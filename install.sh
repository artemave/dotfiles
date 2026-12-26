#!/bin/bash
set -ex -o pipefail
# set -x

dotfiles=( \
  .aider.conf.yml \
  .bash_profile \
  .profile \
  .editorconfig \
  .bashrc \
  .common_env \
  .common_shrc \
  .editrc \
  .gemrc \
  .gitconfig \
  .gitignore \
  .gitmessage \
  .inputrc \
  .spacemacs \
  .tmux-osx.conf \
  .tmux.conf \
  .zlogin \
  .zshenv \
  .zshrc \
  .ideavimrc \
  .vifm \
  .vimrc \
  .vim \
  .plugins.vim \
  .xsessionrc \
  .Xdefaults \
  .Xresources \
  .Xmodmap \
  .npmrc\
  .bunfig.toml\
  bin \
)

function fail() {
  echo "$1\n"
  exit 1
}

# Copy a repo file to a root-owned destination, but only when the content
# differs, so repeat runs stay quiet (no needless sudo cp). Mode is taken from
# the source file. Returns 0 when it actually changed something.
# Usage: sync_system_file <src> <dest>
function sync_system_file() {
  local src=$1 dest=$2
  if cmp -s "$src" "$dest"; then
    return 1
  fi
  echo "Updating $dest"
  sudo install -D -m "$(stat -c '%a' "$src")" "$src" "$dest"
  return 0
}

projects_dir=$HOME/projects

command -v git &> /dev/null || fail "Install git first"

case $1 in
  -packages)
    ./packages/host
    ./packages/tools
    ;;

  -dots)
    for file in "${dotfiles[@]}"; do
      ln -f -s "$(pwd)/$file" ~/
    done

    mkdir -p $HOME/.config

    for dir in $(pwd)/.config/* $(pwd)/.config/.*; do
      if [[ "$dir" =~ \.$ ]]; then
        continue
      fi

      if [[ -d $dir ]]; then
        target_dir=~/.config/$(basename $dir)/
        mkdir -p $target_dir
        for file in $dir/*; do
          ln -f -s $file $target_dir
        done
      else
        ln -f -s $dir ~/.config
      fi
    done

    mkdir -p ~/.ssh
    for file in $(pwd)/.ssh/*; do
      ln -f -s $file ~/.ssh
    done

    mkdir -p $projects_dir

    if [[ ! -d ~/.local/share/applications ]]; then
      mkdir -p ~/.local/share/applications
    fi

    for file in ./applications/*; do
      ln -f -s "$(pwd)/$file" ~/.local/share/applications/
    done

    (cd vicinae/agent-sessions && npm ci && npm run build)

    if [[ ! -d ~/.local/share/mime/packages ]]; then
      mkdir -p ~/.local/share/mime/packages
    fi

    for file in ./mime/*; do
      ln -f -s "$(pwd)/$file" ~/.local/share/mime/packages/
    done

    mkdir -p ~/.claude
    for file in claude/*; do
      ln -f -s "$(pwd)/$file" ~/.claude/
    done

    mkdir -p ~/.codex
    ln -f -s "$(pwd)/claude/AGENTS.md" ~/.codex/AGENTS.md

    if [[ $(uname) == "Linux" ]] && [[ -n "${XDG_RUNTIME_DIR:-}" ]]; then
      systemctl --user enable --now gcr-ssh-agent.socket
    fi

    ;;

  -system)
    # hyprlock (screen locker) from COPR — does fingerprint + password in
    # parallel, unlike swaylock's serial PAM stack.
    if command -v dnf &> /dev/null && ! command -v hyprlock &> /dev/null; then
      sudo dnf copr enable -y lionheartp/Hyprland
      sudo dnf install -y hyprlock
    fi

    # Everything under system/ mirrors its absolute destination
    # (system/etc/pam.d/hyprlock -> /etc/pam.d/hyprlock). Copied, not
    # symlinked, and only when content differs so repeat runs stay quiet.
    # Requires sudo.
    root=$(pwd)/system
    unit_changed=0

    while IFS= read -r src; do
      dest=${src#$root}
      if sync_system_file "$src" "$dest"; then
        case $dest in
          /usr/lib/systemd/system/*|/etc/systemd/system/*) unit_changed=1 ;;
        esac
      fi
    done < <(find "$root" -type f)

    if [[ $unit_changed == 1 ]]; then
      sudo systemctl daemon-reload
    fi
    sudo systemctl enable evremap.service
    ;;

  -tmux)
    command -v tmux &> /dev/null || fail "Install tmux first"

    tpm_home=~/.tmux/plugins/tpm
    if [ ! -d $tpm_home ]; then
      git clone https://github.com/tmux-plugins/tpm $tpm_home
    fi

    tmux new -d -s temp

    ~/.tmux/plugins/tpm/tpm

    $tpm_home/scripts/install_plugins.sh >/dev/null 2>&1

    tmux kill-session -t temp
    ;;

  -nvim)
    command -v nvim &> /dev/null || fail "Install neovim first"

    nvim --headless "+Lazy sync" "+MasonToolsInstallSync" +qa
    ;;

  *)
    $0 -packages
    $0 -dots
    ;;
esac
