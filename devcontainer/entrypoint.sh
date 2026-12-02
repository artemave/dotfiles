#!/usr/bin/env bash
set -euo pipefail

(cd /home/dev/dotfiles && ./install.sh -dots)

# Create a container-local Claude config from the host file (mounted read-only).
# Strip only the most host-specific fields while keeping account/session state.
if [[ -f /home/dev/.claude.json.host ]]; then
  jq 'del(.projects, .githubRepoPaths)' /home/dev/.claude.json.host > /home/dev/.claude.json.tmp
  mv /home/dev/.claude.json.tmp /home/dev/.claude.json
  chmod 600 /home/dev/.claude.json
fi

sudo cp /proxy-ca/mitmproxy-ca-cert.pem /etc/pki/ca-trust/source/anchors/secrets-proxy.pem
sudo update-ca-trust

for f in ./.exrc ./.nvim.lua ./.nvimrc; do
  [[ -f $f ]] && nvim --headless --clean "$f" -c "trust" -c "qa"
done

# Signal the container as ready *after* all pre-exec setup completes. Compose
# healthcheck reads this file; `podman-compose up --wait` blocks on healthy.
# Without this, `podman-compose up -d` returns as soon as PID 1 is alive —
# concurrent with this entrypoint — and downstream consumers (hop's editor
# launch, etc.) can race ahead before the trust file / claude config / etc.
# are in place.
touch /tmp/devcontainer-ready

exec "$@"
