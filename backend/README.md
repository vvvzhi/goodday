# GoodDay API

Cloudflare Worker (Hono + TypeScript strict + D1 + KV) for a single-user calendar app.
Contract: `../openapi.yaml` (source of truth). Design: `../docs/01-architecture.md`.

## Free-tier budget

| Resource | Limit | How this Worker stays inside it |
| --- | --- | --- |
| Worker CPU | 10 ms/request | No RRULE expansion server-side; loops are bounded by `MAX_OPS_PER_PUSH` (200) / pull limit (1000), O(1) per iteration |
| D1 writes | 100k rows/day | 3 rows per applied op (`entity` + `change_log` + `applied_ops`), all in one `db.batch()` |
| KV writes | 1k/day | KV stores **only** refresh-token SHA-256 blacklist entries (one write per refresh/logout) |
| Push | — | Nothing server-side; reminders are scheduled locally on the device |

## Layout

```
src/
  index.ts            app wiring: CORS allowlist, x-server-time, auth split, error envelope
  env.ts              bindings, limits, token TTLs
  schemas.ts          every inbound/outbound Zod schema
  middleware/
    auth.ts           bearer verification -> userId/deviceId
    body.ts           content-length / streamed 256KB body guard
  routes/
    auth.ts           register, login, refresh, logout
    sync.ts           GET /v1/sync (pull), POST /v1/sync (push)
    meta.ts           /me, /devices, /events
  lib/
    crypto.ts         WebCrypto PBKDF2-SHA256, base64, sha256, constant-time compare
    jwt.ts            jose HS256 access tokens (15 min)
    error(s).ts       typed ApiError -> { code, message, details? }
    http.ts           JSON helpers, bounded query parsing
    rrule.ts          structural RRULE guard (no expansion)
    rev.ts            per-user monotonic rev range allocation
    conflict.ts       pure baseRev decision table
  db/
    rows.ts           row types, doc mappers, UPSERT/DELETE/cascade SQL
    pull.ts           change_log range scan + 4 detail queries
    push.ts           precheck -> allocate rev -> single batch
migrations/0001_init.sql
```

## Local development

```powershell
cd backend
npm install

# 1. create the local D1 database and apply the migration
npx wrangler d1 migrations apply goodday-dev --local

# 2. run the worker (http://127.0.0.1:8787)
npm run dev
#    or: npx wrangler dev --local --port 8787
```

`wrangler.toml` ships placeholder D1/KV ids so `wrangler dev --local` works without a
Cloudflare account. Nothing is deployed by `npm run dev`.

Other scripts:

```powershell
npm run typecheck                    # tsc --noEmit (src only, strict)
npm test                             # vitest: rrule / conflict / crypto+jwt
npm run types                        # wrangler types (regenerates bindings)
npm run db:migrate:local             # re-apply migrations locally
```

## Smoke test: register -> login -> push -> pull -> conflict

```powershell
# with `npm run dev` already running in another terminal
powershell -ExecutionPolicy Bypass -File .\scripts\smoke.ps1
# optional: -Base http://127.0.0.1:8787
```

A bash/curl equivalent (WSL, Git Bash, Linux) is `scripts/smoke.curl.sh`:

```bash
bash scripts/smoke.curl.sh
```

What it verifies:

1. `GET /v1/health` returns `{ status: "ok" }` and `x-server-time`.
2. `POST /v1/auth/register` returns tokens (201).
3. `POST /v1/auth/login` for the same device rotates the refresh token.
4. `POST /v1/sync` with `atomic: true` commits one calendar + one event.
5. `GET /v1/sync?since=0` returns both documents with `nextCursor >= 2`.
6. Pushing the event again with a stale `baseRev` returns `status: "conflict"`
   plus `currentRev` and `serverDocument`.

## Error envelope

Every failure returns HTTP status + `{ "code": "...", "message": "...", "details"?: {...} }`.

* `400 bad_request` — schema/param validation (`details.issues` for Zod paths)
* `401 token_expired` — refresh, then retry
* `401 token_invalid` / `401 token_revoked` — full re-login
* `409 cursor_too_old` — `since < oldestAvailableRev`; clear the local DB and pull from `0`
* `409 conflict` — only for non-op-level conflicts (op-level conflicts are `200` with per-op status);
  unique-index collisions during push are pre-checked per op and returned as `rejected`, never as a
  batch-level 409
* `413 payload_too_large` — `/v1/sync` body > 256KB
* `500 internal` — unhandled; never leaks internals

## Deployment notes

```powershell
npx wrangler d1 create goodday-prod           # put the id into wrangler.toml [env.production]
npx wrangler kv namespace create KV           # put the id into wrangler.toml [env.production]
npx wrangler secret put JWT_SECRET --env production
npm run db:migrate:prod
npm run deploy
```

`CORS_ORIGINS` in `[env.production]` must list the exact client origins.
The production entry point is `https://api.gooddayai.com.cn` (custom domain on the
`gooddayai.com.cn` zone), not the `*.workers.dev` subdomain — see BUILD.md section 4.5
for why `workers.dev` is unreachable on some networks.
