#!/usr/bin/env bash
# Syncs the built Apily skill mirror (dist-mirror/) to the apily.ai static root.
# Requires environment variables (never hardcode hosts or keys in this repo):
#   APILY_MIRROR_HOST      SSH target, e.g. ubuntu@apily-origin.example
#   APILY_MIRROR_SSH_KEY   Path to SSH private key
#   APILY_MIRROR_KNOWN_HOSTS Path to known_hosts file
#   APILY_MIRROR_REMOTE_DIR Remote target directory (default: /var/www/apily-skills)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DIST_DIR="${REPO_ROOT}/dist-mirror"

: "${APILY_MIRROR_HOST:?Set APILY_MIRROR_HOST}"
: "${APILY_MIRROR_SSH_KEY:?Set APILY_MIRROR_SSH_KEY}"
: "${APILY_MIRROR_KNOWN_HOSTS:?Set APILY_MIRROR_KNOWN_HOSTS}"
REMOTE_DIR="${APILY_MIRROR_REMOTE_DIR:-/var/www/apily-skills}"

node "${SCRIPT_DIR}/build-mirror.mjs" "${DIST_DIR}"

SSH_OPTS=(
  -i "${APILY_MIRROR_SSH_KEY}"
  -o "UserKnownHostsFile=${APILY_MIRROR_KNOWN_HOSTS}"
  -o StrictHostKeyChecking=yes
  -o BatchMode=yes
)

TAR_STAGE="$(mktemp "${TMPDIR:-/tmp}/apily-mirror.XXXXXX.tar.gz")"
trap 'rm -f "${TAR_STAGE}"' EXIT
COPYFILE_DISABLE=1 tar -C "${DIST_DIR}" -czf "${TAR_STAGE}" .

ssh "${SSH_OPTS[@]}" "${APILY_MIRROR_HOST}" "
  set -euo pipefail
  STAGE=\$(mktemp -d /tmp/apily-skills-stage.XXXXXX)
  trap 'rm -rf \"\$STAGE\"' EXIT
  tar -xzf - -C \"\$STAGE\"
  sudo mkdir -p '${REMOTE_DIR}'
  sudo rsync -a --delete \"\$STAGE/\" '${REMOTE_DIR}/'
  sudo chown -R root:root '${REMOTE_DIR}'
  sudo find '${REMOTE_DIR}' -type d -exec chmod 755 {} +
  sudo find '${REMOTE_DIR}' -type f -exec chmod 644 {} +
" < "${TAR_STAGE}"

echo "Synced Apily skill mirror to ${REMOTE_DIR} on ${APILY_MIRROR_HOST}"
