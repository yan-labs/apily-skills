# Apily Agent Skills

Official [Agent Skills](https://agentskills.io) for **[Apily](https://apily.ai)** — the unified AI API gateway for official OpenAI, Anthropic, Google Gemini, DeepSeek, Qwen, xAI, MiniMax, and media (image, video, audio, live transcription) models behind one API key.

Give your AI coding agent (Claude Code, Codex, Cursor, Antigravity, OpenCode, Windsurf, etc.) this single skill and it can authenticate via `@apily/cli`, configure `apily-mcp`, look up live models & pricing, and integrate any Apily endpoint end-to-end.

**[Русская версия (README.ru.md)](README.ru.md)**

---

## Install the Skill

### Option 1 — Direct from `apily.ai` (recommended; works everywhere without GitHub or VPN)

```sh
curl -fsSL https://apily.ai/install.sh | sh
```

Target a specific client (`claude`, `codex`, `cursor`, `agy`, `antigravity`, `all`) or custom directory:

```sh
curl -fsSL https://apily.ai/install.sh | sh -s -- --client claude
curl -fsSL https://apily.ai/install.sh | sh -s -- --dir ./skills/apily
```

### Option 2 — Via `@apily/cli` (macOS, Linux, Windows — no `curl` or `unzip` required)

```sh
npx --yes --package @apily/cli apily skill install
```

### Option 3 — Via `skills` CLI (GitHub)

```sh
npx skills add yan-labs/apily-skills
```

### Direct Mirror URLs on `apily.ai`

- Raw `SKILL.md`: `https://apily.ai/skill.md`
- Full ZIP archive (`SKILL.md` + `references/`): `https://apily.ai/skills/apily.zip`
- Manifest + raw references: `https://apily.ai/skills/apily/manifest.json`

---

## Quickstart After Installing

```sh
# 1. Install the CLI & MCP server (Node.js 22+)
npm i -g @apily/cli

# 2. One-click browser login (or pipe a key to `apily login --with-token`)
apily login

# 3. Connect MCP to your agent (reuses saved credentials — no key copying)
apily mcp install --client claude   # or cursor | codex | agy | antigravity | windsurf | zed

# 4. Discover live models & run your first call
apily pricing --json
apily chat --body '{"model":"gpt-6.2-sol","messages":[{"role":"user","content":"Hello from Apily!"}]}'
```

---

## What's Inside `skills/apily/`

- [`SKILL.md`](skills/apily/SKILL.md) — Core instructions, 60-second zero-to-first-call walkthrough, auth, MCP setup, and model catalog lookup.
- [`references/cli-and-mcp.md`](skills/apily/references/cli-and-mcp.md) — Full `@apily/cli` & `apily-mcp` command reference.
- [`references/api-protocols.md`](skills/apily/references/api-protocols.md) — OpenAI-compatible, Anthropic native, Gemini native, async media tasks (`/v1/tasks/apily-media`), and real-time live transcription (`wss://apily.ai/v1/realtime`).
- [`references/billing-and-errors.md`](skills/apily/references/billing-and-errors.md) — Quota units, balance/usage checks, HTTP errors, and safe retry rules.

## Links

- Website: https://apily.ai
- Console: https://app.apily.ai
- API Docs: https://apily.ai/docs
- CLI on npm: https://www.npmjs.com/package/@apily/cli

## License

MIT — see [LICENSE](LICENSE).
