# Neovim Configuration

This is a modern Lua-based Neovim configuration migrated from the original Vim configuration, maintaining the same key mappings and functionality while using a more modern plugin ecosystem.

## 🚀 Features

- 📁 **File Management**: nvim-tree (replaces NERDTree)
- 🔍 **Fuzzy Search**: Telescope (replaces fzf)
- 🎨 **Syntax Highlighting**: TreeSitter (replaces vim-polyglot)
- ⚡ **LSP Support**: Native LSP + Mason (replaces vim-lsp)
- 🔧 **Auto Completion**: nvim-cmp (replaces asyncomplete)
- 🎯 **Code Formatting**: conform.nvim (replaces manual formatting)
- 🧪 **Test Integration**: built-in runner that sends commands to the terminal (replaces vim-test)
- 📝 **Comments**: Comment.nvim (replaces nerdcommenter)
- 🎭 **Git Integration**: Gitsigns + vim-fugitive
- 🤖 **AI Assistant**: GitHub Copilot / Minuet AI (switchable)
- 🎨 **Theme**: Gruvbox + multiple alternative themes

## 📦 Plugin Mapping

| Vim Plugin | Neovim Plugin | Function |
|------------|---------------|----------|
| NERDTree | nvim-tree | File tree |
| fzf.vim | telescope.nvim | Fuzzy search |
| vim-airline | lualine.nvim | Status line |
| vim-polyglot | nvim-treesitter | Syntax highlighting |
| vim-lsp | nvim-lspconfig | LSP client |
| asyncomplete | nvim-cmp | Auto completion |
| nerdcommenter | Comment.nvim | Code comments |
| vim-test | custom (`lua/config/testing.lua`) | Test runner |
| tagbar | aerial.nvim | Code outline |
| greplace | nvim-spectre | Global replace |
| vim-caser | text-case.nvim | Case conversion |
| copilot.vim | copilot.vim | AI assistant |
| a.vim | custom :A command | Header/source switch |

## 🎯 Key Mappings

Maintains the same key mappings as the original Vim configuration:

### Basic Operations
- `<Space>sv` - Vertical split window
- `<Space>sh` - Horizontal split window
- `<Leader>[` / `<Leader>]` - Switch buffers
- `mb` / `me` - Move to beginning/end of line
- `∆` / `˚` (Alt+J/K) - Move lines

### Cheat Sheet
- `<Space>?` - Show the keymaps defined in this config, grouped by prefix; `/` to
  search, `q` or `<Esc>` to close
- `<Space>fk` - Fuzzy search the same keymaps by key or description (Telescope)

Vim built-ins (including ones only tweaked here, see `HIDDEN` in
`lua/config/cheatsheet.lua`) and plugin defaults are left out. Both read the live keymaps, so
they follow any change automatically. Give new keymaps a `desc`; name new
prefixes in the which-key `spec` in `lua/plugins/utils.lua`. To put a key in a
section its prefix does not match, add it to `SECTIONS` in `cheatsheet.lua`. Buffer-local keymaps
(LSP, Markdown, nvim-tree) show up only in buffers where they are active.

### File and Search
- `<Space>w` - Toggle file tree
- `<space>j` - Locate current file in tree
- `<space>ff` - Find files
- `<space>fg` - Find Git files
- `<space>fs` - Live grep content
- `<space>fe` - Find buffers

**nvim-tree node keymaps** (cursor on a file/folder in the tree):
- `<S-F2>` - Open the terminal in this folder (for a file, the folder it is in)
  and activate the nearest `.venv`, `venv` or `env`, searching up to the git
  root. ESP-IDF projects get `export.sh` sourced instead, from the project's own
  `esp-idf/` or from `$IDF_PATH`. Reuses the `<F2>` terminal, unless a program is running in it. Node
  versions follow if your shell switches them on `cd` (e.g. `fnm env --use-on-cd`)
- `yp` - Copy the absolute path of the node to the clipboard
- `yc` - **Copy the content** (macOS): images paste as an actual picture; text
  files paste as text. Non-image binary files are not supported (warning).
- `yy` - **Copy the file/folder itself** like a file explorer's Copy (files and
  folders). Paste in Finder to duplicate the file; pasting in an app inserts a
  file reference/attachment (works with binary files too). **macOS only** —
  the other platforms report "not supported".


### Git Operations
- `<space>gs` - Git status
- `<space>gc` - Git commit
- `<space>gb` - Git blame
- `<space>gm` - Git move (type the new path)
- `<space>gr` - Git delete (press Enter to confirm)
- `<space>gd` - Git diff
- `g[` / `g]` - Previous/next Git hunk (gitsigns, in normal buffer)
- `<space>go` - Open Diffview (repo-wide diff)
- `<space>gv` - Diffview file history
- `<space>gf` - Diffview file history (current file)
- `<space>gp` - Diffview file history (current directory)

The Diffview keys use the repository of the current file, or of the node under
the cursor in nvim-tree, so they also work from a workspace directory that
contains several repositories.

#### Diffview Navigation
- `]c` / `[c` - Next / previous diff hunk (inside Diffview diff windows)
- `u` / `d` - Scroll up / down 25% (in Diffview file panel)
- `q` - Close Diffview

### LSP Operations
- `gd` - Go to definition
- `gr` - Find references
- `gi` - Go to implementation
- `K` - Hover documentation
- `<space>rn` - Rename
- `[e` / `]e` - Previous/next diagnostic

### Testing
- `<space>tn` - Run nearest test
- `<space>tf` - Run file tests
- `<space>ts` - Run test suite
- `<space>tl` - Run last test

### Code Formatting
- `<Leader>fc` - Format code

### C/C++ Development
- `:A` - Switch between header (.h/.hpp) and source (.cpp/.cc/.cxx) files
- `<Leader>a` - Same as `:A` (quick switch alternate file)

### Markdown Helpers (markdown buffers only)

All markdown mappings live under `<Leader>m` (buffer-local).

#### Image Paste & Resize (Typora-style)

Workflow: drag an image file onto the markdown buffer (or paste a path).
Place the cursor on that line and press `<Leader>mi` — the path will be
recognized, the file copied into `<basename>.assets/`, and the line
rewritten as `![alt](<basename>.assets/file.ext)`.

- `<Leader>mi` - **Paste image, video or audio**. Reads the current line, finds
  a media path, copies it into `<basename>.assets/` next to the current `.md`
  file, and replaces the path with a Markdown image link (or a
  `<video>` / `<audio>` tag).

  Recognized inputs on the line (in priority order):
    1. an existing `![alt](path)` link
    2. an existing `<img src="...">` tag
    3. a bare absolute path (`/Users/...`, `~/Downloads/...`)
    4. a `file://` URL (percent-decoded)

  Files are recognized by extension, **case-insensitive** (`PNG`, `Png` and
  `png` all work). Images: `png/jpg/jpeg/gif/webp/bmp/svg/tiff/tif/ico/avif/`
  `heic/heif`. For video and audio, see `lua/config/markdown.lua`.

- `<Leader>mz` - **Picture zoom**. Resize the image reference on the
  current line. Prompts for a zoom percentage (default `50`) and rewrites
  the line as `<img src="..." alt="..." style="zoom:NN%;" />`. Works on
  both `![alt](path)` and existing `<img ...>` tags.

The on-disk layout matches Typora exactly, so the same files render in
both Typora and `:MarkdownPreviewToggle`.

#### Insert Table

- `<Leader>mt` - **Insert table**. Prompts for dimensions in `rows x cols`
  format (e.g. `3x4`), inserts a markdown table at the cursor position,
  and enters insert mode on the first header cell.

#### Cleanup Unused Assets

- `<Leader>md` - **Delete unused assets**. Scans the `<basename>.assets/`
  directory, finds files not referenced in the current document, lists
  them, and prompts for confirmation before deleting.

### Mermaid Diagram Rendering

Render Mermaid to `svg` / `png` / `pdf` with
[mermaid-cli](https://github.com/mermaid-js/mermaid-cli) (`mmdc`).

Install once: `npm i -g @mermaid-js/mermaid-cli`

- `<Space>md` - **Render Mermaid** (cursor on a `.mmd` node in nvim-tree; only
  works on `.mmd` files).
  1. Type a number to pick the output format: `1=PNG` `2=SVG` `3=PDF`
  2. Type a number to pick the theme / style: `1=default` `2=neutral`
     `3=dark` `4=forest`, plus `5=custom` (via `mermaid.config.json`)

  At any prompt, **just press `<CR>` (empty) to accept the default (option 1)**,
  press `Esc` to cancel (nothing is rendered), or type an invalid value to be
  re-prompted. `q` is treated as ordinary input, not a cancel key.

The output file `name.svg/png/pdf` is written next to the source `.mmd` file.
The last format/theme is remembered, so an empty `<CR>` reuses it as the
default (option 1) on the next run.

- `<Space>md` in a text buffer - **Render the mermaid code block** under the
  cursor: place the cursor on a ` ```mermaid ` line and the block up to the
  next ` ``` ` is written to a temporary `.mmd` file in the same directory,
  rendered with the same format/theme prompts, then the temp file is deleted.
  The output image name is always **suggested** and pre-filled (nearest
  preceding markdown heading cleaned into a filesystem-safe name:
  `## 1. POC 总体架构` → `1-POC-总体架构.png`; no usable heading → the source
  file name). `<CR>` keeps the suggestion, but you can always type your own
  name; an empty answer falls back to `foo.md` → `foo.png`, `Esc` cancels.

- `<F8>` - **Browser preview**: render the current `.mmd` file to
  `/tmp/mermaid-preview/preview.svg` with `mmdc` and open it in the browser
  (same key also previews PlantUML).

**Sharpness**:
- `svg` / `pdf` are vector formats — crisp at any size.
- `png` is rendered at `3x` scale (`-s 3`) by default so it stays sharp.

**Styling** (theme chosen at render time, further controlled via config):
- Built-in themes: `default`, `neutral`, `dark`, `forest` (via mmdc `-t`).
- Custom style: create `mermaid.config.json` in this `nvim/` directory and sync
  (a mermaid config with `theme` / `themeVariables` / fonts). Don't create it in
  `~/.config/nvim/`: the next sync would delete it. When it exists, a `custom` theme
  becomes available in the style prompt. Its `theme` field overrides `-t`.

Tweak defaults (scale, background, width/height, config/css file) in
`lua/config/mermaid.lua` or via `require("config.mermaid").setup({ ... })`.

### AI Providers
The configuration supports two AI completion providers:
- **Copilot**: GitHub's cloud-based AI (requires authentication)
- **Minuet**: Local AI with Ollama (requires local Ollama setup)

#### AI Completion Provider Management
- `<Leader>At` - Toggle between Copilot and Minuet
- `<Leader>As` - Show current AI completion provider status
- `<Leader>Ac` - Switch to Copilot
- `<Leader>Am` - Switch to Minuet
- `:AICompletionProviderSwitch` - Toggle AI completion provider
- `:AICompletionProviderSwitch copilot` - Switch to Copilot
- `:AICompletionProviderSwitch minuet` - Switch to Minuet
- `:AICompletionProviderStatus` - Show current provider

#### Copilot (when active)
- `<C-l>` - Accept Copilot suggestion (Insert mode)
- `<C-.>` - Next Copilot suggestion (Insert mode)
- `<C-,>` - Previous Copilot suggestion (Insert mode)
- `<C-/>` - Dismiss Copilot suggestion (Insert mode)
- `<space>Ce` - Enable Copilot
- `<space>Cd` - Disable Copilot
- `<space>Cs` - Copilot status
- `<space>Cp` - Copilot panel
- `<space>Ca` - Copilot auth
- `<space>Co` - Copilot signout

#### Minuet (when active)
- `<C-l>` - Accept Minuet suggestion (Insert mode)
- `<C-=>` - Next Minuet suggestion (Insert mode)
- `<C-->` - Previous Minuet suggestion (Insert mode)
- `<C-i>` - Dismiss Minuet suggestion (Insert mode)

## 🛠 Installation

Requires Neovim 0.12+. The scripts install it, along with the tools the config
relies on. [Node.js](https://nodejs.org/) is not installed for you; Copilot,
Markdown preview and some language servers need it.

Syntax highlighting for most languages needs the `tree-sitter` CLI and a C
compiler. Parsers are then installed in the background on startup (see the list
in `lua/plugins/utils.lua`). On Ubuntu older than 24.04 the CLI has to be built
with `cargo install --locked tree-sitter-cli`.

### macOS
```bash
cd nvim
./install-mac.sh
```

### Ubuntu/Debian
```bash
cd nvim
./install-ubuntu.sh
```

## 🔄 Configuration Sync

### Sync configuration to system
Sync project configurations to system `~/.config/nvim/`:
```bash
./sync-to-system.sh
```

This script performs a direct overwrite update (no backup is created).

### Plugin versions (`lazy-lock.json`)
`lazy-lock.json` pins the exact version of every plugin. Lazy.nvim updates the
copy in `~/.config/nvim/`, so after installing, updating or removing plugins,
copy it back and commit it. Otherwise the next sync overwrites it with the old one:
```bash
cp ~/.config/nvim/lazy-lock.json ./lazy-lock.json
```

To install exactly the pinned versions, run `:Lazy restore`.

## 📁 Directory Structure

```
nvim/
├── init.lua                 # Entry point
├── lazy-lock.json           # Pinned plugin versions
├── lua/
│   ├── config/
│   │   ├── options.lua                 # Basic options
│   │   ├── keymaps.lua                 # Key mappings
│   │   ├── autocmds.lua                # Auto commands
│   │   ├── indentation.lua             # Indentation per language
│   │   ├── icons.lua                   # Icon toggle
│   │   ├── cheatsheet.lua              # Keymap cheat sheet
│   │   ├── testing.lua                 # Test runner
│   │   ├── terminal.lua                # Send commands to the terminal
│   │   ├── terminal_state.lua          # Editor position around the terminal
│   │   ├── ai_completion_provider.lua  # AI completion provider manager
│   │   ├── markdown.lua                # Markdown helpers (media, table)
│   │   ├── mermaid.lua                 # Mermaid (.mmd) rendering via mmdc
│   │   └── lazy.lua                    # Plugin manager setup
│   └── plugins/
│       ├── nvim-tree.lua    # File tree
│       ├── telescope.lua    # Fuzzy search
│       ├── lsp.lua          # LSP configuration
│       ├── completion.lua   # Auto completion
│       ├── git.lua          # Git integration
│       ├── formatting.lua   # Code formatting
│       ├── terminal.lua     # Terminal toggle (F2)
│       ├── icons.lua        # Icon provider
│       ├── colorscheme.lua  # Themes
│       ├── comment.lua      # Comment plugin
│       ├── lualine.lua      # Status line
│       ├── copilot.lua      # GitHub Copilot
│       ├── minuet.lua       # Minuet AI (Ollama)
│       └── utils.lua        # Other utilities
├── cd-env.sh                # Shell side of <S-F2>: cd and activate the environment
├── install-mac.sh           # macOS install script
├── install-ubuntu.sh        # Ubuntu install script
└── sync-to-system.sh        # Sync to system script (direct overwrite)
```

## 🔧 Customization

1. Modify `lua/config/options.lua` to adjust basic settings
2. Modify `lua/config/keymaps.lua` to customize key mappings
3. Add or modify plugin configurations in `lua/plugins/`
4. Run `./sync-to-system.sh` to apply changes

### Icons (Nerd Font)

Icons are **enabled by default** and require a [Nerd Font](https://www.nerdfonts.com/) in your terminal.

- **Toggle all icons**: edit `lua/config/icons.lua` and set `vim.g.icons_enabled` to `true` or `false`
- Restart Neovim after changing
- This controls: file/folder icons in nvim-tree, statusline icons in lualine
- Telescope and completion icons are **not affected** (they use plain text/emoji)
- **iTerm2**: set Font and Non-ASCII Font to `JetBrainsMono Nerd Font` (Profiles → Text)

## 📝 Notes

1. On first startup, Lazy.nvim will automatically install all plugins
2. Language servers are not installed automatically: install the ones you need via `:Mason`
3. Configured servers are listed at the top of `lua/plugins/lsp.lua`
   - TypeScript/JavaScript: projects with TypeScript 7+ installed use its built-in server (`tsc`); all others use `ts_ls`
4. Restart terminal and run `nvim` to start using
5. **AI Providers**:
   - By default, **Copilot** is enabled
   - GitHub Copilot requires authentication via `:Copilot auth` on first use
   - To use Minuet, install Ollama first: https://ollama.ai/
   - Switch providers with `<Leader>At` or `:AICompletionProviderSwitch`
   - The selected provider is saved and persists across Neovim restarts
   - After switching providers, restart Neovim for changes to take effect

## 🤝 Differences from Vim Configuration

While functionality is basically the same, there are these main differences:

1. **Configuration Language**: Uses Lua instead of VimScript
2. **Plugin Management**: Uses lazy.nvim instead of vim-plug
3. **LSP**: Uses Neovim built-in LSP instead of vim-lsp
4. **Performance**: Overall faster startup and response times
5. **Modern**: Uses more actively maintained plugin ecosystem

## 🎉 Getting Started

After installation, run `nvim` to start using. First startup will automatically install plugins, please be patient. Enjoy the modern Neovim experience!
