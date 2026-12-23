# Terminal Environment Checks

Reference for four Neovim keymaps that used to live in
`nvim/lua/plugins/terminal.lua`. They were removed because they only typed
common shell commands into the terminal, which has little to do with Neovim.
The commands are kept here for manual use or for reuse in another project.

The automatic environment activation when `<F2>` creates a terminal was **not**
removed.

## Commands

Run these in any POSIX-like shell (zsh, bash).

| Old key | Purpose | Command |
|---------|---------|---------|
| `\te` | Show the active Python venv (empty if none) | `echo $VIRTUAL_ENV` |
| `\tp` | Show which Python is used, and its version | `which python && python --version` |
| `\ti` | Show the ESP-IDF path and version | `echo $IDF_PATH && idf.py --version` |
| `\td` | List all related environment variables | `env \| grep -E '(VIRTUAL_ENV\|CONDA\|IDF_\|ESP_\|PATH)'` |

In the `\td` command, the backslashes only escape the table; the plain form is:

```sh
env | grep -E '(VIRTUAL_ENV|CONDA|IDF_|ESP_|PATH)'
```

`\td` also printed the variables as seen by Neovim itself. This helps when the
terminal and Neovim disagree, for example when an LSP server picks the wrong
Python. The equivalent from Neovim's command line is:

```vim
:lua for _, k in ipairs({ "VIRTUAL_ENV", "CONDA_DEFAULT_ENV", "IDF_PATH", "IDF_TOOLS_PATH" }) do print(k .. ": " .. (vim.env[k] or "not set")) end
```

## Known problems in the old keymaps

Avoid these if you bring the keymaps back:

- **They toggled the terminal.** With the terminal already open, the key closed
  it and the command never ran.
- **`\td` conflicted with gitsigns.** The buffer-local "Toggle deleted" mapping
  in `nvim/lua/plugins/git.lua` took priority in files tracked by gitsigns.

## Reference implementation

A standalone version without those problems. It does not depend on this config:
it opens its own terminal split, or reuses the one it opened before, and sends
the command straight to the shell. The keys use an `\e` prefix ("environment")
to stay clear of `\td`.

```lua
local term_buf

local function run_in_terminal(command)
  if not (term_buf and vim.api.nvim_buf_is_valid(term_buf)) then
    vim.cmd("botright 20split | terminal")
    term_buf = vim.api.nvim_get_current_buf()
  else
    local win = vim.fn.bufwinid(term_buf)
    if win ~= -1 then
      vim.api.nvim_set_current_win(win)
    else
      vim.cmd("botright 20split")
      vim.api.nvim_win_set_buf(0, term_buf)
    end
  end
  vim.fn.chansend(vim.bo[term_buf].channel, command .. "\r")
end

local checks = {
  { "<leader>ee", "echo $VIRTUAL_ENV", "Env: Python venv" },
  { "<leader>ep", "which python && python --version", "Env: Python path" },
  { "<leader>ei", "echo $IDF_PATH && idf.py --version", "Env: ESP-IDF" },
  { "<leader>ed", "env | grep -E '(VIRTUAL_ENV|CONDA|IDF_|ESP_|PATH)'", "Env: Debug" },
}

for _, check in ipairs(checks) do
  vim.keymap.set("n", check[1], function() run_in_terminal(check[2]) end, { desc = check[3] })
end
```

The original code is in the Git history:

```sh
git log -S'Terminal: Debug environment' -- nvim/lua/plugins/terminal.lua
```
