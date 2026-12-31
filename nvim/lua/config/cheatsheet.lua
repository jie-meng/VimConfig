-- ============================================================================
-- Cheat sheet - shows only the keymaps defined in this config
-- ============================================================================
-- Nothing is listed by hand: setup() notes which keymaps are set from files
-- under this config, and open() reads the live keymap tables and keeps those.
-- Vim built-ins and plugin defaults are left out. Section titles come from the
-- which-key groups in lua/plugins/utils.lua, except for the keys in SECTIONS.

local M = {}

local MODES = { "n", "x", "i", "t", "o" }
local EXPAND = { [""] = "nxso", [" "] = "nxso", v = "xs", ["!"] = "ic" }
local COLUMN_WIDTH = 56
local KEY_WIDTH = 14

-- Built-in keys we only tweak (e.g. y also copies to the system clipboard): not
-- worth listing. Buffer-local maps on them, like nvim-tree's d, are still shown.
local HIDDEN = {}
for _, lhs in ipairs({ "y", "x", "d", "dd", "D", "p", "<", ">", "<Esc>", "<CR>", "<Tab>", "<S-Tab>" }) do
  HIDDEN[vim.keycode(lhs)] = true
end

-- Characters macOS types for Option+key, shown as the keys to press
local KEY_LABELS = { ["∆"] = "Alt+J", ["˚"] = "Alt+K" }

-- Keys whose prefix is missing or says little about what they do. Keys not listed
-- here go by their prefix. "i|" limits an entry to that mode.
local SECTIONS = {
  ["Window / Buffer"] = {
    "<C-h>", "<C-j>", "<C-k>", "<C-l>", "<Space>sv", "<Space>sh",
    "<Leader>.", "<Leader>,", "<Leader>=", "<Leader>-", "<Leader>[", "<Leader>]",
  },
  ["Terminal"] = { "<F2>", "<S-F2>", "<F3>", "<S-F3>" },
  ["Copilot"] = { "i|<C-l>", "<C-.>", "<C-,>", "<C-/>" },
  ["LSP"] = {
    "gd", "gi", "gr", "gt", "gR", "gs", "gS", "K", "[e", "]e", "<Space>e", "<Space>rn",
    "<Space>ca", "<Space>cf", "<Space>mr", "<Leader>mc", "<Leader>mh",
  },
  ["Git hunk"] = { "g[", "g]", "ih", "<Leader>tb", "<Leader>td" },
}

-- ["g" or "b" (buffer-local) .. raw lhs] = { [mode .. desc] = true }
local ours = {}

local function each_mode(modes, fn)
  for _, mode in ipairs(type(modes) == "table" and modes or { modes }) do
    for char in (EXPAND[mode] or mode):gmatch(".") do
      for m in (EXPAND[char] or char):gmatch(".") do fn(m) end
    end
  end
end

local function record(modes, lhs, desc, is_buffer)
  local id = (is_buffer and "b" or "g") .. vim.keycode(lhs)
  ours[id] = ours[id] or {}
  each_mode(modes, function(m) ours[id][m .. (desc or "")] = true end)
end

-- Must run before any other config module sets a keymap.
function M.setup()
  local config_dir = "@" .. vim.fn.stdpath("config") .. "/"
  local set = vim.keymap.set
  vim.keymap.set = function(mode, lhs, rhs, opts)
    set(mode, lhs, rhs, opts)
    if vim.startswith(debug.getinfo(2, "S").source, config_dir) then
      local buffer = opts and (opts.buffer or opts.buf)
      record(mode, lhs, opts and opts.desc, buffer ~= nil and buffer ~= false)
    end
  end
end

-- `keys = {}` entries of plugin specs are set by lazy.nvim, not by our files.
local function record_lazy_keys()
  local Plugin = require("lazy.core.plugin")
  local Keys = require("lazy.core.handler.keys")
  for _, plugin in pairs(require("lazy.core.config").plugins) do
    for _, key in pairs(Keys.resolve(Plugin.values(plugin, "keys", true))) do
      record(key.mode, key.lhs, key.desc, key.ft ~= nil)
    end
  end
end

-- Keys like <C-h> have two raw forms; the alternate one is what vim.keycode() returns.
local function raw_lhs(keymap) return keymap.lhsrawalt or keymap.lhsraw end

-- keymap: an entry of nvim_get_keymap() / nvim_buf_get_keymap(). The description
-- has to match too, as a plugin may have replaced our mapping on the same key.
local function is_ours(keymap)
  if keymap.buffer == 0 and HIDDEN[raw_lhs(keymap)] then return false end
  local modes = ours[(keymap.buffer ~= 0 and "b" or "g") .. raw_lhs(keymap)]
  local found = false
  if modes and (keymap.callback or (keymap.rhs or "") ~= "") then
    each_mode(keymap.mode, function(m) found = found or modes[m .. (keymap.desc or "")] == true end)
  end
  return found
end

local function group_names()
  local names = {}
  for _, mapping in ipairs(require("which-key.config").mappings) do
    if mapping.group and mapping.mode == "n" and type(mapping.desc) == "string" then
      names[vim.keycode(mapping.lhs)] = mapping.desc
    end
  end
  return names
end

-- Resolved on use, as <Leader> is not set yet when this file loads
local function section_overrides()
  local titles = {}
  for title, keys in pairs(SECTIONS) do
    for _, key in ipairs(keys) do
      local mode, lhs = key:match("^(%a|)(.+)$")
      lhs = (lhs or key):gsub("<Leader>", function() return vim.g.mapleader or "\\" end)
      titles[(mode or "") .. vim.keycode(lhs)] = title
    end
  end
  return titles
end

-- Returns a list of { title, items = { { key, modes, desc } } }
local function collect()
  record_lazy_keys()
  local names = group_names()
  local overrides = section_overrides()
  local sections, by_title, by_item = {}, {}, {}

  local function add(keymap, mode)
    if not is_ours(keymap) then return end
    local key = KEY_LABELS[keymap.lhs] or keymap.lhs:gsub(" ", "<Space>")
    local desc = keymap.desc or keymap.rhs or "(no description)"
    local item = by_item[keymap.buffer .. key .. desc]
    if item then
      item.modes = item.modes .. mode
      return
    end

    local raw = raw_lhs(keymap)
    local title = overrides[mode .. "|" .. raw] or overrides[raw]
    for len = #raw, 1, -1 do
      title = title or names[raw:sub(1, len)]
    end
    title = title or (keymap.buffer ~= 0 and "This buffer" or "General")

    local section = by_title[title]
    if not section then
      section = { title = title, items = {} }
      by_title[title] = section
      table.insert(sections, section)
    end
    item = { key = key, modes = mode, desc = desc }
    by_item[keymap.buffer .. key .. desc] = item
    table.insert(section.items, item)
  end

  for _, mode in ipairs(MODES) do
    local shadowed = {}
    for _, keymap in ipairs(vim.api.nvim_buf_get_keymap(0, mode)) do
      shadowed[keymap.lhsraw] = true
      add(keymap, mode)
    end
    for _, keymap in ipairs(vim.api.nvim_get_keymap(mode)) do
      if not shadowed[keymap.lhsraw] then add(keymap, mode) end
    end
  end

  for _, section in ipairs(sections) do
    table.sort(section.items, function(a, b) return a.key < b.key end)
  end
  -- Biggest first, so the columns end up balanced
  table.sort(sections, function(a, b)
    if #a.items ~= #b.items then return #a.items > #b.items end
    return a.title < b.title
  end)
  return sections
end

local function pad(text, width)
  if vim.fn.strdisplaywidth(text) > width then
    while vim.fn.strdisplaywidth(text) > width - 1 do
      text = vim.fn.strcharpart(text, 0, vim.fn.strchars(text) - 1)
    end
    text = text .. "…"
  end
  return text .. string.rep(" ", width - vim.fn.strdisplaywidth(text))
end

-- Lay sections out in columns; returns lines and { row, start, end, hl } marks
local function layout(sections, column_count)
  local columns = {}
  for i = 1, column_count do columns[i] = {} end
  for _, section in ipairs(sections) do
    local column = columns[1]
    for _, candidate in ipairs(columns) do
      if #candidate < #column then column = candidate end
    end
    table.insert(column, { title = section.title })
    vim.list_extend(column, section.items)
    table.insert(column, {})
  end

  local height = 0
  for _, column in ipairs(columns) do height = math.max(height, #column) end

  local lines, marks = {}, {}
  for row = 1, height do
    local line = ""
    for _, column in ipairs(columns) do
      local cell = column[row] or {}
      local start = #line + 1
      if cell.title then
        line = line .. " " .. pad(cell.title, COLUMN_WIDTH - 1)
        table.insert(marks, { row - 1, start, #line, "Title" })
      elseif cell.key then
        local key = pad(cell.key, KEY_WIDTH)
        -- Normal mode is the default, so only other modes are spelled out
        local modes = cell.modes == "n" and "" or " [" .. cell.modes .. "]"
        line = line .. " " .. key .. " " .. pad(cell.desc .. modes, COLUMN_WIDTH - KEY_WIDTH - 2)
        table.insert(marks, { row - 1, start, start + #key, "Special" })
      else
        line = line .. string.rep(" ", COLUMN_WIDTH)
      end
    end
    lines[row] = (line:gsub("%s+$", ""))
  end
  return lines, marks
end

function M.open()
  local column_count = math.max(1, math.floor((vim.o.columns - 4) / COLUMN_WIDTH))
  local sections = collect()
  column_count = math.min(column_count, math.max(1, #sections))
  local lines, marks = layout(sections, column_count)

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  local ns = vim.api.nvim_create_namespace("cheatsheet")
  for _, mark in ipairs(marks) do
    vim.api.nvim_buf_set_extmark(buf, ns, mark[1], mark[2], {
      end_col = math.min(mark[3], #lines[mark[1] + 1]),
      hl_group = mark[4],
    })
  end
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "cheatsheet"

  local width = math.min(column_count * COLUMN_WIDTH, vim.o.columns - 2)
  local height = math.max(1, math.min(#lines, vim.o.lines - 4))
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1),
    col = math.max(0, math.floor((vim.o.columns - width) / 2)),
    style = "minimal",
    border = "rounded",
    title = " My keymaps ",
    title_pos = "center",
    footer = " / search   q close ",
    footer_pos = "center",
  })
  vim.wo[win].wrap = false

  local function close()
    if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end
  end
  for _, key in ipairs({ "q", "<Esc>" }) do
    vim.keymap.set("n", key, close, { buffer = buf, silent = true, nowait = true, desc = "Close cheat sheet" })
  end
  vim.api.nvim_create_autocmd("WinLeave", { buffer = buf, once = true, callback = vim.schedule_wrap(close) })
end

-- Fuzzy search over the same keymaps
function M.search()
  record_lazy_keys()
  require("telescope.builtin").keymaps({ modes = MODES, filter = is_ours })
end

return M
