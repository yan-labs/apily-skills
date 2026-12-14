# Apily Billing, Balance & Error Handling Reference

## Real-Time Billing, Receipts & Reconciliation

- **Currency conversion**: `500,000 quota units = $1.00 USD` (`1 quota = $0.000002`).
- **Live catalog pricing**: `GET https://apily.ai/api/pricing` (public, no authentication required) returns live USD pricing for every active model. Read `pricing_display` on each model entry (ignore legacy `model_ratio` / `model_price` when `billing_mode` is `"tiered_expr"`):
  - **Token models** (`pricing_display.unit === "1m_tokens"`): `pricing_display.summary.input_per_1m`, `output_per_1m`, `cache_read_per_1m`, `cache_write_per_1m`, plus context-length `tiers[]` (such as `standard` / `long`).
  - **Media / fixed-unit models** (`unit` such as `"image"`, `"second"`, `"thousand_chars"`, `"generation"`): `pricing_display.min_usd`, `pricing_display.tiers[].usd` / `rates`, and `pricing_display.examples`.
- **Per-request receipt (`usage.cost` & `billing`)**:
  - Every HTTP response returns `x-request-id` (same value as `X-Oneapi-Request-Id`). Save this header immediately when starting a call.
  - Non-streaming responses return `usage.cost` (USD number, actual charge) and top-level `billing`:
    ```json
    {
      "usage": { "prompt_tokens": 2, "completion_tokens": 3, "total_tokens": 5, "cost": 0.0012 },
      "billing": {
        "request_id": "req_demo",
        "status": "settled",
        "currency": "USD",
        "cost": "0.001200"
      }
    }
    ```
  - **Streaming responses**: Chat Completions emits a final `data:` chunk with `choices: []`, `usage` (including `usage.cost`), and `billing` right before `data: [DONE]` (keys on the new protocol emit it by default and also honor `stream_options.include_usage = true`). OpenAI Responses includes `billing` on the terminal `response` object. Claude Messages attaches `billing` on the final `message_delta` event.
  - **Async media tasks**: `POST /v1/tasks/apily-media` and `POST /v1/videos` reserve funds at submission; the terminal status poll (`GET /v1/tasks/{id}` or `GET /v1/videos/{id}`) returns the settled `billing` receipt.
  - **Pending vs. settled**: `billing.cost` is a decimal USD string only when `billing.status === "settled"`. When `billing.status === "pending"`, `billing.cost` is `null`; never treat `null` or client estimates as the final charge.
- **Reconcile by request ID (`GET /v1/generation?id=<request_id>`)**:
  - If a stream drops before the terminal frame or returns `status: "pending"`, query the ledger with your original `sk-...` API key (works even if the account or key just hit zero; revoked or expired keys are rejected):
    ```sh
    apily generation --query '{"id":"req_demo"}'
    # or via curl
    curl -fsS "https://apily.ai/v1/generation?id=req_demo" \
      -H "Authorization: Bearer $APILY_API_KEY"
    ```
  - Returns `data.billing`, `data.total_cost`, and `data.error` if the request failed.

## Per-Request Cost Cap (`Apily-Max-Cost-USD`)

Send the `Apily-Max-Cost-USD` HTTP header to cap the total Apily charge for a single request in USD:

- Format: a single positive USD decimal with up to 6 decimal places (for example `Apily-Max-Cost-USD: 0.050000` or `0.05`). Empty, blank, invalid, or non-positive values (including `0`, negative numbers, scientific notation, duplicate headers, or more than 6 decimal places), as well as endpoints or models without a provable upper cost bound, return `HTTP 400` (`invalid_request_error` / `unsupported_cost_limit`).
- Behavior: if the foreseen worst-case cost exceeds `Apily-Max-Cost-USD`, the gateway rejects the call before execution (`HTTP 402`, `request_cost_limit_exceeded`, `billing.cost: "0.000000"`). If output already started and incremental cost reaches the cap, the stream stops and settles only the generated portion.

```sh
# Via CLI
apily chat --max-cost-usd 0.05 --body '{
  "model": "gpt-6.2-sol",
  "messages": [{"role": "user", "content": "Summarize RFC 9110 in 3 bullets."}]
}'

# Via curl
curl -fsS https://apily.ai/v1/chat/completions \
  -H "Authorization: Bearer $APILY_API_KEY" \
  -H "Apily-Max-Cost-USD: 0.050000" \
  -H "Content-Type: application/json" \
  -d '{"model":"gpt-6.2-sol","messages":[{"role":"user","content":"Hello"}]}'
```

In `apily-mcp`, pass `max_cost_usd` (string or number) on any model tool call.

## Insufficient Balance & Spend Limit Errors (HTTP 402)

Keys enabled on the real-time billing protocol return **`HTTP 402 Payment Required`** with `error.type = "insufficient_quota"`, `error.param = null`, `error.metadata.limit_source`, and `error.billing` (legacy keys keep `HTTP 403` with `insufficient_user_quota` or `pre_consume_token_quota_failed` for backwards compatibility).

Always branch on `error.code` (never parse `error.message`). Do not auto-retry `402` responses or switch channels.

| Trigger | `error.code` | `error.message` | `error.metadata.limit_source` | Action |
|---|---|---|---|---|
| Account balance exhausted | `credit_balance_exhausted` | `Insufficient account balance.` | `account` | Top up balance at `https://app.apily.ai/wallet`. |
| API key spend limit reached | `api_key_spend_limit_exceeded` | `Insufficient API key balance.` | `api_key` | Raise the key's spend cap at `https://app.apily.ai/keys`. |
| Request budget exceeded | `request_cost_limit_exceeded` | `Insufficient request budget.` | `request` | Increase `Apily-Max-Cost-USD` (`--max-cost-usd`) or omit the cap. |

When multiple limits trigger together, priority is `account`, then `api_key`, then `request`.

Pre-flight 402 example (`billing.cost` is `"0.000000"`):

```json
{
  "error": {
    "type": "insufficient_quota",
    "code": "credit_balance_exhausted",
    "param": null,
    "message": "Insufficient account balance.",
    "metadata": { "limit_source": "account" },
    "billing": {
      "request_id": "req_demo",
      "status": "settled",
      "currency": "USD",
      "cost": "0.000000"
    }
  }
}
```

## Mid-Stream Interruption Events (After HTTP 200)

The structured mid-stream error format below applies only to keys on the new real-time billing protocol. Legacy keys retain their original stream-end behavior.

Once HTTP 200 headers are sent, the gateway cannot change the HTTP status code. If balance, key limit, per-request budget, rate limit, or service availability interrupts a stream on a new-protocol key, Apily sends a protocol-native terminal error event with partial settlement inside `error.billing` and closes the connection:

### Chat Completions (`POST /v1/chat/completions`)

On new-protocol keys, sends one `data:` event with top-level `error` and `choices[0].finish_reason: "error"`, then closes the stream without `[DONE]` (legacy keys retain their original stream-end behavior):

```text
data: {"id":"chatcmpl-demo","object":"chat.completion.chunk","created":1800000000,"model":"gpt-6.2-sol","choices":[{"index":0,"delta":{},"finish_reason":"error"}],"error":{"type":"insufficient_quota","code":"request_cost_limit_exceeded","param":null,"message":"Insufficient request budget.","metadata":{"limit_source":"request"},"billing":{"request_id":"req_demo","status":"settled","currency":"USD","cost":"0.001200"}}}
```

Keep any text received before the error as partial output, surface the interruption reason and partial cost from `error.billing.cost`, and never treat partial text as a complete reply. If the connection drops before the terminal frame arrives, query `GET /v1/generation?id=<x-request-id>`.

### OpenAI Responses (`POST /v1/responses`)

Emits `response.failed` (or `error` before a response is created) with `response.status: "failed"` and `response.error` carrying `code`, `message`, and `billing`.

### Anthropic Claude Messages (`POST /v1/messages`)

Emits `event: error` with `type: "error"`, `error.type: "billing_error"` (or `"rate_limit_error"` / `"overloaded_error"`), and the specific code in `error.details.error_code`.

## Upstream Rate Limits (429) vs. Service Outages (503)

Apily separates routing limits and service outages from your account balance:

- **HTTP 429 (`rate_limit_error` / `rate_limit_exceeded`)**: returned with an integer `Retry-After` header and matching `error.metadata.retry_after_seconds` when routes are temporarily saturated. `error.metadata.reason` is one of:
  - `upstream_rate_limited`: `Rate limit reached. Please retry later.`
  - `all_channels_rate_limited`: `All routes are rate limited. Please retry later.`
  - `no_available_channels`: `No routes are currently available. Please retry later.`
- **HTTP 503 (`service_unavailable_error` / `service_unavailable`)**: returned with `error.metadata.reason: "service_temporarily_unavailable"` (`Service temporarily unavailable. Please try again later.`) when no healthy upstream capacity is available. Never ask the user to top up on `503`.

```text
HTTP/1.1 429 Too Many Requests
Content-Type: application/json
Retry-After: 7
x-request-id: req_busy

{"error":{"type":"rate_limit_error","code":"rate_limit_exceeded","param":null,"message":"All routes are rate limited. Please retry later.","metadata":{"reason":"all_channels_rate_limited","retry_after_seconds":7},"billing":{"request_id":"req_busy","status":"settled","currency":"USD","cost":"0.000000"}}}
```

## Checking Balance & Usage

### Option 1: Using Only an API Key (`sk-...`)

Works immediately without a personal access token (provided `allow_user_quota_query` is enabled on the key, which is on by default):

```sh
apily key_usage --json
curl -fsS https://apily.ai/api/usage/token/ -H "Authorization: Bearer $APILY_API_KEY"
```

Response fields (`data`):
- `total_available`: remaining key quota (divide by `500000` for USD; ignore when `unlimited_quota: true`)
- `total_used`: quota spent by this key
- `unlimited_quota`: boolean
- `expires_at`: Unix timestamp (`0` = never expires)
- `user_quota.total_available`: account wallet remaining quota (divide by `500000` for USD)
- `user_quota.total_used`: account wallet total spent quota

### Option 2: Using a Personal Access Token (`nap_...`, provisioned by `apily login`)

```sh
apily balance --json
apily whoami --verify
apily usage_date --query '{"date":"2026-12-10"}'
apily usage_key --query '{"date":"2026-12-10","token_name":"Apily CLI"}'
apily logs --query '{"p":"0","page_size":"20"}'
apily tasks --query '{"p":"0","page_size":"20"}'
```

### Low-Balance Alerts

```sh
apily alert_get
apily alert_set --confirm --body '{"notify_type":"email","quota_warning_threshold":500000,"quota_warning_enabled":true}'
```

## Summary of HTTP Error Codes & Retry Rules

| HTTP Status | Meaning | Action |
|---|---|---|
| `400 Bad Request` | Invalid JSON, missing field, empty, blank, invalid/non-positive, or unsupported `Apily-Max-Cost-USD` (`invalid_request_error` / `unsupported_cost_limit`), or `source_unreadable`. | Fix the request or header; **do not retry** unchanged. |
| `401 Unauthorized` | Missing, malformed, expired, or revoked `sk-...` / `nap_...` credential. | Re-run `apily login` or verify with `apily whoami --verify`. |
| `402 Payment Required` | `credit_balance_exhausted`, `api_key_spend_limit_exceeded`, or `request_cost_limit_exceeded`. | Top up at `https://app.apily.ai/wallet`, raise key cap at `https://app.apily.ai/keys`, or increase `Apily-Max-Cost-USD`. Do not auto-retry. |
| `403 Forbidden` | Model not in `model_limits`, IP not in `allow_ips`, PAT missing scope, or legacy key quota error (`insufficient_user_quota` / `pre_consume_token_quota_failed`). | Check key restrictions or legacy key balance/quota in `https://app.apily.ai/keys` and `https://app.apily.ai/wallet`. |
| `404 Not Found` | Model unavailable for your group, invalid path, or unknown `generation` ID. | Check `GET https://apily.ai/api/pricing` for exact `model_name` and `supported_endpoint_types`. |
| `429 Too Many Requests` | `rate_limit_exceeded` (`upstream_rate_limited`, `all_channels_rate_limited`, `no_available_channels`). | Wait `Retry-After` / `error.metadata.retry_after_seconds` seconds before retrying. |
| `500` / `502` / `503` / `504` | Temporary gateway or upstream outage (`503` `service_unavailable`). | Safe to retry **text/chat/embedding/read** requests with backoff if no output was emitted yet. |

### Critical Retry Rule: Text vs. Media Generation

- **Safe to retry**: read endpoints (`GET`), text completions, embeddings, and rerank when no output has been emitted yet; wait `Retry-After` on `429`/`503` or apply exponential backoff with jitter.
- **Do NOT blindly retry**: `POST /v1/images/generations`, `POST /v1/videos`, `POST /v1/tasks/apily-media` after a timeout or `5xx`, or any stream that already emitted partial text. Query `GET /v1/generation?id=<x-request-id>` (`apily generation`) or `GET /api/task/self` (`apily tasks`) first to avoid duplicate billing.
