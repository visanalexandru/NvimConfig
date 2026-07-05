#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
OS="$(uname -s)"

info() { printf '==> %s\n' "$*"; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }

SUDO=""
if [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
fi

PKG_MGR=""
case "$OS" in
    Darwin)
        command -v brew >/dev/null 2>&1 \
            || die "Homebrew is required on macOS. Install it from https://brew.sh"
        PKG_MGR="brew"
        ;;
    Linux)
        for m in apt-get dnf pacman; do
            if command -v "$m" >/dev/null 2>&1; then
                PKG_MGR="$m"
                break
            fi
        done
        [ -n "$PKG_MGR" ] || die "no supported package manager found (apt-get, dnf or pacman)"
        ;;
    *)
        die "unsupported OS: $OS"
        ;;
esac

pkg_install() {
    info "Installing with $PKG_MGR: $*"
    case "$PKG_MGR" in
        brew)    brew install "$@" ;;
        apt-get) $SUDO apt-get update -qq && $SUDO apt-get install -y "$@" ;;
        dnf)     $SUDO dnf install -y "$@" ;;
        pacman)  $SUDO pacman -S --noconfirm --needed "$@" ;;
    esac
}

# Latest release tag of a github repo, without any leading "v"
latest_release() {
    curl -fsSL "https://api.github.com/repos/$1/releases/latest" \
        | sed -n 's/.*"tag_name": *"v\{0,1\}\([^"]*\)".*/\1/p' | head -n1
}

# nvim from the official prebuilt release binary
install_nvim() {
    local want have="" asset
    want="$(latest_release neovim/neovim)"
    [ -n "$want" ] || die "could not determine the latest neovim release"
    command -v nvim >/dev/null 2>&1 && have="$(nvim --version | sed -n '1s/^NVIM v//p')"
    if [ "$have" = "$want" ]; then
        info "nvim $have is up to date"
        return
    fi

    case "$OS-$(uname -m)" in
        Linux-x86_64)  asset="nvim-linux-x86_64" ;;
        Linux-aarch64) asset="nvim-linux-arm64" ;;
        Darwin-arm64)  asset="nvim-macos-arm64" ;;
        Darwin-x86_64) asset="nvim-macos-x86_64" ;;
        *) die "no nvim release binary for $OS-$(uname -m)" ;;
    esac

    info "Installing nvim $want to /opt/$asset (installed: ${have:-none})"
    curl -fL "https://github.com/neovim/neovim/releases/latest/download/$asset.tar.gz" \
        -o "/tmp/$asset.tar.gz"
    if [ "$OS" = "Darwin" ]; then
        xattr -c "/tmp/$asset.tar.gz" 2>/dev/null || true
    fi
    $SUDO rm -rf "/opt/$asset"
    $SUDO tar xzf "/tmp/$asset.tar.gz" -C /opt
    rm -f "/tmp/$asset.tar.gz"
    $SUDO ln -sf "/opt/$asset/bin/nvim" /usr/local/bin/nvim
    info "Linked /usr/local/bin/nvim -> /opt/$asset/bin/nvim"
}

# tmux built from the official release tarball (no prebuilt binaries exist)
install_tmux() {
    local want have=""
    want="$(latest_release tmux/tmux)"
    [ -n "$want" ] || die "could not determine the latest tmux release"
    command -v tmux >/dev/null 2>&1 && have="$(tmux -V | sed 's/^tmux //')"
    if [ "$have" = "$want" ]; then
        info "tmux $have is up to date"
        return
    fi

    info "Building tmux $want from source (installed: ${have:-none})"
    case "$PKG_MGR" in
        brew)
            pkg_install libevent ncurses pkg-config
            PKG_CONFIG_PATH="$(brew --prefix ncurses)/lib/pkgconfig:$(brew --prefix libevent)/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
            export PKG_CONFIG_PATH
            ;;
        apt-get) pkg_install gcc make pkg-config libevent-dev libncurses-dev bison ;;
        dnf)     pkg_install gcc make pkgconf-pkg-config libevent-devel ncurses-devel bison ;;
        pacman)  pkg_install gcc make pkgconf libevent ncurses bison ;;
    esac

    local tmp
    tmp="$(mktemp -d)"
    curl -fL "https://github.com/tmux/tmux/releases/download/$want/tmux-$want.tar.gz" \
        | tar xz -C "$tmp"
    (
        cd "$tmp/tmux-$want"
        ./configure
        make -j"$(getconf _NPROCESSORS_ONLN)"
        $SUDO make install
    )
    rm -rf "$tmp"
    info "Installed tmux $want to /usr/local/bin/tmux"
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
missing=()
for spec in git:git rg:ripgrep curl:curl; do
    command -v "${spec%%:*}" >/dev/null 2>&1 || missing+=("${spec#*:}")
done
if [ "${#missing[@]}" -gt 0 ]; then
    pkg_install "${missing[@]}"
else
    info "git, ripgrep and curl already installed"
fi

install_nvim
install_tmux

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
