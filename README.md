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

Note: on older apt-based distros the packaged Neovim can be outdated; use the
[neovim PPA](https://launchpad.net/~neovim-ppa/+archive/ubuntu/stable) or a
[release binary](https://github.com/neovim/neovim/releases) if you need a newer version.

## LSP config (optional)

Enabled language servers are listed in `lua/config/lsp.lua`. To use another LSP,
install its server binary and add a `vim.lsp.enable("<server>")` line there.

- Clangd:

```
sudo apt-get install clangd
```

- Rust-Analyzer:

https://rust-analyzer.github.io/manual.html#installation
