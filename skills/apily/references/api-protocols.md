# Apily API Protocols Reference

Base URL: **`https://apily.ai`**
Authentication for all model endpoints: `Authorization: Bearer sk-...` (Anthropic endpoints also accept `x-api-key: sk-...`; Gemini endpoints also accept `x-goog-api-key: sk-...`).
Optional per-request spend cap header on model calls: `Apily-Max-Cost-USD: 0.050000` (non-negative USD decimal, up to 6 decimal places). Every response includes `x-request-id` matching `billing.request_id`; reconcile settled charges with `GET /v1/generation?id=<request_id>`. See [Billing, Balance & Error Handling](billing-and-errors.md) for `HTTP 402` error codes and mid-stream cutoff frames.

Always check `GET https://apily.ai/api/pricing` (public) or `GET https://apily.ai/v1/models` (authenticated) to confirm which `supported_endpoint_types` a model supports before calling it.

---

## 1. OpenAI-Compatible API (`/v1/*`)

Works with any official OpenAI SDK (`openai` in Python / Node.js / Go / Rust) by setting `baseURL` to `https://apily.ai/v1`.

### Chat Completions (`POST /v1/chat/completions`)

```python
from openai import OpenAI

client = OpenAI(
    base_url="https://apily.ai/v1",
    api_key="sk-...",
)

resp = client.chat.completions.create(
    model="gpt-6.2-sol",
    messages=[{"role": "user", "content": "Explain DNSSEC in one paragraph."}],
)
print(resp.choices[0].message.content)
```

```js
import OpenAI from 'openai'

const client = new OpenAI({
  baseURL: 'https://apily.ai/v1',
  apiKey: process.env.APILY_API_KEY,
})

const resp = await client.chat.completions.create({
  model: 'gpt-6.2-sol',
  messages: [{role: 'user', content: 'Hello from Node.js!'}],
  stream: false,
})
console.log(resp.choices[0].message.content)
```

### Responses API (`POST /v1/responses`)

```sh
curl -fsS https://apily.ai/v1/responses \
  -H "Authorization: Bearer $APILY_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gpt-6.2-sol",
    "input": "Give 3 bullet points on HTTP/2 multiplexing."
  }'
```

Other OpenAI-compatible endpoints available when backed by enabled models:
- `POST /v1/embeddings`
- `POST /v1/rerank`
- `POST /v1/audio/speech`
- `POST /v1/audio/transcriptions` (multipart form upload)
- `POST /v1/images/generations` & `POST /v1/images/edits`

---

## 2. Anthropic Native Messages API (`/v1/messages`)

Use this for Claude models (`claude-sonnet-5-5`, `claude-opus-5-5`, `claude-haiku-5-5`, `claude-fable-5-2`) when you want native tool use, extended thinking, or prompt caching (`cache_control`).

Set `baseURL` to **`https://apily.ai`** (without `/v1`, because Anthropic SDKs append `/v1/messages` automatically).

```python
import anthropic

client = anthropic.Anthropic(
    base_url="https://apily.ai",
    api_key="sk-...",
)

msg = client.messages.create(
    model="claude-sonnet-5-5",
    max_tokens=512,
    messages=[{"role": "user", "content": "Write a Go function to reverse a string safely with runes."}],
)
print(msg.content[0].text)
```

```sh
curl -fsS https://apily.ai/v1/messages \
  -H "x-api-key: $APILY_API_KEY" \
  -H "anthropic-version: 2023-06-01" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "claude-sonnet-5-5",
    "max_tokens": 256,
    "messages": [{"role": "user", "content": "Hello!"}]
  }'
```

Token counting: `POST /v1/messages/count_tokens`.

---

## 3. Google Gemini Native API (`/v1beta/models/{model}:generateContent`)

Use this for Gemini models (`gemini-3.8-flash`, `gemini-4-neon`, `gemini-4-carbon`, `gemini-3.8-flash-tts`, `gemini-3.5-transcribe`) when using native Gemini schemas, structured outputs, audio/multimodal parts, or thoughts.

```sh
# Non-streaming
curl -fsS "https://apily.ai/v1beta/models/gemini-3.8-flash:generateContent" \
  -H "x-goog-api-key: $APILY_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "contents": [{"role": "user", "parts": [{"text": "Explain Raft consensus briefly."}]}]
  }'

# Streaming (SSE)
curl -fsS "https://apily.ai/v1beta/models/gemini-3.8-flash:streamGenerateContent?alt=sse" \
  -H "x-goog-api-key: $APILY_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "contents": [{"role": "user", "parts": [{"text": "Count from 1 to 5."}]}]
  }'
```

Both `x-goog-api-key: sk-...` and `Authorization: Bearer sk-...` are accepted.

---

## 4. Media Tasks (Image, Video, Audio, Music)

Check `supported_endpoint_types` in `GET https://apily.ai/api/pricing`:

### A. Synchronous Image Generation (`image-generation`, e.g. `gpt-image-2.6`)

```sh
curl -fsS https://apily.ai/v1/images/generations \
  -H "Authorization: Bearer $APILY_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gpt-image-2.6",
    "prompt": "Clean isometric diagram of a cloud gateway, white background",
    "size": "1024x1024"
  }'
```

### B. Unified Async Media Tasks (`apily-media`)

Used by models tagged `apily-media` in `/api/pricing` (images such as `flux-2-pro`, `nano-banana-3`, `nano-banana-2.1`, `qwen-image-3-pro`, `seedream-5.5`; videos such as `seedance-2-fast`, `seedance-2.5`, `kling-4.0`, `veo-3.1`, `wan-3`, `grok-imagine-video`; audio/music such as `eleven-v4`, `suno-v6`).

1. **Submit task**:
   ```sh
   curl -fsS -X POST https://apily.ai/v1/tasks/apily-media \
     -H "Authorization: Bearer $APILY_API_KEY" \
     -H "Content-Type: application/json" \
     -d '{
       "model": "flux-2-pro",
       "prompt": "Minimalist ink illustration of a paper plane over mountains"
     }'
   ```
   Returns a task object containing `task_id` (or `id`).

2. **Poll task status** (poll every 3–5 seconds until `SUCCESS` / `FAILURE`):
   ```sh
   curl -fsS "https://apily.ai/v1/tasks/${TASK_ID}" \
     -H "Authorization: Bearer $APILY_API_KEY"
   ```

3. **List / download output artifacts**:
   ```sh
   curl -fsS "https://apily.ai/v1/tasks/${TASK_ID}/artifacts" \
     -H "Authorization: Bearer $APILY_API_KEY"
   ```
   Download artifacts using the returned artifact URL or `GET /v1/tasks/${TASK_ID}/artifacts/${ARTIFACT_KEY}/content` (or `/v1/artifacts/${ARTIFACT_ID}`) with `Authorization: Bearer $APILY_API_KEY`.

> **Important**: Never blindly retry a timed-out `POST /v1/tasks/apily-media` or `POST /v1/images/generations` call — the job may have already been accepted and billed. Check `GET /api/task/self` (or `apily tasks`) first.

---

## 5. Real-Time & Live Transcription WebSockets

### Live Audio Transcription (`gemini-3.5-transcribe-live`)

Connect via WebSocket to:

```
wss://apily.ai/v1/realtime?model=gemini-3.5-transcribe-live
```

- **Auth header**: `Authorization: Bearer sk-...`
- **Subprotocol**: `realtime` (optional)
- **Audio format**: raw **16 kHz, 16-bit signed little-endian, mono PCM** (`audio/pcm;rate=16000`), sent as binary WebSocket frames (max 16 KB per frame, max 180 seconds per session).
- **VAD configuration**: automatic Voice Activity Detection is enabled by default (`START_SENSITIVITY_HIGH`, `END_SENSITIVITY_LOW`, `prefixPaddingMs=500`, `silenceDurationMs=800`). Override either via URL query params (`?model=gemini-3.5-transcribe-live&silenceDurationMs=1000&prefixPaddingMs=500`) or by sending a first text JSON frame:
  ```json
  {
    "type": "config",
    "startOfSpeechSensitivity": "START_SENSITIVITY_HIGH",
    "endOfSpeechSensitivity": "END_SENSITIVITY_LOW",
    "prefixPaddingMs": 500,
    "silenceDurationMs": 800
  }
  ```
  For manual turn control, pass `disabled: true` and send manual activity start/end control frames.
- **Server frames**: JSON transcript frames containing interim and final text with sentence-level `beginMs` / `endMs` timestamps.

### OpenAI Realtime & Responses WebSockets

- `wss://apily.ai/v1/realtime?model=<MODEL_ID>` (subprotocol `realtime`)
- `wss://apily.ai/v1/responses` (subprotocol `responses`)
- Both require `Authorization: Bearer sk-...` and do not follow redirects.
