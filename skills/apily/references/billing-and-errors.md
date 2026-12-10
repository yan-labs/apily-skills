# Apily Billing, Balance & Error Handling Reference

## Quota Units & Pricing

- **Currency conversion**: `500,000 quota units = $1.00 USD` (`1 quota = $0.000002`).
- **Transparent live pricing**: `GET https://apily.ai/api/pricing` (public, no authentication required) returns the exact live USD pricing for every active model. Read the `pricing_display` object on each model entry (do not rely on legacy `model_ratio` / `model_price` when `billing_mode` is `"tiered_expr"`). `pricing_display.kind` may be `"token"`, `"matrix"`, `"usage"`, or `"fixed"` — check `pricing_display.unit` and read the fields directly:
  - **Token models** (`pricing_display.unit === "1m_tokens"`): `pricing_display.summary.input_per_1m`, `output_per_1m`, `cache_read_per_1m`, `cache_write_per_1m` (plus context-length `tiers[]` such as `standard` / `long`).
  - **Media / fixed-unit models** (`unit` such as `"image"`, `"second"`, `"thousand_chars"`, `"generation"`): `pricing_display.min_usd`, `pricing_display.tiers[].usd` / `rates`, and human-readable `pricing_display.examples`.
- **Billing**: pay-as-you-go per token or per media unit. No seat fees or markups hidden behind opaque credits.

---

## Checking Balance & Usage

### Option 1 — Using Only an API Key (`sk-...`)

Works immediately without a personal access token (provided `allow_user_quota_query` is enabled on the key, which is on by default):

```sh
# Via CLI
apily key_usage --json

# Via curl
curl -fsS https://apily.ai/api/usage/token/ \
  -H "Authorization: Bearer $APILY_API_KEY"
```

Response fields (`data`):
- `total_available`: remaining key quota (divide by `500000` for USD; ignore when `unlimited_quota: true`)
- `total_used`: quota spent by this key
- `unlimited_quota`: boolean
- `expires_at`: Unix timestamp (`0` = never expires)
- `user_quota.total_available`: account wallet remaining quota (divide by `500000` for USD)
- `user_quota.total_used`: account wallet total spent quota

### Option 2 — Using a Personal Access Token (`nap_...`, provisioned by `apily login`)

```sh
# Account profile & wallet balance
apily balance --json

# Quick human-readable summary with live balance in USD
apily whoami --verify

# Daily usage stats (UTC date YYYY-MM-DD)
apily usage_date --query '{"date":"2026-12-10"}'

# Usage filtered by key name on a UTC date
apily usage_key --query '{"date":"2026-12-10","token_name":"Apily CLI"}'

# Recent request logs & async media tasks
apily logs --query '{"p":"0","page_size":"20"}'
apily tasks --query '{"p":"0","page_size":"20"}'
```

### Low-Balance Alerts

Configure email/webhook balance warnings from the CLI:

```sh
apily alert_get
apily alert_set --confirm --body '{"notify_type":"email","quota_warning_threshold":500000,"quota_warning_enabled":true}'
```

---

## Common Errors & Retry Guidance

| HTTP Status | Meaning | Action |
|---|---|---|
| `400 Bad Request` | Invalid JSON, missing required field, unsupported parameter, or unreadable source media (`source_unreadable`). | Fix the request payload; **do not retry** unchanged. |
| `401 Unauthorized` | Missing, malformed, expired, or revoked `sk-...` / `nap_...` credential. | Re-run `apily login` or verify key with `apily whoami --verify`. |
| `402` / `403` (quota / permission) | Account or key quota exhausted, IP not in `allow_ips`, model not in key's `model_limits`, or PAT missing required scope. | Check `apily key_usage` / `apily balance`, top up at `https://app.apily.ai/wallet`, or update key limits at `https://app.apily.ai/keys`. |
| `404 Not Found` | Model name does not exist or is not enabled on your group, or wrong endpoint path for that model. | Check `GET https://apily.ai/api/pricing` for exact `model_name` and `supported_endpoint_types`. |
| `429 Too Many Requests` | Rate limit reached or upstream capacity temporarily busy. | Respect the `Retry-After` response header if present; otherwise apply exponential backoff with jitter (e.g., 1s -> 2s -> 4s -> 8s, max 3 retries). |
| `500` / `502` / `503` / `504` | Temporary upstream or gateway error. | Safe to retry **text/chat/embedding/read** requests with jittered backoff (and honoring `Retry-After` on `503`). |

### Critical Retry Rule: Text vs. Media Generation

- **Safe to retry**: read endpoints (`GET`), text completions, embeddings, rerank — retry up to 3 times on `429` / `503` / network reset with `Retry-After` or exponential backoff + jitter.
- **Do NOT blindly retry**: `POST /v1/images/generations`, `POST /v1/videos`, `POST /v1/tasks/apily-media` after a client timeout or `5xx` — the generation job may have already been accepted and billed. Check `GET /api/task/self` (`apily tasks`) before submitting a new job.
