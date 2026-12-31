-- ============================================================================
-- Terminal Configuration - replaces vim terminal functions
-- ============================================================================

-- Global terminal state
local default_terminal_height = 20  -- Default height
local terminal_height = default_terminal_height  -- Current height

local terminal_state = require("config.terminal_state")

return {
  -- This is a pseudo-plugin for terminal configuration
  name = "terminal-config",
  dir = vim.fn.stdpath("config"), -- Use config directory
  config = function()
    -- Set split direction to open below current window (like vim's splitbelow)
    vim.opt.splitbelow = true

    -- Helper function to find existing terminal buffer
    -- Only finds user-created terminals (marked with user_terminal)
    local function find_terminal_buffer()
      for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "terminal" then
          -- Check if this is a user terminal (has our marker)
          local ok, is_user_terminal = pcall(vim.api.nvim_buf_get_var, buf, "user_terminal")
          if ok and is_user_terminal then
            return buf
          end
        end
      end
      return nil
    end

    -- Helper function to find terminal window
    local function find_terminal_window(term_buf)
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        if vim.api.nvim_win_get_buf(win) == term_buf then
          return win
        end
      end
      return nil
    end

    -- Helper function to detect environment type
    local function detect_environment()
      local virtual_env = vim.env.VIRTUAL_ENV
      local conda_env = vim.env.CONDA_DEFAULT_ENV
      local idf_path = vim.env.IDF_PATH

      if idf_path then
        return "esp-idf", idf_path
      elseif virtual_env then
        return "venv", virtual_env
      elseif conda_env then
        return "conda", conda_env
      else
        return "normal", nil
      end
    end

    -- Helper function to generate activation command
    local function get_activation_command(env_type, env_path)
      local is_windows = vim.fn.has('win32') == 1

      if env_type == "esp-idf" then
        if is_windows then
          return string.format('"%s\\export.bat"\r', env_path)
        else
          return string.format('. "%s/export.sh"\r', env_path)
        end
      elseif env_type == "venv" then
        if is_windows then
          return string.format('"%s\\Scripts\\activate.bat"\r', env_path)
        else
          return string.format('source "%s/bin/activate"\r', env_path)
        end
      elseif env_type == "conda" then
        return string.format('conda activate %s\r', env_path)
      end
      return nil
    end

    -- Helper function: jump to the bottom-most main editor window (not treeview, not terminal)
    local function goto_bottom_editor_window()
      local editor_wins = {}
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        local buf = vim.api.nvim_win_get_buf(win)
        local ft = vim.bo[buf].filetype
        local bt = vim.bo[buf].buftype
        if bt == "" and ft ~= "NvimTree" and ft ~= "neo-tree" and ft ~= "DiffviewFiles" then
          table.insert(editor_wins, win)
        end
      end
      if #editor_wins > 0 then
        -- Select the bottom editor window
        vim.api.nvim_set_current_win(editor_wins[#editor_wins])
        return true
      end
      return false
    end

    -- Helper function to create new terminal with environment
    -- command: typed into the new shell instead of the default activation
    local function create_new_terminal(command)
      goto_bottom_editor_window()
      vim.cmd("split")
      vim.api.nvim_win_set_height(0, terminal_height)  -- Use stored height

      local env_type, env_path = detect_environment()
      local activation_cmd = get_activation_command(env_type, env_path)

      if command then
        vim.cmd("terminal")
        local job_id = vim.b.terminal_job_id
        vim.defer_fn(function()
          pcall(vim.api.nvim_chan_send, job_id, command .. "\r")
        end, 100)
      elseif activation_cmd then
        vim.cmd("terminal")
        -- Send activation command after terminal opens
        vim.defer_fn(function()
          vim.api.nvim_feedkeys(activation_cmd, "t", false)
        end, 100)
      else
        -- No special environment, create normal terminal
        vim.cmd("terminal " .. vim.o.shell)
      end

      -- Mark this terminal as a user terminal (for F2 management)
      local buf = vim.api.nvim_get_current_buf()
      vim.api.nvim_buf_set_var(buf, "user_terminal", true)

      vim.cmd("startinsert")  -- Enter insert mode automatically
    end

    -- Helper function to show existing terminal
    local function show_existing_terminal(term_buf)
      goto_bottom_editor_window()
      vim.cmd("split")
      vim.api.nvim_win_set_buf(0, term_buf)
      vim.api.nvim_win_set_height(0, terminal_height)  -- Use stored height
      vim.cmd("startinsert")  -- Enter insert mode automatically
    end

    -- Main toggle terminal function
    local function toggle_terminal()
      -- Always save current position when opening terminal
      terminal_state.save_position()

      local term_buf = find_terminal_buffer()

      if term_buf then
        local term_win = find_terminal_window(term_buf)

        if term_win then
          -- User terminal is visible, save height before closing
          terminal_height = vim.api.nvim_win_get_height(term_win)
          vim.api.nvim_win_close(term_win, false)
          -- Restore saved position
          terminal_state.restore_position()
        else
          -- User terminal exists but not visible, show it
          show_existing_terminal(term_buf)
        end
      else
        -- No user terminal exists, create new one
        create_new_terminal()
      end
    end

    -- Quote a path for the shell, as a short ~/... when that is safe
    local function shell_path(path)
      local short = vim.fn.fnamemodify(path, ":~")
      return short:match("^[~/][%w/._-]*$") and short or vim.fn.shellescape(path)
    end

    -- True if the shell itself is in the foreground, i.e. waiting at its prompt
    local function is_shell_idle(pid)
      local out = vim.fn.system({ "ps", "-o", "pgid=,tpgid=", "-p", tostring(pid) })
      local pgid, tpgid = out:match("(%d+)%s+(%d+)")
      return pgid ~= nil and pgid == tpgid
    end

    -- Show the terminal and switch it to dir and its environment (see cd-env.sh)
    local function open_terminal_in_dir(dir)
      -- Leading space: keeps it out of the history when HIST_IGNORE_SPACE is set
      local command = " . " .. shell_path(vim.fn.stdpath("config") .. "/cd-env.sh") .. " " .. shell_path(dir)

      local term_buf = find_terminal_buffer()
      local job_id = term_buf and vim.b[term_buf].terminal_job_id
      local has_pid, pid = pcall(vim.fn.jobpid, job_id or -1)
      if term_buf and not has_pid then
        -- The shell has exited and only its output is left
        vim.api.nvim_buf_delete(term_buf, { force = true })
        term_buf = nil
      end

      if term_buf and not is_shell_idle(pid) then
        vim.notify("Terminal is busy running a program, not changing directory", vim.log.levels.WARN)
        return
      end

      terminal_state.save_position()
      if not term_buf then
        create_new_terminal(command)
        return
      end

      local term_win = find_terminal_window(term_buf)
      if term_win then
        vim.api.nvim_set_current_win(term_win)
        vim.cmd("startinsert")
      else
        show_existing_terminal(term_buf)
      end
      -- Ctrl-U clears anything half-typed at the prompt
      vim.api.nvim_chan_send(job_id, "\21" .. command .. "\r")
    end

    -- Used by the <S-F2> mapping in nvim-tree.lua
    require("config.terminal").open_in_dir = open_terminal_in_dir

    -- Key mappings
    -- F2: Toggle terminal (like original vim config)
    vim.keymap.set({"n", "v"}, "<F2>", toggle_terminal, { desc = "Toggle terminal" })

    -- F2 in terminal mode: Toggle managed terminal
    vim.keymap.set("t", "<F2>", function()
      vim.cmd("stopinsert")
      vim.defer_fn(function()
        toggle_terminal()
      end, 50)
    end, { desc = "Toggle terminal" })

    -- F3: Exit terminal mode to normal mode (works in terminal mode only)
    vim.keymap.set("t", "<F3>", "<C-\\><C-n>", { desc = "Exit terminal mode to normal" })

    -- Shift+F3: Reset terminal height to default (works in all modes)
    local function reset_terminal_height()
      local term_buf = find_terminal_buffer()
      if term_buf then
        local term_win = find_terminal_window(term_buf)
        if term_win then
          vim.api.nvim_win_set_height(term_win, default_terminal_height)
          terminal_height = default_terminal_height
          print("Terminal height reset to: " .. default_terminal_height)
        else
          print("Terminal is not visible")
        end
      else
        print("No terminal buffer found")
      end
    end

    vim.keymap.set({"n", "t", "v"}, "<S-F3>", reset_terminal_height, { desc = "Reset terminal height" })

    -- Easy navigation between terminal and other windows
    vim.keymap.set("t", "<C-h>", "<C-\\><C-n><C-w>h", { desc = "Go to left window" })
    vim.keymap.set("t", "<C-j>", "<C-\\><C-n><C-w>j", { desc = "Go to lower window" })
    vim.keymap.set("t", "<C-k>", "<C-\\><C-n><C-w>k", { desc = "Go to upper window" })
    vim.keymap.set("t", "<C-l>", "<C-\\><C-n><C-w>l", { desc = "Go to right window" })

    -- Terminal autocmds setup
    local function setup_terminal_autocmds()
      local terminal_group = vim.api.nvim_create_augroup("Terminal", { clear = true })

      -- Start in insert mode only when opening a new terminal
      vim.api.nvim_create_autocmd("TermOpen", {
        group = terminal_group,
        callback = function()
          vim.cmd("startinsert")
        end
      })

      -- Remove line numbers and other UI elements in terminal
      vim.api.nvim_create_autocmd("TermOpen", {
        group = terminal_group,
        callback = function()
          vim.opt_local.number = false
          vim.opt_local.relativenumber = false
          vim.opt_local.signcolumn = "no"
        end
      })

      -- Reset terminal height when terminal buffer is deleted (Ctrl-D)
      vim.api.nvim_create_autocmd("BufDelete", {
        group = terminal_group,
        pattern = "term://*",
        callback = function()
          terminal_height = default_terminal_height  -- Reset to default height
        end
      })
    end

    -- Initialize autocmds
    setup_terminal_autocmds()
  end,
}
