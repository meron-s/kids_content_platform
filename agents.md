# links.et for coding agents

> Served at https://links.et/agents.md. Copy it into your own repo as
> AGENTS.md, CLAUDE.md or a Cursor rule so your agent can integrate links.et
> without reading the whole docs site.

links.et verifies Ethiopian payment receipts at the source. You send a receipt
URL, a reference or a screenshot. links.et fetches the receipt from the bank
over an Ethiopia-egress link, parses it, and returns JSON. 17 banks and
wallets, one response envelope.

Use it when your backend cannot reach an Ethiopian bank from its region, or
when you need a receipt confirmed by the bank rather than typed in by a user.

## Base URL and auth

Base URL: `https://links.et`

Pass your key in the `x-api-key` header. Keys start with `vk_live_` and are
minted at https://links.et/dashboard/keys. The plaintext is shown once, so
store it in your secret manager on first sight.

```bash
curl -X POST https://links.et/api/verify \
  -H "x-api-key: $LINKS_ET_API_KEY" \
  -H "content-type: application/json" \
  -d '{"url":"https://transactioninfo.ethiotelecom.et/receipt/ABCD1234EF"}'
```

Never hardcode the key, and never send it from a browser. It is a server-side
credential.

## POST /api/verify

Verifies one receipt. Body takes exactly one of:

| Field       | Type   | Notes                                                                   |
| ----------- | ------ | ----------------------------------------------------------------------- |
| `url`       | string | Full receipt URL. Works for every supported provider.                   |
| `reference` | string | telebirr only. Same as `transactioninfo.ethiotelecom.et/receipt/<ref>`. |

Optional:

| Field    | Type   | Notes                                                                                                                                    |
| -------- | ------ | ---------------------------------------------------------------------------------------------------------------------------------------- |
| `waitMs` | number | Block up to this many ms, then return `202` with a `requestId`. A whole number; waits over 30000 are clamped, and over 60000 is a `400`. |

Optional `webhookUrl` (a public `https://` address) in the body makes
links.et POST the result to your server when the verification finishes. The
call returns `202` at once. The POST is signed (`Links-Signature`, HMAC-SHA256
with the secret from `GET /api/webhooks/secret`), tried up to 6 times over about
8.5 hours, and carries the polling envelope as `data` with an event `id` to
dedupe on. Details: https://links.et/docs/webhooks.md

Optional `expect` in the body, `{ "receiverAccount": "0911000000",
"receiverName": "Full Name" }` with either field or both, makes a success
carry `receiverCheck`: `{ match, account, name, receiver }`. `match` is `true`
(paid to that receiver), `false` (paid to someone else) or `null` (the receipt
shows nothing comparable; check by hand). `ok` stays `true` for a real receipt
paid to someone else, so read `receiverCheck.match` before releasing an order.
The number decides when the receipt shows it; the name decides when it does
not. `account` and `name` are each `match`, `mismatch`, `not_shown` or
`not_sent`. `/api/verify-image` takes the same `expect` and returns
`receiverCheck` at the top level, only when the bank confirmed the receipt.
`expect.amount` (a number of birr) adds `amountCheck`: `{ match, result,
expected, paid, difference }`. `result` is `exact`, `over` or `under`; `paid`
is what reached the receiver, without the sender's fee and VAT, so there is no
per-provider amount field to pick. `match` is `true` only on `exact`, and
`null` when the receipt is not in birr.
Details: https://links.et/docs/verify.md#paid-to-you-receivercheck

Optional `Idempotency-Key` header stops a resent call from starting a second
check. The same key replays the first call's request, including its
`requestId`, even if the body differs. That includes a failure: if the bank
was down, the same key gives the same error and links.et does not ask the bank
again. Retry a failed check with a new key, at least a minute later. Make a
new key for each try, never use the receipt reference. Keys last 30 days.
A key sent without `waitMs` returns `202` at once, so send `waitMs` with it
when you want the answer in the same call.

Default behaviour is synchronous: the call holds open until the bank answers.
A cache hit is instant. An uncached receipt against a busy bank can hold the
connection for over a minute, because links.et waits for an upstream slot
(up to 30s, hard ceiling 120s), then fetches (20s), then retries once on a
different egress address (20s). telebirr is raced instead: a request with no
answer after 2s gets another one on a different address (up to 8, 30s at most). If you cannot hold a request that long, send `waitMs`
and follow up.

### Success

```json
{
	"ok": true,
	"providerKey": "telebirr",
	"resolvedUrl": "<the upstream URL actually fetched>",
	"httpStatus": 200,
	"fetchedAt": "2026-01-01T00:00:00.000Z",
	"rawHtmlLength": 25928,
	"error": null,
	"cached": false,
	"receipt": { "source": "telebirr-html" },
	"history": {
		"scope": "account",
		"checkedBefore": false,
		"previousChecks": 0,
		"firstCheckedAt": null,
		"lastCheckedAt": null
	}
}
```

`history` says whether this account has had a successful check of this receipt
before, across all its keys, in the last 90 days. `checkedBefore: true` on a
new order means one payment is being shown twice. It is on successes only, on
this response and on the polling response, not on the event stream. A replay
with the same `Idempotency-Key` repeats the first answer's `history`.

`receipt` is provider specific. Switch on `receipt.source`, never on the host:
several banks serve more than one host, and two of them share one.

| `source`          | Provider                  |
| ----------------- | ------------------------- |
| `telebirr-html`   | telebirr                  |
| `cbe-pdf`         | CBE, PDF receipt          |
| `mb-json`         | CBE, mobile banking JSON  |
| `cbebirr-pdf`     | CBE Birr                  |
| `boa-json`        | Bank of Abyssinia         |
| `zemen-pdf`       | Zemen Bank                |
| `awash-html`      | Awash Bank                |
| `dashen-pdf`      | Dashen Super App          |
| `dashen-html`     | Dashen Bank               |
| `mpesa-pdf`       | M-PESA                    |
| `ebirr-html`      | COOPay Ebirr, Kaafi Ebirr |
| `amhara-json`     | Amhara Bank               |
| `abay-html`       | Abay Bank                 |
| `berhan-pdf`      | Berhan Bank               |
| `oromia-pdf`      | Oromia Bank               |
| `ahadu-pdf`       | Ahadu Bank                |
| `siinqee-pdf`     | Siinqee Bank              |
| `zamzam-json`     | ZamZam Bank               |
| `hulubeje-dxxrdv` | HuluBeje point of sale    |

Amount types differ by provider. CBE, Zemen, BoA and the JSON sources return
numbers. telebirr returns strings like `"100 Birr"`. Awash returns strings
like `"100 ETB"`. Parse per source; do not assume a number.

Field names are per source too. Read the page for the provider you support:
https://links.et/docs/verify.md

### Async follow-up

A `202` from `waitMs` looks like this:

```json
{
	"processingStatus": "queued",
	"requestId": "550e8400-e29b-41d4-a716-446655440000",
	"statusUrl": "/api/verify/550e8400-e29b-41d4-a716-446655440000",
	"eventsUrl": "/api/verify/550e8400-e29b-41d4-a716-446655440000/events"
}
```

Then either poll `GET {statusUrl}` (same envelope once it resolves, plus
`processingStatus` and `requestId`), or subscribe to
`GET {eventsUrl}` for server-sent events. The events stream replays the last
event for about 5 minutes, so you do not miss a result that landed before you
connected. Both take the same `x-api-key` header; the SSE endpoint also
accepts the key as a query parameter.

A common pattern: submit with `waitMs: 2000`, and on `202` open SSE, falling
back to polling once a second if the connection drops.

## POST /api/verify-image

For when you only have a screenshot. Runs an AI detector over the image, reads
the provider and reference off it, and chains into `/api/verify` for the
bank-side receipt.

```json
{ "images": [{ "imageBase64": "<base64 JPEG or PNG>" }] }
```

`imageBase64` alone works as a single-image shorthand. Up to 5 images of the
same transaction per request, 5 MB of base64 each. One billed call whatever
the image count.

**The detector's output is not a receipt.** It carries provider, reference and
confidence only. The verified receipt is at `upstream.result.receipt`. If you
need trustworthy data, read that field and nothing else.

Screenshots are stored in a private bucket until the account owner asks for
them to be deleted, so the read is auditable and the reader can be improved.
The owner asks from /dashboard/screenshots; they are deleted for good 30 days
later, and there is no API for it. If you are passing along your users'
screenshots, say so in your own privacy notice.

## Health

Both are open, no key needed:

- `GET /api/verify` returns `{ "ok": true, "ts": "..." }`. Is links.et alive.
- `GET /api/status` returns per-component status. Use this to see which bank is
  degraded. Returns `503` only when links.et itself is down, not when one bank is.

## Errors

Every error links.et raises itself has the same shape:

```json
{ "ok": false, "error": { "code": "rate_limited", "message": "..." } }
```

A verification that failed (the rows with code "none") is the success envelope
with `ok: false` and `error` as a plain string.

| HTTP | Code                                        | Retry?                                                                                                   |
| ---- | ------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| 400  | `invalid_json`, `invalid_request`           | No. Fix the body.                                                                                        |
| 400  | `not_an_image`                              | No. The file is a video, PDF or text, not a picture. `error.detected` says which. Send a screenshot.     |
| 400  | `image_too_large`                           | No. One image is over 5 MB of base64.                                                                    |
| 400  | `invalid_request_id`                        | No. The `requestId` in a polling or events URL is malformed.                                             |
| 404  | `not_found`                                 | No. No such request, or it was made with a different key.                                                |
| 400  | none                                        | Yes, with backoff. The call never got an upstream status: bad URL, or gave up waiting for a busy bank.   |
| 401  | `missing_key`, `invalid_key`, `revoked_key` | No. Mint a new key.                                                                                      |
| 429  | `rate_limited`                              | Yes, after `Retry-After`.                                                                                |
| 429  | `quota_exceeded`                            | No timer. `Retry-After` can be days out. Carries `used` and `cap`.                                       |
| 429  | `image_cap_reached`                         | No timer. Monthly screenshot allowance is spent.                                                         |
| 429  | `ocr_daily_cap_reached`                     | Yes, later. Service-wide budget, not your account.                                                       |
| 502  | none                                        | Yes, after a minute. The bank was reached but gave no valid receipt: an error of its own, or a bad body. |
| 502  | `detection_failed`                          | Yes. The screenshot reader failed. Not counted against your allowance.                                   |
| 503  | `ai_not_configured`                         | No. Image extractor is not set up on this deployment.                                                    |

There is no 504. A timeout has no upstream status to report, so it comes back
as a 400 with the reason in `error`.

A failed check is remembered, and a retry inside that time gets the same
answer back with `cached: true` and `cachedFailure: true` without the bank
being asked: 1 minute for a timeout, a bank 5xx or 429, or an unreadable body;
24 hours for any other bank 4xx (receipt not found) and for every Siinqee
failure. So space retries at least a minute apart, and treat three failures in
a row as a real outage rather than retrying forever.

## Limits

- Request rate: 60 requests per minute per key by default. Over it returns
  `429 rate_limited` with `Retry-After`.
- Verification cap: per plan, per window. Only uncached successful
  verifications count. Cache hits are free however often you ask. Failed
  lookups are free. Over the cap returns `429 quota_exceeded`.
- Screenshot reads: counted per calendar month on every plan, separate from
  the verification cap.

Caps per plan: https://links.et/docs/rate-limits.md
Plan prices: https://links.et/pricing

## Rules that are easy to get wrong

1. Switch on `receipt.source`, not on the host or `providerKey`.
2. Do not retry a Siinqee link. Those receipts allow about five views in
   total, so a retry loop destroys the receipt for everyone.
3. `quota_exceeded` is not `rate_limited`. One waits seconds, the other can
   wait until the month rolls over. Handle them separately.
4. A receipt URL is a lookup key for somebody's whole transaction at their
   bank. Treat it like a credential: do not log it, do not put it in an error
   message you ship, do not paste it into a bug report.
5. The landing page demo endpoints (`/api/demo-verify`,
   `/api/demo-verify-image`) take no key and are metered per IP. They exist so
   a human can try the service. Anything built on them will stop working.
6. Amount fields are numbers on some providers and strings on others. Never
   feed them straight into arithmetic.
7. A CBE FT reference alone never resolves. CBE needs the last 8 digits of the
   payer's or the receiver's account with it:
   `https://apps.cbe.com.et:100/?id=<FT reference><8 digits>`. A Receipt ID
   (`v2-…`) needs no digits. Details: https://links.et/docs/providers/cbe.md

## Full docs

Every page is served as markdown by adding `.md` to its URL.

- Index for agents: https://links.et/llms.txt
- Everything in one file: https://links.et/llms-full.txt
- Overview: https://links.et/docs.md
- Authentication: https://links.et/docs/authentication.md
- POST /api/verify: https://links.et/docs/verify.md
- POST /api/verify-image: https://links.et/docs/verify-image.md
- Integration flows: https://links.et/docs/integration-flows.md
- Providers: https://links.et/docs/providers.md
- Errors: https://links.et/docs/errors.md
- Rate limits: https://links.et/docs/rate-limits.md
- Health: https://links.et/docs/health.md
