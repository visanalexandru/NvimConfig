# Setup

Neovim + tmux configuration. Works on Linux (apt, dnf or pacman) and macOS (Homebrew).

## Install

```
./install.sh
```

The script:

- installs `neovim`, `tmux`, `ripgrep` and `git` with your system's package manager (skipping anything already installed),
- symlinks `~/.config/nvim` to this repo and `~/.tmux.conf` to `tmux.conf` (existing files are backed up),
- installs [packer.nvim](https://github.com/wbthomason/packer.nvim) and syncs the plugins headlessly.

The config requires Neovim >= 0.11 (`completeopt` "popup" flag, `vim.lsp.enable`).
If the packaged Neovim is older (e.g. apt on Ubuntu), the script automatically
installs the latest [release binary](https://github.com/neovim/neovim/releases)
to `/opt` and links it as `/usr/local/bin/nvim`.

## LSP config (optional)

Enabled language servers are listed in `lua/config/lsp.lua`. To use another LSP,
install its server binary and add a `vim.lsp.enable("<server>")` line there.

- Clangd:

```
sudo apt-get install clangd
```

- Rust-Analyzer:

https://rust-analyzer.github.io/manual.html#installation
