# Apily Agent Skills

Официальный пакет [Agent Skills](https://agentskills.io) для **[Apily](https://apily.ai)** — единого AI API-шлюза к официальным моделям OpenAI, Anthropic, Google Gemini, DeepSeek, Qwen, xAI, MiniMax, а также моделям генерации изображений, видео, аудио, музыки и потоковой транскрибации речи по одному API-ключу.

Передайте этот skill вашему AI-агенту (Claude Code, Codex, Cursor, Antigravity, OpenCode, Windsurf и др.), и агент самостоятельно выполнит вход через `@apily/cli`, настроит `apily-mcp`, проверит актуальный каталог моделей и цен и интегрирует нужный API.

**[English version (README.md)](README.md)**

---

## Установка (работает в РФ без VPN и без доступа к GitHub)

### Способ 1 — Одна команда с домена `apily.ai` (рекомендуется)

```sh
curl -fsSL https://apily.ai/install.sh | sh
```

Указать конкретный клиент (`claude`, `codex`, `cursor`, `agy`, `antigravity`, `all`) или свою папку:

```sh
curl -fsSL https://apily.ai/install.sh | sh -s -- --client claude
curl -fsSL https://apily.ai/install.sh | sh -s -- --dir ./skills/apily
```

### Способ 2 — Через `@apily/cli` (macOS, Linux, Windows; без `curl` и `unzip`)

```sh
npx --yes --package @apily/cli apily skill install
```

### Способ 3 — Через `skills` CLI (GitHub)

```sh
npx skills add yan-labs/apily-skills
```

### Прямые ссылки на зеркало `apily.ai`

- Исходный `SKILL.md`: `https://apily.ai/skill.md`
- Полный архив ZIP (`SKILL.md` + `references/`): `https://apily.ai/skills/apily.zip`
- Манифест и файлы: `https://apily.ai/skills/apily/manifest.json`

---

## Быстрый старт после установки

```sh
# 1. Установите CLI и MCP-сервер (требуется Node.js 22+)
npm i -g @apily/cli

# 2. Войдите в один клик через браузер (или передайте ключ через --with-token)
apily login

# 3. Подключите MCP к агенту (использует сохранённые учётные данные без копирования ключей)
apily mcp install --client claude   # или cursor | codex | agy | antigravity | windsurf | zed

# 4. Проверьте актуальные модели и выполните первый запрос
apily pricing --json
apily chat --body '{"model":"gpt-6.2-sol","messages":[{"role":"user","content":"Привет из Apily!"}]}'
```

---

## Содержимое `skills/apily/`

- [`SKILL.md`](skills/apily/SKILL.md) — Основная инструкция: вход, установка MCP, каталог моделей и первый запрос за 60 секунд.
- [`references/cli-and-mcp.md`](skills/apily/references/cli-and-mcp.md) — Справочник команд `@apily/cli` и настройки `apily-mcp`.
- [`references/api-protocols.md`](skills/apily/references/api-protocols.md) — Протоколы OpenAI, Anthropic, Gemini, медиазадачи (`/v1/tasks/apily-media`) и потоковая транскрибация (`wss://apily.ai/v1/realtime`).
- [`references/billing-and-errors.md`](skills/apily/references/billing-and-errors.md) — Квоты (`500 000 = $1 USD`), проверка баланса и расхода, коды ошибок и безопасные повторы.

## Полезные ссылки

- Сайт: https://apily.ai
- Консоль: https://app.apily.ai
- Документация: https://apily.ai/docs
- Пакет CLI в npm: https://www.npmjs.com/package/@apily/cli

## Лицензия

MIT — см. [LICENSE](LICENSE).
