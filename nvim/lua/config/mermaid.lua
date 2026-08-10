-- ============================================================================
-- Mermaid diagram rendering (mermaid-cli / mmdc)
-- ============================================================================
-- Renders a `.mmd` file into SVG / PNG / PDF using mmdc
-- (install once: `npm i -g @mermaid-js/mermaid-cli`).
--
-- Wired up in nvim-tree.lua: cursor on a `.mmd` node, press `<Space>md`.
-- The output `name.svg/png/pdf` file is written next to the source file.
--
-- On each run it prompts for the output format, then for the theme/style.
-- The last choices are remembered, so pressing <CR> reuses them.
-- Press <Esc> or q at any prompt to cancel (nothing is rendered).
--
-- Defaults can be overridden:
--   require("config.mermaid").setup({
--     default_format = "png",                  -- svg | png | pdf
--     default_theme  = "default",              -- default | forest | dark | neutral
--     scale          = 3,                      -- raster scale factor (sharp PNG)
--     background     = "white",                -- -b background ("transparent" ok)
--     width          = nil,                    -- optional -w width in px
--     height         = nil,                    -- optional -H height in px
--     config_file    = ~/.config/nvim/mermaid.config.json,  -- mermaid JSON (-c)
--     css_file       = nil,                    -- optional page CSS file (-C)
--   })
-- ============================================================================

local M = {}

local DEFAULT_CONFIG_FILE = vim.fn.stdpath("config") .. "/mermaid.config.json"

local defaults = {
  default_format = "png",            -- svg | png | pdf
  default_theme = "default",         -- default | forest | dark | neutral
  scale = 3,                         -- render PNG at 3x for crisp output
  background = "white",              -- "white" | "transparent" | "#RRGGBB"
  width = nil,                       -- px, mmdc default is 800
  height = nil,                      -- px, mmdc default is 600
  config_file = DEFAULT_CONFIG_FILE, -- used only if the file exists
  css_file = nil,                    -- optional page CSS via -C
}

local options = vim.deepcopy(defaults)

-- Last selections so re-running the key is quick (<CR> reuses them).
-- Initialized from defaults so the first prompt highlights the configured
-- default format / theme.
local last = { format = defaults.default_format, theme = defaults.default_theme }

M.setup = function(opts)
  options = vim.tbl_deep_extend("force", options, opts or {})
end

M.get_options = function()
  return options
end

-- Move the item matching `value` (if any) to the front so <CR> reuses it.
local function move_last_to_front(items, value)
  for i, item in ipairs(items) do
    if item.value == value then
      table.remove(items, i)
      table.insert(items, 1, item)
      break
    end
  end
end

local function select_format(callback)
  local items = {
    { value = "png", label = string.format("PNG  - raster, %dx sharp", options.scale) },
    { value = "svg", label = "SVG  - vector, crisp at any size" },
    { value = "pdf", label = "PDF  - vector, print friendly" },
  }
  move_last_to_front(items, last.format)
  vim.ui.select(items, {
    prompt = "Render Mermaid - output format:",
    format_item = function(item)
      return item.label
    end,
  }, function(choice)
    -- Esc / q (choice == nil) cancels the render entirely.
    if not choice then return end
    last.format = choice.value
    callback(choice.value)
  end)
end

local function select_theme(callback)
  local items = {
    { value = "default", label = "default - classic look" },
    { value = "neutral", label = "neutral - greyscale, print friendly" },
    { value = "dark",    label = "dark - dark colour scheme" },
    { value = "forest",  label = "forest - green tones" },
  }
  -- Offer the custom mermaid config file only when it actually exists.
  if options.config_file and vim.fn.filereadable(options.config_file) == 1 then
    table.insert(items, {
      value = "custom",
      label = "custom - " .. vim.fn.fnamemodify(options.config_file, ":t") .. " (themeVariables)",
    })
  end
  move_last_to_front(items, last.theme)
  vim.ui.select(items, {
    prompt = "Render Mermaid - theme / style:",
    format_item = function(item)
      return item.label
    end,
  }, function(choice)
    -- Esc / q (choice == nil) cancels the render entirely.
    if not choice then return end
    last.theme = choice.value
    callback(choice.value)
  end)
end
local function build_args(input, output, format, theme)
  -- The "custom" option relies on the mermaid config file; -t still needs a
  -- valid value, and the config file's "theme" field overrides it anyway.
  local t = theme == "custom" and "default" or theme

  local args = { "mmdc", "-i", input, "-o", output, "-e", format, "-t", t, "-b", options.background }

  -- Raster output is rendered at options.scale so PNG stays sharp/high-res.
  if format == "png" then
    vim.list_extend(args, { "-s", tostring(options.scale) })
  end

  if options.width then
    vim.list_extend(args, { "-w", tostring(options.width) })
  end
  if options.height then
    vim.list_extend(args, { "-H", tostring(options.height) })
  end

  -- Mermaid config JSON (theme, themeVariables, fonts, ...).
  if options.config_file and vim.fn.filereadable(options.config_file) == 1 then
    vim.list_extend(args, { "-c", options.config_file })
  end

  -- Optional page-level CSS.
  if options.css_file and vim.fn.filereadable(options.css_file) == 1 then
    vim.list_extend(args, { "-C", options.css_file })
  end

  return args
end

local function run_mmdc(input, output, format, theme)
  local args = build_args(input, output, format, theme)
  local in_name = vim.fn.fnamemodify(input, ":t")
  local out_name = vim.fn.fnamemodify(output, ":t")

  vim.notify(string.format("Rendering %s → %s ...", in_name, out_name), vim.log.levels.INFO)

  vim.fn.jobstart(args, {
    on_exit = function(_, code)
      if code == 0 and vim.fn.filereadable(output) == 1 then
        vim.notify(string.format("Mermaid rendered: %s (%s)", out_name, output), vim.log.levels.INFO)
        -- Refresh the tree so the new output file appears.
        vim.schedule(function()
          pcall(function()
            require("nvim-tree.api").tree.reload()
          end)
        end)
      else
        vim.notify(string.format("Mermaid render failed (exit %d): %s", code, in_name), vim.log.levels.ERROR)
      end
    end,
  })
end

-- Render a .mmd file into the same directory with the chosen extension.
M.render = function(file_path)
  if vim.fn.executable("mmdc") == 0 then
    vim.notify("mmdc not found - install with: npm i -g @mermaid-js/mermaid-cli", vim.log.levels.ERROR)
    return
  end

  if string.lower(vim.fn.fnamemodify(file_path, ":e")) ~= "mmd" then
    vim.notify("Not a .mmd file: " .. vim.fn.fnamemodify(file_path, ":t"), vim.log.levels.WARN)
    return
  end

  local dir = vim.fn.fnamemodify(file_path, ":h")
  local base = vim.fn.fnamemodify(file_path, ":t:r")
  local output_for = function(format)
    return dir .. "/" .. base .. "." .. format
  end

  select_format(function(format)
    select_theme(function(theme)
      run_mmdc(file_path, output_for(format), format, theme)
    end)
  end)
end

return M