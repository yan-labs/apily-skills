---
name: apily
description: Integrate and use Apily (https://apily.ai) — a unified AI API gateway for official OpenAI, Anthropic, Google Gemini, DeepSeek, Qwen, xAI, MiniMax, and media (image, video, speech, music, live transcription) models through one API key. Use whenever installing or authenticating @apily/cli, configuring apily-mcp for Claude/Cursor/Codex/Antigravity, querying the live model catalog or pricing, calling OpenAI-compatible/Anthropic/Gemini/media/realtime endpoints, or checking balance, usage, and error/retry behavior.
---

# Apily — Unified AI API Gateway

Apily (`https://apily.ai`) gives you one API key and one balance for official text, coding, reasoning, image, video, audio/TTS, music, and live transcription models from multiple labs, billed transparently per token or per media unit.

- **API Base URL**: `https://apily.ai` (`https://apily.ai/v1` for OpenAI-compatible SDKs)
- **Console**: `https://app.apily.ai`
- **Docs**: `https://apily.ai/docs`
- **Live Pricing & Model Catalog (public, no auth)**: `GET https://apily.ai/api/pricing`

---

## Choose Your Integration Path

1. **Fastest path for terminals & agents (recommended)**: install `@apily/cli` -> run `apily login` -> call models from CLI or run `apily mcp install --client <client>` so your agent gets native MCP tools with zero manual key copying.
2. **Direct SDK / HTTP in application code**: keep using the official OpenAI, Anthropic, or Google GenAI SDKs — only change `base_url` to `https://apily.ai` (or `https://apily.ai/v1`) and pass your `sk-...` Apily API key.

---

## Zero-to-First-Call Walkthrough (60 Seconds)

### Step 1 — Install `@apily/cli` (Node.js 22+)

```sh
npm i -g @apily/cli
# Verify
apily --version
```

*(Without global install: run `npx -y @apily/cli@latest ...`.)*

### Step 2 — Authenticate (pick one)

**A. One-click browser login (recommended — creates both a scoped account token and a dedicated `sk-...` API key):**

```sh
apily login
```

This opens `https://app.apily.ai/device` with an 8-character code (`XXXX-XXXX`). Click **Confirm Authorization** and credentials are saved to `~/.config/apily/credentials.json` (`0600`).

**B. Headless / SSH / no-browser:**

```sh
apily login --no-browser
```

Prints the URL and code to open on any device.

**C. Non-interactive / CI / agent with an existing key (stdin):**

```sh
printf '%s' "$APILY_API_KEY" | apily login --with-token
```

Auto-detects `sk-...` (API key for model calls) or `nap_...` (personal access token for account calls) and validates it against Apily. Use `--no-verify` to skip the online check.

Verify your login (never prints raw secrets):

```sh
apily whoami --verify
```

### Step 3 — Discover Live Models & Pricing

Never guess or hardcode model IDs — query the live catalog first:

```sh
# Public catalog with live prices & supported_endpoint_types (no auth required)
curl -fsS https://apily.ai/api/pricing

# Authenticated list of models available to your key
apily models --json
```

Each entry in `/api/pricing` tells you the exact `model_name`, `supported_endpoint_types` (`openai`, `anthropic`, `gemini`, `image-generation`, `apily-media`), and live USD rates inside `pricing_display` (`pricing_display.summary.input_per_1m` / `output_per_1m` for token models, or `pricing_display.min_usd` / `tiers[].usd` for media models — ignore legacy `model_ratio` / `model_price` when `billing_mode` is `tiered_expr`).

### Step 4 — Make Your First Model Call

**Via CLI:**

```sh
apily chat --body '{
  "model": "gpt-6.2-sol",
  "messages": [{"role": "user", "content": "Say hello in 5 words."}],
  "max_tokens": 32
}'
```

**Or via curl (OpenAI-compatible):**

```sh
curl -fsS https://apily.ai/v1/chat/completions \
  -H "Authorization: Bearer $APILY_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gpt-6.2-sol",
    "messages": [{"role": "user", "content": "Say hello in 5 words."}],
    "max_tokens": 32
  }'
```

### Step 5 — (Optional) Connect MCP to Your Coding Agent

One command configures `apily-mcp` and reuses `~/.config/apily/credentials.json` (no plaintext keys written into client configs):

```sh
apily mcp install --client claude       # Claude Code (~/.claude.json)
apily mcp install --client cursor       # Cursor (~/.cursor/mcp.json)
apily mcp install --client codex        # Codex CLI (~/.codex/config.toml)
apily mcp install --client agy          # Antigravity CLI (~/.gemini/config/mcp_config.json)
apily mcp install --client antigravity  # Antigravity IDE (~/.gemini/antigravity/mcp_config.json)
```

Supported `--client` values: `claude`, `claude-code`, `claude-desktop`, `cursor`, `codex`, `windsurf`, `zed`, `vscode`, `opencode`, `agy` (Antigravity CLI), `antigravity` (Antigravity IDE), `cline`, `roo`. Existing file permissions (e.g. `0600`) and dotfiles symlinks are preserved.

---

## Credential Types at a Glance

| Credential | Prefix | Used For | Revoke In Console |
|---|---|---|---|
| **API Key** (`APILY_API_KEY`) | `sk-...` | All model calls (`/v1/*`, `/v1beta/*`, WebSockets), `apily key_usage`, `apily models` | `https://app.apily.ai/keys` |
| **Personal Access Token** (`APILY_ACCESS_TOKEN`) | `nap_...` | Account balance (`apily balance`), daily usage (`apily usage_date`), key management (`apily tokens`) | `https://app.apily.ai/security` |

`apily login` provisions **both** automatically (default 90-day expiry, strictly scoped to personal non-security permissions). Both can be inspected, limited, or revoked in the console at any time.

---

## Detailed References

Load these reference files as needed for specific integration details:

- **[CLI & MCP Complete Reference](references/cli-and-mcp.md)**: all `apily` commands (including `--max-cost-usd` and `apily generation`), `apily-mcp` stdio and Streamable HTTP transports, key management, and WebSocket CLI sessions.
- **[API Protocols & Media Reference](references/api-protocols.md)**: exact endpoints, headers (`Apily-Max-Cost-USD`, `x-request-id`), and code snippets for OpenAI-compatible (`/v1/chat/completions`, `/v1/responses`), Anthropic native (`/v1/messages` + prompt caching), Gemini native (`/v1beta/models/{model}:generateContent`), async media tasks (`/v1/tasks/apily-media`, images, video, audio/music), and real-time live transcription (`wss://apily.ai/v1/realtime?model=gemini-3.5-transcribe-live`).
- **[Billing, Balance & Error Handling](references/billing-and-errors.md)**: real-time cost receipts (`usage.cost`, `billing`, `GET /v1/generation?id=<request_id>`), per-request spend caps (`Apily-Max-Cost-USD`), HTTP 402 quota errors (`credit_balance_exhausted`, `api_key_spend_limit_exceeded`, `request_cost_limit_exceeded`), mid-stream cutoff events, upstream 429/503 handling, and safe retry rules.
