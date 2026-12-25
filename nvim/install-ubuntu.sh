#!/bin/bash

# ============================================================================
# Neovim Installation Script for Ubuntu/Debian
# ============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== Neovim Installation Script for Ubuntu/Debian ===${NC}"

# Check if running as root
if [[ $EUID -eq 0 ]]; then
   echo -e "${RED}This script should not be run as root${NC}" 
   exit 1
fi

# Update package list
echo -e "${GREEN}Updating package list...${NC}"
sudo apt-get update

# Install essential dependencies
# - build-essential: C compiler and make, to build parsers and native plugins
# - xclip/wl-clipboard: y, d and p use the system clipboard (X11/Wayland)
echo -e "${GREEN}Installing essential dependencies...${NC}"
sudo apt-get install -y \
    build-essential \
    curl \
    git \
    ripgrep \
    unzip \
    wget \
    wl-clipboard \
    xclip

# Names used by the release files of Neovim and tree-sitter
case "$(uname -m)" in
    x86_64)
        NVIM_ARCH="x86_64"
        TS_ARCH="x64"
        ;;
    aarch64 | arm64)
        NVIM_ARCH="arm64"
        TS_ARCH="arm64"
        ;;
    *)
        echo -e "${RED}Unsupported architecture: $(uname -m)${NC}"
        exit 1
        ;;
esac

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# Install Neovim from the official release: this config needs 0.12+, and the
# versions in apt and the Neovim PPA are older.
echo -e "${GREEN}Installing Neovim...${NC}"
NVIM_DIR="nvim-linux-${NVIM_ARCH}"
curl -fL -o "$TMP_DIR/nvim.tar.gz" \
    "https://github.com/neovim/neovim/releases/latest/download/${NVIM_DIR}.tar.gz"
sudo rm -rf "/opt/${NVIM_DIR}"
sudo tar -C /opt -xzf "$TMP_DIR/nvim.tar.gz"
sudo ln -sf "/opt/${NVIM_DIR}/bin/nvim" /usr/local/bin/nvim

# Install the tree-sitter CLI (nvim-treesitter needs it to build parsers)
if ! command -v tree-sitter &> /dev/null; then
    echo -e "${GREEN}Installing tree-sitter CLI (for syntax highlighting)...${NC}"
    curl -fL -o "$TMP_DIR/tree-sitter.gz" \
        "https://github.com/tree-sitter/tree-sitter/releases/latest/download/tree-sitter-linux-${TS_ARCH}.gz"
    gunzip "$TMP_DIR/tree-sitter.gz"
    chmod +x "$TMP_DIR/tree-sitter"
    # The release binary needs a recent glibc (Ubuntu 24.04+)
    if "$TMP_DIR/tree-sitter" --version &> /dev/null; then
        sudo install -m 755 "$TMP_DIR/tree-sitter" /usr/local/bin/tree-sitter
    else
        echo -e "${YELLOW}The tree-sitter CLI does not run on this system. For more syntax highlighting,${NC}"
        echo -e "${YELLOW}build it with Rust: cargo install --locked tree-sitter-cli${NC}"
    fi
fi

# Install fd (for telescope find_files)
echo -e "${GREEN}Installing fd (for file search)...${NC}"
if ! command -v fd &> /dev/null; then
    sudo apt-get install -y fd-find
    # Create symlink for fd command
    mkdir -p ~/.local/bin
    ln -sf "$(command -v fdfind)" ~/.local/bin/fd
else
    echo -e "${YELLOW}fd is already installed.${NC}"
fi


# Install fzf
echo -e "${GREEN}Installing fzf (for fuzzy search)...${NC}"
if ! command -v fzf &> /dev/null; then
    git clone --depth 1 https://github.com/junegunn/fzf.git ~/.fzf
    ~/.fzf/install --all
else
    echo -e "${YELLOW}fzf is already installed.${NC}"
fi

# plantuml (for PlantUML preview)
echo -e "${GREEN}Installing plantuml...${NC}"
if ! command -v plantuml &> /dev/null; then
    sudo apt-get install -y plantuml
else
    echo -e "${YELLOW}plantuml is already installed.${NC}"
fi

# Ensure ~/.local/bin is in PATH
if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    echo -e "${YELLOW}Adding ~/.local/bin to PATH...${NC}"
    echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
    export PATH="$HOME/.local/bin:$PATH"
fi

# Node.js is left to the user: Copilot needs a newer version than apt often has
if ! command -v node &> /dev/null; then
    echo -e "${YELLOW}Node.js not found. Copilot, Markdown preview and some language servers need it.${NC}"
fi

# Get the directory of this script
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Sync configuration to system
echo -e "${GREEN}Syncing configuration to system...${NC}"
if [ -f "$SCRIPT_DIR/sync-to-system.sh" ]; then
    chmod +x "$SCRIPT_DIR/sync-to-system.sh"
    "$SCRIPT_DIR/sync-to-system.sh"
else
    echo -e "${YELLOW}sync-to-system.sh not found. You may need to manually copy the config files.${NC}"
fi

echo -e "${GREEN}✓ Installation completed successfully!${NC}"
echo -e "${BLUE}=== What's included ===${NC}"
echo -e "${GREEN}✓ Neovim${NC}"
echo -e "${GREEN}✓ ripgrep (text search)${NC}"
echo -e "${GREEN}✓ fd (file search)${NC}"
echo -e "${GREEN}✓ fzf (fuzzy search)${NC}"
if command -v tree-sitter &> /dev/null; then
    echo -e "${GREEN}✓ tree-sitter CLI (syntax highlighting)${NC}"
fi
echo ""
echo -e "${BLUE}=== What you may need to install later ===${NC}"
echo -e "${YELLOW}- Additional language servers via :Mason (Rust, Go, etc.)${NC}"
echo -e "${YELLOW}- Code formatters (prettier, autopep8, stylua, etc.)${NC}"
echo -e "${YELLOW}- Git (usually pre-installed)${NC}"
echo -e "${YELLOW}- Node.js (Copilot, Markdown preview, some language servers), Python3${NC}"
echo ""
echo -e "${BLUE}=== Next Steps ===${NC}"
echo -e "${YELLOW}1. Reload your shell: source ~/.bashrc${NC}"
echo -e "${YELLOW}2. Run 'nvim' to start Neovim${NC}"
echo -e "${YELLOW}3. Lazy.nvim will automatically install all plugins on first launch${NC}"
echo -e "${YELLOW}4. Configuration complete! Please restart your terminal.${NC}"
echo -e "${YELLOW}5. You may need to install additional LSP servers using :Mason in nvim${NC}"
echo ""
echo -e "${GREEN}Happy coding with Neovim! 🎉${NC}"
