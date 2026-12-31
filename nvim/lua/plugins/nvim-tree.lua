-- ============================================================================
-- File Explorer (nvim-tree) - replaces NERDTree
-- ============================================================================

-- Constant tree width
local TREE_WIDTH = 50

return {
  "nvim-tree/nvim-tree.lua",
  version = "*",
  lazy = false,
  keys = {
    { "<space>w", ":NvimTreeToggle<CR>", desc = "Toggle file tree" },
    { "<space>j", ":NvimTreeFindFile<CR>", desc = "Find current file in tree" },
  },
  config = function()
    -- File type handlers for different file types
    local file_handlers = {
      audio = {
        extensions = { "mp3", "wav", "pcm", "ogg", "flac", "aac", "m4a", "wma" },
        handler = function(file_path)
          -- Play audio file using playsound command
          local cmd = string.format("playsound '%s'", file_path)
          vim.fn.jobstart(cmd, {
            detach = true,
            on_exit = function(_, exit_code)
              if exit_code ~= 0 then
                vim.notify("Failed to play audio file: " .. file_path, vim.log.levels.WARN)
              else
                vim.notify("Playing: " .. vim.fn.fnamemodify(file_path, ":t"), vim.log.levels.INFO)
              end
            end
          })
        end
      },
      media = {
        extensions = {
          -- Images
          "jpg", "jpeg", "png", "gif", "bmp", "webp", "svg", "tiff", "tif", "ico",
          -- Videos
          "mp4", "avi", "mkv", "mov", "wmv", "flv", "webm", "m4v", "3gp", "ogv",
          -- PDF
          "pdf",
          -- Microsoft Office
          "doc", "docx", "xls", "xlsx", "ppt", "pptx"
        },
        handler = function(file_path)
          -- Open media files with system default application (same as 's' key)
          local filename = vim.fn.fnamemodify(file_path, ":t")
          local cmd

          if vim.fn.has("mac") == 1 then
            cmd = string.format("open '%s'", file_path)
          elseif vim.fn.has("unix") == 1 then
            cmd = string.format("xdg-open '%s'", file_path)
          elseif vim.fn.has("win32") == 1 then
            cmd = string.format("start '' '%s'", file_path)
          else
            vim.notify("Unsupported system for opening media files", vim.log.levels.WARN)
            return
          end

          vim.fn.jobstart(cmd, {
            detach = true,
            on_exit = function(_, exit_code)
              if exit_code == 0 then
                vim.notify("Opening: " .. filename, vim.log.levels.INFO)
              else
                vim.notify("Failed to open: " .. filename, vim.log.levels.WARN)
              end
            end
          })
        end
      },
    }

    -- Function to get file extension
    local function get_file_extension(file_path)
      return string.lower(file_path:match("^.+%.(.+)$") or "")
    end

    -- Function to handle file opening based on type
    local function handle_file_open(file_path)
      local extension = get_file_extension(file_path)

      -- Check each file type handler
      for _, config in pairs(file_handlers) do
        for _, ext in ipairs(config.extensions) do
          if extension == ext then
            config.handler(file_path)
            return true -- File was handled by custom handler
          end
        end
      end

      return false -- File should be opened normally
    end
    -- Disable netrw
    vim.g.loaded_netrw = 1
    vim.g.loaded_netrwPlugin = 1

    require("nvim-tree").setup({
      sort_by = "case_sensitive",
      hijack_cursor = false, -- Don't move cursor to tree when opening
      view = {
        width = TREE_WIDTH,
        side = "left",
        preserve_window_proportions = true, -- Keep window proportions when opening files
        adaptive_size = false, -- Don't auto-resize based on content
      },
      on_attach = function(bufnr)
        local api = require("nvim-tree.api")

        -- Default mappings
        api.map.on_attach.default(bufnr)

        -- Remove default 'f' (live-filter) to avoid conflict with 'fi' mapping
        vim.keymap.del('n', 'f', { buffer = bufnr })

        -- Remove default 'e' (rename basename) so it falls through to normal Vim e (end of word)
        vim.keymap.del('n', 'e', { buffer = bufnr })

        -- Move toggle bookmark from 'm' to 't' to free 'm' for movement combos (mb, me, etc.)
        vim.keymap.del('n', 'm', { buffer = bufnr })
        vim.keymap.set('n', 't', api.marks.toggle, { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = "Toggle bookmark" })
        vim.keymap.del('v', 'm', { buffer = bufnr })
        vim.keymap.set('v', 't', api.marks.toggle, { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = "Toggle bookmark" })

        -- Disable Ctrl-] parent directory root change
        vim.keymap.set('n', '<C-]>', function() end, {
          buffer = bufnr,
          noremap = true,
          silent = true,
          desc = "Disabled in nvim-tree"
        })

        -- Remove default H/M/L (filter toggles) to use for navigation
        pcall(vim.keymap.del, 'n', 'H', { buffer = bufnr })
        pcall(vim.keymap.del, 'n', 'M', { buffer = bufnr })
        pcall(vim.keymap.del, 'n', 'L', { buffer = bufnr })

        -- H/M/L: move to top/middle/bottom of tree (like telescope)
        vim.keymap.set('n', 'H', function()
          vim.cmd('normal! H')
        end, { buffer = bufnr, noremap = true, silent = true, desc = "Go to top of visible area" })

        vim.keymap.set('n', 'M', function()
          vim.cmd('normal! M')
        end, { buffer = bufnr, noremap = true, silent = true, desc = "Go to middle of visible area" })

        vim.keymap.set('n', 'L', function()
          vim.cmd('normal! L')
        end, { buffer = bufnr, noremap = true, silent = true, desc = "Go to bottom of visible area" })

        -- Custom file opening handler
        local function custom_edit()
          local node = api.tree.get_node_under_cursor()
          if not node then return end

          -- Check if this is the parent directory node (..) at the top of tree
          if node.type == "directory" and node.name == ".." then
            -- Do nothing - prevent cd to parent directory
            return
          end

          if node.type == "file" then
            local file_path = node.absolute_path
            -- Try custom handler first
            if not handle_file_open(file_path) then
              -- Fall back to default behavior
              api.node.open.edit()
            end
          else
            -- For directories, use default behavior
            api.node.open.edit()
          end
        end

        -- Override the default <CR> and 'o' mappings
        vim.keymap.set('n', '<CR>', custom_edit, { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = "Open file/folder" })
        vim.keymap.set('n', 'o', custom_edit, { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = "Open file/folder" })

        -- Add custom keymaps from global config
        vim.keymap.set('n', 'mx', ':qa!<CR>', { buffer = bufnr, noremap = true, silent = true, desc = "Quit all (discard changes)" })
        vim.keymap.set('n', 'mq', ':q<CR>', { buffer = bufnr, noremap = true, silent = true, desc = "Quit" })

        -- Shift+C: change root to selected node (change dir)
        vim.keymap.set('n', 'C', function()
          local api = require('nvim-tree.api')
          api.tree.change_root_to_node()
        end, { buffer = bufnr, noremap = true, silent = true, desc = "Change root to selected node" })

        -- Show file/folder info
        local function show_node_info()
          local api = require("nvim-tree.api")
          local node = api.tree.get_node_under_cursor()
          if not node then return end
          local path = node.absolute_path
          local stat = vim.loop.fs_stat(path)
          if not stat then
            vim.notify("Cannot stat: " .. path, vim.log.levels.WARN)
            return
          end
          if node.type == "file" then
            local size = stat.size or 0
            local ext = path:match("%.([^.]+)$") or "(none)"
            local info = string.format(
              "File: %s\nType: %s\nSize: %.1f KB\nModified: %s",
              vim.fn.fnamemodify(path, ":t"),
              ext,
              size / 1024,
              os.date("%Y-%m-%d %H:%M:%S", stat.mtime.sec)
            )
            vim.notify(info, vim.log.levels.INFO, { title = "File Info" })
          elseif node.type == "directory" then
            -- Count files and total size
            local handle = io.popen(string.format('find "%s" -type f | wc -l', path))
            local file_count = handle and tonumber(handle:read("*l")) or 0
            if handle then handle:close() end
            local size_handle = io.popen(string.format('du -sh "%s" 2>/dev/null | cut -f1', path))
            local total_size = size_handle and size_handle:read("*l") or "?"
            if size_handle then size_handle:close() end
            local info = string.format(
              "Folder: %s\nFiles: %d\nSize: %s\nModified: %s",
              vim.fn.fnamemodify(path, ":t"),
              file_count,
              total_size,
              os.date("%Y-%m-%d %H:%M:%S", stat.mtime.sec)
            )
            vim.notify(info, vim.log.levels.INFO, { title = "Folder Info" })
          end
        end
        vim.keymap.set('n', 'fi', show_node_info, { buffer = bufnr, noremap = true, silent = true, desc = "Show file/folder info" })

        -- Copy absolute path of node under cursor to system clipboard
        vim.keymap.set('n', 'yp', function()
          local node = api.tree.get_node_under_cursor()
          if not node then return end
          local path = node.absolute_path
          vim.fn.setreg('+', path)
          vim.notify("Copied: " .. path, vim.log.levels.INFO)
        end, { buffer = bufnr, noremap = true, silent = true, desc = "Copy absolute path to clipboard" })

        -- Shift+F2: open the terminal in the folder under the cursor (or the
        -- folder of the file under the cursor) and activate its venv or ESP-IDF
        vim.keymap.set('n', '<S-F2>', function()
          local node = api.tree.get_node_under_cursor()
          if not node then return end
          -- Folders shown as one line (a/b/c): use the last one
          while node.group_next do node = node.group_next end
          local dir = node.absolute_path
          if vim.fn.isdirectory(dir) == 0 then dir = vim.fs.dirname(dir) end
          require("config.terminal").open_in_dir(dir)
        end, { buffer = bufnr, noremap = true, silent = true, desc = "Open terminal in this folder" })

        -- yy: copy the file/folder to the system clipboard like a file
        -- explorer's "Copy" action — the file/folder itself (not its content).
        -- Pasting in Finder duplicates the file; pasting in an app inserts a
        -- file reference/attachment (works with binary files too). macOS only.
        vim.keymap.set('n', 'yy', function()
          local node = api.tree.get_node_under_cursor()
          if not node then return end
          local path = node.absolute_path
          local fname = vim.fn.fnamemodify(path, ":t")

          local function notify_copied(ok)
            if ok then
              vim.notify("Copied: " .. fname, vim.log.levels.INFO)
            else
              vim.notify("Failed to copy: " .. fname, vim.log.levels.WARN)
            end
          end

          if vim.fn.has("mac") == 1 then
            -- Put a file URL («class furl») on the clipboard — the same
            -- representation Finder uses when copying a file, so Finder and
            -- most apps recognize the paste as a real file/attachment.
            local script = string.format(
              'set the clipboard to (POSIX file %q)', path
            )
            vim.fn.system({ "osascript", "-e", script })
            notify_copied(vim.v.shell_error == 0)
          else
            vim.notify("Copy file to clipboard is only supported on macOS", vim.log.levels.WARN)
          end
        end, { buffer = bufnr, noremap = true, silent = true, desc = "Copy file/folder itself to clipboard (macOS, paste as file)" })

        -- yc: copy the node's content (not the file). Images paste as a
        -- picture; text files paste as text. Other (non-image binary) files
        -- are not supported — pasting their raw bytes would be garbage, so use
        -- yy to copy the file/folder itself instead. macOS only.
        vim.keymap.set('n', 'yc', function()
          local node = api.tree.get_node_under_cursor()
          if not node then return end
          if node.type ~= "file" then
            vim.notify("Copy content only works on files", vim.log.levels.WARN)
            return
          end
          if vim.fn.has("mac") ~= 1 then
            vim.notify("Copy content is only supported on macOS", vim.log.levels.WARN)
            return
          end
          local path = node.absolute_path
          local fname = vim.fn.fnamemodify(path, ":t")
          local ext = string.lower(vim.fn.fnamemodify(path, ":e"))

          local function notify_copied(ok, what)
            if ok then
              vim.notify("Copied " .. what .. ": " .. fname, vim.log.levels.INFO)
            else
              vim.notify("Failed to copy " .. what .. ": " .. fname, vim.log.levels.WARN)
            end
          end

          -- Image formats macOS can place on the clipboard as an actual picture
          local mac_readers = {
            png = "«class PNGf»", jpg = "JPEG picture", jpeg = "JPEG picture",
            gif = "GIF picture", tiff = "TIFF picture", tif = "TIFF picture",
          }
          local reader = mac_readers[ext]
          if reader then
            local script = string.format(
              'set the clipboard to (read (POSIX file %q) as %s)', path, reader
            )
            vim.fn.system({ "osascript", "-e", script })
            notify_copied(vim.v.shell_error == 0, "image")
            return
          end

          -- Heuristic binary detection: if the file contains a NUL byte it is
          -- very likely non-text (and not an image), so warn instead of
          -- pasting garbage. (io.open in binary mode preserves NUL bytes,
          -- unlike vim.fn.readfile which drops them for binary files.)
          local f = io.open(path, "rb")
          if not f then
            vim.notify("Cannot read: " .. fname, vim.log.levels.WARN)
            return
          end
          local raw = f:read("*a") or ""
          f:close()
          if raw:find("\0", 1, true) then
            vim.notify("Cannot copy content of binary file; use yy to copy the file", vim.log.levels.WARN)
            return
          end
          vim.fn.system("pbcopy < " .. vim.fn.shellescape(path))
          notify_copied(vim.v.shell_error == 0, "text")
        end, { buffer = bufnr, noremap = true, silent = true, desc = "Copy file content (image/text) to clipboard" })

        -- Render Mermaid diagram (.mmd) with mmdc: <Space>md (md = mermaid diagram).
        -- Only works on .mmd files; prompts for output format, then theme/style.
        vim.keymap.set('n', '<space>md', function()
          local node = api.tree.get_node_under_cursor()
          if not node then return end
          if node.type ~= "file" then
            vim.notify("Render Mermaid works on .mmd files only", vim.log.levels.WARN)
            return
          end
          local path = node.absolute_path
          if string.lower(vim.fn.fnamemodify(path, ":e")) ~= "mmd" then
            vim.notify("Only .mmd files can be rendered: " .. vim.fn.fnamemodify(path, ":t"), vim.log.levels.WARN)
            return
          end
          require("config.mermaid").render(path)
        end, { buffer = bufnr, noremap = true, silent = true, nowait = true, desc = "Render Mermaid diagram (.mmd)" })

        -- Toggle executable permission on file (chmod a+x / a-x)
        vim.keymap.set('n', 'X', function()
          local node = api.tree.get_node_under_cursor()
          if not node then return end
          if node.type ~= "file" then
            vim.notify("Cannot toggle executable permission on a directory", vim.log.levels.WARN)
            return
          end
          local path = node.absolute_path
          local perms = vim.fn.getfperm(path)
          if perms == "" then
            vim.notify("Cannot read permissions: " .. path, vim.log.levels.WARN)
            return
          end
          local is_executable = perms:sub(3, 3) == "x" or perms:sub(6, 6) == "x" or perms:sub(9, 9) == "x"
          if is_executable then
            vim.fn.system({ "chmod", "a-x", path })
            vim.notify("Removed executable permission: " .. vim.fn.fnamemodify(path, ":t"), vim.log.levels.INFO)
          else
            vim.fn.system({ "chmod", "a+x", path })
            vim.notify("Added executable permission: " .. vim.fn.fnamemodify(path, ":t"), vim.log.levels.INFO)
          end
          vim.schedule(function()
            pcall(api.tree.reload)
          end)
        end, { buffer = bufnr, noremap = true, silent = true, desc = "Toggle executable permission" })

        -- Override delete mapping to handle buffer replacement before deletion
        vim.keymap.set('n', 'd', function()
          local node = api.tree.get_node_under_cursor()
          if not node then return end

          -- If it's a file, replace all windows showing this file with empty buffers
          if node.type == "file" then
            local file_path = node.absolute_path

            -- Find all windows displaying this file
            local windows_with_file = {}
            for _, win in ipairs(vim.api.nvim_list_wins()) do
              local buf = vim.api.nvim_win_get_buf(win)
              if vim.api.nvim_buf_is_valid(buf) then
                local buf_name = vim.api.nvim_buf_get_name(buf)
                if buf_name == file_path then
                  table.insert(windows_with_file, win)
                end
              end
            end

            -- Replace each window with an empty buffer BEFORE deletion
            for _, win in ipairs(windows_with_file) do
              local new_buf = vim.api.nvim_create_buf(true, false)
              vim.api.nvim_win_set_buf(win, new_buf)
            end
          end

          -- Now perform the actual delete operation
          api.fs.remove()
        end, { buffer = bufnr, noremap = true, silent = true, desc = "Delete file/folder" })
      end,
      renderer = {
        group_empty = true,
        icons = {
          show = {
            file = vim.g.icons_enabled,
            folder = vim.g.icons_enabled,
            folder_arrow = true,
            git = true,
          },
          glyphs = {
            default = "",
            symlink = "",
            bookmark = "",
            modified = "●",
            folder = {
              arrow_closed = "▶",
              arrow_open = "▼",
              default = "",
              open = "",
              empty = "",
              empty_open = "",
              symlink = "",
              symlink_open = "",
            },
            git = {
              unstaged = "✗",
              staged = "✓",
              unmerged = "",
              renamed = "➜",
              untracked = "★",
              deleted = "",
              ignored = "◌",
            },
          },
        },
      },
      filters = {
        dotfiles = false,
        custom = { "*.pyc", "*.o", "*.obj", "*.exe", "*.class", ".DS_Store", "*.meta" },
      },
      actions = {
        change_dir = {
          enable = true,
          global = true,
        },
        open_file = {
          resize_window = false, -- Don't resize window when opening files
          quit_on_open = false,  -- Don't close tree when opening files
        },
      },
      update_focused_file = {
        enable = true,
        update_cwd = false,  -- Don't change working directory when focusing files
      },
      git = {
        enable = true,
        ignore = false,
      },
    })

    -- Force a tree reload after any delete. Default nvim-tree relies on
    -- filesystem_watchers to repaint the tree, but on macOS those events can
    -- be missed for nested dirs (e.g. `<basename>.assets`), leaving the
    -- removed file visible in the tree even though the on-disk delete and
    -- the success notification both succeeded. Subscribing here is robust:
    -- it covers the default `d`, the custom `d` below, and any future
    -- delete path.
    do
      local api = require("nvim-tree.api")
      local Event = api.events.Event
      local function reload()
        vim.schedule(function()
          pcall(api.tree.reload)
        end)
      end
      api.events.subscribe(Event.FileRemoved, reload)
      api.events.subscribe(Event.FolderRemoved, reload)
    end

    -- Auto open nvim-tree when starting nvim
    local function open_nvim_tree(data)
      -- buffer is a directory
      local directory = vim.fn.isdirectory(data.file) == 1

      if not directory then
        return
      end

      -- change to the directory
      vim.cmd.cd(data.file)

      -- open the tree
      require("nvim-tree.api").tree.open()

      -- Move focus back to the main window
      vim.cmd("wincmd p")
    end

    vim.api.nvim_create_autocmd({ "VimEnter" }, { callback = open_nvim_tree })

    -- Auto open when no files specified
    vim.api.nvim_create_autocmd("VimEnter", {
      callback = function(data)
        if vim.fn.argc() == 0 and not vim.g.in_pager_mode then
          require("nvim-tree.api").tree.open()
          -- Move focus back to the main window after opening tree
          vim.schedule(function()
            vim.cmd("wincmd p")
          end)
        end
      end
    })
  end,
}
