# Apily CLI & MCP Reference

Package: `@apily/cli` (Node.js >= 22). Exposes two binaries: `apily` and `apily-mcp`.

## Installation

```sh
npm i -g @apily/cli
# or pnpm
pnpm add -g @apily/cli
# or zero-install
npx -y @apily/cli@latest --help
```

## Authentication Commands

Credentials are stored in `~/.config/apily/credentials.json` (mode `0600`, overridable with `APILY_CONFIG_DIR`). Environment variables `APILY_API_KEY` and `APILY_ACCESS_TOKEN` override saved values when set.

| Command | Behavior |
|---|---|
| `apily login` | Starts RFC 8628 OAuth device flow, opens `https://app.apily.ai/device?user_code=XXXX-XXXX`, and saves a scoped `nap_...` PAT + dedicated `sk-...` API key. |
| `apily login --no-browser` | Same device flow without auto-opening a browser (for SSH / headless / remote containers). |
| `apily login --no-api-key` | Requests only a scoped `nap_...` access token without creating an `sk-...` API key. |
| `apily login --name "CI Bot"` | Sets the credential label shown in the console. |
| `printf '%s' "$KEY" \| apily login --with-token` | Reads a single `sk-...` or `nap_...` token from stdin, verifies it against Apily, and merges it into `~/.config/apily/credentials.json`. Add `--no-verify` to skip network verification. |
| `apily login --from-env` | Persists `APILY_API_KEY` / `APILY_ACCESS_TOKEN` from environment variables into `~/.config/apily/credentials.json`. |
| `apily whoami [--verify] [--json]` | Displays masked credential hints, username, expiry, and (with `--verify`) live key validity plus key/account USD balance (works with either `sk-...` or `nap_...`). Alias: `apily auth status`. |
| `apily logout` | Removes `~/.config/apily/credentials.json`. |

## MCP Setup Commands

`apily-mcp` reads `~/.config/apily/credentials.json` automatically — never paste raw API keys into client config files.

```sh
# Install into a client's MCP configuration
apily mcp install --client <client> [--scope user|project] [--config-path PATH] [--dry-run] [--json]

# Remove cleanly without touching other MCP servers
apily mcp uninstall --client <client> [--scope user|project] [--config-path PATH]
```

Supported `--client` targets:
- `claude` / `claude-code` (`~/.claude.json`, or `.mcp.json` with `--scope project`)
- `claude-desktop` (`claude_desktop_config.json`)
- `cursor` (`~/.cursor/mcp.json`, or `.cursor/mcp.json` with `--scope project`)
- `codex` (`~/.codex/config.toml` `[mcp_servers.apily]`)
- `windsurf` (`~/.codeium/windsurf/mcp_config.json`)
- `zed` (`~/.config/zed/settings.json`)
- `vscode` (`.vscode/mcp.json` or user `mcp.json`)
- `opencode` (`~/.config/opencode/opencode.json`)
- `agy` (Antigravity CLI: `~/.gemini/config/mcp_config.json`)
- `antigravity` (Antigravity IDE: `~/.gemini/antigravity/mcp_config.json`)
- `cline`, `roo`

Existing file permissions (such as `0600`) and dotfiles symlinks are preserved. `CLAUDE_CONFIG_DIR` and `CODEX_HOME` environment overrides are respected automatically.

### Running `apily-mcp` Directly

- **Stdio (default)**: `apily-mcp`
- **Streamable HTTP (local only)**:
  ```sh
  export APILY_MCP_SECRET="$(openssl rand -hex 24)"
  apily-mcp --http
  # Listens on http://127.0.0.1:3210/mcp (override port via APILY_MCP_PORT)
  # Send header: Authorization: Bearer $APILY_MCP_SECRET
  ```

## Skill Installation Command (Works Without GitHub)

```sh
apily skill install --client claude      # ~/.claude/skills/apily
apily skill install --client codex       # ~/.codex/skills/apily
apily skill install --client cursor      # ~/.cursor/skills/apily
apily skill install --client agy         # ~/.gemini/config/skills/apily + ~/.agents/skills/apily
apily skill install --client antigravity # ~/.agents/skills/apily
apily skill install                      # installs to ~/.agents/skills/apily and ~/.claude/skills/apily
apily skill install --dir ./skills/apily # custom directory
```

Downloads directly from `https://apily.ai/skills/apily/` with SHA-256 verification.

## Common CLI Operations

Pass `--json` for compact machine-readable output. Pass `--max-cost-usd <USD>` (MCP parameter `max_cost_usd`) on model calls to send `Apily-Max-Cost-USD`. Without `--json`, successful calls print the settled cost and `request_id` to `stderr` while keeping `stdout` valid JSON. On `HTTP 402`, `429`, `503`, or mid-stream cutoff errors, both CLI and MCP surface actionable hints (`https://app.apily.ai/wallet`, `https://app.apily.ai/keys`, or `--max-cost-usd` guidance) along with partial `billing` receipts. All account **write** operations require `--confirm` (or `confirm: true` in MCP).

### Model Calls (requires `sk-...` API key)

```sh
# List models
apily models --json
apily model --id gpt-6.2-sol

# Chat completions (OpenAI-compatible) with optional per-request spend cap
apily chat --max-cost-usd 0.05 --body '{"model":"gpt-6.2-sol","messages":[{"role":"user","content":"Hello"}]}'

# Reconcile actual charge and status by x-request-id
apily generation --query '{"id":"req_demo"}'

# OpenAI Responses API
apily responses --body '{"model":"gpt-6.2-sol","input":"Summarize REST vs RPC in 2 lines."}'

# Anthropic Messages API
apily messages --body '{"model":"claude-sonnet-5-5","max_tokens":256,"messages":[{"role":"user","content":"Hello"}]}'

# Gemini native generateContent
apily generate --id gemini-3.8-flash --body '{"contents":[{"parts":[{"text":"Hello"}]}]}'

# Image generation
apily image --body '{"model":"gpt-image-2.6","prompt":"Minimalist ink sketch of a lighthouse"}'

# Generic model endpoint (e.g. apily-media task submit & poll)
apily model_request --method POST --path /v1/tasks/apily-media --body '{"model":"flux-2-pro","prompt":"Sunset over mountains"}'
apily model_request --method GET  --path /v1/tasks/TASK_ID

# Text-to-speech via Gemini native or async apily-media (e.g. eleven-v4)
apily generate --id gemini-3.8-flash-tts --body '{"contents":[{"parts":[{"text":"Hello from Apily."}]}],"generationConfig":{"responseModalities":["AUDIO"]}}'
apily model_request --method POST --path /v1/tasks/apily-media --body '{"model":"eleven-v4","text":"Hello from Apily."}'

# WebSocket sessions (responses_ws / realtime_ws)
apily responses_ws --body '{"events":[{"type":"response.create","model":"gpt-6.2-sol","input":"Hi"}],"until":"response.completed"}'
apily realtime_ws --interactive --query '{"model":"gemini-3.5-transcribe-live"}'
```

### Account, Balance, Usage & Key Management

```sh
# Public pricing (no auth)
apily pricing --json

# Check current API key usage & account quota (uses sk-... API key)
apily key_usage --json

# Check account profile & balance (uses nap_... access token)
apily balance --json

# Daily usage by UTC date (uses nap_... access token)
apily usage_date --query '{"date":"2026-12-10"}'
apily usage_key  --query '{"date":"2026-12-10","token_name":"Apily CLI"}'

# List, create, update, delete API keys (uses nap_... access token)
apily tokens --json
apily token_create --confirm --body '{"name":"backend-prod","remain_quota":5000000,"unlimited_quota":false,"expired_time":-1,"model_limits":["gpt-6.2-sol","claude-sonnet-5-5"],"group":"default"}'
apily token_update --id 123 --confirm --body '{"unlimited_quota":false,"remain_quota":2500000}'
apily token_delete --id 123 --confirm

# Low-balance alerts
apily alert_get
apily alert_set --confirm --body '{"notify_type":"email","quota_warning_threshold":500000,"quota_warning_enabled":true}'
```
