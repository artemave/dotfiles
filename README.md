# dotfiles
.zshrc, .vimrc, etc.

## Install

```sh
git clone https://github.com/artemave/dotfiles.git
cd myrcs
./install.sh # -packages, then -dots

# or just one step
./install.sh -packages # -dots -tmux -nvim

# hyprlock + root-owned system config (PAM, systemd units, sleep hooks) — needs sudo
./install.sh -system
```

`-packages` runs the two scripts in `packages/`:

- `packages/host` dnf-installs whatever is missing out of zsh, python3-pip,
  procps-ng and file, installs Homebrew into `/home/linuxbrew/.linuxbrew` if it
  isn't there, and then `brew bundle`s `packages/Brewfile`. Sudo is needed only
  for the missing dnf packages and for Homebrew's first install.
- `packages/tools` installs user-level tools: pip packages, zsh plugins, fzf
  and tpm.

`-dots` only symlinks config into `$HOME`; it installs nothing and needs no
network.

The devcontainer image runs `packages/tools` but installs its system packages
itself. It doesn't contain the dotfiles: the repo is mounted read-only at
`/home/dev/dotfiles` and the entrypoint runs `-dots` on every container start.
Package layers stay cached through config edits, and containers use the host's
working tree, uncommitted changes included: edits to existing files show up
immediately, new files at the next container start.

`-system` installs hyprlock (screen locker, from the lionheartp/Hyprland COPR)
and mirrors everything under `system/` to its absolute path (e.g.
`system/etc/pam.d/hyprlock` → `/etc/pam.d/hyprlock`), copying only files whose
content changed. It's kept separate from the default run so `./install.sh`
needs sudo only to install missing packages.

Among those files are two sleep hooks: `10-network-reset.sh` (stops the network
before suspend, which this machine hangs without) and
`20-resuspend-lid-closed.sh` (a minute after a resume, suspends again if the lid
is still shut and the screen still locked — otherwise anything that wakes the
machine mid-sleep, an unplugged charger or screen, leaves it awake indefinitely,
since logind only suspends on an actual lid *switch* event).

Lid policy lives in `etc/systemd/logind.conf.d/10-lid.conf`: suspend on close,
docked or not. It replaces an acpid rule that used to do the docked half of
that. If `/etc/acpi/events/laptop-lid` still exists, delete it — its
`event=button/lid.*` matches lid *open* as well as close, so opening the lid
suspended the machine a few seconds later:

```sh
sudo rm /etc/acpi/events/laptop-lid && sudo systemctl restart acpid
```

Swap is compressed RAM: `etc/systemd/zram-generator.conf` sizes zram to half of
RAM (capped at 24G) with zstd, and `etc/sysctl.d/99-zram.conf` raises swappiness
to 180 so idle pages move there early. Both take effect on next boot; to apply
immediately:

```sh
sudo sysctl --system && sudo systemctl daemon-reload && sudo systemctl restart systemd-zram-setup@zram0
```
