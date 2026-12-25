
local autocmd = vim.api.nvim_create_autocmd
local augroup = vim.api.nvim_create_augroup

-- Patch vim.treesitter.start to never throw. Neovim 0.12+ built-in ftplugins
-- (e.g. ftplugin/lua.lua) call it without pcall. A stale nvim-treesitter
-- parser can produce "Invalid field name" query errors that propagate into
-- async contexts like diffview's buffer-creation coroutine, causing
-- "Failed to create diff buffer" errors. Run :TSUpdate to fix the mismatch.
do
  local _ts_start = vim.treesitter.start
  ---@diagnostic disable-next-line: duplicate-set-field
  vim.treesitter.start = function(...)
    pcall(_ts_start, ...)
  end
end

-- Enable treesitter highlighting for all filetypes (nvim 0.12+ owns this, not nvim-treesitter).
-- pcall silently skips filetypes without a parser.
augroup("TreesitterHighlight", { clear = true })
autocmd("FileType", {
  group = "TreesitterHighlight",
  callback = function()
    pcall(vim.treesitter.start)
  end,
})

-- Always disable auto comment on new line for all buffers
autocmd("BufEnter", {
  callback = function()
    vim.opt_local.formatoptions:remove({"c", "r", "o"})
  end,
})

-- File type specific indentation
augroup("FileTypeIndent", { clear = true })
autocmd("FileType", {
    group = "FileTypeIndent",
    pattern = { "javascript", "typescript", "yaml", "yml", "json" },
    callback = function()
        vim.opt_local.tabstop = 2
        vim.opt_local.shiftwidth = 2
    end,
})

-- Java file type detection
autocmd({ "BufNewFile", "BufRead" }, {
    pattern = { "*.java", "*.jav", "*.aidl" },
    callback = function()
        vim.bo.filetype = "java"
    end,
})

-- Highlight current line and column on window focus
augroup("CursorHighlight", { clear = true })
autocmd("WinLeave", {
    group = "CursorHighlight",
    callback = function()
        vim.opt.cursorline = false
        vim.opt.cursorcolumn = false
    end,
})
autocmd("WinEnter", {
    group = "CursorHighlight",
    callback = function()
        vim.opt.cursorline = true
        vim.opt.cursorcolumn = true
    end,
})

-- Quickfix window positioning
augroup("QuickFixPosition", { clear = true })
autocmd("FileType", {
    group = "QuickFixPosition",
    pattern = "qf",
    callback = function()
        vim.cmd("wincmd J")
        -- Close quickfix with 'q' and return cursor to editor
        vim.keymap.set("n", "q", ":cclose<CR>:wincmd p<CR>", { buffer = true, silent = true, desc = "Close quickfix" })
    end,
})

-- Close preview window when completion is done
autocmd("CompleteDone", {
    callback = function()
        if vim.fn.pumvisible() == 0 then
            vim.cmd("pclose")
        end
    end,
})

-- Remember last position in file
autocmd("BufReadPost", {
    callback = function()
        local mark = vim.api.nvim_buf_get_mark(0, '"')
        local lnum = mark[1]
        local last_line = vim.api.nvim_buf_line_count(0)
        if lnum > 0 and lnum <= last_line then
            vim.api.nvim_win_set_cursor(0, mark)
        end
    end,
})

-- Trim whitespace on save, except where trailing spaces have a meaning:
-- line breaks in Markdown, context lines in diffs
local keep_trailing_space = { markdown = true, diff = true }
autocmd("BufWritePre", {
    callback = function()
        if keep_trailing_space[vim.bo.filetype] then return end
        local save_cursor = vim.fn.getpos(".")
        vim.cmd([[keeppatterns %s/\s\+$//e]])
        vim.fn.setpos(".", save_cursor)
    end,
})

-- C/C++ Header/Source file switching (:A command)
augroup("CppHeaderSwitch", { clear = true })

-- Create :A command for switching between header and source files
vim.api.nvim_create_user_command('A', function()
    local current_file = vim.fn.expand('%:p')
    local file_ext = vim.fn.expand('%:e')
    local file_base = vim.fn.expand('%:p:r')

    local alternate_file = nil

    if file_ext == 'h' or file_ext == 'hpp' or file_ext == 'hxx' then
        -- Header file, look for source
        local source_extensions = {'cpp', 'cc', 'cxx', 'c'}
        for _, ext in ipairs(source_extensions) do
            local candidate = file_base .. '.' .. ext
            if vim.fn.filereadable(candidate) == 1 then
                alternate_file = candidate
                break
            end
        end
    elseif file_ext == 'cpp' or file_ext == 'cc' or file_ext == 'cxx' or file_ext == 'c' then
        -- Source file, look for header
        local header_extensions = {'h', 'hpp', 'hxx'}
        for _, ext in ipairs(header_extensions) do
            local candidate = file_base .. '.' .. ext
            if vim.fn.filereadable(candidate) == 1 then
                alternate_file = candidate
                break
            end
        end
    end

    if alternate_file then
        vim.cmd('edit ' .. alternate_file)
    else
        print('Alternate file not found')
    end
end, { desc = 'Switch between header and source file' })

-- Key mapping for :A command in C/C++ files
autocmd("FileType", {
    group = "CppHeaderSwitch",
    pattern = { "c", "cpp", "cc", "cxx" },
    callback = function()
        vim.keymap.set("n", "<Leader>a", ":A<CR>", { buffer = true, desc = "Alternate file" })
    end,
})

-- Jenkinsfile variants detection (e.g., Jenkinsfile-server, Jenkinsfile-prod)
-- Neovim's default filetype.vim only matches exactly 'Jenkinsfile'.
-- Extend it so any filename beginning with 'Jenkinsfile-' and without an extension is treated as Groovy.
augroup("JenkinsfileDetection", { clear = true })
autocmd({ "BufNewFile", "BufRead" }, {
    group = "JenkinsfileDetection",
    pattern = { "Jenkinsfile-*", "Jenkinsfile_*" },
    callback = function(ev)
        -- Guard: skip if an explicit extension exists (e.g., Jenkinsfile-test.groovy)
        local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(ev.buf), ":t")
        if name:match("%.[%w_.-]+$") then return end
        vim.bo[ev.buf].filetype = "groovy"
    end,
})

-- Handle *.template files: detect filetype from the real preceding extension.
-- e.g., server_config.yaml.template -> yaml, nginx.conf.template -> nginx
augroup("TemplateFiletype", { clear = true })
autocmd({ "BufNewFile", "BufRead" }, {
    group = "TemplateFiletype",
    pattern = "*.template",
    callback = function(ev)
        local fname = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(ev.buf), ":t")
        local without_template = fname:gsub("%.template$", "")
        local ft = vim.filetype.match({ filename = without_template })
        if ft then
            vim.bo[ev.buf].filetype = ft
        end
    end,
})

-- PlantUML filetype detection
augroup("PlantumlFiletype", { clear = true })
autocmd({ "BufNewFile", "BufRead" }, {
    group = "PlantumlFiletype",
    pattern = { "*.puml", "*.plantuml", "*.pu" },
    callback = function(ev)
        vim.bo[ev.buf].filetype = "plantuml"
    end,
})

-- Markdown helpers. Buffer-local mappings under <Leader>m — these
-- keys do nothing in non-markdown buffers.
augroup("MarkdownMaps", { clear = true })
autocmd("FileType", {
    group = "MarkdownMaps",
    pattern = "markdown",
    callback = function(ev)
        vim.keymap.set("n", "<Leader>mi", function()
            require("config.markdown").paste_image()
        end, { buffer = ev.buf, desc = "Markdown: paste media (image/video/audio)" })
        vim.keymap.set("n", "<Leader>mz", function()
            require("config.markdown").resize_image()
        end, { buffer = ev.buf, desc = "Markdown: zoom/resize image or video" })
        vim.keymap.set("n", "<Leader>mt", function()
            require("config.markdown").insert_table()
        end, { buffer = ev.buf, desc = "Markdown: insert table at cursor" })
        vim.keymap.set("n", "<Leader>md", function()
            require("config.markdown").cleanup_assets()
        end, { buffer = ev.buf, desc = "Markdown: delete unused assets" })
    end,
})

