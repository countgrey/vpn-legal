# Admin Panel — Legacy Panel Reference

Reference for the **legacy (server-rendered) admin panel** and how it coexists with the
React panel (`/admin/new`). Written for the team parallel-migrating to React: full route
table, the auth / CSRF / branch-access model with `file:line` pointers, and a step-by-step
"how to add a new legacy route" guide.

All line numbers refer to the working tree as of 2026-12-02. Note: several admin panel
files have uncommitted changes in the repo (see `docs/wip-branch-status.md`); the examples
below cite the current code, not a specific commit.

Related docs: `docs/react-admin-inventory.md` (React section coverage), `docs/architecture.md`,
`docs/database-schema.md`, `docs/payment-flows.md`.

---

## 1. File map

| File | Role |
|---|---|
| `admin/app.py` | FastAPI app: `/metrics`, session middleware, `branch_access` middleware, tracing middleware, router/mount order (L160–174) |
| `admin/dependencies.py` | `require_admin`, `current_branch_id`, `current_role`, `branch_home_url`, `require_central` |
| `admin/views.py` | Shared HTML `page()` layout + `esc()`; `MEDIA_ROOT` (L20); central-actions lazy-CSRF JS (L280); media-upload JS with `X-CSRF-Token` (L292–322) |
| `admin/react_logic.py` | Shared JSON helpers for the v2 API (`_jsonable` etc.) |
| `admin/routers/auth.py` | Login/logout, branch-access exit, `/admin` home |
| `admin/routers/branches.py` | Branch CRUD, enter/impersonate, branch settings & referrals, central actions (maintenance, system settings) |
| `admin/routers/users.py` | User list, user delete / subscription rotate, promocodes, branch sales, Remnawave sync |
| `admin/routers/payments.py` | Payments list, XLSX export, payout creation |
| `admin/routers/statistics.py` | Statistics page (payout form for central) |
| `admin/routers/notifications.py` | Notification rules, test send, broadcast |
| `admin/routers/design.py` | Branch design page, media upload / serve / library |
| `admin/routers/monitoring.py` | Central-only monitoring page + JSON/SSE endpoints |
| `admin/routers/webhooks.py` | `/health`, `/ready`, payment and Remnawave webhooks |
| `admin/routers/react_admin/` | React panel backend: SPA pages (`/admin/new*`) + `/admin/api/v2/*` JSON API (slices: `auth`, `users`, `branches`, `design`, `operations`) |
| `admin/routers/react_design_upload.py` | v2 media upload endpoint used by the React design section |
| `admin/react_dist/` | Built React SPA (single Vite bundle), served at `/admin/new*` and `/admin/new-assets` |
| `frontend/src/main.jsx` | React SPA source (single-file app) |

---

## 2. App assembly & middleware chain (`admin/app.py`)

Request processing order for the admin app:

1. **`SessionMiddleware`** — `app.py:67`
   `SessionMiddleware(secret_key=ADMIN_SECRET_KEY, https_only=False, same_site='lax')`.
   Cookie-based session; every admin state (auth, role, branch scope, CSRF tokens) lives
   in this one cookie.
2. **`branch_access_context`** — `app.py:70–131` (the "branch impersonation" middleware,
   see §4):
   - L74–75: correlation id from `X-Request-ID` header (validated by
     `_REQUEST_ID_RE`, L61–66, else generated) → `request.state.correlation_id`,
     echoed back in the `X-Request-ID` response header (L103).
   - L76–86: validates the `branch_access` **query** token (HMAC-SHA256 over the branch id
     with `ADMIN_SECRET_KEY`, `secrets.compare_digest`, branch must exist in DB). On
     success stores `request.state.branch_access_id` / `request.state.branch_access_token`.
   - L87–102: on monitoring (`MONITORING_ENABLED`) records HTTP metrics and
     `request`/`error` events for the admin component; skips `/metrics`.
   - L104–130: **response rewriting** — if the request was branch-scoped
     (`branch_access_token` present), re-injects the token into:
     - every `RedirectResponse` `Location` (L112–117);
     - every `href="/admin/..."` and `action="/admin/..."` in HTML responses (L119–126),
       skipping `/admin/login`;
     - inserts the `↩ Центральная панель` exit form before `</nav>` for the central role
       (L122–125).
   - L110: the token is **not** forwarded for `/admin/maintenance/toggle` and
     `/admin/branch-access/exit` — otherwise `require_central` would see the request as
     branch-scoped and refuse central-only actions (comment L107–109).
3. **`trace_admin_request`** — `app.py:134–157`: distributed tracing span `admin.request`
   per request; suppressed for `/metrics` and `/admin/monitoring*`.
4. **Routes** — mount order `app.py:160–174`:
   - L162: `app.mount('/admin/new-assets', StaticFiles(directory=.../react_dist, check_dir=False))`
   - L163: `react_admin.router` (the flattened v2 API + SPA pages, §5.3)
   - L164: `react_design_upload.router`
   - L166–174: legacy routers in this order: `auth`, `branches`, `users`, `payments`,
     `statistics`, `notifications`, `webhooks`, `design`, `monitoring`.

   The order is not load-bearing for path correctness (all paths are unique), but the
   React routers are intentionally mounted **first**.

App-level route:

| Method | Path | Auth | Purpose |
|---|---|---|---|
| GET | `/metrics` | Prometheus auth (`metrics.authorized`, `app.py:55–60`) | Prometheus text exposition; 404 when monitoring disabled |

---

## 3. Authentication & session

### 3.1 Login (`admin/routers/auth.py`)

- `GET /admin/login` (auth.py:25–34) — public; renders the login page; if already
  authenticated, 303-redirects to the branch home (branch role) or `/admin/users` (central).
- `POST /admin/login` (auth.py:36–52) — public:
  - 503 `Панель не настроена` if `ADMIN_PASSWORD` is not set (L38–39);
  - **central**: `secrets.compare_digest` against `ADMIN_USERNAME` / `ADMIN_PASSWORD`
    (L40–44) → `session.clear()`, `session['admin'] = True`, `session['role'] = 'central'`
    → 303 `/admin/users`;
  - **branch**: `db.authenticate_branch_admin(username, password)` (L45–51) →
    `session['admin'] = True`, `session['role'] = 'branch'`, `session['branch_id'] = ...`
    → 303 `/admin/users`. Branch admins log in with per-branch credentials created in the
    branch form (`admin_username` / `admin_password`, branches.py:39, 61).
  - otherwise 401.
  - Note: `session.clear()` on login drops any CSRF tokens and branch-access state.
- `POST /admin/logout` (auth.py:55–58) — public (clears the session unconditionally).
- `GET /admin` (auth.py:61–66) — `require_admin`; 303 to `branch_home_url(request)` for
  branch role, else `/admin/users`.

### 3.2 Session keys

| Key | Set where | Meaning |
|---|---|---|
| `admin` | login (auth.py:42, 48) | authenticated flag (checked by `require_admin`) |
| `role` | login (auth.py:43, 49) | `'central'` or `'branch'` |
| `branch_id` | branch login (auth.py:50) | the branch a *branch login* belongs to |
| `branch_access_id` | branch enter (branches.py:272; react_admin/auth.py:74) | central impersonating this branch |
| `branch_access_token` | branch enter (branches.py:273; react_admin/auth.py:75) | the signed token for that impersonation |
| `react_csrf` | `GET /admin/api/v2/session` (react_admin/auth.py:46–49) | CSRF for the v2 API |
| `branch_management_csrf`, `branch_settings_csrf`, `branch_referrals_csrf`, `central_actions_csrf`, `media_upload_csrf`, `design_csrf`, `marketing_csrf`, `payout_csrf` | per-family, see §5 | legacy form CSRF tokens |
| `sync_notice`, `broadcast_notice`, `notification_test_notice` | users.py:355; notifications.py | one-shot banners shown on the next page render |

### 3.3 Helper dependencies (`admin/dependencies.py`)

- `require_admin(request)` (L12–15) — returns a 303 redirect to `/admin/login` when
  `session['admin']` is falsy; otherwise `None`. Pattern:
  `if redirect := require_admin(request): return redirect`.
- `current_branch_id(request)` (L18–27) — the **effective branch scope**:
  - role `central`: `request.state.branch_access_id` (from the `branch_access` query
    token, §4) wins; else `session['branch_access_id']` if the branch still exists in DB;
  - role `branch`: `session['branch_id']`.
- `current_role(request)` (L30–31) — `'branch'` when a branch scope is active, else the
  session `role` (default `'central'`).
- `branch_home_url(request)` (L34–38) — `/admin/branch-notifications`, with the
  impersonation token appended when a central session is in branch scope.
- `require_central(request)` (L43–49) — if `current_role() != 'central'` returns a 303 to
  `branch_home_url(request)`; otherwise `None`. This is what blocks branch logins (and
  central-in-branch-scope) from central-only pages — **as a redirect**, not 403.

---

## 4. Branch access (`branch_access`) mechanism

The central admin can "enter" any branch and work inside it. The impersonation context is
carried two ways, and the **query token wins over the session**:

### 4.1 Token format

```
{branch_id}.{hmac_sha256_hex(ADMIN_SECRET_KEY, str(branch_id))}
```

Issued server-side in exactly two places:

- legacy `POST /admin/branches/{id}/enter` — branches.py:255–274 (token built at
  L268–270, stored in session L272–273, then 303 to
  `/admin/branch-settings?branch_access={token}`);
- React `POST /admin/api/v2/branches/{id}/enter` — react_admin/auth.py:64–76 (token at
  L72–75, stored in session L74–75, returns 204).

### 4.2 Validation (app.py:76–86)

Every request through the admin app: if `?branch_access=` is present, the middleware
splits `branch_text.signature`, recomputes the HMAC with `ADMIN_SECRET_KEY`, compares with
`secrets.compare_digest`, and requires `db.get_branch(branch_id)`. Only then are
`request.state.branch_access_id` / `branch_access_token` set. An invalid token simply
leaves the request unscoped (and `/admin/new` additionally 403s it, §5.3).

### 4.3 Precedence

`current_branch_id` (dependencies.py:18–27) resolves:
`request.state.branch_access_id` (fresh query token) → `session['branch_access_id']`
(persisted impersonation, re-validated against DB) → `session['branch_id']` (branch login).
So a link with a valid `?branch_access=` always scopes the request, even if the session
impersonates a different branch.

### 4.4 Why the middleware rewrites HTML

Inside branch scope, the central admin is still role `central`; `require_central` would
pass everywhere. The middleware instead keeps impersonation *transparent*: every
`/admin/...` link and form action in rendered HTML gets `branch_access={token}` appended
(app.py:126), so each subsequent request re-enters the same branch. Redirects get the same
treatment (app.py:112–117). Two exceptions (app.py:110): `/admin/maintenance/toggle` and
`/admin/branch-access/exit` — the token is deliberately **not** forwarded there, so these
central-only actions remain available while impersonating.

### 4.5 Leaving branch scope

- legacy: `POST /admin/branch-access/exit` (auth.py:16–22) — `require_central`, pops
  `branch_access_id` / `branch_access_token`, 303 `/admin/users`. Rendered as the
  `↩ Центральная панель` button injected before `</nav>` (app.py:122–125).
- React: `POST /admin/api/v2/branch-access/exit` (react_admin/auth.py:53–61) —
  `write_error` + central-in-branch, 204.

---

## 5. CSRF model

Two transports, one store (the session cookie):

- **Legacy pages** — per-family tokens as **hidden form fields**; each family is set on
  the page render and checked on the form POST. On failure: 403 HTML
  `Недействительный защитный токен. Обновите страницу.`; if the form also carries a branch
  id that no longer matches the current scope: 409 HTML
  `Филиал изменился. Обновите страницу.`
- **React v2 API** — a single `react_csrf` token returned by `GET /admin/api/v2/session`,
  sent in the `X-CSRF-Token` header; checked by `write_error`
  (react_admin/auth.py:33–39). On failure: 403 JSON `{'detail': 'Forbidden'}`.
  User-scoped operations additionally compare the `X-Branch-Context` header against the
  current branch (`global` when none) → 409 `{'detail': 'Branch context changed'}`
  (react_admin/users.py:27–29, 40–41).

All comparisons use `secrets.compare_digest` over ASCII-checked strings.

### 5.1 Token family table (legacy)

| Family | Session key | Set (file:line) | Checked (file:line) | Guards |
|---|---|---|---|---|
| Branch management | `branch_management_csrf` | branches.py:28 (GET `/admin/branches`) | `_branch_management_error` (defined L80), checked at L48 (create), L74 (toggle), L144 (edit), L259 (enter), L281 (delete), L292 (tariffs), L307 (tariff delete) | all branch CRUD + enter |
| Branch settings | `branch_settings_csrf` | branches.py:320 (GET `/admin/branch-settings`) | branches.py:378–379 (POST) | branch pricing/trial/support form |
| Branch referrals | `branch_referrals_csrf` | branches.py:434 (GET `/admin/branch-referrals`) | branches.py:456–457 (POST) | referral settings form |
| Central actions | `central_actions_csrf` | lazy JSON: `GET /admin/central-actions/csrf` branches.py:473–478; JS fetches it on click (views.py:280) | `_central_action_error` branches.py:526–531 | `POST /admin/maintenance/toggle`, `POST /admin/settings` |
| Media upload | `media_upload_csrf` | design.py:176 (GET `/admin/branch-design`), notifications.py:75, 200 | header `X-CSRF-Token` checked at design.py:72–75; upload JS views.py:292–322 | `POST /admin/media/upload` |
| Design | `design_csrf` | design.py:175 (GET page, hidden field at :338) | design.py:385–386 (POST) | `POST /admin/branch-design` |
| Marketing | `marketing_csrf` | `_marketing_fields` users.py:27–29 (rendered on users/promo/sale pages) | `_marketing_error` users.py:33–41 | user delete, subscription rotate, `/admin/sync`, sale create/delete, promo create/toggle/delete |
| Payout | `payout_csrf` | statistics.py:38 (payout form on the statistics page, field at :42) | payments.py:144–147 | `POST /admin/payouts/create` |
| Notifications | `notification_csrf` | `_action_fields` notifications.py:24 — rendered as hidden inputs `action_csrf` **+ `action_branch_id`** on the rules/broadcast pages | `_action_error` notifications.py:29–36 (token **and** branch id) | rule create/delete/test, broadcast |
| React API | `react_csrf` | `GET /admin/api/v2/session` react_admin/auth.py:46–49 | `write_error` react_admin/auth.py:36–39 (and inline at users.py:22–25) | all mutating `/admin/api/v2/*` |
| React login | `login_csrf` | `GET /admin/api/v2/login/csrf` react_admin/auth.py:139–140 | `POST /admin/api/v2/login` react_admin/auth.py:153–155 (409 if already authenticated) | v2 login |

Notes:
- The notification family is the only one that also round-trips the branch id in the form
  (`action_branch_id`) — its 409 branch check is part of `_action_error`.
- `central_actions_csrf` is fetched lazily via JS (`views.py:280`) instead of being
  rendered in the page, because the settings/maintenance buttons live in the shared nav
  which is rendered by `views.page()` outside the page's own CSRF scope.
- Tokens are created with `request.session.setdefault('<family>_csrf',
  secrets.token_urlsafe(32))` — one token per session per family, stable across page
  reloads until the session is cleared (e.g. re-login).

---

## 6. Full route table

Access legend:
- **public** — no session needed
- **any admin** — `require_admin` (303 to `/admin/login` otherwise)
- **central** — `require_central` (branch logins and central-in-branch-scope are 303'd to
  the branch home `/admin/branch-notifications`, dependencies.py:43–49)
- **central · plain** — central **and not** impersonating a branch (`current_branch_id()
  is None` enforced in the handler)
- **branch scope** — requires `current_branch_id()`; central without a branch scope is
  303-redirected (target noted per route)

Line numbers are the decorator locations.

### 6.1 `admin/routers/auth.py`

| Method | Path | Line | Access | Purpose |
|---|---|---|---|---|
| POST | `/admin/branch-access/exit` | 16 | central | leave branch impersonation (pops `branch_access_*`), 303 `/admin/users` |
| GET | `/admin/login` | 25 | public | login page; already-authenticated users are redirected home |
| POST | `/admin/login` | 36 | public | central or branch-login; 503 if `ADMIN_PASSWORD` unset, 401 on bad credentials |
| POST | `/admin/logout` | 55 | public | `session.clear()`, 303 `/admin/login` |
| GET | `/admin` | 61 | any admin | 303 to branch home (branch) or `/admin/users` |

### 6.2 `admin/routers/branches.py`

| Method | Path | Line | Access | Purpose |
|---|---|---|---|---|
| GET | `/admin/branches` | 24 | central | branch list + create form; sets `branch_management_csrf` |
| POST | `/admin/branches` | 44 | central + csrf | create branch (bot, Remnawave tag, shop keys, branch admin account); 409 on duplicate slug/login |
| POST | `/admin/branches/{id}/toggle` | 70 | central + csrf | activate/deactivate branch |
| GET | `/admin/branches/{id}/edit` | 88 | central | branch edit page (identity, bot, shop, support) |
| POST | `/admin/branches/{id}/edit` | 140 | central + csrf | save branch edit; 500 on DB failure |
| POST | `/admin/branches/{id}/enter` | 255 | central + csrf | **issue branch_access token**, store in session, 303 `/admin/branch-settings?branch_access=…` |
| POST | `/admin/branches/{id}/delete` | 277 | central + csrf | delete branch + data (system branch id 1 refused) |
| POST | `/admin/branches/{id}/tariffs` | 288 | central + csrf | add branch tariff (days/price/cost/devices/data) |
| POST | `/admin/branches/{id}/tariffs/{tid}/delete` | 303 | central + csrf | delete branch tariff |
| GET | `/admin/branch-settings` | 313 | branch scope (central w/o scope → 303 `/admin/settings`, L318–319) | pricing markup, per-term discounts, trial params, support, subscription mirror domain; sets `branch_settings_csrf` |
| POST | `/admin/branch-settings` | 370 | branch scope + csrf | save branch settings |
| GET | `/admin/branch-referrals` | 427 | branch scope | referral settings page; sets `branch_referrals_csrf` |
| POST | `/admin/branch-referrals` | 448 | branch scope + csrf | save referral settings (409 on stale branch, 400 on bad days) |
| GET | `/admin/central-actions/csrf` | 473 | central | JSON `{csrf_token}` for `central_actions_csrf` (lazy, fetched by nav JS views.py:280) |
| POST | `/admin/maintenance/toggle` | 481 | central + central_actions_csrf | flip global maintenance mode; 303 back to the referrer page if whitelisted (`users`, `payments`, `statistics`, `branches`, `settings`), else `/admin/users` |
| GET | `/admin/settings` | 496 | central | system settings (notification check interval) |
| POST | `/admin/settings` | 509 | central + central_actions_csrf | save interval 1–1440 min |

### 6.3 `admin/routers/users.py`

| Method | Path | Line | Access | Purpose |
|---|---|---|---|---|
| GET | `/admin/users` | 44 | any admin | user list: search/sort/pagination, subscription status; sets `marketing_csrf`; sync button rendered only for central (L81) |
| POST | `/admin/users/{id}/delete` | 98 | branch scope + marketing csrf | delete user (scoped to current branch) |
| POST | `/admin/users/{id}/replace-subscription-url` | 110 | branch scope + marketing csrf | rotate the user's Remnawave subscription URL + reset subscription domain |
| GET | `/admin/promocodes` | 139 | any admin | promo list + create form |
| GET | `/admin/branch-sale` | 159 | branch scope (central w/o scope → 303 `/admin/login`, L164–165) | branch sale list + create form (tariff terms, audience filters) |
| POST | `/admin/branch-sale` | 193 | branch scope + marketing csrf | create sale (0<discount<100, period, terms, audience); 400 on invalid |
| POST | `/admin/branch-sale/{id}/delete` | 226 | branch scope + marketing csrf | delete sale |
| POST | `/admin/promocodes` | 239 | any admin + marketing csrf | create promo (`[A-Z0-9_-]{2,32}`, types `percent/fixed/fixed_price/extend_days/bonus_days`); 409 on duplicate |
| POST | `/admin/sync` | 258 | **central · plain** + marketing csrf (L260–265) | Remnawave users sync (`sync_users_internal`, L269–356): upserts users/subscriptions/traffic, marks trial connect, pays referral owner bonuses, sets `sync_notice`, 303 `/admin/users` |
| POST | `/admin/promocodes/{id}/toggle` | 359 | branch scope + marketing csrf | enable/disable promo |
| POST | `/admin/promocodes/{id}/delete` | 369 | branch scope + marketing csrf | delete promo |

### 6.4 `admin/routers/payments.py`

| Method | Path | Line | Access | Purpose |
|---|---|---|---|---|
| GET | `/admin/payments/export` | 83 | any admin | XLSX export; `_payment_workbook` caps at 1,048,575 rows and 32,767-char cells, strings written via `WriteOnlyCell(data_type='s')` to block formula injection |
| GET | `/admin/payments` | 97 | any admin | payment list with `show_unsuccessful` / `show_zero` / `real_only` (hides test-branch) filters |
| POST | `/admin/payouts/create` | 137 | **central · plain** + `payout_csrf` (403 at L141–147) | create payout for a branch; future `payout_date` rejected |

### 6.5 `admin/routers/statistics.py`

| Method | Path | Line | Access | Purpose |
|---|---|---|---|---|
| GET | `/admin/statistics` | 17 | any admin | funnel / leaderboard / finance cards; **payout form rendered only** for central without branch scope (L37–42) — that form sets `payout_csrf` and posts to `/admin/payouts/create` |

### 6.6 `admin/routers/notifications.py`

| Method | Path | Line | Access | Purpose |
|---|---|---|---|---|
| GET | `/admin/branch-notifications` | 68 | branch scope (central w/o scope → 303 `/admin/users`) | rule list + create form; sets `notification_csrf` (via `_action_fields`, L24) and `media_upload_csrf` (L75) |
| POST | `/admin/branch-notifications` | 96 | branch scope + action csrf (+`action_branch_id`) | create notification rule |
| POST | `/admin/branch-notifications/{id}/delete` | 132 | branch scope + action csrf | delete rule |
| POST | `/admin/branch-notifications/{id}/test` | 145 | branch scope + action csrf | test-send the rule through the **branch's bot token**; result stored in `notification_test_notice` |
| GET | `/admin/branch-broadcast` | 193 | branch scope (central w/o scope → 303 `/admin/users`) | broadcast page (audience: `all` / `trial_lapsed` / `active_purchased`); sets csrf (L200) |
| POST | `/admin/branch-broadcast` | 234 | branch scope + action csrf | send broadcast; idempotent via `request_id` (`db.create_broadcast`); `broadcast_delivery` metrics; `finish_broadcast` with `completed` / `completed_with_errors`; sets `broadcast_notice` |

### 6.7 `admin/routers/design.py`

| Method | Path | Line | Access | Purpose |
|---|---|---|---|---|
| POST | `/admin/media/upload` | 65 | branch scope + `media_upload_csrf` (header `X-CSRF-Token`, L72–75) | multipart media upload: branch id mismatch → 409, extension/size (≤20 MB) checks, ffmpeg compression for video, safe `O_NOFOLLOW` write to `MEDIA_ROOT/{branch}/{uuid4}{ext}` 0o600; 201 JSON `{name, type, url}` |
| GET | `/admin/media/{branch_id}/{name}` | 128 | any admin; 403/404 unless `current_branch_id() == branch_id` (L128–155) | serve stored media (same-dir `O_NOFOLLOW` open chain) |
| GET | `/admin/media/library` | 158 | branch scope | media library picker page (used by the design page) |
| GET | `/admin/branch-design` | 168 | branch scope (**central w/o scope → 303 `/admin/settings`**, L173–174) | design page (texts, buttons, layouts, media); sets `design_csrf` (L175) + `media_upload_csrf` (L176) |
| POST | `/admin/branch-design` | 377 | branch scope + `design_csrf` (L385–386) | save design fields |

### 6.8 `admin/routers/monitoring.py`

All routes: **central** + `MONITORING_ENABLED=1` (`denied()`, monitoring.py:123–131 —
503 `monitoring_disabled` / `Мониторинг отключён` when off). No CSRF: read-only.

| Method | Path | Line | Purpose |
|---|---|---|---|
| GET | `/admin/monitoring` | 206 | live monitor page: summary(24h), filterable paginated event table (page_size 10/20/25), live poll from a captured baseline event id |
| GET | `/admin/monitoring/summary` | 289 | JSON: 24h summary counters |
| GET | `/admin/monitoring/events` | 294 | JSON: one page of events (server-side pagination + filters `error` / `slow`) |
| GET | `/admin/monitoring/groups` | 299 | JSON: events grouped by route/component |
| GET | `/admin/monitoring/events/incremental` | 327 | JSON: events with id > cursor (live-poll endpoint) |
| GET | `/admin/monitoring/timeseries` | 335 | JSON: time-bucketed series |
| GET | `/admin/monitoring/trace/{trace_id}` | 341 | JSON: all spans sharing a trace id |
| GET | `/admin/monitoring/stream` | 355 | SSE stream of new events |
| GET | `/admin/monitoring/health` | 382 | JSON: monitoring self-check |

### 6.9 `admin/routers/webhooks.py`

Public endpoints (no admin session); secured per-provider.

| Method | Path | Line | Purpose |
|---|---|---|---|
| GET | `/health` | 103 | liveness: `{'ok': True}` |
| GET | `/ready` | 136 | readiness: SQLite read/write probe in a 0.5 s thread; 503 on failure |
| POST | `/webhooks/yookassa` | 146 | YooKassa; only `payment.succeeded`; **re-fetches the payment via the SDK** so a forged event cannot activate a subscription |
| POST | `/webhooks/cryptobot` | 167 | CryptoBot: 65 KB body cap, payment must be a cryptobot method, account fingerprint + `crypto-pay-api-signature` verified, only `invoice_paid`, invoice binding is idempotent |
| POST | `/webhooks/remnawave` | 213 | Remnawave: `REMNA_WEBHOOK_SECRET` required; HMAC-SHA256 over the raw or canonical-compact body vs `X-Remnawave-Signature`; `user.first_connected` / `user_hwid_devices.added` → referral bonus processing |
| POST | `/` | 434 | root-path compatibility alias of the YooKassa webhook (for provider URLs without a path) |

### 6.10 React SPA pages & static assets

| Method | Path | Where | Purpose |
|---|---|---|---|
| GET | `/admin/new` | react_admin/auth.py:115 | SPA entry. 403 `Invalid branch access link` if `?branch_access` is present but invalid; 303 to `/admin/new/login[?branch_access=…]` when not authenticated; else `FileResponse(react_dist/index.html)`, `Cache-Control: no-store` |
| GET | `/admin/new/login` | react_admin/auth.py:125 | SPA login page (same 403 guard; serves the same `index.html`) |
| ANY | `/admin/new-assets/*` | app.py:162 | `StaticFiles(react_dist, check_dir=False)` — JS/CSS bundles |

### 6.11 `/admin/api/v2/*` — React panel API

Common guards:
- `scope_error(request)` (react_admin/auth.py:21–30) — 401 `Unauthorized` (no session),
  403 `Forbidden` (invalid `branch_access` param, bad role, branch login without
  `branch_id`, central with stale `branch_access_id`). Used by **reads**.
- `write_error(request)` (react_admin/auth.py:33–39) — `scope_error` + `react_csrf` in
  the `X-CSRF-Token` header (403 on mismatch). Used by **mutations**.
- "central · plain" = additionally `session['role'] == 'central' and
  current_branch_id() is None` → 403.
- "branch required" = `current_branch_id() is None` → 403
  `{'detail': 'Branch context required', 'code': 'branch_context_required'}`.

#### 6.11.1 slice `auth` (react_admin/auth.py)

| Method | Path | Line | Access | Purpose |
|---|---|---|---|---|
| GET | `/admin/api/v2/session` | 42 | any admin | `{csrf_token, can_exit_branch}` — issues/returns `react_csrf` |
| POST | `/admin/api/v2/branch-access/exit` | 53 | central in branch + csrf | 204; clears impersonation |
| POST | `/admin/api/v2/branches/{id}/enter` | 64 | central · plain + csrf | 204; issues + stores branch_access token |
| POST | `/admin/api/v2/branches/{id}/toggle` | 79 | central · plain + csrf | 204/400 (branch 1)/404 |
| DELETE | `/admin/api/v2/branches/{id}` | 93 | central · plain + csrf | 204/400 (branch 1)/404 |
| POST | `/admin/api/v2/logout` | 107 | any admin + csrf | 204; `session.clear()` |
| GET | `/admin/api/v2/login/csrf` | 135 | public | `{csrf_token}` for login; **409 if already authenticated** (SPA uses this to auto-redirect) |
| POST | `/admin/api/v2/login` | 150 | public + `login_csrf` | JSON login (central or branch); 401 on bad credentials |

#### 6.11.2 slice `users` (react_admin/users.py)

| Method | Path | Line | Access | Purpose |
|---|---|---|---|---|
| GET | `/admin/api/v2/users` | 268 | any admin | user listing: search, filters, sort, pagination (page_size 10/20/25 else 422); `X-Branch-Context` response header |
| DELETE | `/admin/api/v2/users/{id}` | 18 | any admin + csrf | 204/404; `X-Branch-Context` mismatch → 409 |
| POST | `/admin/api/v2/users/{id}/replace-subscription-url` | 35 | any admin + csrf | rotate link (strict `X-Branch-Context` match); 502 "Rotation outcome unknown; verify before retrying" |
| POST | `/admin/api/v2/users/bulk-delete` | 59 | any admin + csrf | bulk delete by ids |
| POST | `/admin/api/v2/users/bulk-replace` | 74 | any admin + csrf | bulk link rotation |
| POST | `/admin/api/v2/remnawave/users/{remote_id}/toggle-status` | 105 | any admin + csrf | block/unblock on Remnawave |
| POST | `/admin/api/v2/remnawave/users/{remote_id}/reset-traffic` | 117 | any admin + csrf | reset traffic on Remnawave |
| PATCH | `/admin/api/v2/remnawave/users/{remote_id}` | 129 | any admin + csrf | update Remnawave user (limits etc.) |
| GET | `/admin/api/v2/remnawave/user-devices` | 146 | any admin | HWID devices of a user |
| POST | `/admin/api/v2/users/sync` | 158 | central · plain + csrf | same Remnawave sync as legacy `/admin/sync` |
| GET | `/admin/api/v2/users/{id}/activity` | 175 | any admin | user activity |
| GET | `/admin/api/v2/remnawave/users` | 210 | any admin | Remnawave user list (for matching) |
| GET | `/admin/api/v2/remnawave/nodes` | 222 | any admin | Remnawave nodes |

#### 6.11.3 slice `branches` (react_admin/branches.py)

**Every route in this slice is central · plain** (checks at L20–788).

| Method | Path | Line | Purpose |
|---|---|---|---|
| GET | `/admin/api/v2/branches` | 16 | list branches (id, name, slug, bot, tag, is_active) |
| GET / PUT | `/admin/api/v2/branches/{id}/open-mode` | 62 / 74 | read/write open-mode settings |
| GET / PUT | `/admin/api/v2/branches/{id}/classification` | 86 / 97 | read/write classification |
| POST | `/admin/api/v2/payouts` | 118 | create payout; idempotent `request_key`; future date → 422; conflict → 409 |
| GET / PUT | `/admin/api/v2/branches/{id}/finance` | 139 / 150 | read/write finance settings |
| GET / PUT | `/admin/api/v2/branches/{id}/purchase-rules` | 172 / 184 | read/write purchase rules |
| POST | `/admin/api/v2/branches/{id}/admin-account` | 196 | create/replace branch admin account |
| PUT | `/admin/api/v2/branches/{id}/admin-password` | 218 | change branch admin password |
| GET / PUT | `/admin/api/v2/branches/{id}/admin-username` | 243 / 258 | read/change branch admin username |
| PUT | `/admin/api/v2/branches/{id}/bot-token` | 274 | update branch bot token |
| PUT | `/admin/api/v2/branches/{id}/shop-key` | 293 | update shop key |
| PUT | `/admin/api/v2/branches/{id}/yookassa-telegram-token` | 312 | update YooKassa telegram token |
| PUT | `/admin/api/v2/branches/{id}/heleket-key` | 336 | update Heleket key |
| GET / PUT | `/admin/api/v2/branches/{id}/heleket-merchant` | 357 / 368 | read/write Heleket merchant |
| GET / PUT | `/admin/api/v2/branches/{id}/crypto-mainnet-test` | 387 / 398 | read/write testnet flag |
| PUT | `/admin/api/v2/branches/{id}/crypto-token` | 417 | update CryptoBot token |
| GET / PUT | `/admin/api/v2/branches/{id}/crypto-network` | 438 / 449 | read/write crypto network |
| GET / PUT | `/admin/api/v2/branches/{id}/crypto-preview` | 467 / 478 | read/write crypto preview |
| GET / PUT | `/admin/api/v2/branches/{id}/payment-recipient/{method}` | 495 / 507 | read/write payment recipient per method |
| GET / PUT | `/admin/api/v2/branches/{id}/payment-method/{method}` | 525 / 538 | read/write method enable/disable |
| GET / PUT | `/admin/api/v2/branches/{id}/stars-test-user` | 556 / 567 | read/write Stars test user |
| GET / PUT | `/admin/api/v2/branches/{id}/stars-rate` | 584 / 595 | read/write Stars rate |
| GET / PUT | `/admin/api/v2/branches/{id}/traffic` | 627 / 638 | read/write traffic limits |
| GET / PUT | `/admin/api/v2/branches/{id}/technical` | 660 / 672 | read/write technical settings |
| PUT | `/admin/api/v2/branches/{id}/identity` | 692 | update name/slug/bot identity |
| POST | `/admin/api/v2/branches` | 710 | create branch |
| GET | `/admin/api/v2/branches/{id}/tariffs` | 735 | list branch tariffs |
| PUT | `/admin/api/v2/branches/{id}/tariffs/{tid}` | 760 | update tariff |
| POST | `/admin/api/v2/branches/{id}/tariffs` | 772 | create tariff |
| DELETE | `/admin/api/v2/branches/{id}/tariffs/{tid}` | 784 | delete tariff |

#### 6.11.4 slice `design` (react_admin/design.py)

All routes: any admin (reads via `scope_error`, writes via `write_error`); the effective
branch scope is resolved with `current_branch_id` — the SPA requires a selected branch
for the whole Design section.

| Method | Path | Line | Purpose |
|---|---|---|---|
| GET / PUT | `/admin/api/v2/design/input-placeholder` | 58 / 70 | input placeholder text |
| GET / PUT | `/admin/api/v2/design/support-layout` | 83 / 95 | support layout |
| GET / PUT | `/admin/api/v2/design/trial-available-layout` | 110 / 122 | trial-available layout |
| GET / PUT | `/admin/api/v2/design/reply-layout` | 137 / 149 | default reply layout |
| GET / PUT | `/admin/api/v2/design/purchase-layout` | 164 / 176 | purchase layout |
| GET / PUT | `/admin/api/v2/design/account-layout` | 191 / 205 | account layout |
| GET / PUT | `/admin/api/v2/design/trial-success-layout` | 220 / 232 | trial-success layout |
| GET / PUT | `/admin/api/v2/design/replace-confirm-layout` | 247 / 259 | replace-confirm layout |
| GET / PUT | `/admin/api/v2/design/payment-activated-layout` | 274 / 286 | payment-activated layout |
| GET / PUT | `/admin/api/v2/design/payment-renewed-layout` | 301 / 313 | payment-renewed layout |
| GET / PUT | `/admin/api/v2/design/payment-methods-layout` | 328 / 340 | payment-methods layout |
| GET | `/admin/api/v2/design/media` | 358 | media slot list + current media |
| PUT | `/admin/api/v2/design/welcome-fallback/local` | 377 | point welcome fallback at a locally uploaded file |
| GET | `/admin/api/v2/design/welcome-fallback` | 400 | welcome-fallback config |
| POST | `/admin/api/v2/design/welcome-fallback/clear` | 411 | clear welcome fallback |
| PUT | `/admin/api/v2/design/media/{slot}` | 424 | set media for a slot (local file) |
| PUT | `/admin/api/v2/design/welcome-fallback/file-id` | 454 | set welcome fallback from a Telegram file_id |
| PUT | `/admin/api/v2/design/welcome-fallback/pair` | 478 | set welcome fallback pair (photo+video) |
| PUT | `/admin/api/v2/design/media/{slot}/pair` | 493 | set media pair for a slot |
| PUT | `/admin/api/v2/design/welcome-fallback/url` | 511 | set welcome fallback from URL |
| PUT | `/admin/api/v2/design/media/{slot}/url` | 526 | set media for a slot from URL |
| GET | `/admin/api/v2/design/media/{slot}/configuration` | 543 | per-slot configuration |
| PUT | `/admin/api/v2/design/media/{slot}/file-id` | 557 | set media for a slot from file_id |
| GET | `/admin/api/v2/design/buttons` | 572 | button texts/colors state |
| GET | `/admin/api/v2/design/extra-button-emoji` | 607 | extra-button emoji |
| GET | `/admin/api/v2/design/calculator-emoji` | 618 | per-term calculator emoji |
| PUT | `/admin/api/v2/design/calculator-emoji/{days}` | 629 | set calculator emoji for a term |
| PUT | `/admin/api/v2/design/buttons/{key}/emoji` | 644 | set button emoji |
| PUT | `/admin/api/v2/design/buttons/{key}/color` | 659 | set button color |
| PUT | `/admin/api/v2/design/buttons/{key}` | 674 | set button text |
| GET | `/admin/api/v2/design/texts` | 689 | texts list (branch required, 403 at L695) |
| PUT | `/admin/api/v2/design/texts/{key}/effect` | 712 | set text effect |
| PUT | `/admin/api/v2/design/texts/{key}` | 730 | set text |

#### 6.11.5 slice `operations` (react_admin/operations.py)

| Method | Path | Line | Access | Purpose |
|---|---|---|---|---|
| GET | `/admin/api/v2/broadcast/history` | 32 | any admin, branch required | broadcast history |
| GET | `/admin/api/v2/broadcast/audience` | 49 | any admin | audience sizes |
| POST | `/admin/api/v2/broadcast/validate` | 66 | any admin + csrf | validate audience/size before send |
| GET | `/admin/api/v2/broadcast/status/{request_id}` | 89 | any admin | delivery status by request id |
| POST | `/admin/api/v2/broadcast/send` | 104 | any admin + csrf | send broadcast (idempotent `request_id`) |
| GET | `/admin/api/v2/settings` | 163 | central · plain | system settings |
| PUT | `/admin/api/v2/settings` | 172 | central · plain + csrf | save settings |
| PUT | `/admin/api/v2/maintenance` | 182 | central · plain + csrf | set maintenance mode |
| GET | `/admin/api/v2/monitoring/summary` | 192 | central · plain | 24h summary |
| GET | `/admin/api/v2/monitoring/health` | 203 | central · plain | monitoring self-check |
| GET | `/admin/api/v2/monitoring/timeseries` | 215 | central · plain | time series |
| GET | `/admin/api/v2/monitoring/events/incremental` | 227 | central · plain | events after cursor |
| GET | `/admin/api/v2/monitoring/events/stream` | 240 | central · plain | SSE stream |
| GET | `/admin/api/v2/monitoring/groups` | 266 | central · plain | grouped events |
| GET | `/admin/api/v2/monitoring/events` | 300 | central · plain | events page |
| GET | `/admin/api/v2/monitoring/trace/{trace_id}` | 313 | central · plain | trace by id |
| GET | `/admin/api/v2/notifications` | 351 | any admin, branch required | rule list |
| POST | `/admin/api/v2/notifications` | 362 | any admin + csrf | create rule |
| POST | `/admin/api/v2/notifications/{id}/test` | 398 | any admin + csrf | test send |
| DELETE | `/admin/api/v2/notifications/{id}` | 421 | any admin + csrf | delete rule |
| GET | `/admin/api/v2/branch-settings/preview-parameters` | 437 | any admin | pricing preview parameters |
| GET | `/admin/api/v2/branch-settings` | 486 | any admin, branch required | branch settings |
| PUT | `/admin/api/v2/branch-settings` | 509 | any admin + csrf | save branch settings |
| GET | `/admin/api/v2/referrals` | 539 | any admin, branch required | referral settings |
| GET | `/admin/api/v2/referrals/branch` | 557 | any admin | branch list for referral views |
| PUT | `/admin/api/v2/referrals` | 570 | any admin + csrf | save referral settings |
| GET | `/admin/api/v2/statistics` | 586 | any admin | statistics payload |
| GET | `/admin/api/v2/payments` | 630 | any admin | payment list |
| GET | `/admin/api/v2/payments/export` | 669 | any admin | XLSX export (same workbook guards) |
| GET | `/admin/api/v2/sales` | 746 | any admin, branch required | sale list |
| POST | `/admin/api/v2/sales` | 757 | any admin + csrf | create sale (201) |
| DELETE | `/admin/api/v2/sales/{id}` | 774 | any admin + csrf | delete sale |
| GET | `/admin/api/v2/promos` | 789 | any admin | promo list |
| POST | `/admin/api/v2/promos` | 816 | any admin + csrf | create promo (201) |
| POST | `/admin/api/v2/promos/{id}/toggle` | 830 | any admin + csrf | toggle promo |
| DELETE | `/admin/api/v2/promos/{id}` | 831 | any admin + csrf | delete promo |

#### 6.11.6 `react_design_upload.py`

| Method | Path | Line | Access | Purpose |
|---|---|---|---|---|
| POST | `/admin/api/v2/design/upload` | 32 | any admin + csrf, **branch required** (403) | multipart media upload for the React design section: content-length ≤ 20 MB+64 KB else 413, multipart caps (`max_files=1`, `max_fields=2`, `max_part_size=65536`), branch id mismatch → 409 `Branch context changed`, magic-byte signature check, mp4 compression via shared `compress_mp4`; 201 `{name, kind}` |

### 6.12 Route counts

- Legacy HTML/JSON routes: 63 (auth 5, branches 17, users 11, payments 3, statistics 1,
  notifications 6, design 5, monitoring 9, webhooks 6) + app-level `/metrics` = **64**.
- React SPA pages: 2 (`/admin/new`, `/admin/new/login`) + static mount `/admin/new-assets/*`.
- `/admin/api/v2/*`: **147** (auth 8, users 13, branches 45, design 44, operations 36,
  design-upload 1).
- Grand total of route decorators: 63 + 2 + 147 = **212**, plus app-level `/metrics`.

---

## 7. Legacy + React: coexistence scheme

Both panels run in the **same FastAPI app, behind the same session cookie**, and share the
same `database` layer. There is no separate backend for the React panel — the
`/admin/api/v2/*` slices call the same `db.*` functions as the legacy views.

### 7.1 Serving the SPA

- `frontend/src/main.jsx` (single-file Vite app) builds to `admin/react_dist/`
  (bundle: `assets/index-*.js`).
- `GET /admin/new` and `GET /admin/new/login` return `FileResponse(react_dist/index.html)`
  with `Cache-Control: no-store` (react_admin/auth.py:115–133). Both first reject an
  invalid `?branch_access=` with 403 `Invalid branch access link` (L117–118, L127).
- JS/CSS come from `StaticFiles` at `/admin/new-assets` (app.py:162).
- The React slice is mounted as one flattened router: `react_admin/__init__.py` extends a
  single `router.routes` with the (design, auth, branches, users, operations) sub-routers
  to keep a stable `(method, path, endpoint)` API for the route-inventory tests
  (`tests/test_react_*_route_inventory.py`); `_ReExportModule` mirrors attribute patches
  into the submodules so tests can monkeypatch either facade.

### 7.2 Branch impersonation in the SPA

- The SPA reads `?branch_access=` from its own URL (`main.jsx:33`, `:52`).
- **Every request** the SPA makes goes through the `legacy(path)` helper
  (`main.jsx:53`):
  `const legacy = (path) => token ? `${path}?${new URLSearchParams({branch_access: token})}` : path;`
  i.e. it appends the token to **both** `/admin/api/v2/*` and legacy paths, so the
  app-level middleware scopes every request the same way a legacy link would.
- "Войти в филиал" → `POST /admin/api/v2/branches/{id}/enter` (token issued server-side,
  session updated); "выйти" → `POST /admin/api/v2/branch-access/exit`
  (`main.jsx:55`, gated by `can_exit_branch` from `/admin/api/v2/session`).
- Because the token rides on the query string, the SPA never has to render or follow
  rewritten HTML — the middleware's HTML rewriting (§4.4) only matters for legacy pages.

### 7.3 React sections that embed legacy pages

The React Design section is a hybrid: text/button/layout/media-slot editing is native
v2, but the **full legacy design page is embedded in an `<iframe>`**:

- `main.jsx:109` — `<iframe src={legacy('/admin/branch-design')}>` (the `LegacyDesign`
  component), so the legacy page — including its own `design_csrf` / `media_upload_csrf`
  flow and the legacy `POST /admin/media/upload` — runs inside the SPA.
- `main.jsx:121` — link «Остальные раскладки и настройки медиа доступны в старой панели»
  → `legacy('/admin/branch-design')` opens the full legacy page in a tab.
- The iframe works because (a) the SPA forwards `branch_access` into the iframe URL,
  (b) the iframe is same-origin so it shares the session cookie, and (c) the legacy page
  issues its own CSRF tokens on load.

Consequently, when a central user is **not** in a branch, the React Design section shows a
"выберите филиал" alert, and the legacy `/admin/branch-design` 303s central-without-scope
to `/admin/settings` (design.py:173–174).

### 7.4 Per-operation flow of the SPA (write path)

1. `GET /admin/api/v2/session` (with `legacy()` token) → `{csrf_token, can_exit_branch}`.
2. Mutations send `X-CSRF-Token: csrf_token`; user-scoped operations also send
   `X-Branch-Context: <branch_id|global>`, which must match the server-side current
   branch (`react_admin/users.py:27–29, 40–41`; 409 `Branch context changed` otherwise).
3. Errors are JSON: 401 `Unauthorized`, 403 `Forbidden`, 409 context, 404 `Not found`,
   422 validation (e.g. future payout date, `Invalid page size`).

### 7.5 Coverage status

See `docs/react-admin-inventory.md`: all 13 central sections and 11 branch-context
sections are covered by the SPA; the legacy panel remains the reference for the design
iframe and is kept fully functional (both panels are used in parallel today).

---

## 8. Legacy vs React: behavior differences

| Aspect | Legacy panel | React panel (`/admin/api/v2`) |
|---|---|---|
| Transport | HTML forms + 303 redirects | JSON REST (GET reads, POST/PUT/DELETE/PATCH writes) |
| Auth failure | 303 redirect to `/admin/login` | 401 JSON `{'detail': 'Unauthorized'}` |
| Permission failure | 303 to branch home (`require_central`) or 403 HTML page | 403 JSON `{'detail': 'Forbidden'}` (or `branch_context_required`) |
| CSRF carrier | hidden form field per family | `X-CSRF-Token` header, single `react_csrf` token |
| CSRF failure | 403 HTML «Недействительный защитный токен…» | 403 JSON `Forbidden` |
| Stale branch scope | 409 HTML «Филиал изменился. Обновите страницу.» | 409 JSON `Branch context changed` (header compare) |
| Success | 303 redirect (form) or page re-render | 200/201/204 JSON |
| Branch impersonation | token in query, HTML links rewritten by middleware, `↩` exit button | token in query on every fetch (`legacy()`), enter/exit via API |
| Central-only actions | `require_central` + `central_actions_csrf` | `role == 'central' and current_branch_id() is None` + csrf |
| Notifications CSRF | per-form `action_csrf` + `action_branch_id` | plain `react_csrf` |
| Media upload | `POST /admin/media/upload` (multipart, `media_upload_csrf` header, 201 `{name,type,url}`) | `POST /admin/api/v2/design/upload` (multipart, `react_csrf`, 201 `{name,kind}`, 413 cap) |
| Monitoring | HTML page + JSON/SSE under `/admin/monitoring/*` | JSON/SSE under `/admin/api/v2/monitoring/*` (central · plain) |
| Notices | one-shot session banners (`sync_notice`, …) | response payloads / status endpoints |
| Validation errors | 400/409/500 HTML error pages | 400/409/422 JSON `detail` |

Shared (no difference): session storage, branch_access token format & validation,
`db.*` data access, webhook endpoints, `/metrics`, monitoring event store.

---

## 9. How to add a new legacy route (correct protections)

Template for a branch-scoped page+action pair (the common case):

```python
# admin/routers/<your_module>.py  (router already included in app.py L166–174 if the
# file exists; for a NEW file: create `router = APIRouter()` and add it in
# app.py after L166–174 alongside the other include_router calls)

@router.get('/admin/your-page', response_class=HTMLResponse)
async def your_page(request: Request):
    if redirect := require_admin(request):          # 1. auth
        return redirect
    branch_id = current_branch_id(request)          # 2. branch scope
    if branch_id is None:
        return RedirectResponse('/admin/users', status_code=303)   # pick a sensible target
    csrf = request.session.setdefault('your_family_csrf', secrets.token_urlsafe(32))
    field = f'<input type="hidden" name="your_family_csrf" value="{esc(csrf)}">'
    # 3. render with views.page(title, body, nav, current_role(request)) —
    #    plain /admin/... links are fine: the branch_access middleware
    #    (app.py:112–130) appends the impersonation token to every link/form.
    return HTMLResponse(page('...', f'<form method="post" action="/admin/your-action">{field}...</form>', '...', current_role(request)))

@router.post('/admin/your-action')
async def your_action(request: Request):
    if redirect := require_admin(request):          # 1. auth (same as the page)
        return redirect
    branch_id = current_branch_id(request)
    if branch_id is None:
        return RedirectResponse('/admin/login', status_code=303)
    form = await request.form()                     # 2. CSRF: token (+ branch id, copy the
    expected = request.session.get('your_family_csrf', '')        # notification-family pattern)
    supplied = str(form.get('your_family_csrf', ''))
    if not expected or not supplied.isascii() or not secrets.compare_digest(expected, supplied):
        return HTMLResponse('Недействительный защитный токен. Обновите страницу.', status_code=403)
    if form.get('your_branch_id') != str(branch_id):
        return HTMLResponse('Филиал изменился. Обновите страницу.', status_code=409)
    # 3. validate input -> 400 HTMLResponse(page('Ошибка', ...))
    # 4. db.* calls
    return RedirectResponse('/admin/your-page', status_code=303)
```

Checklist:

1. **Pick the right guard**:
   - central-only page → `require_central` (not `require_admin`);
   - central-only *outside* impersonation (like sync/payout) → `require_central` +
     `if current_branch_id(request) is not None: 403`;
   - branch-scoped → `require_admin` + `current_branch_id()` check with a redirect.
2. **Pick the CSRF family**: reuse the family that already covers your page
   (`marketing_csrf` for anything on users/promo/sale pages, `notification_csrf` for
   rules/broadcast, `design_csrf` for the design page, `branch_settings_csrf`, …).
   Create a new `<name>_csrf` family only for a new page family — set it with
   `session.setdefault(...)` on the GET, check it on every POST of that page.
3. **Use `secrets.compare_digest`** and ASCII-check both sides (copy any existing
   `_*_error` helper; do not hand-roll `==`).
4. **Return 303 redirects** after mutations (PRG pattern) and reuse
   `HTMLResponse(page('Ошибка', ...))` for 400/409/500 with the current
   `current_role(request)`.
5. **Don't strip or add `branch_access`** in your own code — the middleware owns it.
   Write plain `/admin/...` links/actions.
6. **Session banners**: set `request.session['<name>_notice']` for one-shot messages.
7. **Tests**: `tests/test_react_*_route_inventory.py` asserts that legacy operations have
   v2 counterparts — if your route belongs to a covered domain (users/notifications/
   finance), add the matching v2 route (or update the inventory test) in the same change.

### 9.1 How to add a new v2 (React) endpoint

```python
# in the matching admin/routers/react_admin/<slice>.py
@router.post('/admin/api/v2/your-thing', status_code=201)
async def react_your_thing(request: Request, payload: YourInput):
    if error := write_error(request):       # scope + react_csrf (header)
        return error
    branch = current_branch_id(request)
    if branch is None:                       # branch-required operation
        return JSONResponse({'detail': 'Branch context required', 'code': 'branch_context_required'},
                            status_code=403, headers={'Cache-Control': 'no-store'})
    if request.headers.get('X-Branch-Context') != (str(branch) if branch is not None else 'global'):
        return JSONResponse({'detail': 'Branch context changed'}, status_code=409)
    # central-only: add  role != 'central' or current_branch_id(request) is None -> 403
    ...
    return JSONResponse({...}, headers={'Cache-Control': 'no-store'})
```

No router registration needed: `react_admin/__init__.py` flattens the slice routers
automatically. Add the counterpart to the route-inventory test for your domain.

---

## 10. Quick security notes (why the design is what it is)

- One session cookie for everything; `same_site='lax'` + per-family tokens +
  `compare_digest` is the CSRF defence; `https_only=False` because the test stand is
  plain HTTP (the production domain terminates TLS in front).
- `branch_access` tokens are stateless HMACs — safe to put in URLs/links/iframes; they
  are scoped to a branch, never grant central-only access, and are never forwarded to
  the two central-only endpoints (app.py:110).
- Legacy central impersonation and React impersonation are the **same session keys**,
  so a user can enter a branch in one panel and be scoped in the other.
- Webhooks never rely on the admin session; each provider has its own verification
  (§6.9), and YooKassa activation is SDK-verified, not event-trusted.

## 11. Cross-references

- `docs/react-admin-inventory.md` — React section coverage + read-only smoke evidence
- `docs/architecture.md` — overall system
- `docs/database-schema.md` / `schema-dump.sql` — tables used by the panel
- `docs/payment-flows.md` — payment methods & webhook flows
- `docs/legacy-monitoring-retirement.md` — plans around the monitoring endpoints
- `tests/test_react_*_route_inventory.py` — legacy↔v2 parity assertions

