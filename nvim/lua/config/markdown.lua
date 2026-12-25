-- ============================================================================
-- Markdown helpers
--
-- Operations (buffer-local, markdown only):
--   * paste_image()  - read the current line, extract a path that points to
--                      a media file (already-dropped path, file:// URL, or
--                      existing link), then copy that file into
--                      <md-basename>.assets/ and replace the line/segment
--                      with the proper Markdown link:
--                        image -> ![name](path)
--                        video -> <video src="path" controls></video>
--                        audio -> <audio src="path" controls></audio>
--   * resize_image() - find the image/video reference on the current line,
--                      prompt for a size percentage (default 50) and rewrite:
--                        image -> <img src="..." style="zoom:N%;" />
--                        video -> <video src="..." style="width:N%;" controls></video>
--                      Audio is not supported (no visual size).
--   * insert_table() - prompt for rows x cols (e.g. "3x4"), insert a
--                      markdown table at the current cursor position.
--   * cleanup_assets() - scan <basename>.assets/ for files not referenced
--                        in the document and offer to delete them.
--
-- Keybindings (under <Leader>m, buffer-local):
--   <Leader>mi  - paste media (image/video/audio)
--   <Leader>mz  - zoom/resize image or video
--   <Leader>mt  - insert table
--   <Leader>md  - delete unused assets
-- ============================================================================

local M = {}

-- Extension whitelist (lowercase). Lookup is always done after :lower(),
-- so PNG / Png / png all match.
local IMAGE_EXTS = {
  png = true, jpg = true, jpeg = true, gif = true, webp = true,
  bmp = true, svg = true, tiff = true, tif = true, ico = true,
  avif = true, heic = true, heif = true,
}

local VIDEO_EXTS = {
  mp4 = true, mov = true, avi = true, mkv = true, webm = true,
  flv = true, wmv = true, m4v = true, mpg = true, mpeg = true,
}

local AUDIO_EXTS = {
  mp3 = true, ogg = true, wav = true, flac = true, aac = true,
  m4a = true, opus = true, wma = true,
}

-- Magic-number sniff for cases where the extension is missing or wrong.
-- We only need to read the first ~16 bytes.
local function sniff_image(path)
  local f = io.open(path, "rb")
  if not f then return false end
  local head = f:read(16) or ""
  f:close()
  if #head < 4 then return false end

  -- PNG: 89 50 4E 47 0D 0A 1A 0A
  if head:sub(1, 8) == "\137PNG\r\n\26\n" then return true end
  -- JPEG: FF D8 FF
  if head:sub(1, 3) == "\255\216\255" then return true end
  -- GIF87a / GIF89a
  if head:sub(1, 6) == "GIF87a" or head:sub(1, 6) == "GIF89a" then return true end
  -- BMP
  if head:sub(1, 2) == "BM" then return true end
  -- WebP / AVIF / HEIC: RIFF....WEBP  or  ....ftyp{avif|heic|heif|mif1}
  if head:sub(1, 4) == "RIFF" and head:sub(9, 12) == "WEBP" then return true end
  if #head >= 12 and head:sub(5, 8) == "ftyp" then
    local brand = head:sub(9, 12):lower()
    if brand == "avif" or brand == "heic" or brand == "heix"
       or brand == "heif" or brand == "mif1" or brand == "msf1" then
      return true
    end
  end
  -- TIFF: II*\0 (little-endian) or MM\0* (big-endian)
  if head:sub(1, 4) == "II*\0" or head:sub(1, 4) == "MM\0*" then return true end
  -- SVG: text starts with "<?xml" or "<svg"
  local low = head:lower()
  if low:find("^<%?xml") or low:find("^<svg") then return true end

  return false
end

local function is_markdown_buffer()
  if vim.bo.filetype ~= "markdown" then
    vim.notify("Not a markdown buffer", vim.log.levels.WARN)
    return false
  end
  return true
end

local function current_md_path()
  local path = vim.api.nvim_buf_get_name(0)
  if path == nil or path == "" then
    vim.notify("Save the markdown file first so the image can live next to it", vim.log.levels.ERROR)
    return nil
  end
  return path
end

local function expand_path(path)
  path = vim.fn.expand(path)
  if path:sub(1, 1) ~= "/" then
    path = vim.fn.fnamemodify(path, ":p")
  end
  return path
end

local function assets_dir_for(md_path)
  local dir = vim.fn.fnamemodify(md_path, ":h")
  local stem = vim.fn.fnamemodify(md_path, ":t:r")
  return dir .. "/" .. stem .. ".assets"
end

local function ensure_dir(dir)
  if vim.fn.isdirectory(dir) == 1 then return true end
  local ok = vim.fn.mkdir(dir, "p") == 1
  if not ok then
    vim.notify("Failed to create directory: " .. dir, vim.log.levels.ERROR)
  end
  return ok
end

local function read_bytes(p)
  local f = io.open(p, "rb")
  if not f then return nil end
  local data = f:read("*a")
  f:close()
  return data
end

-- Copy src into dst_dir keeping its basename. If something with that name
-- already exists and is byte-identical, reuse it. Otherwise add -1/-2/...
-- to avoid clobbering.
local function copy_into(src, dst_dir)
  local base = vim.fn.fnamemodify(src, ":t")
  local stem = vim.fn.fnamemodify(base, ":r")
  local ext = vim.fn.fnamemodify(base, ":e")
  local dst = dst_dir .. "/" .. base

  if vim.fn.filereadable(dst) == 1 then
    local a = read_bytes(src)
    local b = read_bytes(dst)
    if a and b and a == b then
      return dst, base
    end
    local i = 1
    while true do
      local candidate_name = stem .. "-" .. i .. (ext ~= "" and ("." .. ext) or "")
      local candidate = dst_dir .. "/" .. candidate_name
      if vim.fn.filereadable(candidate) == 0 then
        dst = candidate
        base = candidate_name
        break
      end
      i = i + 1
    end
  end

  local src_data = read_bytes(src)
  if not src_data then
    vim.notify("Failed to read source image: " .. src, vim.log.levels.ERROR)
    return nil
  end
  local out = io.open(dst, "wb")
  if not out then
    vim.notify("Failed to write: " .. dst, vim.log.levels.ERROR)
    return nil
  end
  out:write(src_data)
  out:close()

  return dst, base
end

-- Decide whether `path` points to an image.
--   * extension check is case-insensitive (PNG = png).
--   * content sniff confirms the extension (so a text file named foo.png
--     is rejected) and also catches no-extension or wrong-extension files.
local function is_image_file(path)
  if vim.fn.filereadable(path) == 0 then return false, "file not readable" end
  local ext = vim.fn.fnamemodify(path, ":e"):lower()
  local ext_ok = ext ~= "" and IMAGE_EXTS[ext]
  local sniff_ok = sniff_image(path)
  if ext_ok and sniff_ok then return true end
  if ext_ok and not sniff_ok then
    return false, "extension '." .. ext .. "' but file content is not an image"
  end
  if not ext_ok and sniff_ok then return true end
  if ext == "" then
    return false, "no extension and content does not look like an image"
  end
  return false, "extension '." .. ext .. "' is not an image and content does not look like an image"
end

-- Classify a file as "image", "video", "audio", or nil.
-- Uses extension only (no content sniff for video/audio).
local function classify_media(path)
  if vim.fn.filereadable(path) == 0 then return nil end
  local ext = vim.fn.fnamemodify(path, ":e"):lower()
  if ext == "" then return nil end
  if IMAGE_EXTS[ext] then return "image" end
  if VIDEO_EXTS[ext] then return "video" end
  if AUDIO_EXTS[ext] then return "audio" end
  return nil
end

-- Strip surrounding decoration (quotes, brackets, parens) from the candidate.
local function strip_decor(s)
  s = s:gsub("^%s+", ""):gsub("%s+$", "")
  -- Repeatedly peel matched outer wrappers.
  while #s >= 2 do
    local first, last = s:sub(1, 1), s:sub(-1, -1)
    if (first == '"' and last == '"')
       or (first == "'" and last == "'")
       or (first == "<" and last == ">")
       or (first == "(" and last == ")")
       or (first == "[" and last == "]") then
      s = s:sub(2, -2):gsub("^%s+", ""):gsub("%s+$", "")
    else
      break
    end
  end
  return s
end

-- Normalize what the user dropped/typed:
--   * file:// URL prefix
--   * percent-encoded characters (file:// only)
--   * backslash-escaped spaces (Finder drag on macOS sometimes does this)
--   * surrounding quotes/brackets
local function normalize_path(raw)
  if not raw then return nil end
  local s = strip_decor(raw)
  if s == "" then return nil end

  if s:lower():sub(1, 7) == "file://" then
    s = s:sub(8)
    -- A file:// URL is percent-encoded. Decode %HH.
    s = s:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end)
    -- file://localhost/...  ->  /...
    if s:lower():sub(1, 10) == "localhost/" then
      s = s:sub(10)
    end
  end

  -- Unescape "\ " -> " " (Finder drag style).
  s = s:gsub("\\ ", " ")

  -- Expand ~, env vars; force absolute.
  s = expand_path(s)
  return s
end

-- Try to extract a path from the current line. Returns:
--   path, replace_start, replace_end
-- where replace_start/end are 1-based byte offsets covering the original
-- segment we should swap out (so we can replace just the link, not the whole
-- line). If no good candidate, returns nil.
local function extract_path_from_line(line)
  if not line or line == "" then return nil end

  -- 1) Existing markdown image link: ![alt](path)
  local s, e, _alt, link_path = line:find("!%[([^%]]*)%]%(([^%)]+)%)")
  if s and link_path then
    local p = normalize_path(link_path)
    if p then return p, s, e end
  end

  -- 2) Existing HTML media tag: <img>, <video>, or <audio>.
  for _, tagname in ipairs({ "img", "video", "audio" }) do
    local hs, he = line:find("<" .. tagname .. "[^>]->", 1)
    if hs then
      local tag = line:sub(hs, he)
      local src = tag:match('src%s*=%s*"([^"]+)"')
        or tag:match("src%s*=%s*'([^']+)'")
        or tag:match("src%s*=%s*([^%s/>]+)")
      if src then
        local p = normalize_path(src)
        if p then return p, hs, he end
      end
    end
  end

  -- 3) Bare path on the line. Look for a token containing '/' or starting
  --    with '~'. Be permissive about spaces inside the path: if the entire
  --    trimmed line resolves to a real file, prefer that (handles "My
  --    Folder/foo.png" with literal spaces).
  local trimmed_line = line:gsub("^%s+", ""):gsub("%s+$", "")
  if trimmed_line ~= "" then
    local p = normalize_path(trimmed_line)
    if p and vim.fn.filereadable(p) == 1 then
      local rs = line:find(vim.pesc(trimmed_line), 1, true)
      local re = rs and (rs + #trimmed_line - 1) or nil
      return p, rs, re
    end
  end

  -- 4) Fall back to scanning the line for path-like tokens. We split on
  --    whitespace but keep "\ " (backslash-escaped space, Finder-style)
  --    glued to its surrounding token, since real macOS drag paths look
  --    like /Users/x/My\ Folder/foo.png .
  do
    local i = 1
    local n = #line
    while i <= n do
      -- Skip leading whitespace.
      while i <= n and line:sub(i, i):match("%s") do i = i + 1 end
      if i > n then break end

      local start = i
      while i <= n do
        local ch = line:sub(i, i)
        if ch == "\\" and i < n and line:sub(i + 1, i + 1) == " " then
          i = i + 2  -- consume "\ " as part of the token
        elseif ch:match("%s") then
          break
        else
          i = i + 1
        end
      end
      local stop = i - 1
      local tok = line:sub(start, stop)
      local candidate = strip_decor(tok)

      if candidate:find("/", 1, true) or candidate:sub(1, 1) == "~"
         or candidate:lower():sub(1, 7) == "file://" then
        local p = normalize_path(candidate)
        if p and vim.fn.filereadable(p) == 1 then
          return p, start, stop
        end
      end
    end
  end

  return nil
end

local function replace_segment(line, s, e, replacement)
  return line:sub(1, s - 1) .. replacement .. line:sub(e + 1), s + #replacement - 1
end

function M.paste_image()
  if not is_markdown_buffer() then return end
  local md_path = current_md_path()
  if not md_path then return end

  local row = vim.api.nvim_win_get_cursor(0)[1]
  local line = vim.api.nvim_get_current_line()

  local src_path, seg_s, seg_e = extract_path_from_line(line)
  if not src_path then
    vim.notify("No path found on this line. Drop a file onto the line first.", vim.log.levels.WARN)
    return
  end

  local media_type = classify_media(src_path)
  if not media_type then
    local ext = vim.fn.fnamemodify(src_path, ":e"):lower()
    vim.notify("Unsupported media type: " .. (ext ~= "" and ("." .. ext) or "no extension"), vim.log.levels.ERROR)
    return
  end

  local assets = assets_dir_for(md_path)
  if not ensure_dir(assets) then return end

  local dst, base = copy_into(src_path, assets)
  if not dst or not base then return end

  local rel = vim.fn.fnamemodify(md_path, ":t:r") .. ".assets/" .. base
  local name = vim.fn.fnamemodify(base, ":r")
  local link

  if media_type == "image" then
    link = string.format("![%s](%s)", name, rel)
  elseif media_type == "video" then
    link = string.format('<video src="%s" controls></video>', rel)
  elseif media_type == "audio" then
    link = string.format('<audio src="%s" controls></audio>', rel)
  end

  if seg_s and seg_e then
    local new_line, end_col = replace_segment(line, seg_s, seg_e, link)
    vim.api.nvim_buf_set_lines(0, row - 1, row, false, { new_line })
    vim.api.nvim_win_set_cursor(0, { row, end_col })
  else
    vim.api.nvim_set_current_line(link)
    vim.api.nvim_win_set_cursor(0, { row, #link })
  end

  vim.notify("Pasted " .. media_type .. ": " .. rel, vim.log.levels.INFO)
end

-- Resize the media reference on the current line.
--   Images: ![alt](path) or <img .../>  ->  <img src="..." style="zoom:N%;" />
--   Videos: <video ...></video>          ->  <video src="..." style="width:N%;" controls></video>
--   Audio:  not supported (no visual size).
function M.resize_image()
  if not is_markdown_buffer() then return end
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local line = vim.api.nvim_get_current_line()

  local s, e, alt, src, media_kind

  -- 1) Markdown image link: ![alt](path)
  s, e, alt, src = line:find("!%[([^%]]*)%]%(([^%)]+)%)")
  if s then
    media_kind = "image"
  end

  -- 2) HTML <img> tag
  if not media_kind then
    s, e = line:find("<img[^>]->")
    if s then
      media_kind = "image"
      local tag = line:sub(s, e)
      src = tag:match('src%s*=%s*"([^"]+)"')
        or tag:match("src%s*=%s*'([^']+)'")
        or tag:match("src%s*=%s*([^%s/>]+)")
      alt = tag:match('alt%s*=%s*"([^"]*)"')
        or tag:match("alt%s*=%s*'([^']*)'")
        or ""
      if not src then
        vim.notify("Could not parse <img> src", vim.log.levels.WARN)
        return
      end
    end
  end

  -- 3) HTML <video> tag
  if not media_kind then
    s, e = line:find("<video[^>]*>.-</video>")
    if s then
      media_kind = "video"
      local tag = line:sub(s, e)
      src = tag:match('src%s*=%s*"([^"]+)"')
        or tag:match("src%s*=%s*'([^']+)'")
        or tag:match("src%s*=%s*([^%s/>]+)")
      if not src then
        vim.notify("Could not parse <video> src", vim.log.levels.WARN)
        return
      end
    end
  end

  -- 4) HTML <audio> tag — reject
  if not media_kind then
    if line:find("<audio[^>]->") then
      vim.notify("Cannot resize audio", vim.log.levels.WARN)
      return
    end
    vim.notify("No image or video on this line", vim.log.levels.WARN)
    return
  end

  local prompt_label = media_kind == "video" and "Width % (default 50): " or "Zoom % (default 50): "
  vim.ui.input({
    prompt = prompt_label,
    default = "",
  }, function(input)
    if input == nil then return end -- Esc cancels
    local pct = 50
    if input ~= "" then
      local n = tonumber(input)
      if not n then
        vim.notify("Not a number: " .. input, vim.log.levels.WARN)
        return
      end
      pct = math.floor(n + 0.5)
    end

    local replacement
    if media_kind == "video" then
      replacement = string.format(
        '<video src="%s" style="width:%d%%;" controls></video>',
        src, pct
      )
    else
      if alt == nil or alt == "" then
        alt = vim.fn.fnamemodify(src, ":t:r")
      end
      replacement = string.format(
        '<img src="%s" alt="%s" style="zoom:%d%%;" />',
        src, alt, pct
      )
    end

    local new_line = line:sub(1, s - 1) .. replacement .. line:sub(e + 1)
    vim.api.nvim_buf_set_lines(0, row - 1, row, false, { new_line })
  end)
end

function M.insert_table()
  if not is_markdown_buffer() then return end
  vim.ui.input({
    prompt = "Table size (rows x cols, e.g. 3x4): ",
    default = "2x2",
  }, function(input)
    if not input or input == "" then return end
    local rows, cols = input:match("(%d+)%s*[xX]%s*(%d+)")
    if not rows or not cols then
      vim.notify("Invalid format. Use NxM, e.g. 3x4", vim.log.levels.WARN)
      return
    end
    rows = tonumber(rows)
    cols = tonumber(cols)
    if rows < 1 or cols < 1 then
      vim.notify("Rows and cols must be >= 1", vim.log.levels.WARN)
      return
    end

    local function make_row(cells)
      return "| " .. table.concat(cells, " | ") .. " |"
    end

    local cells = {}
    for _ = 1, cols do
      table.insert(cells, " ")
    end
    local header = make_row(cells)
    local separator = make_row(vim.tbl_map(function() return "---" end, cells))
    local data_row = make_row(cells)

    local lines = { header, separator }
    for _ = 1, rows do
      table.insert(lines, data_row)
    end

    local row = vim.api.nvim_win_get_cursor(0)[1]
    vim.api.nvim_buf_set_lines(0, row, row, false, lines)
    -- Move cursor to first cell (header row, first column content)
    vim.api.nvim_win_set_cursor(0, { row + 1, 2 })
    vim.cmd("startinsert")
  end)
end

function M.cleanup_assets()
  if not is_markdown_buffer() then return end
  local md_path = current_md_path()
  if not md_path then return end

  local assets = assets_dir_for(md_path)
  if vim.fn.isdirectory(assets) ~= 1 then
    vim.notify("No assets directory: " .. vim.fn.fnamemodify(assets, ":~."), vim.log.levels.INFO)
    return
  end

  local basename = vim.fn.fnamemodify(md_path, ":t:r")
  local rel_prefix = basename .. ".assets/"
  local files = vim.fn.readdir(assets)
  if not files or #files == 0 then
    vim.notify("Assets directory is empty", vim.log.levels.INFO)
    return
  end

  local buf = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
  local unused = {}
  for _, f in ipairs(files) do
    local full = assets .. "/" .. f
    if vim.fn.isdirectory(full) == 0 and not f:match("^%.") then
      if not buf:find(rel_prefix .. f, 1, true) then
        table.insert(unused, f)
      end
    end
  end

  if #unused == 0 then
    vim.notify("All assets are referenced. Nothing to clean.", vim.log.levels.INFO)
    return
  end

  vim.ui.input({
    prompt = #unused .. " unused asset(s):\n" .. table.concat(unused, "\n") .. "\n\nDelete? (y/N): ",
    default = "",
  }, function(answer)
    if answer and answer:lower() == "y" then
      local n = 0
      for _, f in ipairs(unused) do
        if vim.fn.delete(assets .. "/" .. f) == 0 then n = n + 1 end
      end
      vim.schedule(function()
        vim.notify("Deleted " .. n .. " unused asset(s)", vim.log.levels.INFO)
        pcall(function() require("nvim-tree.api").tree.reload() end)
      end)
    end
  end)
end

return M
