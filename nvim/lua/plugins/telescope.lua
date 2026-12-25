-- ============================================================================
-- Fuzzy Finder (Telescope) - replaces fzf
-- ============================================================================

local rg_ignore_args = {
  "--glob", "!.git/*",
  "--glob", "!build/*",
  "--glob", "!Build/*",
  "--glob", "!node_modules/*",
  "--glob", "!*.pyc", "--glob", "!*.o", "--glob", "!*.obj",
  "--glob", "!*.exe", "--glob", "!*.class",
  "--glob", "!*.dll", "--glob", "!*.pdb", "--glob", "!*.p7s",
  "--glob", "!*.so", "--glob", "!*.dylib",
  "--glob", "!*.asset", "--glob", "!*.prefab", "--glob", "!*.unity",
  "--glob", "!*.mat", "--glob", "!*.fbx", "--glob", "!*.FBX",
  "--glob", "!*.anim", "--glob", "!*.controller",
  "--glob", "!*.png", "--glob", "!*.jpg", "--glob", "!*.jpeg",
  "--glob", "!*.tga", "--glob", "!*.psd", "--glob", "!*.tif",
  "--glob", "!*.bmp", "--glob", "!*.gif",
  "--glob", "!*.wav", "--glob", "!*.mp3", "--glob", "!*.ogg",
  "--glob", "!*.mp4", "--glob", "!*.avi", "--glob", "!*.mov",
  "--glob", "!*.ttf", "--glob", "!*.otf",
  "--glob", "!*.woff", "--glob", "!*.woff2",
  "--glob", "!*.DS_Store", "--glob", "!*.meta",
  "--glob", "!*.aar", "--glob", "!*.bundle", "--glob", "!*.xcframework",
  "--glob", "!*.pdf", "--glob", "!*.doc", "--glob", "!*.docx",
  "--glob", "!*.ppt", "--glob", "!*.pptx", "--glob", "!*.xls", "--glob", "!*.xlsx",
  "--glob", "!*.odt", "--glob", "!*.ods", "--glob", "!*.odp",
  "--glob", "!*.rtf", "--glob", "!*.epub",
  "--glob", "!*.zip", "--glob", "!*.7z", "--glob", "!*.tar", "--glob", "!*.gz",
  "--glob", "!*.tgz", "--glob", "!*.bz2", "--glob", "!*.xz", "--glob", "!*.rar", "--glob", "!*.zst",
  "--glob", "!*.iso", "--glob", "!*.dmg",
  "--glob", "!*.bin", "--glob", "!*.jar", "--glob", "!*.apk", "--glob", "!*.ipa",
  "--glob", "!*.deb", "--glob", "!*.rpm",
  "--glob", "!*.db", "--glob", "!*.sqlite", "--glob", "!*.sqlite3",
  "--glob", "!*.p12", "--glob", "!*.pfx",
}

return {
  "nvim-telescope/telescope.nvim",
  dependencies = {
    "nvim-lua/plenary.nvim",
    {
      "nvim-telescope/telescope-fzf-native.nvim",
      build = "make",
      cond = function()
        return vim.fn.executable "make" == 1
      end,
    },
  },
  keys = {
    { "<space>fg", ":Telescope git_files<CR>", desc = "Find git files" },
    { "<space>ff", function()
        local args = vim.deepcopy(rg_ignore_args)
        table.insert(args, "--hidden")
        require("telescope.builtin").find_files({ find_command = vim.list_extend({ "rg", "--files" }, args) })
      end, desc = "Find files" },
    { "<space>fF", function()
        require("telescope.builtin").find_files({
          no_ignore = true,
          hidden = true,
          file_ignore_patterns = {},
          find_command = { "rg", "--files", "--no-ignore", "--hidden", "--glob", "!.git/*" }
        })
      end, desc = "Find all files (ignore .gitignore)" },
    { "<space>fe", ":Telescope buffers<CR>", desc = "Find buffers" },
    { "<space>fh", ":Telescope oldfiles<CR>", desc = "Find recent files" },
    { "<space>ft", ":Telescope tags<CR>", desc = "Find tags" },
    { "<space>fs", function()
        require("telescope.builtin").live_grep({ additional_args = function() return vim.deepcopy(rg_ignore_args) end })
      end, desc = "Live grep" },
    { "<space>fS", function()
        require("telescope.builtin").live_grep({
          file_ignore_patterns = {},
          additional_args = function() return {"--no-ignore", "--hidden", "--glob", "!.git/*"} end
        })
      end, desc = "Live grep all files (ignore .gitignore)" },
    { "<space>fw", function()
        require("telescope.builtin").grep_string({ additional_args = function() return vim.deepcopy(rg_ignore_args) end })
      end, desc = "Grep current word" },
    { "<space>fk", function() require("config.cheatsheet").search() end, desc = "Find my keymaps" },
  },
  config = function()
    local telescope = require("telescope")
    local actions = require("telescope.actions")

    telescope.setup({
      defaults = {
        prompt_prefix = "> ",
        selection_caret = "> ",
        path_display = { "truncate" },
        preview = {
          -- Disable treesitter highlighting in preview to avoid nvim 0.12 API breakage.
          -- Remove this once nvim-treesitter fully supports nvim 0.12.
          treesitter = false,
        },
        -- Lua patterns: anchor them, or "%.o" would also hide foo.overrides.ts
        file_ignore_patterns = {
          "^%.git/", "/%.git/",
          "^build/", "/build/",
          "^Build/", "/Build/",
          "^node_modules/", "/node_modules/",
          "%.pyc$",
          "%.o$",
          "%.obj$",
          "%.exe$",
          "%.class$",
          "%.DS_Store$",
          "%.meta$",
          "%.dll$",
          "%.pdb$",
          "%.p7s$",
          "%.so$",
          "%.dylib$",
          "%.asset$",
          "%.prefab$",
          "%.unity$",
          "%.mat$",
          "%.anim$",
          "%.controller$",
          "%.fbx$",
          "%.FBX$",
          "%.png$",
          "%.jpg$",
          "%.jpeg$",
          "%.tga$",
          "%.psd$",
          "%.tif$",
          "%.bmp$",
          "%.gif$",
          "%.wav$",
          "%.mp3$",
          "%.ogg$",
          "%.mp4$",
          "%.avi$",
          "%.mov$",
          "%.ttf$",
          "%.otf$",
          "%.woff$",
          "%.woff2$",
          "%.aar$",
          "%.bundle/",
          "%.pdf$",
          "%.doc$",
          "%.docx$",
          "%.ppt$",
          "%.pptx$",
          "%.xls$",
          "%.xlsx$",
          "%.odt$",
          "%.ods$",
          "%.odp$",
          "%.rtf$",
          "%.epub$",
          "%.zip$",
          "%.7z$",
          "%.tar$",
          "%.gz$",
          "%.tgz$",
          "%.bz2$",
          "%.xz$",
          "%.rar$",
          "%.zst$",
          "%.iso$",
          "%.dmg$",
          "%.bin$",
          "%.jar$",
          "%.apk$",
          "%.ipa$",
          "%.deb$",
          "%.rpm$",
          "%.db$",
          "%.sqlite$",
          "%.sqlite3$",
          "%.p12$",
          "%.pfx$",
          "%.xcframework/",
        },
        mappings = {
          i = {
            ["<C-n>"] = actions.cycle_history_next,
            ["<C-p>"] = actions.cycle_history_prev,
            ["<C-j>"] = actions.move_selection_next,
            ["<C-k>"] = actions.move_selection_previous,
            ["<CR>"] = actions.select_default,
            ["<C-x>"] = actions.select_horizontal,
            ["<C-v>"] = actions.select_vertical,
            ["<C-t>"] = actions.select_tab,
            ["<C-u>"] = actions.preview_scrolling_up,
            ["<C-d>"] = actions.preview_scrolling_down,
            ["<PageUp>"] = actions.results_scrolling_up,
            ["<PageDown>"] = actions.results_scrolling_down,
            ["<Tab>"] = actions.toggle_selection + actions.move_selection_worse,
            ["<S-Tab>"] = actions.toggle_selection + actions.move_selection_better,
            ["<C-q>"] = actions.send_to_qflist + actions.open_qflist,
            ["<M-q>"] = actions.send_selected_to_qflist + actions.open_qflist,
            ["<C-l>"] = actions.complete_tag,
            ["<C-_>"] = actions.which_key, -- keys from pressing <C-/>
          },
          n = {
            ["<esc>"] = actions.close,
            ["<CR>"] = actions.select_default,
            ["<C-x>"] = actions.select_horizontal,
            ["<C-v>"] = actions.select_vertical,
            ["<C-t>"] = actions.select_tab,
            ["<Tab>"] = actions.toggle_selection + actions.move_selection_worse,
            ["<S-Tab>"] = actions.toggle_selection + actions.move_selection_better,
            ["<C-q>"] = actions.send_to_qflist + actions.open_qflist,
            ["<M-q>"] = actions.send_selected_to_qflist + actions.open_qflist,
            ["j"] = actions.move_selection_next,
            ["k"] = actions.move_selection_previous,
            ["H"] = actions.move_to_top,
            ["M"] = actions.move_to_middle,
            ["L"] = actions.move_to_bottom,
            ["<Down>"] = actions.move_selection_next,
            ["<Up>"] = actions.move_selection_previous,
            ["gg"] = actions.move_to_top,
            ["G"] = actions.move_to_bottom,
            ["<C-u>"] = actions.preview_scrolling_up,
            ["<C-d>"] = actions.preview_scrolling_down,
            ["<PageUp>"] = actions.results_scrolling_up,
            ["<PageDown>"] = actions.results_scrolling_down,
            ["?"] = actions.which_key,
          }
        },
      },
      extensions = {
        fzf = {
          fuzzy = true,
          override_generic_sorter = true,
          override_file_sorter = true,
          case_mode = "smart_case",
        }
      }
    })

    -- Enable telescope fzf native, if installed
    pcall(require("telescope").load_extension, "fzf")
  end,
}
