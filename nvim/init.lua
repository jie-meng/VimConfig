-- ============================================================================
-- Neovim Configuration
-- ============================================================================

-- Set leader key
vim.g.mapleader = "\\"
vim.g.maplocalleader = "\\"

-- Disable LuaJIT JIT on macOS: a JIT/GC race in LuaJIT 2.1 crashes nvim
-- (SIGBUS) when diffview's async coroutines are compiled during startup GC.
if jit and vim.fn.has("mac") == 1 then
  jit.off()
end

-- Track keymaps set by this config (must come before the modules below)
require("config.cheatsheet").setup()

-- Load configuration modules
require("config.options")
require("config.keymaps")
require("config.autocmds")
require("config.indentation")
require("config.testing")
require("config.icons")
require("config.ai_completion_provider").setup_commands()
require("config.lazy")
