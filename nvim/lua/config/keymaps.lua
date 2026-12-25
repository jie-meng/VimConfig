-- ============================================================================
-- Keymaps Configuration
-- ============================================================================

local keymap = vim.keymap

-- Remap C-p to C-i (same as vim config)
keymap.set("n", "<C-p>", "<C-i>", { desc = "Jump forward" })

-- Split window
keymap.set("n", "<Space>sv", ":vsplit<CR>", { desc = "Vertical split" })
keymap.set("n", "<Space>sh", ":split<CR>", { desc = "Horizontal split" })

-- Vimdiff
keymap.set("n", "<Space>ds", ":diffthis<CR>", { desc = "Diff this" })

-- Quick edit and reload config
keymap.set("n", "<Leader><F2>", ":e ~/.config/nvim/init.lua<CR>", { desc = "Edit config" })
keymap.set("n", "<Leader>si", ":source ~/.config/nvim/init.lua<CR>", { desc = "Reload config" })

-- Change buffer
keymap.set("n", "<Leader>[", ":bp<CR>", { desc = "Previous buffer" })
keymap.set("n", "<Leader>]", ":bn<CR>", { desc = "Next buffer" })

-- Use "x", not "v": "v" also covers Select mode, where typing over a snippet
-- placeholder would run these mappings instead of inserting the character.
keymap.set("i", "<C-v>", "<ESC>\"+pa", { desc = "Paste from clipboard" })
keymap.set("x", "<C-c>", "\"+y", { desc = "Copy to clipboard" })
keymap.set("x", "<C-d>", "\"+d", { desc = "Cut to clipboard" })
keymap.set("n", "y", "\"+y", { desc = "Yank to system clipboard" })
keymap.set("x", "y", "\"+y", { desc = "Yank to system clipboard" })
keymap.set("n", "x", "\"+x", { desc = "Cut to system clipboard" })
keymap.set("x", "x", "\"+x", { desc = "Cut to system clipboard" })
keymap.set("n", "dd", '"+dd', { desc = "Delete line to system clipboard" })
keymap.set("n", "D", '"+D', { desc = "Delete to end of line to system clipboard" })
keymap.set("x", "d", '"+d', { desc = "Delete selection to system clipboard" })

-- Paste from system clipboard with p
keymap.set("n", "p", '"+p', { desc = "Paste from system clipboard" })
keymap.set("x", "p", '"+p', { desc = "Paste from system clipboard" })

-- Move
keymap.set("n", "mb", "^", { desc = "Move to beginning of line" })
keymap.set("n", "me", "$", { desc = "Move to end of line" })
keymap.set("x", "mb", "^", { desc = "Move to beginning of line" })
keymap.set("x", "me", "$", { desc = "Move to end of line" })
keymap.set("n", "mu", "<C-b>M", { desc = "Page up and center cursor" })
keymap.set("n", "md", "<C-f>M", { desc = "Page down and center cursor" })
keymap.set("x", "mu", "<C-b>M", { desc = "Page up and center cursor" })
keymap.set("x", "md", "<C-f>M", { desc = "Page down and center cursor" })
keymap.set("n", "mo", ":A<CR>", { desc = "Switch to alternate file" })
keymap.set("n", "mw", ":w<CR>", { desc = "Write file" })
keymap.set("n", "mr", ":e<CR>", { desc = "Reload file" })
keymap.set("n", "mq", ":q<CR>", { desc = "Quit" })
keymap.set("n", "mx", ":qa!<CR>", { desc = "Quit all (discard changes)" })
keymap.set("n", "mn", ":noh<CR>", { desc = "Clear search highlight" })

-- Alt + J/K move line (Mac symbols: ∆ = Alt+J, ˚ = Alt+K)
keymap.set("n", "∆", ":m .+1<CR>==", { desc = "Move line down" })
keymap.set("n", "˚", ":m .-2<CR>==", { desc = "Move line up" })
keymap.set("i", "∆", "<Esc>:m .+1<CR>==gi", { desc = "Move line down" })
keymap.set("i", "˚", "<Esc>:m .-2<CR>==gi", { desc = "Move line up" })
keymap.set("x", "∆", ":m '>+1<CR>gv=gv", { desc = "Move selection down" })
keymap.set("x", "˚", ":m '<-2<CR>gv=gv", { desc = "Move selection up" })

-- Shifting blocks visually
keymap.set("n", ">", ">>", { desc = "Indent line" })
keymap.set("n", "<", "<<", { desc = "Unindent line" })
keymap.set("x", ">", ">gv", { desc = "Indent selection" })
keymap.set("x", "<", "<gv", { desc = "Unindent selection" })

-- Tab for indenting in normal and visual mode
keymap.set("x", "<Tab>", ">gv", { desc = "Indent selection" })
keymap.set("x", "<S-Tab>", "<gv", { desc = "Unindent selection" })

-- Tab for indenting in insert mode (only indent cursor position, not whole line)
keymap.set("i", "<Tab>", function()
  if vim.fn.pumvisible() == 1 then
    return "<C-n>"  -- Navigate completion menu
  else
    -- Insert spaces based on shiftwidth (respects expandtab setting)
    local sw = vim.bo.shiftwidth
    if vim.bo.expandtab then
      return string.rep(" ", sw)  -- Insert spaces
    else
      return "\t"  -- Insert actual tab character
    end
  end
end, { expr = true, desc = "Indent at cursor or next completion" })

keymap.set("i", "<S-Tab>", function()
  if vim.fn.pumvisible() == 1 then
    return "<C-p>"  -- Navigate completion menu backwards
  else
    return "<C-d>"  -- Unindent
  end
end, { expr = true, desc = "Unindent or previous completion" })

-- F4 in normal mode: Toggle quickfix window
keymap.set({"n", "v", "t"}, "<F4>", function()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.fn.getwininfo(win)[1].quickfix == 1 then
      vim.cmd("cclose")
      return
    end
  end
  vim.cmd("copen")
end, { desc = "Toggle quickfix window" })

-- Disable auto-insert-line after RETURN on autocomplete
keymap.set("i", "<CR>", function()
    return vim.fn.pumvisible() == 1 and "<C-Y>" or "<CR>"
end, { expr = true, desc = "Smart enter" })

-- Resize window
keymap.set("n", "<Leader>.", ":vertical resize +10<CR>", { desc = "Increase width" })
keymap.set("n", "<Leader>,", ":vertical resize -10<CR>", { desc = "Decrease width" })
keymap.set("n", "<Leader>=", ":resize +10<CR>", { desc = "Increase height" })
keymap.set("n", "<Leader>-", ":resize -10<CR>", { desc = "Decrease height" })

-- Better window navigation
keymap.set("n", "<C-h>", "<C-w>h", { desc = "Go to left window" })
keymap.set("n", "<C-j>", "<C-w>j", { desc = "Go to lower window" })
keymap.set("n", "<C-k>", "<C-w>k", { desc = "Go to upper window" })
keymap.set("n", "<C-l>", "<C-w>l", { desc = "Go to right window" })

-- Toggle wrap (global, affects all existing and new buffers in this session)
keymap.set("n", "<Space>W", function()
  vim.o.wrap = not vim.o.wrap
  local new_wrap = vim.o.wrap
  -- Update all existing windows to match the global setting
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    vim.wo[win].wrap = new_wrap
  end
  vim.notify("wrap: " .. (new_wrap and "on" or "off"))
end, { desc = "Toggle line wrap" })

-- Clear search highlight and close floats attached to this window (diagnostics)
keymap.set("n", "<Esc>", function()
  vim.cmd("nohlsearch")
  local win = vim.api.nvim_get_current_win()
  for _, float in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local config = vim.api.nvim_win_get_config(float)
    if config.relative ~= "" and config.win == win then
      vim.api.nvim_win_close(float, true)
    end
  end
end, { desc = "Clear search highlight, close floats" })

-- Disable F1-F12 in insert mode
for i = 1, 12 do
  keymap.set("i", "<F" .. i .. ">", "<Nop>", { desc = "Disable F" .. i .. " in insert mode" })
end

-- AI Completion Provider management
keymap.set("n", "<Leader>At", ":AICompletionProviderSwitch<CR>", { desc = "Toggle AI completion provider (Copilot/Minuet)" })
keymap.set("n", "<Leader>As", ":AICompletionProviderStatus<CR>", { desc = "Show current AI completion provider" })
keymap.set("n", "<Leader>Ac", ":AICompletionProviderSwitch copilot<CR>", { desc = "Switch to Copilot" })
keymap.set("n", "<Leader>Am", ":AICompletionProviderSwitch minuet<CR>", { desc = "Switch to Minuet" })

-- AI BGM toggle
keymap.set("n", "<F10>", function()
  vim.fn.jobstart("bgm toggle")
end, { desc = "Toggle AI BGM" })

-- PlantUML / Mermaid preview (F8) — renders to /tmp to avoid cluttering source dir
keymap.set("n", "<F8>", function()
  local filepath = vim.api.nvim_buf_get_name(0)
  local ft = vim.bo.filetype
  local opener = vim.fn.has("macunix") == 1 and "open" or "xdg-open"

  if ft == "plantuml" then
    local tmpdir = "/tmp/plantuml-preview"
    vim.fn.mkdir(tmpdir, "p")
    local basename = vim.fn.fnamemodify(filepath, ":t:r")
    local out = tmpdir .. "/preview.svg"
    vim.fn.jobstart({ "plantuml", "-tsvg", "-o", tmpdir, filepath }, {
      on_exit = function(_, code)
        if code == 0 then
          os.remove(out)
          os.rename(tmpdir .. "/" .. basename .. ".svg", out)
          vim.fn.jobstart({ opener, out })
          vim.notify("PlantUML preview: " .. vim.fn.fnamemodify(out, ":t"), vim.log.levels.INFO)
        else
          vim.notify("PlantUML render failed (exit " .. code .. ")", vim.log.levels.ERROR)
        end
      end,
    })
    return
  end

  if ft == "mermaid" then
    local tmpdir = "/tmp/mermaid-preview"
    vim.fn.mkdir(tmpdir, "p")
    local out = tmpdir .. "/preview.svg"
    vim.fn.jobstart({ "mmdc", "-i", filepath, "-o", out }, {
      on_exit = function(_, code)
        if code == 0 then
          vim.fn.jobstart({ opener, out })
          vim.notify("Mermaid preview: " .. vim.fn.fnamemodify(out, ":t"), vim.log.levels.INFO)
        else
          vim.notify("Mermaid render failed (exit " .. code .. ")", vim.log.levels.ERROR)
        end
      end,
    })
    return
  end

  vim.notify("Not a plantuml or mmd file", vim.log.levels.WARN)
end, { desc = "Preview diagram (PlantUML / Mermaid)" })

-- Render mermaid code block under cursor (<Space>md) — cursor must be on a
-- ```mermaid line; output image is written next to the source file.
-- (In nvim-tree the buffer-local <Space>md render of .mmd files takes over.)
keymap.set("n", "<Space>md", function()
  require("config.mermaid").render_block()
end, { desc = "Render mermaid block under cursor" })

-- Copy file:line:code to clipboard (for AI context)
keymap.set("n", "<space>yl", function()
  local filepath = vim.api.nvim_buf_get_name(0)
  local cursor = vim.api.nvim_win_get_cursor(0)
  local line_num = cursor[1]
  local line_content = vim.fn.getline(line_num)
  local lines = {
    "File: " .. filepath,
    "Line: " .. line_num,
    "Code: " .. line_content,
  }
  local all = table.concat(lines, "\n")
  vim.fn.setreg('+', all)
  vim.fn.setreg('"', all)
  vim.notify(string.format("Copied: %s:%d — %s", vim.fn.fnamemodify(filepath, ":t"), line_num, line_content), vim.log.levels.INFO)
end, { desc = "Copy file:line:code to clipboard" })

-- Copy file absolute path to clipboard
keymap.set("n", "<space>yf", function()
  local filepath = vim.api.nvim_buf_get_name(0)
  vim.fn.setreg('+', filepath)
  vim.fn.setreg('"', filepath)
  vim.notify(string.format("Copied: %s", filepath), vim.log.levels.INFO)
end, { desc = "Copy file path to clipboard" })

-- Copy file directory to clipboard
keymap.set("n", "<space>yd", function()
  local filepath = vim.api.nvim_buf_get_name(0)
  local dir = vim.fn.fnamemodify(filepath, ":h") .. "/"
  vim.fn.setreg('+', dir)
  vim.fn.setreg('"', dir)
  vim.notify(string.format("Copied: %s", dir), vim.log.levels.INFO)
end, { desc = "Copy file directory to clipboard" })
