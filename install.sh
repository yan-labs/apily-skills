#!/usr/bin/env sh
# Apily Agent Skill Installer
# Works globally and in regions where GitHub is unreachable (downloads from https://apily.ai by default).
# Usage:
#   curl -fsSL https://apily.ai/install.sh | sh
#   curl -fsSL https://apily.ai/install.sh | sh -s -- --client claude
#   curl -fsSL https://apily.ai/install.sh | sh -s -- --dir ./skills/apily
set -eu

BASE_URL="${APILY_SKILL_BASE_URL:-https://apily.ai}"
SOURCE="apily"
CLIENT="auto"
CUSTOM_DIR=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --client)
      CLIENT="${2:-}"
      shift 2
      ;;
    --dir)
      CUSTOM_DIR="${2:-}"
      shift 2
      ;;
    --source)
      SOURCE="${2:-}"
      shift 2
      ;;
    --base-url)
      BASE_URL="${2:-}"
      shift 2
      ;;
    -h|--help)
      cat <<'EOF'
Apily Agent Skill Installer

Options:
  --client <auto|all|claude|codex|cursor|agents|agy|antigravity>
  --dir <path>            Install directly into a custom directory
  --source <apily|github> Download source (default: apily)
  --base-url <url>        Override base URL (default: https://apily.ai)
EOF
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

need_cmd() {
  command -v "$1" >/dev/null 2>&1
}

fetch_file() {
  url="$1"
  dest="$2"
  if need_cmd curl; then
    curl -fsSL --connect-timeout 15 --max-time 60 "$url" -o "$dest"
  elif need_cmd wget; then
    wget -qO "$dest" --timeout=30 "$url"
  else
    echo "Error: curl or wget is required." >&2
    exit 1
  fi
}

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/apily-skill.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

STAGE_DIR="$TMP_DIR/apily"
mkdir -p "$STAGE_DIR/references"

download_from_apily() {
  if need_cmd unzip; then
    if fetch_file "${BASE_URL}/skills/apily.zip" "$TMP_DIR/apily.zip" 2>/dev/null; then
      if unzip -qo "$TMP_DIR/apily.zip" -d "$TMP_DIR/unpacked" 2>/dev/null && [ -f "$TMP_DIR/unpacked/apily/SKILL.md" ]; then
        cp -R "$TMP_DIR/unpacked/apily/." "$STAGE_DIR/"
        return 0
      fi
    fi
  fi
  fetch_file "${BASE_URL}/skills/apily/SKILL.md" "$STAGE_DIR/SKILL.md"
  fetch_file "${BASE_URL}/skills/apily/references/cli-and-mcp.md" "$STAGE_DIR/references/cli-and-mcp.md"
  fetch_file "${BASE_URL}/skills/apily/references/api-protocols.md" "$STAGE_DIR/references/api-protocols.md"
  fetch_file "${BASE_URL}/skills/apily/references/billing-and-errors.md" "$STAGE_DIR/references/billing-and-errors.md"
}

download_from_github() {
  GH_BASE="https://raw.githubusercontent.com/yan-labs/apily-skills/main/skills/apily"
  fetch_file "${GH_BASE}/SKILL.md" "$STAGE_DIR/SKILL.md" &&
  fetch_file "${GH_BASE}/references/cli-and-mcp.md" "$STAGE_DIR/references/cli-and-mcp.md" &&
  fetch_file "${GH_BASE}/references/api-protocols.md" "$STAGE_DIR/references/api-protocols.md" &&
  fetch_file "${GH_BASE}/references/billing-and-errors.md" "$STAGE_DIR/references/billing-and-errors.md"
}

case "$SOURCE" in
  apily)
    download_from_apily
    ;;
  github)
    if ! download_from_github; then
      echo "GitHub unreachable; falling back to ${BASE_URL}..." >&2
      download_from_apily
    fi
    ;;
  *)
    echo "Unsupported --source: $SOURCE (expected apily or github)" >&2
    exit 1
    ;;
esac

if [ ! -s "$STAGE_DIR/SKILL.md" ]; then
  echo "Error: downloaded SKILL.md is missing or empty." >&2
  exit 1
fi

TARGETS=""
add_target() {
  if [ -z "$TARGETS" ]; then
    TARGETS="$1"
  else
    TARGETS="${TARGETS}
$1"
  fi
}

if [ -n "$CUSTOM_DIR" ]; then
  add_target "$CUSTOM_DIR"
else
  case "$CLIENT" in
    auto)
      add_target "${HOME}/.claude/skills/apily"
      add_target "${HOME}/.agents/skills/apily"
      [ -d "${HOME}/.codex" ] && add_target "${HOME}/.codex/skills/apily"
      [ -d "${HOME}/.cursor" ] && add_target "${HOME}/.cursor/skills/apily"
      [ -d "${HOME}/.gemini/config" ] && add_target "${HOME}/.gemini/config/skills/apily"
      ;;
    all)
      add_target "${HOME}/.claude/skills/apily"
      add_target "${HOME}/.agents/skills/apily"
      add_target "${HOME}/.codex/skills/apily"
      add_target "${HOME}/.cursor/skills/apily"
      add_target "${HOME}/.gemini/config/skills/apily"
      ;;
    claude|claude-code)
      add_target "${HOME}/.claude/skills/apily"
      ;;
    codex)
      add_target "${HOME}/.codex/skills/apily"
      ;;
    cursor)
      add_target "${HOME}/.cursor/skills/apily"
      ;;
    agy)
      add_target "${HOME}/.gemini/config/skills/apily"
      add_target "${HOME}/.agents/skills/apily"
      ;;
    agents|antigravity)
      add_target "${HOME}/.agents/skills/apily"
      ;;
    *)
      echo "Unsupported --client: $CLIENT" >&2
      exit 1
      ;;
  esac
fi

echo "Installed Apily Agent Skill:"
printf '%s\n' "$TARGETS" | while IFS= read -r dest; do
  [ -n "$dest" ] || continue
  mkdir -p "$dest/references"
  cp "$STAGE_DIR/SKILL.md" "$dest/SKILL.md"
  cp "$STAGE_DIR/references/"*.md "$dest/references/"
  echo "  - $dest"
done

echo ""
echo "Next steps:"
echo "  1. npm i -g @apily/cli"
echo "  2. apily login"
echo "  3. apily mcp install --client claude   # or cursor / codex / agy / antigravity"
