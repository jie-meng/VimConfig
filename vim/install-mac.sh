#!/bin/sh

set -e

# Config files are copied from next to this script, whatever directory it runs from
cd "$(dirname "$0")"

main() {
    # ag (the_silver_searcher)
    if brew ls --versions the_silver_searcher > /dev/null; then
        echo "You had install ag"
    else
        brew install the_silver_searcher
    fi

    # fzf
    if brew ls --versions fzf > /dev/null; then
        echo "You had install fzf"
    else
        brew install fzf
        "$(brew --prefix)/opt/fzf/install"
    fi

    # ctags
    if brew ls --versions ctags > /dev/null; then
        echo "You had install ctags"
    else
        brew install ctags
        # Note: add the following to your ~/.zshrc or ~/.bashrc to use Homebrew ctags:
        # alias ctags="$(brew --prefix)/bin/ctags"
    fi

    # clangd (used by vim-lsp for C/C++) comes with the Xcode command line tools
    if ! command -v clangd > /dev/null; then
        echo "clangd not found. Install it with: xcode-select --install"
    fi

    # vim-plug
    if [ ! -f ~/.vim/autoload/plug.vim ]; then
        curl -fLo ~/.vim/autoload/plug.vim --create-dirs \
            https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim
    fi

    cp ./.vimrc ~
    cp ./.ctags ~

    vim -c :PlugInstall
}

main
