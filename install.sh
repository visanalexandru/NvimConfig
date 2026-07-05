#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"

info() { printf '==> %s\n' "$*"; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }

SUDO=""
if [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
fi

install_packages() {
    local missing=()
    for pkg in "$@"; do
        command -v "${pkg%%:*}" >/dev/null 2>&1 || missing+=("${pkg#*:}")
    done
    [ "${#missing[@]}" -eq 0 ] && { info "nvim, tmux and ripgrep already installed"; return; }

    case "$(uname -s)" in
        Darwin)
            command -v brew >/dev/null 2>&1 \
                || die "Homebrew is required on macOS. Install it from https://brew.sh"
            info "Installing with brew: ${missing[*]}"
            brew install "${missing[@]}"
            ;;
        Linux)
            if command -v apt-get >/dev/null 2>&1; then
                info "Installing with apt-get: ${missing[*]}"
                $SUDO apt-get update
                $SUDO apt-get install -y "${missing[@]}"
            elif command -v dnf >/dev/null 2>&1; then
                info "Installing with dnf: ${missing[*]}"
                $SUDO dnf install -y "${missing[@]}"
            elif command -v pacman >/dev/null 2>&1; then
                info "Installing with pacman: ${missing[*]}"
                $SUDO pacman -S --noconfirm --needed "${missing[@]}"
            else
                die "no supported package manager found (apt-get, dnf or pacman)"
            fi
            ;;
        *)
            die "unsupported OS: $(uname -s)"
            ;;
    esac
}

# The config needs nvim >= 0.11 (completeopt "popup" flag, vim.lsp.enable);
# distro packages are often older, so fall back to the official release binary.
NVIM_MIN_VERSION="0.11.0"

nvim_version_ok() {
    command -v nvim >/dev/null 2>&1 || return 1
    local ver
    ver="$(nvim --version | sed -n '1s/^NVIM v\([0-9][0-9.]*\).*/\1/p')"
    [ -n "$ver" ] || return 1
    [ "$(printf '%s\n' "$NVIM_MIN_VERSION" "$ver" | sort -V | head -n1)" = "$NVIM_MIN_VERSION" ]
}

install_nvim_release() {
    local asset
    case "$(uname -s)-$(uname -m)" in
        Linux-x86_64)  asset="nvim-linux-x86_64" ;;
        Linux-aarch64) asset="nvim-linux-arm64" ;;
        Darwin-arm64)  asset="nvim-macos-arm64" ;;
        Darwin-x86_64) asset="nvim-macos-x86_64" ;;
        *) die "packaged nvim is older than $NVIM_MIN_VERSION and there is no release binary for $(uname -s)-$(uname -m)" ;;
    esac
    info "Packaged nvim is older than $NVIM_MIN_VERSION; installing the latest release to /opt/$asset"
    curl -fL "https://github.com/neovim/neovim/releases/latest/download/$asset.tar.gz" \
        -o "/tmp/$asset.tar.gz"
    if [ "$(uname -s)" = "Darwin" ]; then
        xattr -c "/tmp/$asset.tar.gz" 2>/dev/null || true
    fi
    $SUDO rm -rf "/opt/$asset"
    $SUDO tar xzf "/tmp/$asset.tar.gz" -C /opt
    rm -f "/tmp/$asset.tar.gz"
    $SUDO ln -sf "/opt/$asset/bin/nvim" /usr/local/bin/nvim
    info "Linked /usr/local/bin/nvim -> /opt/$asset/bin/nvim"
}

# link <target> <link-path>: symlink, backing up whatever is already there
link() {
    local target="$1" link_path="$2"
    if [ "$(readlink "$link_path" 2>/dev/null)" = "$target" ]; then
        info "$link_path already points to $target"
        return
    fi
    if [ -e "$link_path" ] || [ -L "$link_path" ]; then
        local backup="$link_path.bak.$(date +%Y%m%d%H%M%S)"
        info "Backing up existing $link_path to $backup"
        mv "$link_path" "$backup"
    fi
    mkdir -p "$(dirname "$link_path")"
    ln -s "$target" "$link_path"
    info "Linked $link_path -> $target"
}

# command-to-check:package-to-install pairs
install_packages nvim:neovim tmux:tmux rg:ripgrep git:git

nvim_version_ok || install_nvim_release

link "$REPO_DIR" "$HOME/.config/nvim"
link "$REPO_DIR/tmux.conf" "$HOME/.tmux.conf"

PACKER_DIR="$HOME/.local/share/nvim/site/pack/packer/start/packer.nvim"
if [ ! -d "$PACKER_DIR" ]; then
    info "Installing packer.nvim"
    git clone --depth 1 https://github.com/wbthomason/packer.nvim "$PACKER_DIR"
else
    info "packer.nvim already installed"
fi

info "Syncing plugins"
nvim --headless -c 'autocmd User PackerComplete quitall' -c 'PackerSync'
echo

info "Done. Start tmux and nvim to pick up the new configs."
