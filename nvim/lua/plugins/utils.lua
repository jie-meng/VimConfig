-- ============================================================================
-- Utility Plugins - replaces various vim plugins
-- ============================================================================

return {
  -- Syntax highlighting - replaces vim-polyglot
  -- nvim-treesitter (main branch) is a full rewrite for nvim 0.12+.
  -- It no longer owns highlight/indent activation — those are nvim-native.
  -- The plugin only installs parsers/queries. The build hook `:TSUpdate` updates
  -- installed parsers; missing ones are installed by install() below.
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    config = function()
      -- The new main-branch rewrite stores queries under runtime/queries/ inside
      -- the plugin dir, but nvim's rtp lookup expects queries/ at the rtp root.
      -- Adding the plugin's runtime/ subdir to rtp bridges that gap so nvim can
      -- find highlight queries for languages not bundled with nvim (python, json, …).
      -- Append, don't prepend: for bundled languages (vim, lua, markdown, …) nvim's
      -- own queries must win, since they match the parsers nvim ships with. The
      -- plugin's queries may target newer parsers and fail with "Query error".
      local runtime_dir = vim.fn.stdpath('data') .. '/lazy/nvim-treesitter/runtime'
      if vim.uv.fs_stat(runtime_dir) then
        vim.opt.rtp:append(runtime_dir)
      end

      -- setup() is optional (only needed to override install_dir).
      local ok, ts = pcall(require, "nvim-treesitter")
      if ok and type(ts.setup) == "function" then
        ts.setup()
      end

      -- Installs in the background and skips parsers that are already there.
      -- Needs the tree-sitter CLI. The languages bundled with nvim (c, diff, lua,
      -- markdown, query, vim, vimdoc) are left out on purpose, see above.
      if ok and vim.fn.executable("tree-sitter") == 1 then
        ts.install({
          "bash", "c_sharp", "cpp", "css", "go", "groovy", "html", "java",
          "javascript", "json", "kotlin", "make", "python", "ruby", "rust",
          "scss", "swift", "toml", "tsx", "typescript", "xml", "yaml",
        })
      end
    end,
  },

  -- Auto pairs
  {
    "windwp/nvim-autopairs",
    event = "InsertEnter",
    config = function()
      require("nvim-autopairs").setup({
        disable_filetype = { "TelescopePrompt", "vim" },
        fast_wrap = {},
        map_cr = true,
        pairs_map = {
          ["'"] = "'",
          ['"'] = '"',
          -- intentionally omit backtick
        },
        ignored_next_char = [=[[%w%%%'%["%.]]=],
      })
      -- Remove backtick from rules
      local npairs = require("nvim-autopairs")
      npairs.get_rule('`'):with_pair(function() return false end)
    end,
  },

  -- Surround - replaces vim-surround functionality
  {
    "kylechui/nvim-surround",
    version = "*",
    event = "VeryLazy",
    config = function()
      require("nvim-surround").setup({})
    end,
  },

  -- Case conversion - replaces vim-caser
  {
    "johmsalas/text-case.nvim",
    dependencies = { "nvim-telescope/telescope.nvim" },
    config = function()
      require("textcase").setup({})
      require("telescope").load_extension("textcase")
    end,
    keys = {
      { "ga", desc = "Change case" }, -- Default invocation prefix
      { "ga.", "<cmd>TextCaseOpenTelescope<CR>", mode = { "n", "x" }, desc = "Telescope" },
    },
    cmd = {
      "Subs",
      "TextCaseOpenTelescope",
      "TextCaseOpenTelescopeQuickChange",
      "TextCaseOpenTelescopeLSPChange",
      "TextCaseStartReplacingCommand",
    },
  },

  -- Tagbar replacement
  {
    "stevearc/aerial.nvim",
    opts = {},
    dependencies = {
       "nvim-treesitter/nvim-treesitter",
    },
    keys = {
      { "<Leader><F12>", ":AerialToggle<CR>", desc = "Toggle aerial" },
    },
    config = function()
      require("aerial").setup({
        backends = { "treesitter", "lsp", "markdown", "man" },
        layout = {
          max_width = { 40, 0.2 },
          width = nil,
          min_width = 10,
          win_opts = {},
          default_direction = "prefer_right",
          placement = "window",
        },
        show_guides = true,
        filter_kind = {
          "Class",
          "Constructor",
          "Enum",
          "Function",
          "Interface",
          "Module",
          "Method",
          "Struct",
        },
      })
    end,
  },

  -- Markdown preview - replaces previm
  {
    "iamcco/markdown-preview.nvim",
    cmd = { "MarkdownPreviewToggle", "MarkdownPreview", "MarkdownPreviewStop" },
    ft = { "markdown" },
    build = function() vim.fn["mkdp#util#install"]() end,
    keys = {
      { "<F8>", ":MarkdownPreviewToggle<CR>", ft = "markdown", desc = "Markdown preview" },
      { "<Leader>mp", ":MarkdownPreviewToggle<CR>", ft = "markdown", desc = "Markdown preview" },
      { "<Leader>mb", function() vim.fn["mkdp#util#install"]() end, ft = "markdown", desc = "Build markdown-preview" },
    },
    config = function()
      if vim.fn.has("macunix") == 1 then
        vim.g.mkdp_browser = "Google Chrome"
      elseif vim.fn.has("unix") == 1 then
        vim.g.mkdp_browser = "firefox"
      end
  vim.g.mkdp_auto_start = 0
  -- 0 keeps each buffer's preview tab open when switching files, so multiple
  -- markdown files can be previewed side by side (1 closes the tab on leave).
  vim.g.mkdp_auto_close = 0
      vim.g.mkdp_refresh_slow = 0
      vim.g.mkdp_command_for_global = 0
      vim.g.mkdp_open_to_the_world = 0

      -- Workaround for upstream markdown-preview.nvim:
      --   * stop_server uses synchronous rpcrequest with no timeout, so an
      --     unresponsive Node preview server freezes nvim, and the autocmd
      --     on VimLeave can make :q hang indefinitely.
      --   * get_server_status reads an autoload script-local cache that our
      --     stop_server override cannot reset, so the next toggle calls
      --     open_browser on a dead channel and the preview never reopens.
      -- Replace stop_server with a non-blocking variant (rpcnotify + jobstop
      -- + bounded jobwait), and reimplement get_server_status against the
      -- live channel list. pcall first to force the autoload file to source
      -- so our overrides win.
      pcall(vim.fn["mkdp#rpc#get_server_status"])
      vim.cmd([[
        function! mkdp#rpc#stop_server() abort
          let l:jobs = []
          for l:chan in nvim_list_chans()
            if !has_key(l:chan, 'argv') | continue | endif
            let l:argv_str = join(l:chan.argv, ' ')
            if l:argv_str =~? 'markdown-preview' || l:argv_str =~? '/mkdp/'
              try | silent! call rpcnotify(l:chan.id, 'close_all_pages') | catch | endtry
              try | silent! call jobstop(l:chan.id) | catch | endtry
              call add(l:jobs, l:chan.id)
            endif
          endfor
          if !empty(l:jobs)
            silent! call jobwait(l:jobs, 200)
          endif
          let b:MarkdownPreviewToggleBool = 0
        endfunction

        function! mkdp#rpc#get_server_status() abort
          for l:chan in nvim_list_chans()
            if !has_key(l:chan, 'argv') | continue | endif
            let l:argv_str = join(l:chan.argv, ' ')
            if l:argv_str =~? 'markdown-preview' || l:argv_str =~? '/mkdp/'
              return 1
            endif
          endfor
          return -1
        endfunction
      ]])
    end,
  },

  -- Markdown renderer - inline rendering of markdown elements in normal mode
  {
    "MeanderingProgrammer/render-markdown.nvim",
    dependencies = { "nvim-treesitter/nvim-treesitter" },
    ft = { "markdown" },
    keys = {
      { "<Leader>mr", "<cmd>RenderMarkdown toggle<CR>", ft = "markdown", desc = "Toggle markdown render" },
    },
    config = function()
      require("render-markdown").setup({})
    end,
  },

  -- Global replace - replaces greplace
  {
    "nvim-pack/nvim-spectre",
    dependencies = {
      "nvim-lua/plenary.nvim",
    },
    keys = {
      { "<space>GS", function() require("spectre").open() end, desc = "Open Spectre" },
      { "<space>GF", function() require("spectre").open_file_search() end, desc = "Search current file" },
    },
    config = function()
      require("spectre").setup({
        color_devicons = true,
        open_cmd = 'vnew',
        live_update = false,
        line_sep_start = '┌─────────────────────────────────────────',
        result_padding = '│  ',
        line_sep       = '└─────────────────────────────────────────',
        highlight = {
            ui = "String",
            search = "DiffChange",
            replace = "DiffDelete"
        },
        mapping = {
          ['toggle_line'] = {
              map = "dd",
              cmd = "<cmd>lua require('spectre').toggle_line()<CR>",
              desc = "toggle current item"
          },
          ['enter_file'] = {
              map = "<cr>",
              cmd = "<cmd>lua require('spectre.actions').select_entry()<CR>",
              desc = "goto current file"
          },
          ['send_to_qf'] = {
              map = "<leader>q",
              cmd = "<cmd>lua require('spectre.actions').send_to_qf()<CR>",
              desc = "send all item to quickfix"
          },
          ['replace_cmd'] = {
              map = "<leader>c",
              cmd = "<cmd>lua require('spectre.actions').replace_cmd()<CR>",
              desc = "input replace vim command"
          },
          ['show_option_menu'] = {
              map = "<leader>o",
              cmd = "<cmd>lua require('spectre').show_options()<CR>",
              desc = "show option"
          },
          ['run_current_replace'] = {
              map = "<leader>rc",
              cmd = "<cmd>lua require('spectre.actions').run_current_replace()<CR>",
              desc = "replace current line"
          },
          ['run_replace'] = {
              map = "<leader>R",
              cmd = "<cmd>lua require('spectre.actions').run_replace()<CR>",
              desc = "replace all"
          },
          ['change_view_mode'] = {
              map = "<leader>v",
              cmd = "<cmd>lua require('spectre').change_view()<CR>",
              desc = "change result view mode"
          },
          ['change_replace_sed'] = {
            map = "trs",
            cmd = "<cmd>lua require('spectre').change_engine_replace('sed')<CR>",
            desc = "use sed to replace"
          },
          ['change_replace_oxi'] = {
            map = "tro",
            cmd = "<cmd>lua require('spectre').change_engine_replace('oxi')<CR>",
            desc = "use oxi to replace"
          },
          ['toggle_live_update']={
            map = "tu",
            cmd = "<cmd>lua require('spectre').toggle_live_update()<CR>",
            desc = "update change when vim write file."
          },
          ['toggle_ignore_case'] = {
            map = "ti",
            cmd = "<cmd>lua require('spectre').change_options('ignore-case')<CR>",
            desc = "toggle ignore case"
          },
          ['toggle_ignore_hidden'] = {
            map = "th",
            cmd = "<cmd>lua require('spectre').change_options('hidden')<CR>",
            desc = "toggle search hidden"
          },
          ['resume_last_search'] = {
            map = "<leader>l",
            cmd = "<cmd>lua require('spectre').resume_last_search()<CR>",
            desc = "resume last search before close"
          },
        },
        find_engine = {
          -- rg is map with finder
          ['rg'] = {
            cmd = "rg",
            -- default args
            args = {
              '--color=never',
              '--no-heading',
              '--with-filename',
              '--line-number',
              '--column',
            },
            options = {
              ['ignore-case'] = {
                value = "--ignore-case",
                icon = "[I]",
                desc = "ignore case"
              },
              ['hidden'] = {
                value = "--hidden",
                desc = "hidden file",
                icon = "[H]"
              },
              -- you can put any option you want here it can toggle with
              -- show_option function
            }
          },
        },
        replace_engine = {
          ['sed'] = {
            cmd = "sed",
            args = nil,
            options = {
              ['ignore-case'] = {
                value = "--ignore-case",
                icon = "[I]",
                desc = "ignore case"
              },
            }
          },
        },
        default = {
            find = {
                cmd = "rg",
                options = {"ignore-case"}
            },
            replace = {
                cmd = "sed"
            }
        },
      })
    end,
  },

  -- Better quickfix
  {
    "kevinhwang91/nvim-bqf",
    ft = "qf",
  },

  -- Which key
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    init = function()
      vim.o.timeout = true
      vim.o.timeoutlen = 300
    end,
    config = function()
      -- Prefix names, also used as section titles by config/cheatsheet.lua
      require("which-key").setup({
        spec = {
          { "<space>c", group = "Code" },
          { "<space>C", group = "Copilot" },
          { "<space>d", group = "Diff" },
          { "<space>f", group = "Find" },
          { "<space>g", group = "Git" },
          { "<space>G", group = "Search & replace" },
          { "<space>m", group = "Project / Mermaid" },
          { "<space>r", group = "Refactor" },
          { "<space>s", group = "Split window" },
          { "<space>t", group = "Test" },
          { "<space>y", group = "Copy to clipboard" },
          { "<leader>A", group = "AI completion" },
          { "<leader>c", group = "Comment" },
          { "<leader>f", group = "Format" },
          { "<leader>h", group = "Git hunk", mode = { "n", "v" } },
          { "<leader>l", group = "Lualine" },
          { "<leader>L", group = "Lazy (plugins)" },
          { "<leader>m", group = "Markdown / LSP" },
          { "<leader>s", group = "Config" },
          { "<leader>t", group = "Theme / Toggle" },
          { "ga", group = "Change case" },
          { "m", group = "Move / File" },
        },
      })
    end,
    keys = {
      { "<space>?", function() require("config.cheatsheet").open() end, desc = "Cheat sheet (my keymaps)" },
    },
  },
}
