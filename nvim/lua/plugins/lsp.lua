-- ============================================================================
-- LSP Configuration - replaces vim-lsp, vim-lsp-settings
-- ============================================================================
-- Supported LSP servers & Mason install names:
--   :Mason → find below, press `i` to install
--
--   lua-language-server (lua_ls)
--   typescript-language-server (ts_ls)
--   pyright (pyright)
--   clangd (clangd)
--   sourcekit-lsp (sourcekit, prefer Xcode toolchain)
--   ruby-lsp (ruby_lsp)
--   roslyn_ls (roslyn-language-server)
--   rust-analyzer (rust_analyzer, not configured yet)
--   jdtls (jdtls, Java, commented out)
--   kotlin-lsp (kotlin_lsp, Kotlin, commented out)
-- ============================================================================

return {
  {
    "neovim/nvim-lspconfig",
    dependencies = {
      "williamboman/mason.nvim",
      "williamboman/mason-lspconfig.nvim",
      "hrsh7th/cmp-nvim-lsp",
    },
    config = function()
      vim.keymap.set("n", "<Leader>mc", function()
        local log_path = vim.fn.stdpath("log") .. "/lsp.log"
        local ok = os.remove(log_path)
        if ok then
          vim.notify("LSP log cleared: " .. log_path, vim.log.levels.INFO)
        else
          vim.notify("Failed to clear LSP log: " .. log_path, vim.log.levels.ERROR)
        end
      end, { desc = "Clear LSP log file" })

      -- Restart LSP workspace (thorough restart - preserves copilot and other services)
        vim.keymap.set("n", "<space>mr", function()
        vim.notify("Performing thorough LSP restart...", vim.log.levels.INFO)

        -- Define services to preserve (copilot, null-ls, etc.)
        local preserve_services = { "copilot", "null-ls", "none-ls" }
        local clients = vim.lsp.get_clients()
        local stopped_clients = {}
        local preserved_clients = {}

        -- Stop all clients except preserved services
        for _, client in pairs(clients) do
          local should_preserve = false
          for _, service_name in ipairs(preserve_services) do
            if client.name:match(service_name) then
              should_preserve = true
              table.insert(preserved_clients, client.name)
              break
            end
          end

          if not should_preserve then
            table.insert(stopped_clients, client.name)
            client:stop(true)
          end
        end

        if #stopped_clients > 0 then
          vim.notify("Stopping LSP servers: " .. table.concat(stopped_clients, ", "), vim.log.levels.INFO)
          if #preserved_clients > 0 then
            vim.notify("Preserving services: " .. table.concat(preserved_clients, ", "), vim.log.levels.INFO)
          end

          -- Wait for clients to fully stop, then perform thorough restart
          vim.defer_fn(function()
            -- Get current buffer and all visible buffers
            local current_buf = vim.api.nvim_get_current_buf()
            local visible_buffers = {}

            -- Collect all buffers that are currently visible in any window
            for _, win in ipairs(vim.api.nvim_list_wins()) do
              local buf = vim.api.nvim_win_get_buf(win)
              visible_buffers[buf] = true
            end

            -- Close only invisible buffers with empty buftype (normal editing buffers)
            for _, buf in ipairs(vim.api.nvim_list_bufs()) do
              if not visible_buffers[buf] and vim.api.nvim_buf_is_loaded(buf) then
                -- Only close normal editing buffers (empty buftype), keep terminals, help, etc.
                if vim.bo[buf].buftype == '' then
                  pcall(vim.api.nvim_buf_delete, buf, { force = true })
                end
              end
            end

            -- Clear all LSP-related autocommands and state for current buffer
            pcall(vim.api.nvim_clear_autocmds, { buffer = current_buf, group = "LspFormatOnSave" })

            -- Clear diagnostic cache for current buffer
            vim.diagnostic.reset(nil, current_buf)

            -- Re-enable all language servers
            local language_servers = { "lua_ls", "ts_ls", "pyright", "clangd", "sourcekit", "ruby_lsp", "jdtls", "kotlin_language_server", "roslyn_ls" }
            for _, server in ipairs(language_servers) do
              pcall(vim.lsp.enable, server)
            end

            -- Reload current buffer to trigger fresh LSP attachment
            pcall(function() vim.cmd("silent! edit!") end)

            -- Send workspace refresh to preserved clients
            vim.defer_fn(function()
              for _, client in pairs(vim.lsp.get_clients()) do
                if client:supports_method("workspace/didChangeConfiguration") then
                  client:notify("workspace/didChangeConfiguration", { settings = client.config.settings })
                end
              end
              vim.notify("Thorough LSP restart completed! All language servers reinitialized.", vim.log.levels.INFO)
            end, 500)

          end, 500)  -- Allow more time for complete shutdown
        else
          vim.notify("No language servers to restart", vim.log.levels.WARN)
        end
      end, { desc = "Thorough LSP workspace restart (preserves copilot)" })
      -- Initialize Mason and LSP
      require("mason").setup()
      require("mason-lspconfig").setup({
        automatic_enable = false,
      })

      local cmp_nvim_lsp = require("cmp_nvim_lsp")

      local capabilities = cmp_nvim_lsp.default_capabilities()

      -- Format on save with multi-language, multi-condition support
        local function format_on_save(client, bufnr)
        if not (client.supports_method and client:supports_method("textDocument/formatting")) then
          return
        end

        -- List of condition functions, each returns true/false
        local format_conditions = {}

        -- clangd: only if .clang-format exists in project root
        table.insert(format_conditions, function()
          if client.name ~= "clangd" then return false end
          local root_dir = vim.fs.root(vim.api.nvim_buf_get_name(bufnr), ".clang-format")
          return root_dir and vim.fn.filereadable(root_dir .. "/.clang-format") == 1
        end)

        -- Add more language-specific conditions here, e.g.:
        -- table.insert(format_conditions, function()
        --   if client.name ~= "jdtls" then return false end
        --   local root_dir = util.root_pattern("pom.xml", "build.gradle")(vim.api.nvim_buf_get_name(bufnr))
        --   return root_dir ~= nil
        -- end)

        -- Enable format on save if any condition is met
        local should_format = false
        for _, condition in ipairs(format_conditions) do
          if condition() then
            should_format = true
            break
          end
        end

        if should_format then
          vim.api.nvim_create_autocmd("BufWritePre", {
            group = vim.api.nvim_create_augroup("LspFormatOnSave", { clear = false }),
            buffer = bufnr,
            callback = function()
              vim.lsp.buf.format({ async = false })
            end,
          })
        end
      end

      -- Utility functions for window management
      local function setup_quickfix_keymaps()
        local function find_editor_window()
          for _, win in ipairs(vim.api.nvim_list_wins()) do
            local buf = vim.api.nvim_win_get_buf(win)
            if vim.bo[buf].buftype == '' then
              return win
            end
          end
          return nil
        end

        local function close_and_return()
          local editor_win = find_editor_window()
          vim.cmd("cclose")
          if editor_win and vim.api.nvim_win_is_valid(editor_win) then
            vim.api.nvim_set_current_win(editor_win)
          else
            vim.cmd("wincmd p")
          end
        end

        vim.keymap.set("n", "q", close_and_return, { buffer = true, silent = true, desc = "Close list and return to editor" })
        vim.keymap.set("n", "<Esc>", close_and_return, { buffer = true, silent = true, desc = "Close list and return to editor" })
      end

      -- Global keymaps and autocmds
      vim.keymap.set("n", "<Leader>mh", function()
        vim.cmd("checkhealth vim.lsp")
      end, { desc = "Check LSP health" })

      vim.keymap.set("n", "<Esc>", function()
        local win = vim.api.nvim_get_current_win()
        for _, float in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
          local config = vim.api.nvim_win_get_config(float)
          if config.relative ~= "" and config.win == win then
            vim.api.nvim_win_close(float, true)
          end
        end
      end, { desc = "Close diagnostic float" })

      vim.api.nvim_create_autocmd("FileType", {
        pattern = "qf",
        callback = setup_quickfix_keymaps,
      })

      vim.api.nvim_create_autocmd("WinLeave", {
        callback = function()
          local win = vim.api.nvim_get_current_win()
          pcall(function()
            for _, float in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
              local config = vim.api.nvim_win_get_config(float)
              if config.relative ~= "" and config.win == win then
                vim.api.nvim_win_close(float, true)
              end
            end
          end)
        end,
      })

      -- LSP attach function
      local function on_attach(client, bufnr)
        local opts = { buffer = bufnr, silent = true }

        -- Navigation keymaps
        vim.keymap.set("n", "gd", vim.lsp.buf.definition, vim.tbl_extend("force", opts, { desc = "Go to definition" }))
        vim.keymap.set("n", "gi", vim.lsp.buf.implementation, vim.tbl_extend("force", opts, { desc = "Go to implementation" }))
        vim.keymap.set("n", "gr", vim.lsp.buf.references, vim.tbl_extend("force", opts, { desc = "Go to references" }))
        vim.keymap.set("n", "gt", vim.lsp.buf.type_definition, vim.tbl_extend("force", opts, { desc = "Go to type definition" }))

        -- Search keymaps
        vim.keymap.set("n", "gR", function()
          local word = vim.fn.expand("<cword>")
          if word == "" then
            vim.notify("No word under cursor", vim.log.levels.WARN)
            return
          end
          require("telescope.builtin").grep_string({
            search = word,
            word_match = "-w",
            prompt_title = "Global Word Search: " .. word,
            use_regex = false,
          })
        end, vim.tbl_extend("force", opts, { desc = "Global word search" }))

        vim.keymap.set("n", "gs", vim.lsp.buf.document_symbol, vim.tbl_extend("force", opts, { desc = "Document symbols" }))
        vim.keymap.set("n", "gS", vim.lsp.buf.workspace_symbol, vim.tbl_extend("force", opts, { desc = "Workspace symbols" }))

        -- Diagnostic keymaps (g[ and g] are git hunks, see git.lua)
        vim.keymap.set("n", "[e", function() vim.diagnostic.jump({ count = -1, float = true }) end, vim.tbl_extend("force", opts, { desc = "Previous diagnostic" }))
        vim.keymap.set("n", "]e", function() vim.diagnostic.jump({ count = 1, float = true }) end, vim.tbl_extend("force", opts, { desc = "Next diagnostic" }))
        vim.keymap.set("n", "K", vim.lsp.buf.hover, vim.tbl_extend("force", opts, { desc = "Hover" }))
        vim.keymap.set("n", "<space>e", vim.diagnostic.open_float, vim.tbl_extend("force", opts, { desc = "Show diagnostic" }))

        -- Diagnostic copy keymap
        vim.keymap.set("n", "<space>ye", function()
          local cursor = vim.api.nvim_win_get_cursor(0)
          local line = cursor[1] - 1
          local diagnostics = vim.diagnostic.get(bufnr, { lnum = line })
          if #diagnostics > 0 then
            local filepath = vim.api.nvim_buf_get_name(bufnr)
            local messages = {}
            table.insert(messages, filepath .. ":" .. cursor[1])
            table.insert(messages, "")
            for _, diag in ipairs(diagnostics) do
              table.insert(messages, diag.message)
            end
            local all = table.concat(messages, "\n")
            vim.fn.setreg('+', all)
            vim.fn.setreg('"', all)
            vim.notify(string.format("Copied %d diagnostics to clipboard", #diagnostics), vim.log.levels.INFO)
          else
            vim.notify("No diagnostic found at cursor line", vim.log.levels.WARN)
          end
        end, vim.tbl_extend("force", opts, { desc = "Copy diagnostic message" }))

        -- Action keymaps
        vim.keymap.set("n", "<space>rn", vim.lsp.buf.rename, vim.tbl_extend("force", opts, { desc = "Rename" }))
        vim.keymap.set("n", "<space>ca", vim.lsp.buf.code_action, vim.tbl_extend("force", opts, { desc = "Code action" }))
        vim.keymap.set("n", "<space>cf", function()
          -- Special handling for Python with autopep8
          if client.name == "pyright" then
            local current_file = vim.api.nvim_buf_get_name(bufnr)
            if vim.fn.executable("autopep8") == 1 then
              -- Save current cursor position
              local cursor_pos = vim.api.nvim_win_get_cursor(0)
              -- Run autopep8
              vim.fn.system(string.format("autopep8 --in-place --aggressive --aggressive %s", vim.fn.shellescape(current_file)))
              -- Reload the buffer
              vim.cmd("edit!")
              -- Restore cursor position
              pcall(vim.api.nvim_win_set_cursor, 0, cursor_pos)
              vim.notify("Python file formatted with autopep8", vim.log.levels.INFO)
            else
              vim.notify("autopep8 not found. Install with: pip install autopep8", vim.log.levels.WARN)
            end
          else
            -- Default LSP formatting for other languages
            vim.lsp.buf.format({ async = true })
          end
        end, vim.tbl_extend("force", opts, { desc = "Format" }))

        -- Project sync keymap for Gradle/Maven/Makefile
        vim.keymap.set("n", "<space>ms", function()
          local terminal_utils = require("config.terminal")
          local cwd = vim.fn.getcwd()
          local cmd, desc
          if vim.fn.filereadable(cwd .. "/gradlew") == 1 or vim.fn.filereadable(cwd .. "/gradlew.bat") == 1 then
            cmd = "./gradlew --refresh-dependencies"
            desc = "Gradle"
          elseif vim.fn.filereadable(cwd .. "/pom.xml") == 1 then
            cmd = "mvn dependency:resolve"
            desc = "Maven"
          else
            vim.notify("No Gradle wrapper or Maven file found in project root", vim.log.levels.WARN)
            return
          end
          vim.notify("Syncing project dependencies with " .. desc .. "...", vim.log.levels.INFO)
          terminal_utils.send_to_terminal(cmd)
        end, vim.tbl_extend("force", opts, { desc = "Sync project dependencies (Gradle/Maven)" }))

        -- Build project (auto-detect Gradle/Maven/Makefile)
        vim.keymap.set("n", "<space>mb", function()
          local cwd = vim.fn.getcwd()
          local terminal_utils = require("config.terminal")
          local cmd
          if vim.fn.filereadable(cwd .. "/gradlew") == 1 then
            cmd = "./gradlew build"
          elseif vim.fn.filereadable(cwd .. "/pom.xml") == 1 then
            cmd = "mvn clean install"
          elseif vim.fn.filereadable(cwd .. "/Makefile") == 1 then
            cmd = "make"
          else
            vim.notify("No Gradle, Maven or Makefile build file found", vim.log.levels.WARN)
            return
          end
          vim.notify("Building project...", vim.log.levels.INFO)
          terminal_utils.send_to_terminal(cmd)
        end, vim.tbl_extend("force", opts, { desc = "Build project (Gradle/Maven/Makefile)" }))

        -- Find TODO comments using Python tools
        vim.keymap.set("n", "<space>mt", function()
          local cwd = vim.fn.getcwd()
          if vim.fn.filereadable(cwd .. "/tools.py") == 0 then
            vim.notify("tools.py not found in project root", vim.log.levels.WARN)
            return
          end

          -- Execute python tools.py todo and capture output
          local cmd = "python tools.py todo"
          local output = vim.fn.system(cmd)

          if vim.v.shell_error ~= 0 then
            vim.notify("Error executing tools.py: " .. output, vim.log.levels.ERROR)
            return
          end

          -- Parse output and create quickfix entries
          local qf_entries = {}
          for line in output:gmatch("[^\r\n]+") do
            line = line:gsub("^%s+", ""):gsub("%s+$", "") -- trim whitespace
            if line ~= "" then
              -- Parse format: file:line:col: message
              local file, lnum, col, text = line:match("^([^:]+):(%d+):(%d+):%s*(.*)$")
              if file and lnum and col and text then
                table.insert(qf_entries, {
                  filename = file,
                  lnum = tonumber(lnum),
                  col = tonumber(col),
                  text = text,
                  type = 'I'  -- Info type
                })
              end
            end
          end

          if #qf_entries == 0 then
            vim.notify("No TODO comments found", vim.log.levels.INFO)
            return
          end

          -- Set quickfix list and open quickfix window
          vim.fn.setqflist(qf_entries, 'r')
          vim.cmd("copen")
          vim.notify(string.format("Found %d TODO comments", #qf_entries), vim.log.levels.INFO)
        end, vim.tbl_extend("force", opts, { desc = "Find TODO comments" }))

        -- Setup conditional format on save
        format_on_save(client, bufnr)
      end

      -- Diagnostic configuration with modern sign definition
      vim.diagnostic.config({
        virtual_text = false,
        signs = {
          text = {
            [vim.diagnostic.severity.ERROR] = "✗",
            [vim.diagnostic.severity.WARN] = "⚠",
            [vim.diagnostic.severity.HINT] = "",
            [vim.diagnostic.severity.INFO] = "ℹ",
          },
        },
        underline = true,
        update_in_insert = false,
        severity_sort = true,
        float = {
          focusable = false,
          style = "minimal",
          border = "rounded",
          source = true,
          header = "",
          prefix = "",
        },
      })

      -- Language server configurations
      local home = os.getenv("HOME")
      local servers = {
        lua_ls = {
          settings = {
            Lua = {
              runtime = { version = "LuaJIT" },
              diagnostics = { globals = { "vim" } },
              workspace = { library = vim.api.nvim_get_runtime_file("", true) },
            },
          },
        },
        ts_ls = {},
        pyright = {},
        clangd = {
          cmd = {
            "clangd",
            "--compile-commands-dir=.",
            "--background-index",
            "--clang-tidy",
            "--header-insertion=iwyu",
            "--completion-style=detailed",
            "--function-arg-placeholders",
            "--fallback-style=google",
            "--query-driver=/usr/bin/clang*,/usr/bin/g*,/usr/local/bin/clang*,/usr/local/bin/g*," .. home .. "/.espressif/tools/**",
          },
          filetypes = { "c", "cpp", "objc", "objcpp", "cc", "cxx" },
        },
        sourcekit = {                     -- Swift/Objective-C for iOS development
          cmd = { "sourcekit-lsp" },
          filetypes = { "swift", "objective-c", "objective-cpp" },
          root_dir = function(filename)
            return vim.fs.root(filename, { "Package.swift", ".git" })
              or vim.fs.root(filename, ".git")
              or vim.fn.getcwd()
          end,
        },
        -- jdtls = {},                    -- Java
        -- kotlin_language_server = {},   -- Kotlin
        ruby_lsp = {
          filetypes = { "ruby", "eruby" },
        },
        roslyn_ls = {                     -- C# / .NET (official Microsoft Roslyn)
          filetypes = { "cs" },
          -- Mason's roslyn-language-server needs DOTNET_ROOT to find the runtime.
          -- Without this, roslyn-language-server fails with "You must install .NET".
          -- Homebrew .NET:     cmd_env = { DOTNET_ROOT = "/opt/homebrew/opt/dotnet/libexec" }
          -- Official installer: cmd_env = { DOTNET_ROOT = "/usr/local/share/dotnet" }
          -- Other: run `dotnet --list-runtimes` to find the runtime root, then set that path.
          cmd_env = {
            DOTNET_ROOT = "/opt/homebrew/opt/dotnet/libexec",
          },
        },
      }

      -- Setup all language servers using vim.lsp.config
      for server, config in pairs(servers) do
        local merged_config = vim.tbl_deep_extend("force", {
          capabilities = capabilities,
        }, config)

        vim.lsp.config(server, merged_config)
        vim.lsp.enable(server)
      end

      -- Use LspAttach autocommand instead of on_attach in vim.lsp.config
      -- to avoid E729 (Funcref as String) when checkhealth serializes the config
      vim.api.nvim_create_autocmd("LspAttach", {
        callback = function(args)
          local client = vim.lsp.get_client_by_id(args.data.client_id)
          if client then
            on_attach(client, args.buf)
          end
        end,
      })

      -- Auto-start roslyn_ls for C# files (workaround for vim.lsp.enable not attaching)
      vim.api.nvim_create_autocmd("FileType", {
        pattern = { "cs" },
        callback = function(args)
          local clients = vim.lsp.get_clients({ bufnr = args.buf, name = "roslyn_ls" })
          if #clients == 0 then
            local config = vim.lsp.config.roslyn_ls
            if config then
              config = vim.deepcopy(config)
              -- Resolve root_dir function to a string before calling vim.lsp.start
              -- to avoid client.root_dir being stored as a Funcref (E729 in checkhealth)
              if type(config.root_dir) == "function" then
                config.root_dir(args.buf, function(root_dir)
                  config.root_dir = root_dir
                  vim.schedule(function()
                    vim.lsp.start(config, { bufnr = args.buf })
                  end)
                end)
              else
                vim.lsp.start(config, { bufnr = args.buf })
              end
            end
          end
        end,
      })
    end
  }
}
