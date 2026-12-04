# React admin migration inventory

## Stand full-section read-only smoke (2026-11-30)

Read-only browser smoke over the test service (`127.0.0.1:8011` / `https://testbot.justdefault.top`): 55/55 PASS at 1280 and 390 px — unauthenticated login, all 13 central sections (users, promos, sales, payments, statistics, referrals, branch-settings, notifications, branches, globalSettings, broadcast, design, monitoring), branch-1 entry, 11 branch-context sections, 2 central-only sections rendered with their access errors, branch exit, central state restored.

Strict network allowlist (same-origin GET/HEAD + `/admin/api/v2/login` POST + exactly one `/admin/api/v2/branches/1/enter` POST + exactly one `/admin/api/v2/branch-access/exit` POST; everything else aborted and counted): allowed 126 (121 GET/HEAD + 1 login + 2 enter + 2 exit), external 0, disallowed 0. pageErrors 0. consoleErrors 32, all `Failed to load resource`: 22×403 and 10×503 — expected access-control (branch-context prompts, central-only sections) and the monitoring 503, each rendered in its verified UI state. Zero JS/page errors.

Commands: canonical script `/tmp/opencode/stand_sections_smoke.mjs` (copied to `frontend/.stand-sections-smoke.tmp.mjs` because Playwright module resolution requires running from `frontend/`, then run as `cd frontend && node .stand-sections-smoke.tmp.mjs`; temporary copy deleted after the run); full log `/tmp/opencode/stand-sections-smoke-full.log`; screenshots `/tmp/opencode/stand-sections/{width}-{context}-{section}.png` (55 files). Only session-scoped branch enter/exit; no stand data changed, no broadcasts/payments/deletions, no second polling. Live design save intentionally still unverified (would change stand data).

## Remnawave visual parity re-verification (2026-11-30)

Re-ran `frontend/tests/compare-reference-login.mjs` against the current build: it starts its own isolated Remnawave 3.4.1.11 Vite reference plus the local fixture server (never the stand) and fails on any unmocked reference API path. Login at 390/1280: 2 inputs on both sides. Empty users at 390/1280 (reference mobile table-warning dismissed): 2 status mock calls; 8 external/unknown requests blocked; no unmocked reference API paths.

Assessment — login: same skeleton (centered narrow dark card, two labeled fields with required asterisks, full-width icon button, same spacing density). Intended differences: VPN Admin branding, added heading/description, legacy panel link.

Assessment — users: same skeleton (two-tier header, horizontal nav, stats-card row with colored icon circles, single main card with icon headers, empty-state table, pagination footer). Intended differences: 4 metric cards vs reference 5 (Remnawave's "Limited" status does not exist in this bot), React safety warning bar, domain-specific table columns and toolbar controls. Blocked web fonts and empty fixture data limit fidelity; full visual parity not claimed.

Fresh screenshots in `/tmp/opencode/login-comparison/` (`reference-*`, `react-*`, `*-users-*`, `reference-users-390-dismissed.png`); log `/tmp/opencode/compare-rerun.log`. No live service accessed.

## Current reconciliation (2026-11-29)

Legacy global sync requires session CSRF and central unscoped context; users form supplies token. Full-app temporary DB test with mocked Remnawave checks rejection and valid central request, plus related suite 106 passed, 9 warnings. Browser/live reload and latest full suite pending.

Legacy payout form now supplies session CSRF and POST validates it before persistence, retaining central/unscoped role guard. Temporary DB full-app test checks 403 and mocked valid write, including branch role/context denial; focused payout suite 19 passed, 4 warnings. Initial parity fixture DB wiring corrected. Sync and browser/live audit pending; last full suite predates change.

Full rerun: pytest 1493 passed, 7 skipped, 53 warnings; `bash ./init.sh` failed compilation because existing `__pycache__` directories were not writable. Equivalent compileall with cache redirected to `/tmp/opencode/vpn-compile-cache` passed; exact command in progress.md. Direct script invocation also lacks execute permission. Payout/sync CSRF audit and live reload remain pending.

Full `PATH="$PWD/.venv/bin:$PATH" bash ./init.sh` failed 19 tests (1474 passed, 7 skipped, 53 warnings), due to direct-call test fixtures missing CSRF and outdated media picker mock signature. Focused rerun of affected six files after fixture updates: 31 passed, 4 warnings; full rerun pending. No production CSRF checks removed.

Legacy branch management browser: synthetic temporary DB at 1280/390 verified create/edit/toggle/enter/delete with external network prohibited; first popup response listener was incorrect, corrected. Static review finds no explicit handler CSRF for legacy payout creation and sync; full-app isolated audit pending. Standard script direct execution permission denied; bash invocation running, result pending.

Legacy branch enter/delete/tariff create/delete now require session CSRF and central role; enter/delete forms supply token. No current legacy tariff forms found; direct POST clients must obtain token from branch pages. Full-app temporary DB checks rejection, permitted synthetic actions, branch role and cross-branch tariff isolation: 12 passed, 4 warnings. Browser and live reload unverified.

Legacy branch edit now validates session CSRF and central role; full-app temporary DB checks token rejection, valid edit and branch-role denial. Focused branch/edit parity tests: 44 passed, 4 warnings. Delete, enter and tariff legacy actions remain unaudited; browser and live reload pending.

Legacy branch create/toggle: form CSRF and central-role checks verified through full app on temporary DB; missing/wrong token 403, valid actions and branch denial. `.venv/bin/python -m pytest -q tests/test_legacy_branch_management_csrf.py tests/test_react_branches.py`: 21 passed, 4 warnings. Bot startup mocked; existing startup code is unreachable after exception return and was not changed. Other branch management handlers and browser/live verification remain open.

Central legacy forms browser: isolated fixture at 1280/390 verified CSRF fetch, successful settings and maintenance submissions and persisted state; no external requests allowed. Initial fixture DB wiring, navigation and redirect assumptions required correction. Static review finds no explicit handler CSRF on central branch creation/toggle; full-app verification pending. Live reload unverified.

Legacy central settings/maintenance CSRF: central-only session token endpoint feeds both forms via JS; POST handlers validate token. Full-app temporary DB test confirms token rejection, central success and branch role denial; focused suite 16 passed, 4 warnings. JS required for these forms; browser/live reload/full audit remain open. Initial middleware approach failed session ordering and was replaced.

Legacy referrals browser: temporary branch fixture at 1280/390 confirmed successful form save/reload and rejected late-invalid FormData without partial write; no external calls. Static review finds no explicit handler CSRF on legacy central maintenance toggle and system settings POST; full-app isolated audit remains. Live reload unverified.

Legacy referrals follow-up: full-app temporary DB reproduced tokenless partial write on invalid late field. Form/POST now check session token and branch; all values validated before atomic settings write. Existing legacy value semantics retained. `.venv/bin/python -m pytest -q tests/test_legacy_referrals_csrf.py tests/test_react_referrals.py`: 13 passed, 4 warnings. Browser/live reload/full audit open.

Legacy branch settings browser: synthetic branch fixture at 1280/390 verified form save/reload and invalid late trial submission preserving prior support setting, external requests blocked. Static review of legacy branch-referrals POST shows no explicit CSRF and sequential writes during validation; full-app isolated confirmation remains. Live reload unverified.

Legacy branch settings atomicity follow-up: pre-existing temporary DB tests reproduced partial writes for invalid trial fields. Handler now collects and validates all values before atomic grouped write, using existing domain-preserving transaction if domain supplied. Regression checks trial settings and domain/support unchanged on late validation error; focused settings tests 15 passed, 4 warnings. Browser/live reload unverified; validation bounds otherwise unchanged.

Legacy branch-settings CSRF: form now submits session token and branch ID; POST validates both before writes. Full-app temporary DB test verifies missing/wrong token 403, stale branch 409, other branch unchanged and valid save; focused tests 15 passed, 4 warnings. Existing legacy handler can write settings before subsequent validation fails; this pre-existing atomicity gap remains open. Browser and live reload unverified.

Legacy user actions browser: synthetic in-memory branch fixture at 1280/390 submitted protected mocked rotation and synthetic deletion, returning 200/303; users absent after deletion, external calls blocked. Initial test timeout corrected by selector. Legacy branch settings POST has no explicit handler CSRF on static review and requires full-app isolated audit. Live reload not confirmed.

Legacy user actions CSRF: delete and subscription-link rotation validate session token and branch/central scope before action; form fields added. Full-app temporary DB regression checks missing/wrong token 403, stale branch 409, foreign user 404 and own actions with mocked rotation. Four focused test files: 16 passed, 4 warnings. Browser and deployed reload unverified; remaining legacy operations open.

Legacy sales/promo browser: synthetic branch in-memory fixture at 1280/390 submitted sale create/delete and promo create/toggle/delete; disabled state persisted. No external calls. Static follow-up identifies no explicit handler CSRF in legacy user delete or subscription-link rotation; actual middleware/mitigations need isolated audit. Live backend reload unverified.

Legacy sales/promo CSRF: create/delete sales and create/toggle/delete promos validate session token and branch/central context. Full-app temporary DB regression tests 403 missing/wrong token, 409 stale branch, own actions and foreign promo isolation. `.venv/bin/python -m pytest -q tests/test_legacy_marketing_csrf.py tests/test_react_sales.py tests/test_react_promos.py`: 41 passed, 4 warnings. Browser and live backend reload not verified; other legacy routes remain open.

Legacy notification/broadcast browser follow-up: synthetic in-memory branch fixture submitted create/test/delete notification and broadcast forms at 1280/390; all 303, execution/delivery mocked, no external calls. Static inspection identifies legacy sale create/delete and promo create handlers without explicit handler CSRF; actual middleware/mitigations and safe isolated tests remain to audit. Live backend reload unverified.

Legacy notifications/broadcast CSRF: create/delete/test and broadcast forms now submit session-bound token and branch ID; handlers reject invalid token or stale branch before action. Full-app temporary DB regression exercises all four with mocked delivery/broadcast; focused six test files: 32 passed, 4 warnings. Initial picker mock signature corrected after one failure. Browser forms, deployed reload and remaining legacy write routes remain unverified.

Legacy upload picker browser: synthetic in-memory branch fixture and temporary media directory verified Design, Notifications and Broadcast file inputs at 1280/390; upload 200, branch 1 URL and success status; external requests blocked, no notification, broadcast or settings action. Initial test checked an intermediate status incorrectly and was corrected. Static review identified no explicit handler-level CSRF checks for legacy notification create/delete/test and broadcast POST handlers; middleware and mitigations require further audit. Live backend reload remains unverified.

Legacy media upload follow-up: session-bound CSRF header and explicit branch ID now checked before storage; pickers on Design, Notifications and Broadcast carry both. React upload is separate and unchanged. Full-app temporary storage test checks missing/wrong token 403, foreign branch 409, no files on rejection and successful own-branch upload. `tests/test_admin_mp4_media.py tests/test_react_design_texts.py tests/test_react_welcome_fallback.py`: 34 passed, 4 warnings; `tests/test_notification_media_scope.py tests/test_react_notifications.py tests/test_react_broadcast_send.py`: 23 passed, 6 warnings. Browser picker upload, live reload and other legacy routes remain unverified.

Legacy CSRF browser follow-up: synthetic in-memory branch fixture at 1280/390 rejected a tokenless POST (403), submitted form with token (303) and reloaded persisted synthetic value. External requests blocked. Hidden editor input was set via DOM; this does not test editor interaction or full deployed middleware. Adjacent legacy `/admin/media/upload` writes files without an explicit CSRF check; separate React `/admin/api/v2/design/upload` calls `write_error` and validates branch. Legacy upload audit/fix and live backend reload remain open.

Legacy design save CSRF follow-up: SameSite=Lax was the only identified cookie-side mitigation; POST accepted no token. The form now emits a session-bound token and POST checks it before writes. Temporary DB full-app regression rejects missing, invalid, non-ASCII and different-session tokens and verifies branch mismatch/valid save. Relevant four test files: 35 passed, 4 warnings; focused test after extra cases: 1 passed, 16 deselected, 4 warnings. This covers only legacy design save, not media upload or other legacy mutations. Live reload/browser and full suite not checked.

Correction: prior legacy empty-button change hit text loop, not button loop. Actual button loop fixed and text loop restored. Full-app temporary DB legacy regression verifies wrong branch 409, own empty caption 303, and other branch unchanged; `.venv/bin/python -m pytest -q tests/test_react_design_texts.py -k 'legacy_device_button_clear or design_button_scope_csrf'`: 2 passed, 15 deselected, 4 warnings. V2 CSRF covered; legacy POST was accepted without CSRF token, so legacy CSRF protection is not established. Read-only service checks cannot establish backend version for this write-only behavior; no live writes. Webhook fallback confirmed at `admin/routers/webhooks.py:301-310`.

Device notification button empty fallback: `device_connected_button` lacks a static default and bot falls back to `devices_button`; both legacy and v2 previously indexed missing default on empty save, raising KeyError. Both now preserve empty value for runtime fallback. Extended v2 temporary DB test checks missing CSRF, mismatched branch, empty save and other-branch preservation. `.venv/bin/python -m pytest -q tests/test_react_design_texts.py tests/test_remnawave_device_notification_metrics.py tests/test_admin_mp4_media.py`: 45 passed, 4 warnings. Isolated signed branch browser set and cleared synthetic caption at 1280/390, external requests blocked. Legacy clear not independently tested; live backend reload and delivery unverified. Prior effect help verified authenticated service branch desktop/mobile without writes.

Effect help: `design_effect_kwargs` only enables effects for private chat; existing-message edits do not attach an effect. Editor states this and notes purchase-menu edit limitation. `cd frontend && npm run build -- --outDir /tmp/opencode/design-effect-help-build` succeeded and deployed retaining assets (backup `/tmp/opencode/design-effect-help-dist-backup`). Isolated signed branch browser verified help at 1280/390 without overflow/writes; `.venv/bin/python -m pytest -q tests/test_react_design_texts.py -k effect`: 2 passed, 14 deselected, 4 warnings. Previous media-draft warning/clear verified on authenticated service branch desktop/mobile without writes. No Telegram delivery tested; new live build and broader audit open.

Media draft destination: URL/file-ID drafts are retained on slot change; editor now warns which slot will receive a subsequent save and offers local clear, without silently dropping drafts. `cd frontend && npm run build -- --outDir /tmp/opencode/design-media-draft-build` succeeded, deployed retaining assets (backup `/tmp/opencode/design-media-draft-dist-backup`). Isolated signed branch browser verified switching slots, destination and clear at 1280/390 without overflow/writes; `.venv/bin/python -m pytest -q tests/test_react_design_file_id.py`: 9 passed, 4 warnings. Prior account color warnings verified on authenticated service branch desktop/mobile without writes. New live build and broader inventory open.

Account color audit: `handlers/user_commands.py` reads configured color for replace-link only; account devices, referral, open-link and copy-link button constructors omit style. Editor warns on these four while preserving values; replace remains unflagged. Build `cd frontend && npm run build -- --outDir /tmp/opencode/design-account-color-build` succeeded, deployed retaining assets (backup `/tmp/opencode/design-account-color-dist-backup`). Isolated signed branch browser checked four warnings and replace exception at 1280/390, no overflow or writes. `.venv/bin/python -m pytest -q tests/test_react_design_texts.py -k color`: 2 passed, 14 deselected, 4 warnings. Previous calculator warnings checked on authenticated service branch desktop/mobile without overflow or writes; new live build and remaining audit open.

Calculator color consumer discrepancy: Design stores `calculator_*_button_color`, but `keyboards.subscription_calculator` does not consume those settings; pay style uses branch setting `calculator_pay_button_style`, selected term style is scenario-driven. Added warnings on calculator color controls, preserving compatibility. Build `cd frontend && npm run build -- --outDir /tmp/opencode/design-calculator-color-build` succeeded and deployed retaining assets (backup `/tmp/opencode/design-calculator-color-dist-backup`). Isolated signed branch browser checked pay/term warnings at 1280/390 without overflow or writes; `.venv/bin/python -m pytest -q tests/test_react_design_texts.py -k color`: 2 passed, 14 deselected, 4 warnings. Live check and full color audit remain open.

Caption preview follow-up: synthetic signed branch browser saved caption and confirmed layout preview and reloaded value at 1280/390; only fixture caption PUT permitted, external requests blocked. `.venv/bin/python -m pytest -q tests/test_react_design_texts.py -k button`: 4 passed, 12 deselected, 4 warnings; existing temporary DB checks include CSRF, foreign branch rejection, isolation and bot consumer. Authenticated service branch browser confirmed unsaved caption preview/layout isolation at 1280/390 without overflow or design writes. Does not establish all caption semantics or full parity.

Button caption preview: API supplies static defaults for design captions except `device_connected_button`, whose handler uses a context-dependent fallback. React now shows literal unsaved caption preview and says layout preview uses saved captions. Build `cd frontend && npm run build -- --outDir /tmp/opencode/design-button-draft-build` succeeded and deployed retaining assets (backup `/tmp/opencode/design-button-draft-dist-backup`). Isolated signed branch browser verified literal preview, no unsaved caption leakage into layout and draft retention at 1280/390 with writes blocked; `.venv/bin/python -m pytest -q tests/test_react_design_inventory.py tests/test_react_design_texts.py`: 18 passed, 4 warnings. Live and post-save checks pending.

Layout reset follow-up: synthetic signed branch fixture browser saved changed layout, modified draft, reset to saved baseline and reloaded persisted result at 1280/390; only fixture reply-layout PUT permitted, external requests blocked. Initial attempts failed a test movement assumption and a detached locator, corrected. Authenticated real service branch browser verified unsaved move/reset at 1280/390 with no overflow, only login/session branch-selection POST allowed, no design writes. Does not establish full layout semantics or parity.

Layout draft reset: editor now offers local reset to last loaded or successfully saved rows; save updates reset baseline. Build `cd frontend && npm run build -- --outDir /tmp/opencode/design-layout-reset-build` succeeded and deployed retaining assets (backup `/tmp/opencode/design-layout-reset-dist-backup`). Synthetic signed branch browser verified move and reset at 1280/390 with writes blocked; `.venv/bin/python -m pytest -q tests/test_react_reply_layout.py`: 62 passed, 4 warnings. Reset after actual save and live build unverified. Authenticated service branch confirmed previous placeholder help at 1280/390 without overflow/writes.

Input placeholder: `keyboards.get_main_reply_menu` renders branch_id, branch_name, days, devices, device_word, traffic and price then truncates to 64 characters. Editor now explains these values and truncation. Build `cd frontend && npm run build -- --outDir /tmp/opencode/design-placeholder-help-build` succeeded, deployed retaining assets (backup `/tmp/opencode/design-placeholder-help-dist-backup`). Isolated signed branch browser verified help at 1280/390, writes blocked; `.venv/bin/python -m pytest -q tests/test_react_design_inventory.py tests/test_react_design_texts.py`: 18 passed, 4 warnings. Authenticated service branch confirmed prior purchase picker at 1280/390 without overflow/writes. New build live check and broader inventory remain open.

Purchase text context: `show_calculator` first renders days, devices, device_word, traffic, price and branch_id; `edit_or_send_design_message` then renders branch_id, branch_name, telegram_id and username. Picker now reflects this nine-variable union. Build `cd frontend && npm run build -- --outDir /tmp/opencode/design-purchase-vars-build` succeeded and deployed retaining assets (backup `/tmp/opencode/design-purchase-vars-dist-backup`). Isolated signed branch browser checked exact options at 1280/390 with writes blocked; `.venv/bin/python -m pytest -q tests/test_react_design_texts.py tests/test_react_design_inventory.py tests/test_missing_design_media.py`: 21 passed, 4 warnings. Authenticated service branch confirmed previous account picker and help at 1280/390 without overflow/writes; purchase picker live check remains open.

Account context: authenticated service branch media picker exposes newly added no-subscription slot, selected at 1280/390 without overflow or writes. `handlers/user_commands.py` renders account template with branch_id, branch_name, status, expire_at, traffic_info, connected_devices, device_limit, telegram_id and username; five account-specific values were absent from help and are added, picker filtered to nine. Build `cd frontend && npm run build -- --outDir /tmp/opencode/design-account-vars-build` succeeded and deployed retaining assets (backup `/tmp/opencode/design-account-vars-dist-backup`). Isolated signed branch browser verified exact options at 1280/390 with writes blocked; `.venv/bin/python -m pytest -q tests/test_react_design_texts.py tests/test_react_design_inventory.py`: 18 passed, 4 warnings. Live backend help/build not yet verified, reload needed; complete inventory and parity open.

No-subscription media gap: `handlers/user_commands.py` sends with slot `account_no_subscription_text`, and `send_design_message` reads that slot's media settings, but shared `DESIGN_MEDIA_SLOTS` omitted it. Added slot to shared registry, allowing existing legacy/v2 editors and scoped API to manage it. `.venv/bin/python -m pytest -q tests/test_react_design_file_id.py tests/test_react_design_inventory.py`: 11 passed, 4 warnings; new test checks CSRF, foreign branch rejection and temporary DB isolation. Isolated signed branch browser selected slot at 1280/390 with writes blocked. Live backend reload needed and not verified. Previous legacy-media warning build checked on authenticated service branch at 1280/390, no overflow or settings writes. Delivery and full inventory remain open.

Media inventory: `DESIGN_MEDIA_SLOTS` includes historical `not_found_text` and `start_required_text`, with no current handler references; selecting either now warns its media is not used by current handlers, without removing settings. `cd frontend && npm run build -- --outDir /tmp/opencode/design-legacy-media-build` succeeded and deployed preserving assets (backup `/tmp/opencode/design-legacy-media-dist-backup`). Isolated signed branch browser at 1280/390 verified warnings for both and no warning for welcome; writes blocked. `.venv/bin/python -m pytest -q tests/test_react_design_inventory.py tests/test_react_design_texts.py`: 18 passed, 4 warnings. Live service check and broader inventory remain open.

Promo prompt contexts: command sends only helper-supplied branch_id, menu action supplies additional menu_context; picker presents common branch_id and explains other values depend on entry. Build `cd frontend && npm run build -- --outDir /tmp/opencode/design-promo-context-build` succeeded and deployed retaining assets (backup `/tmp/opencode/design-promo-context-dist-backup`). Synthetic signed branch browser verified picker/hint at 1280/390 with writes blocked; authenticated service branch browser verified deployed picker and no overflow at both sizes. Live branch API returned 200 and includes previously added `{data_gb}` help; no settings writes or bot actions. `.venv/bin/python -m pytest -q tests/test_react_design_texts.py tests/test_react_design_inventory.py`: 18 passed, 4 warnings. Full consumer inventory and parity remain open.

Additional variable contexts: `trial_success_text` command/callback both supply branch_id, trial_days, trial_devices, trial_data_gb, day_word, days, devices, data_gb; data_gb was missing from `DESIGN_VARIABLE_HELP` and is added. Support supplies branch_id/support_username; account-no-subscription and payment-methods each supply branch_id. Picker filters these four contexts; promo prompt remains unfiltered due to multiple caller contexts. `cd frontend && npm run build -- --outDir /tmp/opencode/design-trial-vars-build` succeeded and deployed retaining assets (backup `/tmp/opencode/design-trial-vars-dist-backup`). Isolated signed branch browser verified exact four picker sets at 1280/390 with writes blocked; `.venv/bin/python -m pytest -q tests/test_react_design_texts.py tests/test_react_design_inventory.py`: 18 passed, 4 warnings. Live backend reload needed for new variable help and not performed; no live check of this build.

Device notification context: `admin/routers/webhooks.py` renders `device_connected_text` with `subscription_username`, `device_model`, `device_platform`, `device_user_agent`, `device_connected_at`, without `branch_id`. Picker now filters to these five and editor notes the distinction. `cd frontend && npm run build -- --outDir /tmp/opencode/design-device-vars-build` succeeded, deployed preserving old assets (backup `/tmp/opencode/design-device-vars-dist-backup`). Authenticated branch service browser checked exact options and hint at 1280/390, no overflow or design writes. `.venv/bin/python -m pytest -q tests/test_remnawave_device_notification_metrics.py tests/test_react_design_texts.py`: 35 passed, 4 warnings. No actual webhook events. Other consumers remain open.

Variable picker now filters options for five previously verified message contexts using frontend `designMessageVariables`; other contexts remain unfiltered and warn about availability, and general variable help remains. `cd frontend && npm run build -- --outDir /tmp/opencode/design-filter-vars-build` succeeded and deployed retaining assets (backup `/tmp/opencode/design-filter-vars-dist-backup`). Authenticated service branch desktop/mobile browser checked exact options for welcome, payment activation and replacement confirmation, no overflow or design writes. `.venv/bin/python -m pytest -q tests/test_react_design_texts.py`: 16 passed, 4 warnings; frontend filtering has no durable automated test yet. Other consumers remain unverified.

Payment text variables: webhook `services/payment_webhook.py` and callback `handlers/user_callbacks.py` render activation and renewal templates with `branch_id`, `days`, `devices`, `traffic`; both editors now specify that set. `cd frontend && npm run build -- --outDir /tmp/opencode/design-payment-vars-build` succeeded and was deployed with old assets retained, backup `/tmp/opencode/design-payment-vars-dist-backup`. Authenticated branch-context service browser verified both hints and no overflow at 1280/390; no settings writes or payment actions. `.venv/bin/python -m pytest -q tests/test_react_design_texts.py`: 16 passed, 4 warnings. Other message contexts remain unverified.

Replacement confirmation variables: `confirm_subscription_url_replacement` renders `replace_confirm_text` with `branch_id` only; editor now explicitly says so. Build `cd frontend && npm run build -- --outDir /tmp/opencode/design-replace-hint-build` succeeded and deployed preserving assets (backup `/tmp/opencode/design-replace-hint-dist-backup`). Authenticated test-service branch-context desktop/mobile checks show hint and no document overflow; no design writes. `.venv/bin/python -m pytest -q tests/test_user_subscription_url_replacement.py tests/test_react_design_texts.py`: 20 passed, 4 warnings. Other consumers and full parity remain unverified.

Start-message variables: `handlers/user_commands.py` calls `send_design_message` for welcome and trial offer with `branch_name`; helper also passes `branch_id`. Editor now states those two variables apply to that start scenario, without assuming all other callers. `cd frontend && npm run build -- --outDir /tmp/opencode/design-welcome-vars-build` succeeded; deployed preserving old assets, backup `/tmp/opencode/design-welcome-vars-dist-backup`. Authenticated test-service branch browser at 1280/390 verified hint and caret insertion into unsaved welcome text; no overflow, no design write. Only login and session branch selection POST allowed. Other message contexts and bot delivery not checked.

Design text variables: `DESIGN_VARIABLE_HELP` provides placeholders consumed by `render_design_text`, with availability dependent on actual caller. Editor now offers a caret insertion picker from API-provided help, retaining unknown-placeholder warning; it does not execute or render HTML. `cd frontend && npm run build -- --outDir /tmp/opencode/design-variable-build` succeeded; deployed new assets retaining previous files, backup `/tmp/opencode/design-variable-dist-backup`. Synthetic signed branch browser at 1280/390 confirmed insertion and unsaved draft persistence across tabs, all writes blocked; `.venv/bin/python -m pytest -q tests/test_react_design_texts.py`: 16 passed, 4 warnings, including existing branch/CSRF coverage. Real service new build and per-message variable availability remain unverified.

Live branch layout preview smoke: confirmed authenticated central session selecting a branch through existing session-only endpoint; 1280 preview visible, initial 390 document overflow caused by long layout save button. Mobile CSS now allows button labels to wrap; `cd frontend && npm run build -- --outDir /tmp/opencode/design-mobile-preview-build` succeeded and new assets deployed without deleting old assets (backup `/tmp/opencode/design-mobile-preview-dist-backup`). Repeat service browser at 1280/390 confirms preview visible, new CSS loaded and no document overflow. Only login and branch-selection POST permitted, no design writes or external requests. Reviewed handler text consumers; full consumer inventory and editing verification remain open.

Design layout preview: existing 10 legacy layout defaults mapped in `tests/test_react_design_inventory.py`; support layout remains explicitly marked unused by its consumer. React now displays schematic live row/button preview driven by unsaved layout and branch-matched saved captions, and hides raw JSON behind optional details. Built `cd frontend && npm run build -- --outDir /tmp/opencode/design-preview-build`; deployed index/assets while preserving previous files, backup `/tmp/opencode/design-preview-dist-backup`. Synthetic signed branch browser confirmed moving a button updates preview and JSON starts hidden at 1280/390, no writes; initial browser attempts had fixture path, disabled-button and locator errors, corrected. No real service check for this build, exact Telegram rendering or all consumer semantics asserted.

Owner reprioritized Design usability and actual bot consumers; monitoring excluded. Design page now groups existing forms in Texts, Buttons, Layouts and Media tabs, keeping all panels mounted to preserve drafts. Existing support layout explicitly warns it is not used by support handler. `cd frontend && npm run build -- --outDir /tmp/opencode/design-tabs-build` succeeded with bundle warning; copied index/assets into deployment without removing files, backup `/tmp/opencode/design-tabs-dist-backup`. Authenticated test-service browser switched all tabs at 1280/390 without document overflow; only login POST and GET allowed, no settings changed. `.venv/bin/python -m pytest -q tests/test_react_design_inventory.py tests/test_react_reply_layout.py tests/test_react_design_texts.py`: 80 passed, 4 warnings. This does not establish complete consumer inventory, real branch editing, draft preservation test, or visual parity.

Authorized test-service smoke: isolated headless browser logs in with credentials loaded privately and restricts network to same-origin GET/HEAD plus login POST. Users page loaded on `127.0.0.1:8011` at 1280 and 390 px, deployed `index-D3OC0FHI.css` detected, document has no horizontal overflow, zero page errors and zero blocked requests. Initial attempt timed out on label locator before login submission; subsequent input-name attempt succeeded. No business writes, messages or user data output; does not verify all sections, data semantics or visual parity.

User confirmed test-service identity and authorized existing session or .env credentials without disclosure, no broadcasts. Empty users table styling now centers/italicizes its message with reference-like height and adds pagination divider; security warning retained. Isolated build `cd frontend && npm run build -- --outDir /tmp/opencode/react-visual-20261130` succeeded (large chunk warning); new assets/index installed preserving old files and prior dist backed up in `/tmp/opencode/react-dist-before-visual-20261130`. `node tests/compare-reference-login.mjs` with configured Chromium passed 390/1280 fixture screenshots; `node tests/run-monitoring-browser.mjs` initially failed sidebar bounds during parallel run but passed standalone. Unauthenticated HTTP GET to 127.0.0.1:8011 returned 200 for new CSS; this does not verify authenticated page or visual parity. Screenshots at `/tmp/opencode/login-comparison/`.

Post-finalization full verification: `PYTHONPYCACHEPREFIX=/tmp/opencode/finalization-check-compile PYTHON=.venv/bin/python bash ./init.sh` — 1481 passed, 7 skipped, 53 warnings; compilation succeeded. `cd frontend && npm run build -- --outDir /tmp/opencode/react-build-finalization-check` succeeded, with ignored Mantine `use client` directives and chunk size warning; output is isolated and existing `admin/react_dist/` was not overwritten. These checks do not establish complete semantic or visual parity or authorized service behavior.

Historical snapshot recovery and concurrent claim finalization: `tests/test_promo_snapshot_recovery.py` uses file-backed temporary SQLite and two distinct concurrent connections; a single claim increments usage once. A separately confirmed synthetic Telegram payment containing historical Infinity claim metadata is processed through the payment service with mocked remote and bot; it retains the saved snapshot, consumes the claim once and repeat processing returns `already_processed`. `.venv/bin/python -m pytest -q tests/test_promo_snapshot_recovery.py tests/test_database_features.py tests/test_payment_webhook_observability.py`: 51 passed, 5 warnings. Existing invalid discounts in payment snapshots are honored, not retroactively repaired; this is not fault-injection or exhaustive concurrency proof. No real payments or external delivery.

Historical promo payment snapshot: temporary SQLite regression confirms guarded preview does not rewrite an existing snapshot, including its claim ID. Sequential finalization of the same claim previously incremented `used_count` repeatedly; `mark_promo_used` now increments only if its conditional claim update succeeds. `.venv/bin/python -m pytest -q tests/test_database_features.py tests/test_react_promos.py tests/test_payment_webhook_observability.py`: 69 passed, 5 warnings. No live payment; the database-level test does not exercise concurrent connections or end-to-end recovery. Existing snapshots can still reflect historical discounts and are not recalculated by this change.

Historical malformed promo guard: shared `available_promo` rejects non-finite/missing/unparseable discount values; `promo_preview` excludes invalid existing claims from calculations and returned claim IDs without mutating them. Temporary SQLite legacy Infinity test verifies rejection and repeated previews leave claim intact; mixed mock claims verify valid fixed discount still applies and invalid bonus values do not raise. `.venv/bin/python -m pytest -q tests/test_react_promos.py tests/test_services.py tests/test_payment_provider_regression.py tests/test_referral_claim_sqlite.py`: 55 passed, 9 warnings. `PYTHONPYCACHEPREFIX=/tmp/opencode/promo-guard-compile PYTHON=.venv/bin/python bash ./init.sh`: 1478 passed, 7 skipped, 53 warnings; compile succeeded. No real payments or DB changes. Existing payment snapshots, concurrent changes and all malformed legacy types not comprehensively tested.

Historical infinite fixed promo consumer characterization: after signed legacy creation on temporary SQLite, shared `available_promo` accepts it and a synthetic claim causes `promo_preview` on 100 to return price 0, discount 100. `.venv/bin/python -m pytest -q tests/test_react_promos.py tests/test_services.py`: 35 passed, 4 warnings. No actual payment, external call or live DB; only fixed Infinity tested. Existing v2 write rejection and scoped-list checks retained. This identifies a legacy-data safety risk; behavior was not modified, broader remediation and payment flow remain unverified.

Invalid trial fields partial legacy write: signed branch session with foreign signed link, temporary SQLite; zero in each trial field returns legacy 400 and v2 422. V2 leaves all three trial fields unchanged, while legacy saves preceding trial fields before returning 400; legacy may also modify earlier unrelated form fields. Other branch unchanged; v2 no CSRF 403 and stale context 409. `.venv/bin/python -m pytest -q tests/test_react_branch_settings.py`: 14 passed, 4 warnings. Intentional v2 atomic rejection retained; legacy not modified. No trial activation, live data or external service.

Historical nonfinite promo central/branch reads: signed central global list on temporary SQLite returns branch 1's `inf` text alongside branch 2's numeric normal value; signed branch-2 context returns only its normal promo, invalid signature yields 403, and original infinity remains unchanged. `.venv/bin/python -m pytest -q tests/test_react_promos.py`: 20 passed, 4 warnings. GET has no CSRF requirement; existing write assertions in same test cover CSRF and context. No redemption or live data; not full parity.

Historical non-finite promo browser: in-memory fixture seeds a synthetic fixed Infinity record and signed branch session; `cd frontend && PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH=/home/countgrey/.cache/ms-playwright/chromium-1255/chrome-linux64/chrome node tests/run-monitoring-browser.mjs` passed, including `historical non-finite promo: visible at 390/1280 on isolated branch fixture`. Existing fixture suite also passed. Browser network restricted to fixture origin; no real data or payment. This checks visible text, not visual parity or redemption. Full init predates fixture/test extension.

Historical non-finite promo list fix: legacy can store fixed Infinity, which `JSONResponse` cannot encode as a JSON number and previously broke the v2 promo list. V2 now serializes non-finite float discount values as visible strings without modifying stored data or relaxing write validation. Signed foreign-link temporary SQLite test reads the legacy-created record as `inf`, confirms no-store and retains CSRF/context checks. `.venv/bin/python -m pytest -q tests/test_react_promos.py`: 20 passed, 4 warnings. Full `PYTHONPYCACHEPREFIX=/tmp/opencode/promo-nonfinite-compile PYTHON=.venv/bin/python bash ./init.sh`: 1470 passed, 7 skipped, 53 warnings; compilation succeeded. UI/browser rendering and redemption of historical invalid values not verified; no real payment or live service.

Non-finite promo value discrepancy: signed branch session with foreign signed link on temporary SQLite submits fixed-discount `Infinity`. Legacy accepts and stores infinity (303), while v2 rejects 422; v2 valid request without CSRF yields 403 and foreign branch payload yields 409, other branch remains empty. `.venv/bin/python -m pytest -q tests/test_react_promos.py`: 20 passed, 4 warnings. V2 finite restriction retained; legacy unchanged, since this reveals unsafe historical behavior rather than a safe parity target. No redemption or real payment; potential impact of pre-existing non-finite data is not assessed.

Invalid broadcast audience read: signed branch session with foreign valid link and temporary SQLite receives legacy page defaulting invalid audience to `all` (own branch count 1), while v2 audience GET rejects 422. No history entry is created. This is a confirmed validation difference, not silently equated; preserving explicit v2 rejection avoids inadvertently broadening an invalid audience. `.venv/bin/python -m pytest -q tests/test_react_broadcast_history.py tests/test_react_broadcast_send.py`: 13 passed, 6 warnings. No delivery; send tests use stubs. Existing write-validation test covers CSRF/context separately.

Signed central statistics context switch: temporary SQLite with two synthetic payment rows, signed central session requests branch contexts 1 → 2 → 1. Both legacy HTML and v2 show only selected branch revenue, v2 excludes global finance; invalid signature gets v2 403. `.venv/bin/python -m pytest -q tests/test_react_statistics.py`: 10 passed, 4 warnings. GET only, no CSRF requirement, payment execution or live service. Does not verify all statistics fields or leaving context.

Non-finite sale discount comparison: extended signed branch foreign-link boundary scenario with string `NaN` and `Infinity`; legacy returns 400, v2 422, and neither branch receives a sale. Existing valid-payload CSRF 403 and foreign-context 409 assertions execute in both cases. `.venv/bin/python -m pytest -q tests/test_react_sales.py`: 20 passed, 4 warnings. No real payment or sale. This checks selected serialized values, not all invalid inputs.

Signed sale discount boundaries: branch session and foreign signed link on temporary SQLite compare legacy/v2 creating 0%, 100%, -1%, 0.01% and 99.99%; first three rejected, last two saved identically within own branch only. V2 valid payload without CSRF returns 403 and foreign payload branch returns 409. `.venv/bin/python -m pytest -q tests/test_react_sales.py`: 18 passed, 4 warnings. No live sale or payment; other values, roles and browser remain outside this scenario.

Payment/statistics route inventory: `tests/test_react_finance_route_inventory.py` tracks the four current legacy payment list/export, payout create and statistics method/path operations against v2 counterparts. `.venv/bin/python -m pytest -q tests/test_react_finance_route_inventory.py tests/test_react_payments.py tests/test_react_payout_idempotency.py tests/test_react_statistics.py`: 34 passed, 4 warnings. Related tests include selected signed-role, CSRF and idempotency checks with synthetic database records; no real payment or transfer. Route mapping does not prove complete semantic, UI or authorization parity.

Signed branch payment filters with foreign link: temporary SQLite test compares all four unsuccessful/zero filter combinations across legacy/v2 with succeeded, pending and failed synthetic records in two branches. Both return exactly the expected own-branch records despite a valid foreign branch link; invalid signature yields v2 403. `.venv/bin/python -m pytest -q tests/test_react_payments.py`: 16 passed, 4 warnings. GET requires no CSRF; no payment execution or live access. This is a filter/scope comparison, not complete payment parity.

Traffic boundary comparison: signed temporary SQLite legacy/v2 branch-edit requests reject (0,0), (-1,10), (10,-1), preserving both settings; accept (0,1) and (1,0), with matching stored values. Valid v2 writes by branch role or without CSRF return 403. `.venv/bin/python -m pytest -q tests/test_react_branch_traffic.py`: 8 passed, 4 warnings. Legacy edit touches other form defaults for valid requests; only the traffic fields were compared. No external subscription, payment or live access; upper bounds and browser not compared here.

Invalid purchase rules: signed legacy/v2 temporary SQLite test submits -1, NaN and Infinity for each of three pricing fields, and 101 for both percentage fields. Legacy rejects 400 and v2 422; all three stored settings in both branches stay unchanged. Valid v2 payload without CSRF and signed branch-role write each return 403. `.venv/bin/python -m pytest -q tests/test_react_branch_purchase_rules.py`: 4 passed, 4 warnings. Legacy has no v2 daily-rate upper bound; that difference is not tested or changed. No payment, external service or browser.

Notifications and broadcasts route inventory: `tests/test_react_notifications_route_inventory.py` tracks all six current legacy method/path operations against v2 notification, broadcast audience/history and send counterparts. `.venv/bin/python -m pytest -q tests/test_react_notifications_route_inventory.py tests/test_react_notifications.py tests/test_react_broadcast_history.py tests/test_react_broadcast_send.py`: 25 passed, 6 warnings. This establishes route presence and runs existing selected role/CSRF/replay tests, not complete semantic or UI parity. Broadcast delivery is stubbed in send tests; no real messages sent.

Invalid finance values: signed central temporary SQLite comparison submits -1, 101, NaN and Infinity independently in fee and tax fields. Legacy responds 400 and v2 422, with both fields unchanged in both synthetic branches after all attempts. A valid v2 payload without CSRF and a signed branch-role write both return 403. `.venv/bin/python -m pytest -q tests/test_react_branch_finance.py`: 10 passed, 4 warnings. This checks strings and selected fields only; no payment, live data or browser interaction.

Finance settings to statistics: signed central session saves branch-2 fee 10% and tax 5% via v2 after missing-CSRF denial. Two synthetic succeeded payment rows in temporary SQLite produce central revenue 300, fees 20, taxes 10 and net 270 in v2; legacy HTML displays the same fees, taxes and net. Branch-1 session cannot change branch-2 settings and its v2 report contains only branch 1 revenue 100, without central finance. `.venv/bin/python -m pytest -q tests/test_react_branch_finance.py tests/test_react_statistics.py`: 15 passed, 4 warnings. No payment execution or external service; this is one accounting scenario, not full financial parity.

Welcome fallback pair consumer: extended signed branch legacy/v2 temporary SQLite scenario to call `send_design_message` with an empty welcome slot and stubbed Telegram after saving both fallback sources. It chooses the synthetic file ID over the URL. Existing assertions cover missing CSRF 403, foreign payload 409, invalid URL 422 and foreign branch preservation. `.venv/bin/python -m pytest -q tests/test_react_welcome_fallback.py`: 6 passed, 4 warnings. No message or URL fetch; does not prove fallback after Telegram errors or complete design parity.

Updated full verification after recent tests: `PYTHONPYCACHEPREFIX=/tmp/opencode/current-full-compile PYTHON=.venv/bin/python bash ./init.sh` — 1447 passed, 7 skipped, 53 warnings in 191.42s; compilation completed. The seven integration skips remain unverified; a passing suite is not evidence of complete parity or authorized live-service behavior.

Notification list legacy/v2 scope: signed central sessions scoped to branches 1 and 2 and a branch-1 session with a valid foreign branch-2 link see only the effective branch's synthetic rule in both legacy HTML and v2. Invalid signed link is denied by v2. `.venv/bin/python -m pytest -q tests/test_react_notifications.py`: 11 passed, 4 warnings; GET does not require CSRF, separate existing creation tests cover write CSRF/context. Temporary SQLite, no worker/delivery or live access; list names and scope only, not full semantic parity.

Reference mobile users after warning: comparison script now dismisses the reference-only table warning and waits until hidden before screenshot. `cd frontend && PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH=/home/countgrey/.cache/ms-playwright/chromium-1255/chrome-linux64/chrome node tests/compare-reference-login.mjs` passed, no unmocked reference APIs; `/tmp/opencode/login-comparison/reference-users-390-dismissed.png` shows five stacked cards and dense table toolbar. React uses four cards, a persistent safety warning and different search/sort controls. These differences include different domain features; copying the reference modal or removing safety warning is not justified by visual comparison alone. Empty fixture and blocked fonts limit fidelity. First screenshot was captured during exit animation; wait fixed and re-run.

Sale list branch scope: signed branch-1 session with valid foreign branch-2 signed link sees its own synthetic sale only in legacy HTML and v2 list; invalid link yields v2 403. `.venv/bin/python -m pytest -q tests/test_react_sales.py`: 13 passed, 4 warnings. Temporary SQLite; GET has no CSRF requirement, existing separate creation tests exercise CSRF/context denials. No payment or live access. No visual change or additional visual validation in this step.

Rendered users comparison: `cd frontend && PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH=/home/countgrey/.cache/ms-playwright/chromium-1255/chrome-linux64/chrome node tests/compare-reference-login.mjs` produced reference and signed in-memory React screenshots at 390/1280 under `/tmp/opencode/login-comparison/*users*`; no unmocked reference API paths. First run failed because mock metadata version `fixture` is not semver; corrected to 3.4.11. Visual inspection: desktop both dark horizontal navigation, summary cards and empty table; React has four cards vs reference five, safety warning, different table/filter controls and spacing. Mobile reference displays a complex-table warning modal; React shows cards and warning without it. Screenshots represent empty synthetic data; blocked fonts/external requests limit fidelity. No external API or live data; browser interception is not OS-level sandbox. No full visual or functional parity claim.

Reference internal-screen mock preparation: source inspection identifies localStorage `sessionStore` token as auth-provider prerequisite and `/dashboard/management/users` as user route. Contract schema probes using isolated Node found empty responses for `/api/internal-squads/` require `{response:{total:0,internalSquads:[]}}`, `/api/external-squads/` requires `{response:{total:0,externalSquads:[]}}`, `/api/nodes/` accepts `{response:[]}`, and `/api/users/tags` requires `{response:{tags:[]}}`. These probes did not render the page or prove all its API needs. No service calls, mock credentials or token used outside fixture.

Rendered login comparison: `cd frontend && PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH=/home/countgrey/.cache/ms-playwright/chromium-1255/chrome-linux64/chrome node tests/compare-reference-login.mjs` started isolated reference and in-memory fixture, produced screenshots at `/tmp/opencode/login-comparison/{reference,react}-{390,1280}.png`, 2 mocked auth-status calls and 8 blocked external/unknown requests. Both show two fields and dark centered narrow forms. Visual inspection: React has distinct VPN Admin branding, extra heading/role guidance and legacy link; reference lacks those and has a different logo, text/icon coloring and vertical positioning. Blocked remote fonts affect reference fidelity. This is a login-only comparison, not full visual parity. No sign-in or live services; browser interception does not sandbox server processes. Script requires prepared temporary reference and isolated config, which are not part of the repository.

Reference mock login smoke: isolated Vite with `envDir:false`, no font plugin/proxy, loopback and HMR disabled started. Browser Playwright route fulfilled `/api/auth/status` with contract-valid synthetic password-only status, allowed only same-origin non-API resources and aborted all other requests with service workers blocked. At 390px page displayed `Remnawave / Username / Password / Sign in`, one mock status call and four blocked external requests. Initial mock missed required provider keys and produced validation errors; corrected. Production-mode domain selection was needed to keep API same-origin. Own Vite process stopped; no live bot service or external requests. This is not a screenshot comparison, desktop check or fully isolated server-side network sandbox.

Reference isolated Vite preparation: `/tmp/opencode/remnawave-render-reference/vite.isolated.config.ts` disables env loading, omits webfont plugin and proxy, binds loopback with HMR off. Initial `vite --config vite.isolated.config.ts --host 127.0.0.1 --port 0` reported Vite 8.2.2 ready on ephemeral port 37035; stopped the process we launched (143). Changed deprecated `envFile: false` to `envDir: false` afterward; revised configuration not re-run. Backend contract identifies `/api/auth/status` and response schema, but mock and network-blocking browser remain unimplemented; no comparison or external service request.

Reference dependencies: installed Node `v24.22.3` as `node-linux-x64@24` under `/tmp/opencode/reference-node`, then `PATH=/tmp/opencode/reference-node/node_modules/node-linux-x64/bin:$PATH npm ci --ignore-scripts --no-audit --no-fund` in isolated `/tmp/opencode/remnawave-render-reference` succeeded (615 packages). npm 9.2.0 warns two lottie packages require npm >=9.5; installation success does not establish runtime compatibility. Packages downloaded from npm; no install scripts run. Reference Vite config includes webfont downloader and dotenv import, so do not start unchanged: first isolate config and block external requests/mock API. No backend, browser or service started; rendered comparison still open.

Central scoped design URL: signed central branch-2 session and temporary SQLite compare legacy and v2 URL assignments to separate slots; selected type, URL and cleared file ID match, branch 1 unchanged. Missing CSRF 403 and mismatched payload branch 409 leave old target ID intact. `.venv/bin/python -m pytest -q tests/test_react_design_file_id.py`: 8 passed, 4 warnings. No URL fetch, message, browser or live service; partial legacy form affects other defaults, which are not compared.

Trial minimum scoped comparison: signed branch-1 session with foreign branch-2 link saves minimum 1 day/device/GB via legacy then v2 on temporary SQLite; selected values match and branch 2 stays at 77. V2 missing CSRF 403 and stale context 409. `.venv/bin/python -m pytest -q tests/test_react_branch_settings.py`: 11 passed, 4 warnings. No trial activation or external call. Compatible Node search `find /opt /usr/local /tmp/opencode -type f -name node -executable` returned no matches; this is not an exhaustive system search, mock reference backend remains unimplemented.

Reference rendering setup attempt: `git archive HEAD` exported the local reference to `/tmp/opencode/remnawave-render-reference`; `npm ci --offline --ignore-scripts --no-audit --no-fund` there failed with `ENOTCACHED` for `zwitch-2.0.4.tgz`. System Node is 18.19.1 while Vite 8 requires Node ^20.19 or >=22.12 and other dependencies require >=24. No dependencies downloaded, scripts executed, backend contacted or existing server touched. Isolated copy may contain partial install; rendered comparison and mocked backend remain unimplemented.

Reference rendering prerequisite: local Remnawave 3.4.11 checkout has no `node_modules` (`test -d node_modules`); its login page depends on backend auth status (`src/pages/auth/login/login.page.tsx`), so a real rendered side-by-side comparison requires installed reference dependencies and a controlled mocked backend. Neither dependencies nor backend were started or downloaded in this check. Source inspection is not rendered visual parity; existing listening servers were not accessed or stopped.

Central scoped broadcast audience comparison: signed central session and temporary SQLite, two branch contexts and three filters (`all`, `trial_lapsed`, `active_purchased`); legacy HTML recipient count matches v2 (branch 1: 1/1/0, branch 2: 2/1/1). `.venv/bin/python -m pytest -q tests/test_react_broadcast_history.py`: 6 passed, 4 warnings. GET does not require CSRF; existing separate validation test covers CSRF and branch scope. No send, worker or live access; counts only, not delivery or visual parity.

Central scoped notification creation: signed central branch-2 context with temporary SQLite compares selected legacy/v2 stored fields including both media sources; branch 1 stays empty. V2 missing CSRF returns 403, stale context 409, with no writes after denials. `.venv/bin/python -m pytest -q tests/test_react_notifications.py`: 11 passed, 4 warnings. No delivery, worker, media fetch or live service; other combinations remain unverified.

Central scoped promo toggle: signed central session with branch-2 link, temporary SQLite and separate legacy/v2 records; both transition active→inactive→active, branch-1 record stays active. V2 missing CSRF 403, stale context 409, foreign record 404, with no change after denials. `.venv/bin/python -m pytest -q tests/test_react_promos.py`: 19 passed, 4 warnings. No redemption, payment, browser or live call; this is one selected scope and operation.

Current users-router route inventory: `tests/test_react_users_route_inventory.py` explicitly maps all 11 legacy method/path operations in `admin/routers/users.py` (users, sync, promos and sales) to existing v2 routes, and fails if that legacy set changes. Current source exposes both sync and link rotation in React; older entries below describing them as disconnected are historical and do not describe this tree. `.venv/bin/python -m pytest -q tests/test_react_users_route_inventory.py tests/test_react_user_operations.py tests/test_react_promos.py`: 29 passed, 4 warnings. Route presence is not proof of UI wiring, full semantic parity, authorization or CSRF; external sync/rotation remain uncertain-effect operations.

User rotation empty response: signed branch session and temporary SQLite with stubbed Remnawave return no URL; legacy and v2 both return 502 without resetting the stored domain. V2 additionally returns no-store and warns outcome is unknown; missing CSRF 403 and stale context 409 cause no stub call. `.venv/bin/python -m pytest -q tests/test_react_user_operations.py`: 10 passed, 4 warnings. Initial test failed because User does not expose subscription_domain; corrected to inspect SQLite. No external request; this cannot determine whether a real remote changed state before an empty response.

Finance boundaries: signed sessions on temporary SQLite compare legacy branch edit and v2 finance saves for both fee and tax at 0% and 100%, with matching stored values. Branch role and central request without CSRF receive 403, and target settings remain unchanged after both denials. `.venv/bin/python -m pytest -q tests/test_react_branch_finance.py`: 5 passed, 4 warnings. No live settings or payment calls; only these boundary combinations were compared.

Payment branch read scope: signed branch session presenting a valid foreign signed link sees only its own synthetic payment in both legacy HTML and v2; invalid signed link returns v2 403. `.venv/bin/python -m pytest -q tests/test_react_payments.py`: 15 passed, 4 warnings. Temporary SQLite, read-only GET with no CSRF requirement, no real payment or live call; other filters/roles not established by this case.

Central global promo creation: actual signed middleware on temporary SQLite confirms legacy and v2 both store new records in branch 1 when no branch is selected; selected fields match, branch 2 unchanged. V2 missing CSRF returns 403 and explicit branch 2 payload returns 409. `.venv/bin/python -m pytest -q tests/test_react_promos.py`: 18 passed, 4 warnings. No claim, payment, browser or live service; this does not prove all global context transitions.

Read-only visual attempt: opening `http://127.0.0.1:8011/admin/new/login` at 390x844 in the available Playwright browser returned page title `Пользователи — VPN Admin`, not the expected login title; a pre-existing browser session may have been present. Browser was closed immediately; no user data inspected, credentials entered or actions performed. This does not confirm backend identity, visual parity or authorized test scope. Desktop comparison not attempted; require user confirmation of target and access before authenticated browsing.

Central scoped promo read comparison: signed central session and temporary SQLite with one synthetic code per branch; legacy HTML and v2 list show branch 2's code and exclude branch 1, invalid signature yields v2 403. `.venv/bin/python -m pytest -q tests/test_react_promos.py`: 17 passed, 4 warnings. Read-only GET; CSRF not applicable, no redemption, browser or live service. Only selected scope and codes compared.

Additional promo types: signed branch session with a foreign signed link and temporary SQLite compares `fixed_price`, `extend_days`, `bonus_days` creation in legacy and v2; selected fields match for one value each, missing CSRF 403 and mismatched branch 409, other branch empty. `.venv/bin/python -m pytest -q tests/test_react_promos.py`: 16 passed, 4 warnings. Stored-data comparison only; no redemption, extension, payment, browser or live call.

Pair form validation: separate pair forms do not inherit the single-source inputs' HTML constraints; both now explicitly reject malformed IDs or non-HTTP(S) URLs before confirmation/request. `cd frontend && npm run build` and `PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH=/home/countgrey/.cache/ms-playwright/chromium-1255/chrome-linux64/chrome npm run test:monitoring-browser` passed; synthetic signed branch 390/1280 checks invalid slot ID and fallback FTP URL cause no PUT, then valid saves/readbacks succeed. Server remains authoritative; not exhaustive URL parser parity, deployed UI or live service.

Local service identification (read-only): `ss -ltnp` and `ps -p 48454 -o pid,user,args` show the process listening on 127.0.0.1:8080 is code-server, not a confirmed vpn-tgbot; no credentials sent. README identifies 127.0.0.1:8011 as a testbot proxy with real configured database/integrations. Unauthenticated GET `/admin/new` there returns 303 to `/admin/new/login`, GET login 200 HTML. This identifies a plausible UI endpoint, not its current backend/build or an authenticated session. No login, database writes, media, messages or other external operations; authenticated check requires a known authorized session/test credentials and assurance of target scope.

Promo boundary browser: synthetic signed branch SessionMiddleware fixture and SQLite in memory at 390/1280 show 100% validation message without a POST, then create 99% via real v2 and display the returned list entry. `cd frontend && PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH=/home/countgrey/.cache/ms-playwright/chromium-1255/chrome-linux64/chrome npm run test:monitoring-browser` passed. No claims, purchases, real database or live service; fixture middleware differs from deployment.

Promo 100% boundary: signed branch session with foreign signed link and temporary SQLite; legacy rejects 100% with 400, v2 with 422, neither branch receives a record. Separate valid 99% payload without CSRF gives 403 and foreign branch payload with token gives 409. `.venv/bin/python -m pytest -q tests/test_react_promos.py`: 13 passed, 4 warnings. No purchase, claim, browser or live call; other inputs and roles not established.

Central scoped promo creation: signed central session on temporary SQLite creates fixed-discount records through legacy and v2 in branch 2 with matching selected fields. V2 missing CSRF 403 and stale branch payload 409, branch 1 untouched. `.venv/bin/python -m pytest -q tests/test_react_promos.py`: 12 passed, 4 warnings. No claim, purchase, browser or live call; only one input combination and role/context covered.

Skip diagnostics: `.venv/bin/python -m pytest -q -rs tests/test_react_design_upload_isolated.py tests/test_monitoring_e2e.py tests/test_monitoring_bundle.py tests/test_tempo_e2e.py tests/test_tracing_real_e2e.py tests/test_tracing_overlay_integration.py tests/test_tracing_self_monitor_e2e.py` returned 10 passed, 7 skipped, 4 warnings. Skips: explicit test FFmpeg binary missing; Prometheus/Alertmanager missing; promtool missing; pinned Collector/Tempo binary variables absent; three Docker E2Es opt-in disabled. `command -v ffmpeg` found none. No binaries downloaded, Docker launched, real media processed or service accessed; skipped tests remain unverified and this does not establish sandbox isolation.

Notification pair browser: fixture signed branch session with SQLite in memory creates a rule with both media fields via the React form and re-reads it through v2 at 390/1280. `cd frontend && PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH=/home/countgrey/.cache/ms-playwright/chromium-1255/chrome-linux64/chrome npm run test:monitoring-browser` passed. Initial attempts failed due to a locator mismatch and an unaccepted confirmation; corrected. Fixture uses SessionMiddleware, no worker, URL fetch or message; this is not live or visual-reference parity.

Notification media pair: signed branch middleware and temporary SQLite compare legacy form and v2 rule creation with both file ID and URL; selected stored media fields match, foreign branch stays empty, v2 missing CSRF returns 403 and stale branch header 409. `.venv/bin/python -m pytest -q tests/test_react_notifications.py`: 10 passed, 4 warnings. Source review of `tasks/background.py` and `admin/routers/notifications.py` shows file ID preferred to URL; this test does not execute delivery or prove browser wiring. No messages or URL fetch.

Full verification after pair implementation: `PYTHONPYCACHEPREFIX=/tmp/opencode/pair-current-compile PYTHON=.venv/bin/python bash ./init.sh` — 1429 passed, 7 skipped, 53 warnings in 200.60s; compilation successful. It started before the central context-switch test was added; that test passed separately. This does not prove live, visual or complete operation/authorization parity.

Pair-write central context switch: signed application middleware and temporary SQLite test both fallback and slot pair endpoints. A branch-1 payload under signed branch 2 is denied without CSRF (403) and with token (409), preserving both branches; correctly scoped writes affect branch 2 only. `.venv/bin/python -m pytest -q tests/test_react_welcome_fallback.py`: 6 passed, 4 warnings. No media delivery, URL fetch, browser or live service access in this test.

Welcome fallback pair now has an explicit React save action with the same validated input policy as the slot pair; existing single-source actions retain replacement semantics. Signed actual-middleware branch test compares legacy fields and checks pair missing CSRF 403, foreign context 409, invalid URL 422 and successful re-read; other branch preserved. `.venv/bin/python -m pytest -q tests/test_react_welcome_fallback.py tests/test_react_design_file_id.py`: 12 passed, 4 warnings. `cd frontend && npm run build` and `PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH=/home/countgrey/.cache/ms-playwright/chromium-1255/chrome-linux64/chrome npm run test:monitoring-browser` passed, including fixture branch pair save and GET at 390/1280. Browser fixture uses SessionMiddleware, not deployed middleware; no media fetch, delivery or live service. Legacy permits a wider set of values than v2 validation.

Media pair browser: signed branch SessionMiddleware fixture with in-memory SQLite saved file ID and URL through actual v2 slot route and re-read them after switching slots at 390/1280. `cd frontend && PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH=/home/countgrey/.cache/ms-playwright/chromium-1255/chrome-linux64/chrome npm run test:monitoring-browser` passed; first run failed due to an incorrect generic-role locator, corrected to an aria-label selector. Library entries stubbed; no external origins. Separately, signed-middleware temporary SQLite comparison confirms legacy welcome fallback stores both fields while v2 file-ID replacement clears URL; missing CSRF 403 and mismatched branch 409 preserve it. `.venv/bin/python -m pytest -q tests/test_react_welcome_fallback.py`: 5 passed, 4 warnings. Pair editing for welcome fallback remains unimplemented; no live access.

Combined design media: legacy accepts both file ID and URL and the bot selects file ID first, without automatic URL fallback on Telegram failure. React now provides explicit pair save for design slots, retaining existing single-source replacement actions. Signed branch temporary SQLite test compares legacy saved fields, verifies missing CSRF 403, foreign context 409, invalid URL 422, foreign branch unchanged, and exercises the real consumer with stubbed Telegram; `.venv/bin/python -m pytest -q tests/test_react_design_file_id.py`: 7 passed, 4 warnings. `cd frontend && npm run build` passed; existing synthetic 390/1280 monitoring-browser suite passed but does not exercise this new form. Only HTTP(S) URLs and validated IDs are accepted; broader legacy input and welcome fallback pair are not covered. No network media fetch or delivery.

Design file ID comparison: signed branch session with foreign signed link and temporary SQLite; legacy explicitly clears the prior URL when setting an animation file ID, v2 does so automatically. Selected type/file ID/URL fields match; v2 missing CSRF 403 and mismatched branch 409 leave the old URL unchanged, foreign branch preserved. `.venv/bin/python -m pytest -q tests/test_react_design_file_id.py`: 6 passed, 4 warnings. Legacy permits specifying both URL and file ID; this test does not claim equivalent behavior for that case. Partial legacy form writes other settings; no media delivered, URL fetched, live service or browser checked.

Monitoring incremental legacy/v2 comparison: signed application middleware and stubbed events confirm identical shared event fields and cursor for one page, with server time on both; v2 excludes a private route and denies branch and central-in-branch requests before reading events. `.venv/bin/python -m pytest -q tests/test_react_monitoring_incremental.py`: 6 passed, 4 warnings. These GETs do not require CSRF. Legacy has a different event field set and React's separate feed/refresh is not identical to the legacy journal; retention loss, live service and visual parity remain unproven.

Current verification: `PYTHONPYCACHEPREFIX=/tmp/opencode/current-parity-compile PYTHON=.venv/bin/python bash ./init.sh` — 1424 passed, 7 skipped, 53 warnings in 191.85s; Python compilation successful. Frontend Node tests separately 24 passed. Skips remain unverified; this does not establish full operation, authorization, rendered visual or live service parity.

Tariff create signed-middleware comparison: central global session on temporary SQLite submits identical decimal-price 47-day tariffs to legacy form and v2, yielding matching fields and active flags in branch 2 while branch 1 has no matching tariff. V2 without CSRF or while central is in signed branch context returns 403 without writes. `.venv/bin/python -m pytest -q tests/test_react_tariff_edit.py`: 7 passed, 4 warnings. No purchase or live data; branch-role denial covered separately, not a complete validation or browser audit.

Design media URL comparison: signed branch session with foreign link and temporary SQLite; legacy design form and v2 URL assignment to separate slots save matching type, URL and cleared file ID. V2 missing CSRF returns 403, foreign payload branch 409; foreign branch URL unchanged. `.venv/bin/python -m pytest -q tests/test_react_design_file_id.py`: 5 passed, 4 warnings. Initial legacy fixture omitted mandatory `design_branch_id` and returned 409; corrected. Legacy partial form also affects other defaults, so comparison is limited to these media fields. No URL fetched, media delivered or live data changed; central role/browser remain unverified in this scenario.

Referral client validation now matches the server's oversized legacy rule: with loaded 40000, unchanged 40000 and in-range 36500 are valid, while 39999 and 40001 are invalid. `cd frontend && npm run build` and synthetic `PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH=/home/countgrey/.cache/ms-playwright/chromium-1255/chrome-linux64/chrome npm run test:monitoring-browser` passed at 390/1280, including separate in-memory branch save/CSRF/context checks. The boundary values were browser validation only, not submitted; no live service.

Referral form post-save browser integration: localhost-only fixture with signed branch cookie and isolated in-memory SQLite loads existing 36501, checks PUT without CSRF 403 and wrong branch context 409, then saves 12 through the form, reads it from v2 GET and confirms 36501 becomes invalid in the form after save. `cd frontend && PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH=/home/countgrey/.cache/ms-playwright/chromium-1255/chrome-linux64/chrome npm run test:monitoring-browser` passed at 390 and 1280. Fixture uses SessionMiddleware and real v2 router, not deployed app middleware; no live data or external calls.

Referral form bound correction: maximum now derives from last loaded or successfully saved values, not the evolving input; existing oversized value remains valid unchanged, while a larger value and a newly oversized normal field trigger native validation. `cd frontend && npm run build` passed; synthetic `PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH=/home/countgrey/.cache/ms-playwright/chromium-1255/chrome-linux64/chrome npm run test:monitoring-browser` passed at 390/1280 with intercepted referral GET. Browser did not submit or exercise updated post-save maximum; backend scope/CSRF behavior unchanged and existing tests described below. No live service access.

Sale audience field comparison: signed branch session with foreign signed link and temporary SQLite; legacy and v2 store matching registration bounds, expired subscription, never-purchased status and empty/all terms. V2 missing CSRF 403 and mismatched branch 409; other branch unchanged. `.venv/bin/python -m pytest -q tests/test_react_sales.py`: 12 passed, 4 warnings. This compares one saved combination, not all audience selection semantics, central role, browser or service behavior; no payment or message.

Sale inactive custom term: signed central session in branch 2 and temporary SQLite with inactive 47-day tariff; legacy and v2 create records with matching selected fields and term, v2 GET lists 47, missing CSRF is 403 and mismatched payload branch is 409; branch 1 remains empty. `.venv/bin/python -m pytest -q tests/test_react_sales.py`: 11 passed, 4 warnings. This confirms saved-data behavior only, not whether purchases should offer inactive tariffs, duplicate selection policy, browser or live service behavior; no payment or external call.

Promo toggle direct legacy/v2 comparison: signed branch session with foreign signed link, separate own promos and temporary SQLite; legacy POST and v2 toggle both transition active→inactive→active, foreign branch promo unchanged. V2 missing CSRF returns 403, mismatched context 409, foreign promo 404. `.venv/bin/python -m pytest -q tests/test_react_promos.py`: 11 passed, 4 warnings. No delete, claim, payment, browser or live service action in this scenario; central role not compared here.

Payment test-branch filter: signed central session in a test branch behaves as branch role via `current_role`; legacy and v2 both show its synthetic payment regardless of `real_only` and v2 returns `central=false`. A signed branch session also sees its own payment. `.venv/bin/python -m pytest -q tests/test_react_payments.py`: 14 passed, 4 warnings. Initial assumption that central role persisted in branch context was incorrect and an attempted behavior change was removed. GET only, temporary SQLite; CSRF not applicable, no real payment.

Branch pricing domain stale-context check extends existing signed central-session test: when a branch-1 form is submitted under branch 2, missing CSRF returns 403 and stale context 409; branch 2's domain and its synthetic user's null domain stay unchanged. With correct branch-2 context, save sets the new branch domain and pins the synthetic user to the old domain. `.venv/bin/python -m pytest -q tests/test_react_global_settings.py tests/test_react_branch_settings.py`: 34 passed, 4 warnings. Temporary SQLite only; no browser or live writes. Legacy form field counterparts and deliberate omission differences remain documented below.

Notification test action: actual signed branch middleware, temporary SQLite and a stubbed delivery verify that a branch administrator presenting a valid foreign branch link cannot test the foreign rule: no CSRF 403, foreign payload context 409, own context/foreign rule 404; own rule reaches only the stub. `.venv/bin/python -m pytest -q tests/test_react_notifications.py`: 9 passed, 4 warnings. No message sent. Local default documented HTTP endpoint `127.0.0.1:8080` returned 401 for unauthenticated GET `/health` and `/admin/new`; service identity and authorized UI remain unverified, no login or branch data requested.

**Correction, current source (2026-11-30):** Earlier entries claiming React MP4 compression is unavailable or disabled are incorrect for the current working tree. `frontend/src/DesignUpload.jsx` exposes the checkbox and `admin/routers/react_design_upload.py` calls legacy `compress_mp4` for valid compressed uploads. The legacy subprocess uses a `file,pipe` protocol whitelist and timeout, but filesystem/network isolation has not been established; this is not evidence of a sandbox. `.venv/bin/python -m pytest -q tests/test_react_design_upload_isolated.py`: 8 passed, 1 skipped, 4 warnings; the real FFmpeg test skipped without `TEST_FFMPEG_BINARY`, while the signed branch/CSRF test uses a stub. No actual compression or live upload was performed. Historical entries below do not describe current behavior.

Referral stale-save concurrency: two SQLite connections on a temporary database; one holds a write transaction replacing legacy 36501 with 12 while the other attempts a stale save including an unrelated setting change. After the first commit, the stale save returns false and both the new 12 and unrelated setting remain intact. `.venv/bin/python -m pytest -q tests/test_react_referrals.py`: 12 passed, 4 warnings. This tests repository lock serialization for this ordering only, not concurrent HTTP sessions or all races; no live data.

Full verification following legacy referral numeric representation fix: `PYTHONPYCACHEPREFIX=/tmp/opencode/referral-format-compile PYTHON=.venv/bin/python bash ./init.sh` — 1416 passed, 7 skipped, 53 warnings in 192.93s; compilation successful. Focused role coverage does not prove concurrency or live behavior.

Referral preservation additionally compares oversized stored values numerically while retaining their exact original string: signed central branch-context synthetic test reads `036501` as 36501, rejects missing CSRF and mismatched context, saves another setting and preserves both the original representation and another branch. `.venv/bin/python -m pytest -q tests/test_react_referrals.py`: 11 passed, 4 warnings. Full init pending; no concurrency or live data tested.

Full verification after referral legacy preservation: `PYTHONPYCACHEPREFIX=/tmp/opencode/referral-preserve-compile PYTHON=.venv/bin/python bash ./init.sh` — 1415 passed, 7 skipped, 53 warnings in 194.53s; Python compilation successful. The focused signed branch and synthetic browser scope described below remains unchanged; this does not prove full role, concurrency or live service parity.

Referral legacy value compatibility: v2 preserves an identical existing value above 36500 while rejecting new/changed oversized values atomically in `BEGIN IMMEDIATE`; other settings can be saved without silently lowering the old value. Signed branch test exercises legacy 36501, CSRF/context rejection, failed mixed update and successful preservation; `.venv/bin/python -m pytest -q tests/test_react_referrals.py` 10 passed, 4 warnings. Frontend build and synthetic 390/1280 browser show a valid legacy value; the browser uses intercepted GET, does not submit. Initial browser fixture had no branch context; replaced with intercepted synthetic response. Full init pending. No live changes; central role/concurrent race not independently exercised.

Referral legacy boundary: signed branch middleware and isolated SQLite confirm legacy accepts 36501 days, v2 GET returns it, but unchanged v2 PUT returns 422. With a valid in-range payload, missing CSRF returns 403 and foreign context returns 409; both branch values remain unchanged. `.venv/bin/python -m pytest -q tests/test_react_referrals.py`: 10 passed, 4 warnings. This characterizes a known bound difference; it does not settle whether to allow or migrate legacy values, and browser behavior was not tested.

Legacy mutation route inventory refreshed using Python AST across `admin/routers/*.py`: 28 decorated legacy POST routes found across auth, branches, design, notifications, payments and users. V2 route listing contains named counterparts for these operation categories, including split branch/design saves and renamed user sync. This is a route-level mapping only: it does not prove matching fields, UI access, role/CSRF behavior or execution parity. Legacy MP4 compression remains intentionally unavailable in v2 pending a verified isolation design; no upload, send, delete, payment or service call was performed.

Custom sale term: signed branch session with foreign link creates matching legacy/v2 synthetic sale fields for an active 47-day branch tariff in temporary SQLite; no sale appears in the other branch. V2 missing CSRF and mismatched payload branch denied. `.venv/bin/python -m pytest -q tests/test_react_sales.py`: 10 passed, 4 warnings. This compares storage only; custom-term purchase flow, inactive/duplicate tariffs, central role and browser remain open. No payment.

Invalid sale term: signed branch session with foreign link on temporary SQLite sends 999-day term to legacy and v2; legacy 400, v2 422, no sale in either branch. V2 missing CSRF 403 and mismatched branch 409. `.venv/bin/python -m pytest -q tests/test_react_sales.py`: 9 passed, 4 warnings. No payment; custom tariff terms, central role and browser are not covered by this scenario.

Invalid welcome HTML: actual signed branch middleware with foreign signed link, temporary SQLite and legacy/v2 writes: both return 400 for unclosed `<b>` and preserve both branches' prior texts. V2 missing CSRF gives 403 and mismatched payload branch gives 409. `.venv/bin/python -m pytest -q tests/test_react_design_texts.py tests/test_react_broadcast_history.py`: 22 passed, 4 warnings. No Telegram send; other invalid HTML, roles and browser not covered.

Broadcast audience signed branch comparison: on temporary SQLite, legacy HTML and v2 audience GET agree for all, trial_lapsed and active_purchased counts (1, 1, 0) despite a valid foreign signed link. `.venv/bin/python -m pytest -q tests/test_react_broadcast_history.py`: 6 passed, 4 warnings. GET requires no CSRF; no send or external calls. Other data/central role and browser parity are not established by this comparison.

Welcome effect ID: signed central branch-context legacy form and v2 endpoint save identical trimmed synthetic numeric effect on separate temporary SQLite branches; missing v2 CSRF and mismatched context rejected. `.venv/bin/python -m pytest -q tests/test_react_design_texts.py`: 15 passed, 4 warnings. Legacy form may update other design fields; Telegram rendering, branch role and browser not checked; no message sent.

Test-branch classification: signed central legacy form and v2 endpoint set test flag on separate temporary SQLite branches; v2 central payment list excludes both synthetic successful payments by default and includes both with real_only=0. V2 branch role and missing CSRF denied. `.venv/bin/python -m pytest -q tests/test_react_branches.py`: 20 passed, 4 warnings. Legacy edits additional fields; this checks v2 payments filter, not statistics or browser. No real payment.

Traffic settings legacy/v2: signed central legacy form and v2 endpoint saved base 10 and 20 GB/device in separate temporary SQLite branches; shared menu placeholder gives 70 GB for three devices in both. V2 branch role and missing CSRF denied. `.venv/bin/python -m pytest -q tests/test_react_branch_traffic.py`: 3 passed, 4 warnings. Legacy form modifies additional fields; this comparison does not cover actual subscriptions, browser or all roles.

Purchase rules legacy/v2: signed central legacy branch form and v2 endpoint saved equal 5 daily rate, 30% extra device and 2% term discount on separate temporary SQLite branches; shared calculator produces equal raw and rounded cost for 30 days/two devices. V2 branch role and missing CSRF denied. `.venv/bin/python -m pytest -q tests/test_react_branch_purchase_rules.py`: 3 passed, 4 warnings. Legacy form also edits other settings; no order/payment, browser or full pricing policy verified.

Branch finance save comparison: signed central legacy form and v2 finance endpoint on separate temporary SQLite branches save equal 3.5% fee and 6% tax; v2 branch role and missing CSRF rejected. `.venv/bin/python -m pytest -q tests/test_react_branch_finance.py`: 3 passed, 4 warnings. Legacy form writes additional settings, so only these two stored fields compared; accounting consumer and browser not covered, no payment executed.

Trial settings consumer: after signed v2 save, synthetic callback invokes a stubbed Remnawave adapter with 7 days, 3 devices and 250 GB; stub returns no link, activation flag resets and no subscription is saved. Telegram response is stubbed. Existing legacy/v2 settings and CSRF/context comparison remains. Initial test assumed trial flag was exposed on User model; corrected to inspect SQLite. `.venv/bin/python -m pytest -q tests/test_react_branch_settings.py tests/test_react_promos.py`: 20 passed, 4 warnings. Success path, branch-role, browser and actual services not covered here.

Trial settings comparison: signed central session on temporary SQLite saves 7 days, 3 devices and 250 GB through legacy branch-1 form and v2 branch-2 settings; saved values match. V2 missing CSRF and stale branch context reject 403/409. `.venv/bin/python -m pytest -q tests/test_react_branch_settings.py`: 10 passed, 4 warnings. Legacy form also saves other settings; this compares only three trial values, not activation, branch-role behavior or browser UI. No subscription created.

Promo creation signed branch comparison: temporary SQLite legacy form and v2 API created separately named percent promos with matching discount, limits, naive expiry, active flag and branch despite foreign signed link. V2 without CSRF denied. `.venv/bin/python -m pytest -q tests/test_react_promos.py`: 10 passed, 4 warnings. No payment or claim; central role, invalid inputs and UI not covered by this comparison.

Subscription open mode: signed middleware central legacy form and v2 API set `miniapp` on separate temporary SQLite branches; v2 denies branch role and missing CSRF. Initial legacy fixture omitted its required branch administrator and got 400; corrected fixture passes. `.venv/bin/python -m pytest -q tests/test_react_branches.py tests/test_react_notifications.py`: 27 passed, 4 warnings. Legacy edits a broader form, so this compares the resulting setting only; consumer/browser and all roles are not established by this test.

Notification creation legacy/v2 comparison: actual signed branch middleware with a foreign signed link creates equivalent synthetic rules in temporary SQLite, including timing, condition, media and trimmed text; foreign branch stays empty and v2 without CSRF is denied. `.venv/bin/python -m pytest -q tests/test_react_notifications.py`: 8 passed, 4 warnings. No delivery attempted. This covers one valid input and branch role, not all validation or central/browser scenarios.

Signed branch exact user ID search: temporary SQLite legacy/v2 comparison with foreign signed link finds own maximum signed 64-bit Telegram ID; v2 `telegram_id_text` preserves exact digits. `.venv/bin/python -m pytest -q tests/test_react_admin_username_search.py`: 9 passed, 4 warnings. An initial misplaced fixture caused two test failures and was moved into the correct test. Read-only GET; browser search and other numeric boundaries remain open.

User search signed branch comparison: existing real signed middleware temporary SQLite test now checks legacy HTML as well as v2 when a branch admin supplies another branch's signed link and all users share a Telegram username. Both return own Telegram ID 101 and exclude foreign 202/203; v2 summary remains scoped. Legacy displays Telegram username instead of fallback Marzban name when present; initial assertion assuming otherwise was corrected. `.venv/bin/python -m pytest -q tests/test_react_admin_username_search.py`: 9 passed, 4 warnings. Read-only GET; CSRF not applicable. Other search patterns and browser remain open.

Valid payout creation comparison: actual signed central middleware, temporary SQLite synthetic equal credits in two branches; legacy form and CSRF-protected v2 each create 12.50 local record with equal date, trimmed note and paid status, leaving each balance 87.50. Missing v2 CSRF rejected. `.venv/bin/python -m pytest -q tests/test_react_payout_idempotency.py tests/test_react_statistics.py`: 17 passed, 4 warnings. No transfer; retry semantics differ and other roles/failures are covered only separately.

Insufficient payout comparison: signed central session temporary SQLite synthetic 50 balance, 60 request: both legacy and v2 reject 400, v2 missing CSRF rejects 403, balance unchanged and no payout record. `.venv/bin/python -m pytest -q tests/test_react_payout_idempotency.py tests/test_react_statistics.py`: 16 passed, 4 warnings. No transfer; concurrent requests and all roles not covered by this comparison.

Future payout date: actual signed middleware temporary SQLite comparison found legacy raised NameError in its rejection path because logger was undefined; added module logger. Legacy now returns 400, v2 returns 422, neither writes; v2 branch role and missing CSRF denied. `.venv/bin/python -m pytest -q tests/test_react_payout_idempotency.py tests/test_react_statistics.py`: 15 passed, 4 warnings. No transfer or live data; other rejection paths and roles not fully reconciled.

Payout insufficient balance: extended signed central v2 synthetic SQLite creation/retry test with a distinct request key and amount above available balance; API returns 400, balance and single existing payout remain unchanged and scoped report contains only that payout. `.venv/bin/python -m pytest -q tests/test_react_payout_idempotency.py tests/test_react_statistics.py`: 14 passed, 4 warnings. No real funds or external calls; concurrent different-key balance contention not established here.

Payout creation to report: actual signed middleware temporary SQLite test now adds synthetic credit, verifies branch/context/missing CSRF denials, creates one central payout, retries the same key (201 then 200, same ID), and reads the single target-branch record through signed statistics. `.venv/bin/python -m pytest -q tests/test_react_payout_idempotency.py tests/test_react_statistics.py`: 14 passed, 4 warnings. This is local bookkeeping only, no transfer; legacy form does not use the v2 idempotency contract. Other failure and concurrency cases are not established by this scenario.

Payout report signed branch comparison: temporary SQLite fixture added boundary and foreign payout records; legacy and v2 show own 17/19 within March and exclude own April 29 and foreign 31 despite foreign signed link. Existing revenue boundaries checked too. `.venv/bin/python -m pytest -q tests/test_react_statistics.py`: 9 passed, 4 warnings. Legacy does not render payout notes; initial test assumption that it did failed and was corrected to compare displayed amounts. Read-only GET; no payout created through service and CSRF not applicable.

Statistics date boundaries: actual signed branch middleware with foreign valid link, synthetic SQLite payments and legacy/v2 GET shows own revenue 34 from March 1 00:00 and March 31 23:59:59, excluding April 1 and foreign branch. `.venv/bin/python -m pytest -q tests/test_react_statistics.py`: 9 passed, 4 warnings. Read-only GET; CSRF not applicable; timezone interpretation, central role and browser remain open.

Payment pagination bounds: signed branch-admin temporary SQLite test with foreign signed link confirms page 999 clamps to scoped final page, and page 0 / unsupported size 11 return 422. `.venv/bin/python -m pytest -q tests/test_react_payments.py`: 13 passed, 4 warnings. Legacy list is not paginated by this v2 parameter; GET is read-only and CSRF does not apply. Concurrent changes and browser recovery remain untested.

Payment pagination scope: signed branch-admin middleware test with a foreign valid signed link and 12 synthetic payments per branch confirms page size 10 returns 10+2 own rows, total 12, no duplicates or foreign IDs. `.venv/bin/python -m pytest -q tests/test_react_payments.py`: 13 passed, 4 warnings. Read-only GET; no CSRF applicable, real payments or external calls. Dynamic pagination under concurrent changes and central roles remain open.

Payment filter signed-branch comparison: actual signed middleware branch-admin test presenting another branch's valid signed link now compares legacy HTML with v2 for all four show-unsuccessful/show-zero combinations on own successful paid and pending zero synthetic records. Both exclude the foreign branch and agree in these cases. `.venv/bin/python -m pytest -q tests/test_react_payments.py`: 12 passed, 4 warnings. Read-only GET needs no CSRF; this does not cover every status, central role or browser. No real payments.

Tariff valid-create comparison: isolated temporary SQLite central SessionMiddleware fixture posts identical 47-day finite decimal values to legacy form and CSRF-protected v2 API. Both create active records with identical days, price, cost, devices and traffic. `.venv/bin/python -m pytest -q tests/test_react_tariff_edit.py`: 6 passed, 4 warnings. This comparison does not use production signed middleware (separate existing signed v2 test covers selected role/CSRF denials), supported-term order creation, edge validations or browser rendering.

Term discount plus sale: existing signed branch v2 sale creation test now follows actual calculator and combined preview on temporary SQLite. A configured 25% term discount gives 45 from 60, then the created 20% sale gives 36 for matching 30 days; a 90-day sale lookup leaves the supplied 45 unchanged. CSRF, stale context and branch scope denials retained. `.venv/bin/python -m pytest -q tests/test_react_sales.py tests/test_database_features.py`: 24 passed, 5 warnings. No payment or message; claims and other pricing combinations remain open.

Existing promo claim on toggle: signed scoped v2 temporary SQLite test creates a synthetic fixed-5 claim before disabling. Shared preview changes 100→95 while enabled, returns no active claim while disabled, and again returns 95 when re-enabled. Initial assertion expecting the disabled claim to remain active failed; repository explicitly filters inactive codes. `.venv/bin/python -m pytest -q tests/test_react_promos.py tests/test_services.py`: 24 passed, 4 warnings. No payment or message; concurrent changes and already-created payment snapshots remain unverified.

Promo toggle consumer: signed branch-session temporary SQLite test now follows v2 toggle through shared `available_promo`: enabled code available, disabled rejected, re-enabled available; other branch remains enabled. Existing foreign signed-link, CSRF and stale context denials retained. `.venv/bin/python -m pytest -q tests/test_react_promos.py tests/test_services.py`: 24 passed, 4 warnings. No message, claim or payment; existing claims after disable are not covered.

Per-term retail discount: legacy pricing form and v2 expose the same discount setting. Signed branch-session temporary SQLite test rejects missing CSRF and foreign context; after setting 30-day discount to 25%, actual calculator price changes 60→45 while other branch stays 60 and 14-day price stays 28. `.venv/bin/python -m pytest -q tests/test_react_branch_settings.py tests/test_admin_keyboards_bot.py`: 37 passed, 4 warnings. No order or external call; combined promotions and complete roles remain open.

Term visibility limitation: signed v2 term-disable test now sends synthetic `calc_pay` callback for disabled 30-day term to the shared calculator handler. It reaches the mocked payment-menu handler despite the hidden button. This is not a demonstrated React-specific difference; no actual payment is made, and downstream provider/activation behavior is not tested. Focused `.venv/bin/python -m pytest -q tests/test_react_branch_settings.py tests/test_admin_keyboards_bot.py`: 36 passed, 4 warnings. Policy for stale/forged callbacks remains unresolved.

Term visibility: legacy and v2 expose the same term-active settings. Signed branch-session temporary SQLite test disables 30 days, verifies missing CSRF and stale branch context denials, and checks the actual calculator keyboard hides that term only for the target branch while preserving 14 days. Sales helpers mocked; no Telegram call. `.venv/bin/python -m pytest -q tests/test_react_branch_settings.py tests/test_admin_keyboards_bot.py`: 36 passed, 4 warnings. This checks keyboard visibility, not forged callback rejection or all-terms-disabled behavior.

Per-term rounding: legacy pricing form and v2 expose the same 30-day round-to-9 setting. Signed branch session temporary SQLite test rejects missing CSRF and stale branch context, then verifies actual calculator changes 60 to 69 for 30 days while another branch remains 60 and the 14-day price stays 28. `.venv/bin/python -m pytest -q tests/test_react_branch_settings.py tests/test_admin_keyboards_bot.py`: 35 passed, 4 warnings. No order, message or external call; other rounding combinations and complete role parity remain open.

Branch traffic order snapshot: extended signed central v2 update test into actual Stars order creation on temporary SQLite. After saving base 10 and 20 per device, a three-device pending order stores 70 GB in target branch, while previous assertions retain other branch settings and role/CSRF denials. Invoice and promotion preview mocked; no external calls or activation. `.venv/bin/python -m pytest -q tests/test_react_branch_traffic.py tests/test_react_preview.py`: 5 passed, 4 warnings. This does not establish activation or complete authorization parity.

Duplicate supported-duration order: temporary SQLite characterization uses the seeded 30-day tariffs plus another, deactivates the first returned row, and follows calculator callback into actual Stars order creation with invoice and promotion preview mocked. Pending payment retains inactive tariff ID; synthetic rate settings calculate 60 RUB and mocked invoice 30 Stars independently of tariff price. This does not cover promotions, activation, Telegram or end-to-end paymethod callback. `.venv/bin/python -m pytest -q tests/test_react_tariff_edit.py`: 5 passed, 4 warnings. Selection policy remains unresolved.

Duplicate tariff durations: legacy and v2 creation both call the same repository and allow duplicates. Signed v2 temporary SQLite characterization creates two same-duration tariffs, deactivates the first returned row through v2, and confirms calculator callback nevertheless passes that inactive row to mocked payment-menu handler. The query orders only by days, so tie order is not guaranteed; this behavior is shared downstream, not a proven migration difference. Test uses 47 days to avoid seeded fixtures and does not exercise actual order creation (payment callback only accepts supported durations). No payment or message. `.venv/bin/python -m pytest -q tests/test_react_tariff_edit.py`: 4 passed, 4 warnings. Selection policy, downstream pricing and remediation remain open.

Tariff creation: signed central v2 creation test now exercises the actual calculator callback on temporary SQLite and verifies it passes the newly created unique-duration tariff ID to a mocked payment-menu handler. Existing CSRF and role denials and other-branch isolation remain covered. `.venv/bin/python -m pytest -q tests/test_react_tariff_edit.py`: 3 passed, 4 warnings. Duplicate durations, downstream order pricing and full parity are not established; no payment or message sent.

CryptoBot accounting recipient: legacy and v2 edit the shared recipient setting.
Extended signed central middleware temporary SQLite test snapshots the v2 value
into a synthetic succeeded payment using the same `funds_recipient` helper as
order creation. After setting changes back, payment retains `branch` and payout
balance is -70 for a 200 amount/70 cost example; other branch remains central.
`.venv/bin/python -m pytest -q tests/test_react_payment_recipient.py
tests/test_branch_payment_methods.py`: 6 passed, 4 warnings. No provider call or
real payment; this does not test full order callback or all financial cases.

Stars rate: legacy and v2 write the same rate used by `quote_stars` during
payment creation. Signed middleware temporary SQLite test now passes each stored
branch rate to the actual pricing function: 100 RUB at 2.1250 yields 48 Stars,
while the unchanged other branch at 1.5 yields 67. Role and CSRF denials remain
covered. `.venv/bin/python -m pytest -q tests/test_react_branch_stars_rate.py
tests/test_telegram_stars.py`: 8 passed, 4 warnings. No invoice or real payment;
this test does not exercise the invoice callback end-to-end.

Stars payment method availability: legacy branch editor and v2 save the shared
enabled flag. Extended signed-middleware temporary SQLite test through actual
payment-method keyboard: central authorized enable with valid synthetic rate
shows Stars only in the target branch; branch-admin, branch-context central and
missing CSRF denials remain covered. Message edit mocked, no order or payment.
`.venv/bin/python -m pytest -q tests/test_react_branch_payment_enabled.py
tests/test_payment_design.py`: 5 passed, 4 warnings. Other methods, actual
payment and complete authorization parity remain unverified.

Test notification: legacy and v2 invoke the same delivery formatter. Signed
branch-session temporary SQLite test now reaches that formatter with Bot and
media send mocked: CSRF, branch context and foreign rule denials occur before
send; valid request expands three variables, escapes rule name, preserves
button text/color, branch and recipient, and closes the synthetic bot session.
`.venv/bin/python -m pytest -q tests/test_react_notifications.py
tests/test_notification_media_scope.py`: 12 passed, 4 warnings. No Telegram or
external delivery; client rendering and all roles are not established.

Notification creation and candidate selection: legacy and React create active
rules; neither offers a status toggle. Signed middleware temporary SQLite test
checks missing/invalid CSRF, stale context and a branch admin's foreign signed
link, then creates a three-day never-purchased rule and confirms the actual
candidate query selects only the matching own-branch synthetic user. No worker
or send executed. `.venv/bin/python -m pytest -q tests/test_react_notifications.py
tests/test_notification_media_scope.py`: 11 passed, 4 warnings. Other timing
modes, delivery and complete authorization remain open.

Referral account callback now honors the branch enabled flag when displaying
rewards, consistent with the reply menu; stored day values remain unchanged.
Signed v2 temporary SQLite test covers missing CSRF, stale context, disabled and
re-enabled display and another branch setting; answers mocked. `.venv/bin/python
-m pytest -q tests/test_react_referrals.py tests/test_handlers_and_webhooks.py`:
18 passed, 4 warnings. This does not establish all roles or client rendering.

Referral disable flag: legacy and React expose the same setting, but purchase
activation previously granted bonuses even when disabled. Activation now skips
purchase bonuses when the referred user's branch is disabled. Signed scoped v2
temporary SQLite synthetic-payment test checks enabled and disabled, repeat
processing and another branch; remote grant and notifications mocked. Disabled
purchase leaves referral bonus flag unset, so a later distinct purchase after
re-enabling may still award it. Focused referrals/payment/provisioning suite:
51 passed, 26 warnings. No real payment or external call.

Referral purchase gate follow-up: temporary SQLite signed v2/handler test now
also confirms a pending synthetic payment does not unlock the link, a succeeded
payment does, and another branch bot does not expose the first branch user.
`.venv/bin/python -m pytest -q tests/test_react_referrals.py
tests/test_handlers_and_webhooks.py`: 16 passed, 4 warnings. Message answers are
mocked; no real payments. Full init for the handler fix remains outstanding.

Referral purchase gate: direct standard reply-button handler previously exposed
the referral link despite `referral_require_purchase`; callback and generic
dispatcher already checked it. Handler now resolves user in bot branch and
enforces the setting. Signed v2 temporary SQLite test checks CSRF/stale context,
enabled denial and disabled link, preserving another branch; answers mocked.
`.venv/bin/python -m pytest -q tests/test_react_referrals.py
tests/test_handlers_and_webhooks.py`: 16 passed, 4 warnings. Purchased-user and
other roles not exhaustively checked; no messages or payments.

Purchase referral days: legacy and v2 store the same owner/invited keys read by
payment activation. Signed session temporary SQLite test saves 11/5 days after
CSRF and stale context denials, processes a synthetically confirmed Telegram
order, verifies mocked remote bonus calls and repeat payment idempotency, and
preserves another branch's setting. Notifications and remote calls are mocked;
no real payment. `.venv/bin/python -m pytest -q tests/test_react_referrals.py`:
6 passed, 4 warnings. Other roles and failure/recovery scenarios remain open.

First-connect referral downstream: signed session v2 update on temporary SQLite
followed by signed synthetic Remnawave webhook uses 9 owner and 4 invited days;
repeat event does not regrant, other branch setting remains unchanged. Remote
grant is mocked and Telegram bot construction forbidden. `.venv/bin/python -m
pytest -q tests/test_react_referrals.py`: 5 passed, 4 warnings. This is not a
real remote grant or complete referral role and purchase-bonus coverage.

Referral settings: legacy and v2 use the same six branch settings; first-connect
webhook source reads the configured owner/invited connection days. Signed session
temporary SQLite test verifies a branch admin presenting a foreign signed link
sees own settings, missing/invalid CSRF and stale branch header deny writes, and
an authorized update leaves the other branch untouched. Focused command
`.venv/bin/python -m pytest -q tests/test_react_referrals.py
tests/test_referral_claim_sqlite.py`: 11 passed, 9 warnings. This does not connect
the v2 write to a simulated webhook grant, nor establish all roles or purchase
bonus behavior; no live changes, messages or external calls.

Support contact button color was also saved by both editors but ignored by the
handler. The handler now applies allowed styles and falls back for other values.
Signed temporary SQLite test checks missing/invalid CSRF, foreign branch and
invalid color denial, own save/reset, preserved other branch and support URL;
send mocked. `.venv/bin/python -m pytest -q
tests/test_support_layout_characterization.py tests/test_react_design_texts.py`:
18 passed, 4 warnings. Telegram client rendering not checked.

Support layout now reaches the bot handler through the common validated layout
reader, with malformed data falling back to the support button. Both legacy and
v2 allow only that single button, so there is currently no observable alternative
arrangement. Signed temporary SQLite test covers missing/invalid CSRF, foreign
payload, invalid rows and own save; handler reads the saved setting and another
branch remains unchanged. Mocked send; `.venv/bin/python -m pytest -q
tests/test_support_layout_characterization.py tests/test_react_reply_layout.py`:
65 passed, 4 warnings. No Telegram or live data access.

Support contact caption: both editors expose `support_contact_button`, but the
handler previously ignored it. The handler now renders the stored caption and
branch variables, retaining the previous fallback for an empty stored value.
Signed-middleware temporary SQLite test covers CSRF and foreign-branch denial,
own save, v2 default reset and the handler keyboard with the send mocked:
`.venv/bin/python -m pytest -q tests/test_support_layout_characterization.py
tests/test_react_design_texts.py` — 16 passed, 4 warnings. Support layout itself
still has no identified consumer; no Telegram message was sent.

Tariff button emoji: legacy and React use `tariff_button_emoji_id`. The
signed-middleware temporary SQLite test now verifies missing/invalid CSRF,
foreign payload rejection, and successful save and clearing through the actual
reply keyboard, with the other branch unchanged. Pricing helpers stubbed;
`.venv/bin/python -m pytest -q tests/test_react_design_button_emoji.py`:
3 passed, 4 warnings. Telegram ID validity and client rendering not checked.

Reply button color: legacy and React store the same `tariff_button_color`
setting. Signed-middleware temporary SQLite test denies missing/invalid CSRF,
foreign context and invalid color, then verifies actual reply-keyboard `success`
style and empty-value default, preserving another branch's `danger`. Pricing
helpers stubbed; no message sent. `.venv/bin/python -m pytest -q
tests/test_react_design_texts.py tests/test_admin_keyboards_bot.py`: 42 passed,
4 warnings. Other buttons, Telegram client rendering and complete roles remain open.

Input placeholder: legacy and React write the same setting; a signed-middleware
temporary SQLite test now also renders the actual reply keyboard after a scoped
write. Variables expand for the owning branch; an empty stored value falls back
to the branch name in the keyboard. React now explains this fallback. Focused
placeholder tests: 2 passed, 4 warnings; frontend build and synthetic 390/1280
browser suite passed, though the new explanatory text was not specifically
asserted there. Pricing helpers were stubbed; no message or live write.

Reply-menu layout: legacy editor and React v2 use the shared `reply_menu_layout`
setting. Signed-middleware temporary SQLite test verifies missing/invalid CSRF
and foreign branch payload denial, then renders changed rows through the actual
reply keyboard while another branch keeps its default order. Pricing helpers
stubbed; no message sent. `.venv/bin/python -m pytest -q
tests/test_react_reply_layout.py`: 62 passed, 4 warnings. Other layout consumers
and complete role or browser parity are not established by this test.

Reply button caption: legacy design editor and React edit the shared
`tariff_button` setting. New signed-middleware temporary SQLite test verifies
missing/invalid CSRF and foreign branch payload denial, then renders the actual
reply keyboard with `Offer {devices}` → `Offer 3` for the owning branch while
the other branch remains unchanged. Pricing helpers stubbed, no message sent.
`.venv/bin/python -m pytest -q tests/test_react_design_texts.py
tests/test_react_design_inventory.py`: 15 passed, 4 warnings. This covers one
caption and one role, not complete design or Telegram parity.

Promo expiry follow-up: legacy can store timezone-aware expiry values, and the
shared redemption check previously raised TypeError when comparing them to
naive local time. Such values now fail closed with the existing invalid-expiry
message, without changing stored data or assuming a timezone. Regression test
first reproduced two TypeErrors for Z/offset; `.venv/bin/python -m pytest -q
tests/test_services.py tests/test_react_promos.py` after fix: 24 passed, 4 warnings.
Existing v2 signed branch/CSRF checks remain; no Telegram message or live data.
No automatic migration or timezone interpretation is provided.

Branch traffic rules: legacy editor and React expose the same base/per-device
settings, and v2 is central-global-only with CSRF. Extended signed-middleware
temporary SQLite test through the actual reply-keyboard template consumer: for
three devices target output changes from 23 to 70 GB after valid save, while
the other branch remains 23 GB. Pricing helpers stubbed; no Telegram send or
subscription activation. `.venv/bin/python -m pytest -q
tests/test_react_branch_traffic.py tests/test_react_preview.py`: 5 passed,
4 warnings. Other consumers and complete authorization parity remain open.

Branch purchase rules: legacy editor and React v2 write the same three settings;
the React editor sends those values to the scoped central-only endpoint. Extended
the actual signed-middleware temporary SQLite test to pass saved values through
`keyboards.calculate_subscription`: target raw cost 195 and discounted cost 82,
other branch unchanged. Existing test checks branch/central-context denial and
invalid CSRF. `.venv/bin/python -m pytest -q tests/test_react_branch_purchase_rules.py
tests/test_branch_procurement.py`: 6 passed, 4 warnings. No purchase or external
call; selected parameters only, not complete financial or role parity.

Sale creation audience reconciliation: legacy form and React expose subscription,
purchase and tariff-term filters; the v2 API persists them for the shared sale
matching logic. Signed-middleware temporary SQLite test verifies branch-admin
CSRF and foreign-context rejection, then actual 30-day/never-purchased discount
matching, 90-day and foreign-branch exclusion, and exclusion after a synthetic
successful payment record. `.venv/bin/python -m pytest -q tests/test_react_sales.py
tests/test_database_features.py`: 24 passed, 5 warnings. No payment or external
operation; other audience combinations, browser and complete role parity remain open.

Promo creation expiry: legacy and React forms use local datetime input; v2 previously
also accepted ISO timestamps with timezone, incompatible with the naive local
comparison in `services/promotions.py`. V2 now rejects timezone-aware values;
signed-middleware temporary SQLite test covers CSRF, foreign branch context,
rejection of Z/offset, and valid local expiry through actual availability check.
`.venv/bin/python -m pytest -q tests/test_react_promos.py tests/test_services.py`:
21 passed, 4 warnings. Existing records and legacy writes are not repaired; no
live mutation or complete role/expiry audit.

Promo deletion reconciliation: legacy `/admin/promocodes/{id}/delete` and React
delete action both exist; React sends CSRF and list branch context to the v2
DELETE endpoint. Actual signed-middleware test with temporary SQLite verifies
missing/invalid CSRF, stale context and foreign promo denial, and deletion of
only the branch administrator's own synthetic promo even with another branch's
signed link. `.venv/bin/python -m pytest -q tests/test_react_promos.py`: 8 passed,
4 warnings. No live deletion; other roles and full parity remain unverified.

Users metrics now form one four-card row at the supplied 1280px reference
width and one column at 390px. Build and synthetic desktop/mobile grid checks
passed. Four local metrics and the breakpoint are not a verbatim copy of the
five-metric upstream grid; no full visual parity claim.

Users summary now precedes the retained operation warning and controls,
aligning its ordering more closely with the supplied Remnawave screenshot.
Build and synthetic 390/1280 ordering checks passed. Content still differs;
this is not a full visual parity claim.

User-provided rendered Remnawave screenshots show a metrics-first users page;
the local extra visible page header was removed while retaining a semantic
visually hidden heading. Build and synthetic 390/1280 browser passed. Local
warning banners and content remain different; mobile warning was not copied,
so this is not a full visual parity claim.

Payment pagination toolbar adopts Remnawave users-table bottom surface;
build and synthetic desktop/mobile surface/width checks passed. No pagination
logic changes, live data or rendered-upstream comparison.

Login now uses a centered local brand mark/title and button glyph inspired by
Remnawave's login layout. Build and synthetic 390/1280 login checks passed;
authentication behavior was not changed and rendered-upstream comparison was
not conducted in this step.

Payment statuses now use Remnawave-inspired soft badges and local decorative
icons, preserving existing status mapping and labels. Build and synthetic
390/1280 three-status browser checks passed; no live payment or rendered
upstream comparison.

Payments and statistics loading states now use an accessible, reduced-motion
aware Remnawave-inspired shimmer. Build and synthetic 390/1280 delayed payment
checks passed; statistics loading and rendered upstream remain separately
unverified. No business logic or live data changes.

Empty sales and promo tables now use a centered Remnawave-inspired empty-state
component with local text and icons. Build and synthetic 390/1280 promo
empty/non-empty checks passed; sales empty state and rendered upstream have not
been separately compared. No operation changes.

Payment history now uses a reusable static table title adapted from
Remnawave CardTitle; existing controls and data remain unchanged. Build and
synthetic 390/1280 browser title/icon/viewport checks passed; no rendered
upstream comparison or live payment operation.

Central finance cards now adapt Remnawave MetricCardShared icon/text layout
and surface using local icons; values remain wrapped and readable. Frontend
build and synthetic 390/1280 browser passed. No live data or business logic
changes and no rendered-upstream parity claim.

Shared page header now adapts Remnawave's wrapping content/actions layout;
sales uses it for its existing scoped branch badge. Build and existing
synthetic 390/1280 browser passed; no dedicated long-label or rendered-upstream
comparison, no operation changes.

Remnawave-inspired PageHeader card now covers eight additional sections with
local descriptions; attribution updated. Frontend build and existing synthetic
desktop/mobile browser passed. This is a visual adaptation, not proof of
rendered upstream parity or migration of a new operation.

Maintenance change now marks state unconfirmed and blocks another change in
the mounted component after dispatched failure. Synthetic desktop/mobile PUT
abort, build and global settings role/CSRF suite (24 passed) succeeded. This
guard is not durable across navigation or clients, and reading state cannot
prove a previous write has finished. No live operation.

Global notification interval cannot be edited while saving, avoiding a saved
message next to a newer unsaved draft. Synthetic central desktop/mobile held
CSRF-bearing PUT, build and global settings suite (24 passed) succeeded; no
live write, deployed check or cross-tab guarantee.

Central signed-branch sale deletion now has actual-middleware synthetic SQLite
coverage for missing/invalid CSRF, stale context, cross-branch denial and
authorized selected-branch-only deletion: sales suite 7 passed, 4 warnings.
No live mutation or new browser verification; this does not establish full
role or operation parity.

Current full `PYTHONPYCACHEPREFIX=/tmp/opencode/vpn-current-compile
PYTHON=.venv/bin/python bash ./init.sh` completed: 1370 passed, 7 skipped,
53 warnings, Python compilation complete. Historical referrals branch-selection
gap below is already addressed by current `branch_context_required` handling;
other 403 responses retain an access-denied message. No new browser, live-service
or sandbox verification in this pass.

Manual media refresh failure no longer falsely claims a file was uploaded;
synthetic 390/1280 503/retry, build and selected signed assignment scope/CSRF
tests (2 passed) succeeded. No live check or new legacy operation.

Refreshing media clears a selection absent from the resulting same-branch
list. Synthetic desktop/mobile and signed assignment scope/CSRF tests passed;
deployed read-only refresh GET 200 at 390/1280. This does not cover all
cross-tab races or prove full media parity.

Media library now offers a scoped read-only refresh after an uncertain upload;
synthetic 390/1280, build and media scope/CSRF tests (20 passed) succeeded.
Refresh does not guarantee an earlier upload has finished. Separately, denying
FFmpeg execute in the synthetic sandbox stopped it with no output; the sandbox
is not integrated or fully verified.

Media upload now warns that a dispatched failed request may have saved a file,
and separately reports successful upload followed by failed list refresh.
Synthetic desktop/mobile abort test, build and upload scope/CSRF suite (8
passed) succeeded; retry is not durably fenced. Synthetic sandbox seccomp
rule-add failure aborted with no output; broader isolation remains unproven.

An injected seccomp-load failure stopped the synthetic FFmpeg launcher with no
output; other failures remain unverified. Actual signed-middleware media-slot
assignment now checks foreign context, missing/invalid CSRF and own-only write;
two selected tests passed. No live write or runtime sandbox integration.

Synthetic Landlock denied one symlink from an allowed directory to an outside
fixture; this is not full sandbox verification. Signed middleware file-ID
media configuration now tests foreign link/payload and absent/invalid CSRF,
then own-only write; focused suite 4 passed, 4 warnings. No runtime change.

Synthetic FFmpeg prototype ran with host-specific individually allowed shared
libraries, denying `/usr/lib` enumeration and outside hostname. Initial late
libseccomp loading failed closed; preloading allowed the transcode. Dependency
discovery, dynamic loading, syscall/FD coverage and deployment remain open.
Signed media URL test also verifies invalid CSRF preserves both branches;
focused suite 3 passed, 4 warnings. No runtime change or live media.

Synthetic Landlock library allowlist allows enumeration of `/usr/lib`, a broad
read surface requiring narrower design; no secret exposure was demonstrated.
Actual signed-middleware media configuration GET verifies a branch admin with
foreign link sees own settings and invalid link is denied; selected media
scope/CSRF suites 11 passed, 1 deselected, 4 warnings. No runtime change.

One injected sandbox setup failure (missing Landlock path) aborted the
synthetic FFmpeg launcher with no output; this is not comprehensive fail-closed
verification. Central signed-branch synthetic media upload now checks valid
own-context success along with missing CSRF, stale context and invalid link;
two selected upload tests passed. No runtime change or live upload.

Synthetic expanded seccomp filter denied io_uring_setup and socket after exec;
FFmpeg still transcoded a synthetic MP4 under Landlock and the expanded filter.
This is not an integrated or complete sandbox; fail-closed deployment, other
syscalls and resource/library exposure remain unverified.

Synthetic sandbox probe verified close_range closes FD 4096 and a forked child
inherits UDP socket denial. io_uring_setup remained allowed; no io_uring network
operation or bypass was tested. This remains an incomplete prototype, not an
application safeguard or evidence of complete isolation.

Synthetic libseccomp probe denied tested TCP/UDP/Unix/socketpair creation and
closed a fixture FD in range 3..1023; combined Landlock/seccomp FFmpeg transcode
succeeded. This is not production-ready isolation: high FDs, syscall bypasses,
library access, descendants and deployment compatibility remain unverified.

Further synthetic Landlock boundary probe found inherited FDs still readable,
Unix pathname socket connect and UDP loopback send allowed. Fresh outside-file
open was denied and RLIMIT_FSIZE blocked excess writes. This rules out treating
the prior prototype as full network/FD isolation; application unchanged.

Synthetic local FFmpeg transcode under Landlock and process resource limits
succeeded; outside-file access denied and a separate TCP loopback bind/connect
probe was denied. Not a complete sandbox: UDP/Unix sockets, library-directory
access, inherited FDs, process containment, effective limits and deployment
compatibility remain open. No runtime integration or actual media processing.

Landlock feasibility probe on current kernel reported ABI 4. A forked
synthetic process could read/write only its temporary directory and was denied
an outside file (exit 0). This is not an FFmpeg sandbox: runtime libraries,
network, inherited descriptors, resource limits, bypasses and other deployment
environments remain untested. Compression behavior was not changed.

Design upload now prevents simultaneous same-component submissions via a
synchronous guard. Synthetic desktop/mobile intercepted upload asserts one
CSRF-bearing request; build and isolated upload suite passed. This is not
cross-tab idempotency or FFmpeg isolation; no actual upload was performed.

Compressed upload now has a synthetic signed-middleware authorization test:
foreign payload and missing CSRF are rejected before the stub compressor runs;
own branch succeeds in temporary storage. One focused test passed. This does
not test or establish filesystem/network isolation of host FFmpeg.

Sales now prevents same-turn duplicate mutation dispatch with a synchronous
ref. Synthetic 390/1280 checks one scoped CSRF POST for two submits; sales
scope/CSRF suite 6 passed, build passed. Deployed signed-branch sales GET and
form checked read-only at both widths; no writes. Cross-tab/server idempotency
and in-flight completion remain unresolved.

Unconfirmed sale deletion now triggers the existing list-review fence; synthetic
desktop/mobile intercepted DELETE verifies the warning and disabled action.
Sales scope/CSRF suite 6 passed. This is not durable idempotency and cannot
prove an earlier request has finished. No live deletion or live check.

After a failed promo-list refresh, a successful refresh clears its stale load
error while retaining mutation warnings. Synthetic browser 390/1280, frontend
build and existing promo scope/CSRF suite (7 passed) passed. No API change.

Promo creation now distinguishes the specific duplicate 409 from uncertain
outcomes; synthetic desktop/mobile verifies the draft remains editable and a
503 still remains uncertain. Existing isolated promo tests 7 passed, including
duplicate isolation and CSRF. No live write or new legacy operation.

Central signed-branch referrals identity now has actual middleware coverage:
correct identity, no-store, absent context and invalid signature; focused
login/referrals suites 6 passed, 4 warnings. No operation added; legacy-only
MP4 compression remains blocked on isolation and safe external access.

Promo form now rejects percentage >=100 before sending, showing legacy's
specific validation message rather than treating server rejection as an
uncertain outcome. Synthetic 390/1280 verified no POST; existing promo
scope/CSRF tests 7 passed. This does not establish complete promo parity.

Promo initial load now has a read-only retry after failure; synthetic 503 then
success passes at 390/1280. Build and existing promo scope/CSRF suite (7 passed)
passed. This is recovery behavior, not a newly ported legacy operation; live
verification and complete role coverage remain open.

Deployed test-service signed-branch read-only check confirms sales GET 200 and
its scoped branch name matches the badge at 390/1280. No branch-entry POST or
sale mutation was performed; full role and visual parity remain unverified.

Sales now displays the effective scoped branch name as legacy does, using an
additive GET field and a soft badge. Signed middleware test confirms a branch
administrator with another branch's signed link sees their own branch name;
sales suite 6 passed, 4 warnings, with existing CSRF and isolation checks.
Build and synthetic 390/1280 browser passed; no live mutation or live check.

Payout selection comparison now parses actual legacy HTML and matches its IDs
to React API on synthetic regular/own/test branches; focused statistics and
payout tests: 13 passed, 4 warnings. Deployed authenticated read-only UI/API
both returned zero eligible choices at 390/1280; no live payout attempted and
the nonempty deployed case remains unverified.

Legacy payout form excludes own/test branches; React now obtains separate
central `payout_branches` from the same branch list and exclusion rules instead
of using report rows. An old server without this field yields no selectable
branches, while pending retry remains available. Focused statistics/payout
tests: 13 passed, 4 warnings; frontend build and intercepted synthetic selector
checks at 390/1280 passed. No live payout or live check; write authorization
and existing transactional validation remain separate from this UI selection.

Synthetic desktop/mobile browser now verifies an SSE event without batch-end
is discarded and retry retains the previous cursor (33). On the deployed test
service an authenticated read-only stream request with maximum cursor returned
503 at both sizes, so live SSE has not been verified. Full init with a temporary
Python cache completed: 1366 passed, 7 skipped, 53 warnings, compilation passed.
No functional legacy gap was closed in this step.

React opt-in monitoring feed now consumes finite SSE batches, validates event
IDs and batch completion, resumes from the committed cursor and stops for
manual retry on errors. Focused signed middleware tests: 5 passed, 4 warnings;
frontend build and synthetic 390/1280 monitoring browser runner passed,
including retry after 503 with preserved cursor. No live monitoring check;
retention, all connection races and full SSE parity remain unproven.

First-stage v2 SSE endpoint now returns a finite batch of up to 50 redacted
events, validates Last-Event-ID and checks central/global scope on each
connection. Synthetic signed-middleware suite: 5 passed, 4 warnings via
`.venv/bin/python -m pytest -q tests/test_react_monitoring_incremental.py`.
That initial endpoint-only phase has since been followed by the client work
above; retention loss and live deployment are not verified, and reconnect
does not revoke signed cookies.

Entries below are chronological and may describe superseded states. Current
source exposes user synchronization and subscription-link replacement via
`frontend/src/main.jsx` and `admin/routers/react_admin.py`; their legacy-backed
external operations still have uncertain outcomes and no cross-writer fencing.
`frontend/src/DesignUpload.jsx` also exposes optional MP4 compression, subject
to server FFmpeg availability; the host execution is not sandboxed. Earlier
claims below that these operations are unavailable describe older states.

Legacy `admin/routers/monitoring.py`
streams indefinitely after an initial authorization check; React uses the
separate finite-batch v2 SSE endpoint. Do not point React at the legacy stream
as a drop-in replacement. Complete reconnection and retention semantics remain
unverified.
Neither visual nor complete functional parity is established.

Tariff validation gap follow-up: actual signed middleware synthetic creation test rejects string `NaN`, `Infinity` and `-Infinity` for price/cost with 422 and unchanged tariffs in both branches; existing role and CSRF assertions remain. `.venv/bin/python -m pytest -q tests/test_react_tariff_edit.py`: 3 passed, 4 warnings. Legacy restrictions differ; numeric non-standard JSON, browser and mixed-version behavior not established. No live changes.

Promo toggle: existing simplified-session legacy/React CRUD coverage supplemented by actual signed-middleware synthetic branch-admin test with foreign signed link, missing/invalid CSRF, stale context and foreign promo; valid own toggle preserves foreign promo. `.venv/bin/python -m pytest -q tests/test_react_promos.py`: 7 passed, 4 warnings. No live mutation; complete role audit remains open.

Sale deletion: actual signed middleware synthetic SQLite test covers branch admin with foreign signed link, missing/invalid CSRF, stale context and another branch's sale; authorized deletion removes only own sale. `.venv/bin/python -m pytest -q tests/test_react_sales.py`: 6 passed, 4 warnings. No live deletion; other roles remain unverified.

Sale creation: legacy/React date parity and simplified branch/CSRF coverage existed; added actual signed middleware synthetic SQLite coverage for a branch admin with a foreign signed link, missing/invalid CSRF, foreign payload and valid own-branch creation. `.venv/bin/python -m pytest -q tests/test_react_sales.py`: 5 passed, 4 warnings. No live changes; not a complete sales role audit.

Data-driven navigation mapping adapted from Remnawave mobile navigation into `AdminNavigation.jsx`, preserving local actions and legacy link; attribution updated. Build, synthetic browser and deployed read-only navigation to payments passed 390/1280. Upstream grouping/router/Menubar not ported; full init predates change.

Upstream shared table body-color surface extended to content table scroll regions; source attribution updated. Build, synthetic 390/1280 browser and deployed read-only payment table computed style checks passed. Data and actions unchanged; full data table parity not established, full init predates CSS change.

Upstream shared table CardSection body-color surface adapted to user-table scroll area; source attribution updated. Frontend build, synthetic 390/1280 browser and deployed read-only computed surface checks passed; sorting/actions retained. Other tables and full upstream data table not adapted; full init predates CSS edit.

Adapted upstream Fieldset surface to native visible form groups, preserving semantic disable wrappers; source attribution updated. Build and synthetic browser 390/1280 verified computed sales fieldset colors/radius. Deployed read-only sales page and CSS rule checked at both widths; rendered fieldset requires branch context and was not inspected live. Full init predates change.

Remnawave mobile section-title accent adapted to existing navigation; navigation scroll area labelled and keyboard-focusable, existing items and handlers retained. Build, synthetic 390/1280 browser and deployed read-only checks passed; attribution updated. Full init predates change; upstream grouping and full visual parity not implemented.

Remnawave 3.4.11 soft color resolver and badge defaults adapted to Mantine 7, with fallback for missing palettes; provenance updated. Resolver smoke, frontend build and synthetic 390/1280 browser passed; deployed read-only users screens loaded with existing explicit badge variants. Soft variant currently unused; full init predates change and full visual parity remains unproven.

Adapted Remnawave 3.4.11 desktop/mobile navigation active styling to existing NavLinks (source CSS documented in THIRD_PARTY_REMNAWAVE.md). Frontend build, synthetic browser and deployed authenticated read-only checks passed at 390/1280; active mobile gradient and desktop 2px underline verified. Full upstream navigation components and visual parity not established; full init predates CSS change.

Remnawave source-based design priority: 3.4.11 compact/sidebar layout dimensions and mobile surface adapted with current navigation; additional button/input defaults integrated in Mantine 7. Source attribution and license details in THIRD_PARTY_REMNAWAVE.md. Build and synthetic browser 390/1280 passed; deployed read-only navigation checked both sizes. Upstream resolver/full components and visual parity remain incomplete; full init predates changes. In-flight payment exact-ID fix also finished (12 focused tests and browser mock).

User list now displays additive exact Telegram ID text from API, avoiding JavaScript numeric rounding while preserving old numeric field. Focused central/branch and user-operation tests 14 passed, build and synthetic browser 390/1280 passed; deployed read-only users GET 200 with new field. Other screens remain unaudited for ID precision; full init predates change.

Full init after notification exact-ID change: 1362 passed, 6 skipped, 53 warnings in 274.09s; compilation complete. Exact command in progress.md; frontend build and browser checks ran separately. Complete parity and license compliance remain unproven.

Deployed backend reload for exact notification ID verified by child process timestamp and safe denied requests: maximum decimal string without CSRF returned 403, out-of-range string 422; unauthenticated valid string returned 401. No message sent. Full init after change running (command in progress.md); awaits completion.

Notification test recipient now uses decimal strings up to 2^63-1, validated and converted exactly server-side; existing integer clients remain supported. Synthetic branch/context, CSRF, exact conversion and mocked browser tests passed at 390/1280; frontend build passed. Deployed read-only JS contains new limit; backend deployment/reload not verified. No actual delivery. Full init predates this change.

Notification test recipient UI rejects noncanonical, zero and unsafe JS integer IDs rather than silently rounding them to another recipient. This deliberately does not provide full legacy support for IDs above 9007199254740991; API unchanged. Build, synthetic browser 390/1280 with mocked delivery and 10 focused API/media tests passed; deployed read-only JS guard and global-context 403 verified. Full init predates UI change; no real message sent.

Branch edit technical fields compared: bot username/link, Remnawave tag, external squad UUID, shop ID and support username map to React technical API; bot token and shop key use separate writes. Focused technical tests passed (2); signed middleware tests include branch, central branch-context and missing CSRF denial, plus secret preservation. Legacy combines more settings in one form, so combined-save parity is not established. No new browser or deployed verification in this step.

Legacy branch editing includes numerous technical and payment settings; React has separate edit actions, so its misleading legacy-only guidance was corrected while retaining the legacy link. Build, synthetic 390/1280 browser and 21 focused branch/tariff tests passed; deployed JS and branch GET checked read-only. This does not establish field-by-field parity; full init predates this text change.

Full init after tariff race and CSS edits completed: 1362 passed, 6 skipped, 53 warnings in 281.56s; Python compilation complete. Exact command in progress.md; separate frontend and synthetic browser checks passed. This is not proof of complete parity or license compliance.

React tariff list selection now discards stale success/error responses when another branch is selected; delayed branch-1 and immediate branch-2 synthetic intercepted responses checked at 390/1280, frontend build passed. Deployed read-only page/JS/tariff GET 200. This does not establish cross-tab fencing or all branch-operation race safety; no live mutation.

Legacy branch tariff create/delete and React equivalents compared; React also offers edit, validates ownership/bounds, and requires central global context with CSRF for writes. Focused tariff/branch tests 21 passed. Deployed read-only branch list and tariff GET returned 200; branch 1 has 6076 tariffs, with performance not measured. No mutation or new desktop/mobile test; full parity remains unproven.

Source-level statistics section reconciliation confirms React represents legacy central finance/distribution/leaderboard/funnel/payouts and branch finance/funnel/promo/referrals/payouts; focused statistics tests 7 passed, 4 warnings. No newly identified missing operation, browser or deployed check in this step; this is not complete numerical, role or visual parity.

Remnawave Card background/border adapted to existing bordered content Paper, no fade animation; attribution updated. Frontend build and synthetic 390/1280 browser verified computed colors and existing workflows. Deployed read-only login, page/CSS and promos GET succeeded; minified CSS rule verified. Full init predates this CSS edit; license obligations remain unresolved.

Native promo-form inputs/selects/textareas use the adapted upstream-derived Mantine palette and medium radius without replacing HTML semantics; visible keyboard focus retained. Frontend build and synthetic 390/1280 browser passed, including promo input computed style, focus and existing CSRF workflows. Full init predates CSS edit; legal review remains open.

Full init after theme adaptation: 1362 passed, 6 skipped, 53 warnings in 267.39s; compilation complete (exact command in progress.md). Frontend/browser tests ran separately. This does not prove visual/functional parity or license compliance.

Owner authorized copying upstream: reference commit `20fabab0d788af97273d646614c6b9980f6f29d1` theme and common defaults adapted to Mantine 7 in `frontend/src/theme.js`. Current shell, breakpoint and focus behavior retained; custom resolver not ported. Provenance and legal caveats in `THIRD_PARTY_REMNAWAVE.md`, verbatim upstream license in `licenses/remnawave-frontend-LICENCE`. Frontend build and synthetic 390/1280 browser passed; deployed read-only login 200 and cyan primary token verified. Full init running. Full parity and legal compliance not established.

Stable 1280x800 reference and deployed React login screenshots captured read-only after both reference inputs loaded and progress indicator disappeared. Username fields had identical x=436, width=408 and height=36, with y≈351; React retains its own title, explanatory text and legacy link. Button presentation still differs. No upstream code or branding copied and no credentials submitted; this comparison does not establish full visual parity.

Actual reference/mobile and React login screenshots compared; React independently centers its own borderless login form and adds Mantine password visibility toggle while retaining CSRF/login and legacy link. Frontend build, synthetic 390/1280 browser and deployed read-only toggle/link checks passed; reference desktop screenshot was during loading, so stable desktop parity not established. No upstream component copied; full init predates UI edit.

Upstream source reference: test UI version label `3.4.11`, upstream tag [`3.4.11`](https://github.com/remnawave/frontend/tree/3.4.11) at `20fabab0d788af97273d646614c6b9980f6f29d1` declares package version 3.4.11. This matches the label, not a deployed binary hash. Upstream uses Mantine 9.5.2 and React ^19.2.8 versus local Mantine 7.17.8 and React 18.3.1. Theme, table/input defaults and layout source reviewed; no upstream source copied. Package declares AGPL-3.0-only; tagged `LICENCE` has unusual 2025 version-date/copyright header, and complete upstream tree has no NOTICE-named file. No tracked project license found; compatibility and actual obligations require owner/legal review, not an assertion of incompatibility or compliance. No new visual integration or desktop/mobile comparison in this step.

Fresh authorized reference login redirected to `/dashboard` at 1280x800; automated link extraction exposed no navigation labels, so no new equivalent-screen or mobile comparison was established. Reference data was not changed. This probe does not establish parity.

Focused observability skip check: 2 passed, 6 skipped (`pytest -q -rs` command in progress.md). Reasons were missing Prometheus/Alertmanager, missing promtool, unspecified pinned Collector/Tempo binaries, and three unset Docker test opt-ins. These are default skip reasons; Docker availability was not rechecked. This does not establish UI, functional or permissions parity.

Selected source comparison of legacy notification rules and React found corresponding create fields, media selection, list, test and delete controls; React warns that new rules are active. No equivalent Remnawave page was established, no new viewport or role/CSRF audit was performed, and this comparison alone does not prove parity. No messages or settings were changed.

Referral initial-load errors now offer retry while explicit missing-branch response still offers branch selection. Frontend build and synthetic 390/1280 browser (intercepted 503 followed by successful read) passed; deployed read-only page/asset and expected missing-context response checked. No live settings write; no confirmed equivalent reference referral section, visual parity remains open.

Current full init with explicit TEST_FFMPEG_BINARY after recent UI changes completed: 1362 passed, 6 skipped, 53 warnings in 274.09s; compilation complete. This includes synthetic real-FFmpeg upload; it does not prove full visual or permission parity.

Legacy payment statuses use pills; React now renders success/failed/other status badges. Build, synthetic intercepted 390/1280 browser and deployed read-only JS/payments GET passed. Remnawave table status styling is analogous; no directly equivalent payment registry confirmed, so visual parity is not established.

Legacy statistics finance summary and Remnawave dashboard card pattern compared; React finance summary now uses responsive four-card layout, preserving calculations. Build and synthetic 390/1280 browser passed; deployed asset and statistics GET returned 200. Reference dashboard is not an equivalent financial report; visual parity remains unproven.

Legacy users and Remnawave mobile users compared: React now shows a nonblocking horizontal-scroll hint on mobile rather than reference's blocking modal. Build and synthetic 390/1280 browser passed; deployed service login 204, page and JS asset 200, hint present. Not full visual parity; full init predates UI edit.

Deployment documentation now describes FFMPEG_BINARY and persistent/transient systemd setup. Test unit itself is transient; a permanent drop-in alone does not restore it after reboot. No autostart or polling lifecycle change was made; owner service-creation mechanism remains needed for persistent dev deployment.

Deployed test service verified: runtime service-only FFmpeg drop-in and authorized restart yielded active single main.py process; synthetic branch 1 compressed upload 201, media GET 200 (1585 bytes, MP4 signature). Synthetic `4e92a76664774779bfc9c5e656c38b3d.mp4` retained; no payment/message/delete. Runtime drop-in does not survive reboot, so persistent deployment config remains to be arranged; FFmpeg runs unisolated by owner instruction.

Deployed test service synthetic compressed MP4 upload reached endpoint after authorized branch entry but returned 503 FFmpeg unavailable; service process FFMPEG_BINARY unset and PATH lacks ffmpeg. No media published. Service-specific process configuration and restart are needed; binary exists. No .env, real payment, message or deletion was changed.

Actual signed app middleware and FFmpeg full React upload tested on temporary SQLite/media: missing CSRF 403, wrong branch 409 without publication, valid generated MP4 compressed and served. Focused opt-in test 1 passed, 7 deselected, 4 warnings (`TEST_FFMPEG_BINARY` command in progress.md); in-process ASGI only, no deployed service or external data touched.

Owner authorized host FFmpeg without sandbox. React optional MP4 upload compression now reuses legacy compression with branch/CSRF, size, timeout and shared process-local concurrency controls. `FFMPEG_BINARY` optionally selects executable; configured at process deployment, no `.env` changed. Real FFmpeg compressed generated synthetic video; 17 focused media tests and synthetic intercepted 390/1280 browser passed; frontend build passed. FFmpeg runs unisolated with file protocol access, a known risk. Reference Users desktop/mobile inspected; React summary displayed as responsive cards. Full init completed: 1361 passed, 6 skipped, 53 warnings; compilation complete. Visual parity not established.

Direct chroot check as UID 1001 (`chroot / /usr/bin/true`) returned Operation not permitted; this mechanism cannot establish media isolation in the current permissions. Reference Users read-only screenshot capture was started; completion pending.

Stable authenticated reference dashboard and synthetic React users screenshots captured at 1280/390; different content prevents a full visual parity claim. Native content selects styled to dark shell with keyboard focus; frontend build and synthetic 390/1280 browser passed. FFmpeg exists; chroot/setpriv/prlimit availability alone is not verified media isolation. MP4 remains disabled.

Correction: user-supplied FFmpeg executable runs (n9.0.1); prior statement that FFmpeg was unavailable is incorrect. Legacy compression uses file protocol without verified filesystem/network isolation; React compression remains disabled pending isolation, not absent FFmpeg. Authorized reference login and Disclaimer acceptance succeeded. Desktop active navigation cyan underline added; frontend build and synthetic 390/1280 browser passed. Reference mobile screenshot during transition is insufficient for parity; further visual comparison required.

User authorized accepting reference Disclaimer; fresh reference visit instead redirects to login. Login screen captured at 1280x844 and 390x844; internal visual comparison needs reference-specific credentials or authenticated session. Recheck found no ffmpeg in PATH or searched local directories, Docker socket denied, systemd user bus unavailable; this does not exclude all possible sandboxes. No reference data changed.

Desktop navigation now runs horizontally below the header, informed by the partially visible Remnawave reference; mobile burger remains. Frontend build and synthetic 390/1280 browser passed. Disclaimer not accepted and visual parity not established. Full init after this change completed: 1360 passed, 6 skipped, 53 warnings; compilation complete. MP4 compression remains blocked on FFmpeg and verified sandbox.

Synthetic intercepted browser regression at 390/1280 confirms a javascript: rotation response is not rendered as a clickable open link. The value remains visible/copyable; this verifies link activation filtering only, not full URL trust. No real rotation/navigation or runtime change.

Combined targeted recent synthetic user-operation and branch-permission regression: 47 passed, 4 warnings (exact pytest command in progress.md). Latest UI build and intercepted 390/1280 browser passed separately. No real external operations; neither this selection nor the prior full init establishes a complete permissions audit or live-service parity.

Rotation result now offers legacy-style open action for parseable HTTP(S) URLs without credentials, using noopener/noreferrer; build and intercepted synthetic 390/1280 browser checked href and rel without clicking. No real rotation or external navigation; URL syntax does not establish destination trust. Full init predates UI edit.

React sync and rotation treat invalid JSON or malformed success payload as unknown outcome and advise checking before retry. Build and synthetic intercepted 390/1280 browser passed (malformed sync JSON and rotation object). No real operation; does not establish safe retry, URL authenticity, or cross-writer coordination. Full init predates UI change.

React sync result now warns that errors may leave partial changes and advises checking before retrying, without parsing localized legacy counts. Build and intercepted synthetic 390/1280 browser passed; legacy partial failure focused test 1 passed, 8 deselected. No real sync; warnings do not provide atomicity, safe retry or writer coordination. MP4 sandbox and reference Disclaimer remain open.

Synthetic SQLite React sync remote-fetch timeout through actual legacy handler returns 502 unknown/no-store rather than a stale session success notice; stub called once. Focused test 1 passed, 8 deselected, 4 warnings. No remote call; failure occurs before processing users, not evidence of atomicity or safe retry after later failures.

Synthetic SQLite React sync test through actual legacy handler with one valid and one malformed fixture reports one update and one error; successful subscription persists and the failed record's user remains without subscription. Focused test 1 passed, 7 deselected, 4 warnings. No external calls. This confirms partial non-atomic side effects; it does not prove safe retry or remote reconciliation.

Legacy branch editor exposes name/slug. Actual signed middleware synthetic SQLite identity test denies foreign-link branch, central branch context and invalid CSRF without mutation; valid central edit preserves other branch, synthetic secret and unrelated setting. Identity selection 2 passed, 16 deselected, 4 warnings. No live changes; selected coverage only.

Legacy branch form exposes own_branch/test_branch classification flags. Actual signed-middleware synthetic SQLite test of React counterpart denies foreign-link branch, central branch context and missing CSRF without changes; valid central sets both flags only on target. Classification selection 2 passed, 15 deselected, 4 warnings. No live changes; does not establish complete financial/report parity or audit.

Extended existing actual signed-middleware SQLite open-mode test: a branch administrator with another branch's valid signed link and valid own-session CSRF is denied, both branch settings unchanged. Open-mode selection 2 passed, 14 deselected, 4 warnings. No external operation; selected role coverage only.

Actual signed middleware synthetic SQLite Crypto Pay network test denies foreign-link branch, central branch context and missing CSRF before mutation; valid central edit changes target branch only. Crypto network suite 2 passed, 4 warnings. No live payment/settings or external call; selected coverage only.

Actual signed middleware synthetic SQLite admin-account creation test denies foreign-link branch, central branch context and missing CSRF before creation; valid central request creates a synthetic account without echoing its password. Focused test 1 passed, 14 deselected, 4 warnings; no real credentials or external calls, selected coverage only.

The six previously skipped integration cases comprise monitoring E2E (Prometheus and Alertmanager binaries), PromQL rules (promtool), Tempo E2E (pinned Collector and Tempo binaries), and three explicitly opted-in local Docker tracing E2Es. Earlier environment checks found the binaries unavailable and Docker socket access denied. No rerun or container launch in this review; these are unverified integrations, not failures or proof of runtime parity.

Actual signed middleware synthetic SQLite branch-technical test denies foreign-link branch read/write, central branch-context write and missing CSRF; valid central edit preserves other branch and synthetic secret fields. Technical selection: 2 passed, 14 deselected, 4 warnings. No live credentials or external calls; selected authorization coverage only.

Actual signed middleware synthetic SQLite Stars-rate test denies foreign-link branch, central branch context and missing CSRF without mutation; valid central edit changes only target branch. Stars-rate suite 2 passed, 4 warnings. No real payment or external call; selected coverage only.

Actual signed middleware synthetic SQLite purchase-rules test denies foreign-link branch, central branch context and invalid CSRF without mutation; valid global central update leaves other branch and global rate unchanged. Purchase rules suite 2 passed, 4 warnings; no live change, selected coverage only. MP4 requires available FFmpeg, verified filesystem/network/process isolation and resource limits, and a mixed-version plan; current environment cannot verify these.

MP4 sandbox feasibility probe: ffmpeg, bwrap, firejail and podman are absent from PATH; `unshare --user --map-root-user --mount --net true` fails writing uid_map with Operation not permitted even though the user namespace sysctl reads 1. Docker socket was previously inaccessible; systemd-run is present but not verified as a sandbox. No files processed and compression remains unimplemented.

Actual signed middleware synthetic SQLite traffic-limit test denies foreign-link branch, central branch context and invalid CSRF without mutation; valid global central updates both limits only on target branch. Traffic suite 2 passed, 4 warnings. No live data or external operation; selected authorization coverage only.

Actual signed middleware synthetic SQLite test covers branch-admin password update: foreign-link branch, central branch context and missing CSRF denied before mutation; authorized central changes only target password, preserves usernames and does not echo synthetic secret. Password suite 2 passed, 4 warnings. No session revocation or complete role audit established.

Actual signed middleware synthetic SQLite test covers branch administrator username: foreign-link branch, central branch context and invalid CSRF are denied without mutation; valid central rename preserves password hashes and other branch. Username suite 4 passed, 4 warnings. Synthetic credentials only; selected coverage, not a full audit.

Synthetic SQLite test through actual signed middleware covers finance settings: foreign-link branch admin, central branch context and invalid CSRF are denied; valid central update affects only target branch. Finance suite 2 passed, 4 warnings. No real finance change or external operation; selected coverage only.

Actual signed middleware synthetic SQLite test covers Telegram Stars payment-method toggle: branch administrator with foreign link, central in branch context and global central without CSRF denied; valid central update affects only target branch. Payment-enabled suite 2 passed, 4 warnings. No real settings/payment changed; selected method and role scenarios only.

Actual signed middleware with synthetic SQLite now covers CryptoBot recipient edits: branch admin presenting foreign link, central in branch context and central missing CSRF denied; valid central update changes only targeted branch. Recipient suite 2 passed, 4 warnings. No payment or external call; other methods and full authorization audit not established.

Synthetic SQLite test through actual signed middleware denies payout record creation by branch admin presenting foreign branch link, central in signed branch context, and global central without CSRF; payout table remains empty. Payout suite: 5 passed, 4 warnings. This is selected authorization coverage, not a full audit; no real payout or external action.

Synthetic actual-middleware central sync test denies valid branch-context link and invalid signature before invoking remote fetch stub; user operations suite 7 passed, 4 warnings. This is selected authorization coverage only, no external operation or runtime change.

Signed-middleware synthetic SQLite coverage for user operations: a branch administrator presenting another branch's valid link cannot rotate that branch's user or run sync; missing CSRF and mismatched context are rejected before the remote stub, and own-branch rotation reaches the stub. User operations tests: 6 passed, 4 warnings. This is selected coverage, not a complete permissions audit; no external calls.

Full init after users UI busy guards completed: 1341 passed, 6 skipped, 53 warnings; compilation complete. Build and intercepted desktop/mobile browser tests passed separately. No external operation or bot polling initiated.

Users local guard now also holds while a deletion is in flight; sync and rotation buttons are disabled. Build and synthetic desktop/mobile browser passed with a held intercepted DELETE returning 503; first browser run used an incorrect exact alert selector and timed out, corrected run passed. No deletion reached API; no cross-tab/process guarantee; full init predates UI edit.

Users UI disables deletion during sync/rotation, checks a synchronous local guard, and shows an in-flight status. Build and synthetic browser 390/1280 passed with sync intercepted and held; delete and rotation buttons were disabled. No real operation was performed. A deletion already in progress, other tabs, legacy/bot writers and remote uncertainty remain outside this guard; full init predates UI change.

Full init after React sync, link rotation and navigation-clearing changes completed: 1341 passed, 6 skipped, 53 warnings; compilation complete. Prior focused synthetic user-operation tests, frontend build and desktop/mobile browser passed; `init.sh` does not run frontend browser tests. Real operations remain untested.

Users now clears the displayed replacement link on navigation away and ignores completion from an operation started before navigation. Build and synthetic intercepted browser at 390/1280 verified link disappears after leaving and returning; late response guard was not independently exercised. This does not cancel the remote call, remove copied clipboard data, or protect other tabs.

Read-only test-service recheck: React login page visible, central login POST returned 204; GET new UI, session, users, branches and statistics returned 200, design media without branch context returned 403 and monitoring health returned 503. No response records captured or mutations beyond login. These statuses do not identify deployment version or diagnose 403/503, and do not verify new operations or branch context.

Synthetic SQLite integration now checks missing remote rotation response: React returns 502 unknown/no-store and preserves the previous local domain; operation tests 4 passed, 4 warnings. The remote may nevertheless have rotated the link; this does not make retry safe. No external call or runtime change.

Synthetic in-memory SQLite test now exercises React sync through the actual legacy handler with a stubbed remote user stream: missing CSRF blocks the fetch, central/global valid POST imports one synthetic user and subscription with expected limits and reports one update; a referral renewal stub is not called. User operation tests: 3 passed, 4 warnings. No live call, bonus, concurrency or uncertain-outcome verification; known legacy risks remain.

Read-only reference revisit reached the Remnawave dashboard behind a blocking Disclaimer. The modal was not accepted; partially visible horizontal navigation and cards do not establish visual parity. Further interactive reference inspection requires a user decision about accepting the terms. No live write or application change occurred.

React replacement endpoint now has a synthetic in-memory SQLite integration test through the actual shared legacy helper: a stubbed remote returns a fixture URL, the prior user domain is reset and the branch domain is used. User operations tests: 2 passed, 4 warnings. No real remote request; ambiguity and concurrency remain. MP4 remains blocked on verified FFmpeg sandbox, rather than reusing the legacy file-protocol path for untrusted input.

Replacement link result now offers copying, with a manual fallback when clipboard access fails; synthetic 390/1280 browser verified the exact fixture link using a stubbed clipboard and intercepted rotation POST. Build passed; OS clipboard and real rotation not exercised. Existing uncertain-result and mixed-writer risks remain.

Full init after statistics duration change completed: 1339 passed, 6 skipped, 53 warnings; compilation complete. Frontend/browser tests run separately. Legacy SSE source still checks scope before an unbounded stream and emits a broader representation; React incremental GET rechecks central/global scope on each request and uses a narrower allowlist. No stream was invoked or added; existing SSE/reconnect/session limitations remain.

Statistics now shows the inclusive day count of the loaded report, corresponding to legacy's period indicator, calculated from the API response rather than editable inputs. Node date tests (2 passed), statistics API tests (7 passed), build and synthetic actual-app central browser 390/1280 passed; browser checked 30-day default, three-day leap period and unchanged report label after draft edit. Read-only display, no CSRF/write or financial calculation change; branch browser, live service and visual parity are not covered; full init predates edit.

Synthetic browser 390/1280 now checks group classification scope and truncation warning together, intercepting the synthetic API response to set truncated and child_count 101. Monitoring browser runner passed. This does not exercise actual 101-row grouping through the browser or add an operation; no runtime or payment setting changed. Branch editor source comparison in this pass found no additional confirmed safe operation.

Full init after group-state wording and media fallback browser test completed: 1339 passed, 6 skipped, 53 warnings; compilation complete; frontend browser tests are separate. Legacy referral form GET/POST source comparison shows React counterparts for both boolean and four day fields and saving; React's previously tested day upper bound differs from legacy. This is not a complete permission, consumer or functional parity audit; no runtime change or referral write in this review.

Mixed-version media label fallback checked in actual synthetic app at 390/1280 by removing slot_labels from intercepted scoped GET: welcome_text renders its raw key, trial_text retains its hardcoded label, and selecting trial_text issues a successful configuration GET. Corrected browser run passed after initial timing and incorrect trial expectation failures. No actual older server, media write, runtime change or complete compatibility claim. Source comparison of statistics leaderboard, funnel and payouts found counterparts for listed fields, not exhaustive financial parity.

Group state is now labelled as based on displayed events, alongside the existing truncation warning. Frontend build and synthetic browser 390/1280 passed with label assertion; group API tests 2 passed, 4 warnings. Truncated group was not separately checked in the browser; no server or CSRF change, full init predates UI edit. This clarifies a limitation rather than adding a legacy operation.

Full init after grouped-monitoring status change completed: 1339 passed, 6 skipped, 53 warnings; compilation complete. Focused group role/privacy tests, build and synthetic desktop/mobile browser passed; these do not establish complete parity.

Grouped monitoring headings now show the highest-priority legacy state computed with `monitoring.event_state` from returned children; API returns classification and label, not raw `result` or `error_type`. Synthetic SQLite group tests (2 passed) checked an error group and role/redaction cases; build and synthetic actual-API browser at 390/1280 showed a successful group. This discloses the classification itself, not proof of complete privacy or classification parity; no CSRF is needed for GET, no live monitoring accessed, and full init predates change.

Full init after monitoring group operation change completed: 1339 passed, 6 skipped, 53 warnings; compilation complete. Previous synthetic group role/privacy tests, frontend build and desktop/mobile browser passed; they do not establish complete migration or visual parity.

React grouped-monitoring heading now shows the first returned child's explicit operation, or `Операция не указана`, without using the legacy group field that can fall back to route. Synthetic SQLite role/privacy tests (2 passed) cover explicit operation, absent operation with private route, denied roles and route/metadata omission. Build and synthetic actual-API browser 390/1280 passed, showing operation without the fixture group route. This preserves existing exposure of child operation, not a guarantee that arbitrary operation values contain no sensitive data; GET has no CSRF, no external service was contacted, and full init predates change.

Full init after grouped parent-span change completed: 1339 passed, 6 skipped, 53 warnings; compilation complete. Legacy group heading includes `group.operation`; `observability.group_event_rows` sets it from raw `operation` or, if missing, raw `route`. V2 currently excludes this group field and routes, so directly exposing it could undo route redaction. Safe explicit-operation representation and privacy tests are needed before porting this display. Source review only, no monitoring request or runtime change in this pass.

Legacy grouped-event child rows expose parent span; React now includes `parent_span_id` in central-only grouped GET and displays it, retaining the route/metadata exclusion and an absent-value fallback. Synthetic SQLite group tests: 2 passed, 4 warnings (anonymous, branch and central-with-branch denied, central allowed, private fields excluded). Build and actual synthetic API browser 390/1280 passed displaying fixture parent. Read-only GET needs no CSRF; no live traces or external network checks, full init predates change.

Full init after monitoring timeseries retry and referral-preservation test completed: 1339 passed, 6 skipped, 53 warnings; compilation complete. Source comparison of legacy notification creation form and React found counterparts for name, offset, timing, condition, button text/color, media type/file ID/URL and message. Both accept check_interval with nonzero offset, but notification candidate selection uses it only at zero; React labels that restriction. This is not complete behavioral, security or browser parity; no notification was created or sent.

Monitoring timeseries now offers explicit retry of the current query after failure and ignores aborted success/error. Build and synthetic actual-app browser 390/1280 passed with first GET 503, retry success and unchanged default period/bucket; incremental polling had not started. Existing timeseries API test passed (1 passed, 4 warnings); initial mistyped pytest filename collected zero tests. Read-only UI recovery, not a new legacy operation, server/CSRF change, live monitoring check or full race proof; late JSON behavior was not separately exercised and full init predates this change. Source review corrected an initial suspicion: `observability.timeseries` generates zero-filled intervals, so equal horizontal spacing is appropriate for its normal response.

Branch pricing source comparison: legacy form does not include `referral_enabled`, but its POST writes `0` when omitted; React pricing PUT leaves it unchanged. Synthetic two-branch SQLite test confirms missing React CSRF rejects, valid React save preserves the enabled flag, and a deliberately partial legacy POST on the other branch resets it; focused test plus prior traffic comparison: 2 passed, 4 deselected, 4 warnings. The full normal legacy form was not submitted in this test. This is a destructive legacy omission side effect intentionally not replicated, not a new React operation; no live data changed and full init predates the test.

Media list API now adds existing `DESIGN_MEDIA_SLOTS` labels in `slot_labels`, preserving `slots`; React displays labels with unchanged keys, preserving the special trial-success wording and falling back to raw keys if labels are absent. Scoped synthetic GET test passed for anonymous, central global, branch and central branch context (1 passed, 10 deselected); build and synthetic actual-app browser 390/1280 passed checking welcome/trial labels and trial configuration GET. No media mutation or CSRF change; fallback against an older server and full visual parity remain unverified. Full init completed: 1338 passed, 6 skipped, 53 warnings; Python compilation complete.

The media selector now labels `trial_text` as `Успешная пробная подписка (trial_text)`, matching the legacy editor's trial-success mapping while preserving the slot key. Synthetic actual-app browser at 390/1280 confirmed the previous raw-only label and, after build, the new label, unchanged selected value and successful configuration GET. No media assignment or API/authorization change; no visual-parity or Telegram-delivery claim. Build passed with Mantine `use client` warnings; full init predates this UI change.

Field-family source review: legacy and v2 share text/effect key lists, media slots and emoji maps; React renders editors for texts/effects, button caption/color/emoji, extra and term emoji, placeholder, media slots and layouts. Legacy associates the trial-success message with `trial_text` media, while React presents raw slot keys; usability of this mapping remains untested. Existing source-inventory tests cover button keys and layout defaults, not complete UI wiring or actual Telegram consumers. Focused inventory, emoji and text suites: 19 passed, 4 warnings. No runtime change, media operation or message sent; no complete field, security or visual parity established.

Route-level reconciliation of `admin/routers/design.py` identifies legacy upload, direct read, library, editor GET and editor POST, with counterparts recorded in the React inventory except optional MP4 compression. Legacy upload invokes FFmpeg on supplied MP4 when compression is requested; previously documented isolation and mixed-version blockers remain. This does not establish field-level or end-to-end parity. No media was uploaded or processed in this pass.

Local monitoring trace source comparison: legacy response includes `trace_id` and top-level `incomplete`, `partial_trace`, `non_telegram_operation`, `trace_type`; v2 returns `items`, `bottleneck` and `tempo`, with classification within `bottleneck`. React renders summary and incomplete warning. This is an API shape difference, not proof of missing UI functionality or semantic parity; consumer compatibility remains to be assessed. No monitoring request or external call was made.

Full init including layout and tariff test additions completed without concurrent session tests: 1338 passed, 6 skipped, 53 warnings; compilation complete. Legacy sale creation and React `sales_terms` source both include inactive tariff durations and use 14/30/90/180/365 fallback when no tariffs exist; React additionally validates name and list length. No sale created; source review is not a complete validation or visual audit.

Tariff creation source comparison: React imposes upper bounds and finite price/cost where the legacy handler checks lower bounds only. These validation differences remain pending downstream financial safety assessment; restrictions were not removed. Existing isolated role/CSRF test now checks over-maximum values of all five fields and unchanged data: 1 passed, 14 deselected, 4 warnings. No real tariff changed; non-finite, browser and mixed-version behavior were not covered by this addition. Full init predates test.

Support consumer source clarification: `handlers/user_commands.py:btn_support` constructs a single URL button with hard-coded text `Связаться`; it uses the configured `support_contact_button` emoji but does not read the stored support layout or configured caption. Existing `tests/test_support_layout_characterization.py` characterizes layout non-use. Both editors expose stored settings without demonstrating a bot effect; no runtime behavior changed or messages sent. This is a shared legacy limitation, not proof of end-to-end feature parity.

Single-button support and trial-available layouts now have separate isolated branch-session tests: missing CSRF and empty/duplicate/unknown layouts are rejected without writes; valid PUT/GET round-trips. Focused test: 2 passed, 59 deselected, 4 warnings. Not signed-middleware/browser or Telegram consumer verification; support consumer remains unidentified. No new operation; full init predates tests.

Full init after payment stale-response UI and central filter test completed without concurrent session tests: 1336 passed, 6 skipped, 53 warnings; compilation complete. Targeted source review found React GET/PUT counterpart for legacy limited Crypto Pay mainnet-test configuration with central/global and CSRF checks. No real setting changed; this is not full payment security or visual parity.

Payments loader now ignores aborted success/error even when JSON parsing finishes later. Build and synthetic actual-app browser 390/1280 passed with old zero-filter JSON held until after a newer empty list appeared; no payment or export occurred. No server authorization/CSRF change, new operation, cross-tab fencing or complete race proof; full init predates UI change.

Central payment filters now have an isolated SQLite legacy/React comparison across all eight failed/zero/test-branch combinations with synthetic succeeded/failed records in two branches. Focused test: 1 passed, 11 deselected, 4 warnings; initial fixture omitted mandatory user_id and was corrected. No payment executed; pending status, pagination, signed middleware and browser are outside this particular test. No runtime change or new operation; full init predates test.

Full init after media retry and signed-media tests completed without concurrent session tests: 1335 passed, 6 skipped, 53 warnings; compilation complete. Legacy user list and broadcast audience source review in this pass found previously documented React counterparts, not a new operation or complete parity audit.

Design media library offers a read-only retry on failed initial GET and ignores aborted responses. Build and synthetic 390/1280 browser with intercepted 503 then successful retry passed. Initial browser attempts failed on an overly strict request count and ambiguous mobile menu selector; corrected final run passed. No file write or server/CSRF change; this is recovery UI, not a new legacy operation or visual parity. Full init predates the change.

Direct media GET actual signed-middleware synthetic audit additionally covers anonymous (login redirect), central without context (404), central with branch-2 signature (own file 200, branch-1 file 404), and central with invalid signature/no saved context (404). Combined with branch-role test: 2 passed, 22 deselected, 4 warnings. No live files or writes; CSRF is not applicable to GET, browser and complete security parity remain unverified. Full init predates tests.

Actual signed-middleware temporary-file regression verifies a branch-1 administrator presenting a valid branch-2 link can read only branch-1 media. An invalid signature is ignored by the legacy media route (own file 200, foreign file 404), unlike React APIs that may reject it: initial expectation of 403 failed, corrected characterization passed (1 passed, 22 deselected). No live files accessed; central/anonymous/browser cases and full security parity remain unverified. Full init predates test.

Full init following notification empty-state UI completed without concurrent session tests: 1333 passed, 6 skipped, 53 warnings; compilation complete. Global settings' two identified legacy operations already have React counterparts and selected signed-middleware coverage as documented below; no new operation identified in this pass.

Statistics calculation follow-up: both implementations query shared statistics repositories; existing stubbed-row central/branch finance comparison and separate real-SQL period/branch isolation tests were rerun: 2 passed, 5 deselected, 4 warnings. This is not complete financial or authorization parity and identified no new operation.

React notification rules table now displays the legacy empty-list message on a successful empty result. Frontend build and synthetic actual-app browser at 390/1280 passed. No send, API or authorization change; this is not a new operation or evidence of complete visual parity. Full init predates this UI change.

Full init after main-branch comparison test and broadcast GIF help completed: `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-notification-review PYTHON=.venv/bin/python bash ./init.sh` => 1333 passed, 6 skipped, 53 warnings; compilation complete. Six external integration skips and migration, authorization and visual gaps remain.

Source review during the pending full run confirms legacy and React payment export call the shared workbook with unfiltered current-branch rows and no-store/nosniff headers; legacy returns HTML on representational errors while React returns JSON. Existing isolated signed-middleware and synthetic download evidence remains as documented below; no export was performed in this review.

Full init after main-branch comparison test and broadcast GIF help started without concurrent session tests; result pending.

Broadcast draft restores legacy guidance to use `animation.file_id` for GIF rather than thumbnail or unique IDs. Build and synthetic real-app browser 390/1280 passed, no message sent. This is help text, not Telegram validation or a new operation; full init predates the frontend change.

Main-branch toggle investigation resolves the apparent state difference: legacy's visible button calls repository SQL with `id != 1`, so it returns 303 without changing branch 1; React instead rejects with 400 and hides the button. A synthetic SQLite comparison verifies both outcomes preserve state; the existing selected role/CSRF test also passed (2 tests total). `configured_bots` always includes the main bot independently of branch flags and filters additional bots on configuration. No polling or real toggle; this does not establish mixed-version runtime behavior.

Branch-list comparison identifies a concrete difference: legacy renders the toggle for branch 1, while React hides it and rejects the API request. The reason for the React restriction and effects on the main bot, availability and mixed-version operation require investigation before any change. No real branch was toggled; list display columns have counterparts.

Targeted field-level review of legacy branch creation found all twelve visible fields in the React form and `BranchCreateInput`; React explicitly notes it does not start the bot. This is not validation, role, security, mixed-version or visual parity, and no branch was created.

Full init after branch domain help change completed: `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-notification-review PYTHON=.venv/bin/python bash ./init.sh` => 1332 passed, 6 skipped, 53 warnings; compilation complete. Six external integration skips and migration, authorization and visual gaps remain.

Full init after branch domain help change started without concurrent session tests; result pending.

Branch settings now include legacy's subscription-domain help for domain-only input, existing links and empty/global fallback. Build, synthetic 390/1280 browser and branch-settings suite (5 passed) succeeded; no live changes or link replacement. This is help text, not a new operation or proof of visual parity; full init predates change.

Referral browser follow-up now navigates away while the parsed body is held, checks the request abort signal, releases that body, then re-enters and checks the fresh branch settings at 390/1280. The synthetic real-app suite passed; this does not directly observe state writes on an unmounted component or establish cross-tab safety. No referral write in this scenario and no new operation.

Full init after referral loader change completed: `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-notification-review PYTHON=.venv/bin/python bash ./init.sh` => 1332 passed, 6 skipped, 53 warnings; compilation complete. Six external integration skips and migration, authorization and visual gaps remain.

Full init after referral loader change started without concurrent session tests; result pending.

Referral loader now applies parsed settings and branch context together only if its request is still active. Synthetic actual-app 390/1280 browser held the response body and checked the form appears only after release with correct branch settings; cancellation during parsing was not exercised. Build and referral API suite (3 passed) succeeded. No live write, authorization or CSRF change; not cross-tab fencing or a new legacy operation. Full init predates frontend change.

Integration prerequisite recheck: Docker CLI is installed but `docker info` returns permission denied on the local socket; Prometheus, Alertmanager and promtool were not found on PATH. No containers were started. This explains current local prerequisites only, not application integration results or all possible configured tool locations.

Full init after users stale-response fix completed: `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-notification-review PYTHON=.venv/bin/python bash ./init.sh` => 1332 passed, 6 skipped, 53 warnings; compilation complete. Six external integration skips and migration, authorization and visual gaps remain.

Targeted legacy design field source review found React counterparts for effects, media, input placeholder and button controls, not full semantic/security parity. Full init after users stale-response fix started without concurrent session tests; result pending.

Users list now ignores an aborted response even when JSON parsing completes later, preventing a superseded search from replacing the visible list or its deletion context. Synthetic actual-app browser at 390/1280 delayed an old response body until after a newer search; build and focused search/sort suite (9 passed) succeeded. No delete performed; server authorization/CSRF unchanged. This does not fence session changes or other tabs and is not a new legacy operation. Full init predates the frontend change.

Full init after sales list retry completed: `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-notification-review PYTHON=.venv/bin/python bash ./init.sh` => 1332 passed, 6 skipped, 53 warnings; compilation complete. Six external integration skips and migration, authorization and visual gaps remain.

Full init after sales list retry started without concurrent session tests; result pending, 195 MB free at launch.

Sales list now offers a read-only retry after a failed load without requiring navigation away; missing-branch context retains its branch selection. Synthetic real-app browser at 390/1280 intercepted the first GET as 503, then loaded the fixture on retry. Build and focused sales API suite (4 passed) succeeded; no live operations or new legacy operation. Full init predates this frontend change.

Full init after monitoring summary retry completed: `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-notification-review PYTHON=.venv/bin/python bash ./init.sh` => 1332 passed, 6 skipped, 53 warnings; compilation complete. Six external integration skips and migration, role and visual gaps remain.

Full init after monitoring summary retry started without concurrent session tests; result pending. Disk had 197 MB free at launch.

Monitoring summary now offers a read-only retry after failure even when the period selector is unavailable. Synthetic browser at 390/1280 intercepted the first summary response with 503, retried successfully against the isolated fixture and asserted no incremental polling before explicit start. Frontend build and focused summary API test (1 passed) succeeded; this GET adds no CSRF behavior and does not verify live monitoring or add a legacy operation. Full init predates the frontend change.

Source-level comparison of legacy statistics sections and React found visible counterparts for the report period, finance, funnel, central distribution/leaderboard, branch promo/referral marketing and payout list. This does not establish financial calculation, role, CSRF, browser or visual parity; no operation or runtime behavior was added.

Payment filter coverage clarification: `tests/test_react_payments.py::test_payment_filter_combinations_match_legacy_for_branch` already compares all four failed/pending and zero-amount filter combinations against actual legacy HTML and React API in a synthetic branch session. Focused rerun: 1 passed, 4 warnings. This does not cover all roles, statuses or browser behavior; no runtime behavior changed.

Full init after broadcast mixed-version recovery fix completed: `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-notification-review PYTHON=.venv/bin/python bash ./init.sh` => 1332 passed, 6 skipped, 53 warnings, compilation complete. Six integration skips and migration, authorization and visual gaps remain.

Full init after mixed-version broadcast recovery fix started without concurrent session tests; result pending. Disk had 158 MB free at launch.

Mixed-version correction: when an older audience API omits `bot_configured`, the new loader retains scoped branch/count for pending-status recovery but blocks new send and reports unknown token state; malformed non-boolean values remain rejected. Synthetic 390/1280 browser used an omitted-field response and stub status GET; no send. Build, 5 Node loader tests and 13 focused broadcast API tests passed. This is not a test against an actual old server; full init predates the frontend fix.

Full init after broadcast token-presence behavior completed: `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-notification-review PYTHON=.venv/bin/python bash ./init.sh` => 1332 passed, 6 skipped, 53 warnings; Python compilation complete. External integration skips and documented migration, role and visual gaps remain.

Full current-state init after broadcast token-presence behavior started without concurrent session tests, reusing a session compile cache; disk had 161 MB free at launch. Result pending.

Legacy broadcast's missing-bot-token warning/disabled send now has a React counterpart. Scoped audience API provides only a boolean, validated by the loader; UI blocks new sends if false or absent, while the existing server check remains authoritative. Synthetic signed-branch API tests check effective scope and token omission, and 390/1280 browser uses an intercepted missing-token audience without sending. Build, 4 loader and 13 broadcast API tests passed. Presence does not validate token or delivery; old-server/new-UI combinations fail closed, and full init predates this change.

Targeted legacy media route recheck found React counterparts for uncompressed upload, scoped library/read and slot assignment; MP4 compression remains intentionally unavailable. Isolated `tests/test_react_design_upload_isolated.py tests/test_react_design_file_id.py`: 9 passed, 4 warnings. This is not full format, browser or security parity; no live files were touched.

Full init after notification review guard completed: `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-notification-review PYTHON=.venv/bin/python bash ./init.sh` => 1332 passed, 6 skipped, 53 warnings; Python compilation completed. Six external integration skips and migration, role and visual gaps remain.

Full init after the notification review guard was started without concurrent session tests; result pending. Two prior session-generated compile caches were removed after available disk reached 119 MB; logs remain.

Notification create uncertainty review now rejects list responses requested before the later failed POST. A synthetic actual-app 390/1280 browser delayed an in-memory GET, intercepted POST with CSRF check and 503, then verified review remained disabled. Build and notification/login suites (8 passed) passed; no notification rule or message was created. This local guard is not durable idempotency or cross-tab protection and is not a new legacy operation.

Full init after design navigation and layout inventory changes completed: `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-design-current PYTHON=.venv/bin/python bash ./init.sh` => 1332 passed, 6 skipped, 53 warnings; Python compilation completed. External integration skips and functional, authorization and visual gaps remain.

Targeted source review of visible central branch edit fields found corresponding React endpoint/editor categories for identity, technical fields, credentials, classification, payments, purchase rules and traffic. This does not prove semantic, financial, concurrency or visual parity. Full init after design navigation and layout inventory changes started; result pending.

Design inventory now compares all ten layout defaults in both legacy page and save handlers against React constants; `tests/test_react_design_inventory.py tests/test_react_design_texts.py` passed 13 tests. This checks source defaults only, not API wiring, dynamic account-layout fallback, all roles or visual parity. No new operation was added.

Design now offers branch navigation on an explicit missing-context response from the texts API, not on a generic 403. Build and synthetic real-app browser passed at 390/1280; focused login/design suites passed 14 tests including existing role/CSRF coverage. This is a navigation improvement, not an additional legacy operation; no design change was sent in the new scenario. Full init predates it.

Actual legacy users HTML and React users API sort order now have a synthetic SQLite regression for all eight keys, ascending and descending, including active/expired/no subscription and exclusion of another branch. Focused `tests/test_react_admin_username_search.py`: 9 passed, 4 warnings. The fixture uses a fixed branch session and limited ties, so it is not a complete role, browser or edge-case audit; no writes through either route occur.

Current-state `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-current-isolated PYTHON=.venv/bin/python bash ./init.sh` completed: 1330 passed, 6 skipped, 53 warnings; Python compilation completed. No other session tests ran concurrently, but the cause of the prior child timeouts remains unknown. Six integration skips and the functional and visual gaps remain.

Two prior full-run child readiness timeouts occurred at different test stages; their cause is not established. A subsequent current-state init was started without concurrent tests from this session, though other system workloads remain active; result pending. Session-generated compile caches were removed to relieve low disk space.

Subsequent full init exited 1 with 1329 passed, 6 skipped, 53 warnings: another branch-admin spawned-child event timed out after 15 seconds. Its isolated rerun passed (1 passed, 4 warnings, 11.22s); root cause remains unknown and compilation was not reached. The run predates broadcast changes.

Synthetic actual-app browser coverage additionally verifies that broadcast send and Telegram HTML validation buttons are disabled in the missing-branch view at 390/1280. This does not establish cross-tab safety or complete authorization parity; no message was sent.

Broadcast history identifies valid missing branch context with an explicit code; React offers branch navigation only for that response, not a generic 403. Build, synthetic real-app 390/1280 browser and login/history/send API suites (16 passed) succeeded; no broadcast was sent. Initial nonexistent pytest path failed collection and the browser fixture initially timed out during parallel startup; corrected and isolated reruns passed. Full init predates this change.

The prior full-run readiness timeout occurs before a spawned test child signals after SQLite BEGIN and index creation; the available log does not identify the cause. The isolated test passed on rerun and its timeout was not changed. Full init was restarted on current state; result pending.

Notifications now explicitly identify an authenticated missing branch context; React offers branch selection only for this 403 code, not a generic 403. Synthetic actual-app browser 390/1280, loader tests (5), focused login/notification API tests, and frontend build passed; no notifications were sent. The prior full init failed one branch-admin child-process readiness timeout (1329 passed, 6 skipped); the isolated failing test passed on rerun but the cause is unknown, and that full run predates this feature.

The grouped Tempo lookup-failure state has now been tested through the real React API using an in-memory synthetic fixture that raises during correlation: at 390/1280 the expanded group shows the unavailable message and no Tempo link. Monitoring browser suite and focused groups API suite (2 passed) passed. No live Grafana or Tempo was contacted; no new operation was added.

Targeted source reconciliation of legacy branch payment controls and `services/payment_methods.py`: all five currently enumerated methods are marked implemented, so the generic legacy preview control for unimplemented methods is presently inactive; Crypto Pay has a separate preview and limited mainnet-test control with React counterparts. This is not exhaustive financial or visual parity, and no payment configuration was changed.

Route-level recheck of legacy `admin/routers/users.py` confirms user list/delete and the enumerated promo/sale operations have React counterparts; sync and subscription-link replacement remain deliberately disconnected. This is not semantic or visual parity. Full init after the latest frontend changes has been started; result pending.

Sales review now rejects a list response from before the latest failed create when enabling acknowledgement. A synthetic real-app desktop/mobile browser held an earlier GET and intercepted successful then failed POSTs; releasing the older GET did not unlock review. Build passed; no sale created. Late server completion and cross-tab cases remain outside this local protection.

Promo review now uses a local generation: a GET started before a later mutation failure cannot enable acknowledgement after that failure. Synthetic real-app browser at 390/1280 holds the earlier actual GET response, stubs successful then failed POSTs, and verifies no acknowledgement on release; no promo mutation reaches the app. Build passed. This does not fence a late server-side mutation or cross-tab activity.

Full init for the post-promo-change state completed with `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-current-promo PYTHON=.venv/bin/python bash ./init.sh`: 1330 passed, 6 skipped, 53 warnings, and Python compilation completed. Six external monitoring/tracing integration skips remain unverified. Frontend build and synthetic desktop/mobile browser were run separately, as init does not substitute for them.

Promo UI now warns after dispatched mutation failure and requires a successful list refresh and explicit acknowledgement before further actions. Synthetic real-app 390/1280 browser checks intercepted create 503 and failed/successful refresh; no promo write reaches the application. Build and focused API suite (6 passed) succeeded. Toggle response-loss itself was not tested. Late completion, cross-tab actions and reload remain unprotected; this is not durable idempotency.

Promo busy-state browser follow-up injects a synthetic row into a real scoped GET at 390/1280 and confirms toggle/delete controls are disabled during intercepted create and re-enabled after synthetic 503. No promo write reaches the application; this is not a test of toggle/delete dispatch or cross-tab behavior.

Promo actions now share a synchronous per-component in-flight guard and disable mutation controls while pending. Synthetic real-app browser at 390/1280 submits the create form twice immediately, intercepts one CSRF-bearing POST with 503 and checks the draft remains; no POST reaches the application. Focused promo API suite 6 passed and frontend build passed. Toggle/delete overlap is not browser-tested, and this does not address cross-tab, navigation or uncertain-response idempotency.

An isolated SQLite regression parses the actual legacy branch-pricing form and compares its named visible controls to React branch-settings GET, including expansion of term fields; the focused settings suite passed 5 tests. This is a field-inventory guard, not proof of React rendering or semantic parity; handler-only resets for absent fields are intentionally excluded.

Sales form comparison found the legacy end-date label explicitly says inclusive; React now does too. Frontend build, in-memory real-app browser at 390/1280 and focused sales API tests (4 passed) passed. Date behavior and permissions were unchanged; this is not a new operation.

Full `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-final-sales PYTHON=.venv/bin/python bash ./init.sh` subsequently completed: 1329 passed, 6 skipped, 53 warnings and compilation complete. It began before the later sales review-refresh UI and browser test changes, which were verified separately by frontend build and synthetic 390/1280 browser. The six skipped integrations remain unverified.

Recovery audit of `frontend/tests/login-real.browser.js` against OpenCode snapshot blob `0f45116c961d7a2d8e3d5e09e7e747bf3d730e06` found only deliberate later sales stale-list and failed-refresh assertions; the recovered tail matches exactly. This confirms consistency with that snapshot, not an independent record of the original file.

Sales uncertainty follow-up: acknowledgement is unavailable on the old list or after a failed refresh; a subsequent successful list load is required. In-memory real-app browser at 390/1280 verified aborted POST, failed refresh and successful refresh; build passed. The original request can still complete late, and navigation or reload clears this UI state: this is not durable idempotency.

Recovery follow-up: line-based comparison with OpenCode snapshot blob `d9105d09a55ae9e832fb0bb89b149145fe03afb3` shows only the four deliberately changed Sales component lines differ; all remaining source lines match that snapshot. Full init was restarted after deleting only session-created compilation caches; result pending and disk remains constrained.

Sales UI now warns and blocks immediate retry after a dispatched creation failure until the operator refreshes and acknowledges the list. A synthetic 390/1280 browser aborts the POST and checks this flow; no sale is created. This is not durable idempotency: a late original POST, reload or navigation can still produce duplicates. Full init after the prior monitoring change failed because disk space was exhausted (exit 120, pytest setup ENOSPC); compilation was not established. ENOSPC truncated the frontend source and browser test; their tails were recovered using prior session context and a matching OpenCode snapshot source suffix, respectively, then frontend build and synthetic browser passed. Exact pre-truncation source identity remains unverified.

Sales now identifies a valid authenticated global context without a branch using `branch_context_required`, allowing React to navigate to its branches section; a generic 403 does not offer that shortcut. Focused login/sales suites passed 7 tests, and synthetic real-app browser checks at 390/1280 exercised the shortcut and generic 403. This does not add a new sales mutation or solve cross-tab session races.

Subsequent in-memory real-app desktop/mobile browser coverage confirms that after branch selection the sales form loads and GET returns the selected branch and terms. No sale was created or deleted in this scenario.

Confirmed test panel mobile read-only smoke at 390 px opened the menu and navigated all 13 sections, verifying headings. Requests were restricted to the confirmed origin and GET/HEAD plus login POST. Global-session branch API 403 and monitoring 503 were observed; this neither diagnoses the responses nor proves responsive visual parity, operations or branch-role access.

React incremental monitoring now exposes an explicit retry after a failed poll, retaining its cursor and unacknowledged event count. Synthetic desktop/mobile browser tests inject 503 then verify retry from cursor 33 and preserved count; focused monitoring API suites 7 passed and frontend build passed. This is GET-only, does not change authorization, and does not guarantee event retention or live monitoring availability.

User-confirmed test service read-only smoke: authenticated React login succeeded; desktop navigation exposed section headings for users, promos, sales, payments, statistics, referrals, branch settings, notifications, branches, system settings, broadcasts, design and monitoring. Mobile menu button was visible at 390 px. Browser blocked non-GET/HEAD requests except login POST; no record contents captured. Headings alone do not establish successful API reads, access for every role, functional parity, or mobile/visual parity.

Subsequent status-only read-only smoke in the observed global central session: GET users, promos, payments, statistics, branches and settings returned 200; branch-context endpoints returned 403; monitoring health, summary, events, groups and timeseries returned 503. No response bodies or records were captured. These are observed statuses, not a diagnosis of monitoring availability or proof of branch-specific behavior.

Full verification after invalid-link fix: `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-latest-login PYTHON=.venv/bin/python bash ./init.sh` produced 1328 passed, 6 skipped, 53 warnings and successful compilation. Source review found the referrals 403 message still directs users to select a branch in legacy even though React branch entry exists; a 403 may have other causes, so a role/context-aware navigation improvement remains unimplemented.

Follow-up: referral GET now returns `branch_context_required` specifically for valid authenticated global context; React displays a button to its branches section only for that code. Other 403s display an access error. Actual middleware tests distinguish global context from invalid signed links; synthetic real-app browser at 390/1280 checked navigation and an intercepted generic 403. Choosing and entering a branch after navigation was not part of this check; no session fencing was added.

The subsequent real-app in-memory browser test at 390/1280 follows that button, enters the synthetic branch with a CSRF-bearing POST 204, and verifies its scoped referral value and response context. Focused branch entry role/CSRF and login tests: 4 passed, 4 warnings. This does not establish cross-tab session fencing or live mutation behavior.

Branch settings now has the same explicit missing-context code and React branch-list navigation; other 403s remain access errors. Focused signed-middleware API test, five Node loader tests and synthetic real-app desktop/mobile browser checks passed. The branch-selection button does not itself write settings; cross-tab context changes remain outside this coverage.

The synthetic real-app browser subsequently followed branch selection with a settings edit at 390 and 1280 px: a PUT without CSRF returned 403 without changing either branch, and the UI's CSRF/context-bearing save returned 204 and updated only the selected branch's markup. This checks one field and one central-in-branch scenario, not all roles, concurrency, or real-service mutations.

Session-transition experiment (not integrated): a storage marker prototype hides its local view before attempting the marker write; four Node tests cover overlap, interruption, and storage read/write failure. This cannot notify other tabs if the write fails and does not fence late Set-Cookie responses or uninstrumented legacy clients. It must not be treated as cross-tab protection.

An isolated signed-session regression confirms legacy logout does not provide server-side session revocation. This documents current behavior, not an endorsement; session fencing and migration remain necessary and unimplemented.

Separate isolated SQLite generation-fence model rejects an old cookie after a newer transition, uses a conditional generation update for competing transitions, revokes on logout, and rejects legacy cookies without a generation. Four model tests pass. This is not middleware: it does not implement signed cookies, real concurrent connections, login/bootstrap, authentication migration, multi-worker deployment, or recovery when a late cookie overwrites a valid one. Rejecting legacy cookies demonstrates an unresolved compatibility/rollout problem, not compatibility with old servers or clients.

The isolated model was subsequently tested with two concurrent connections to a temporary SQLite file: both read generation 0, exactly one conditional update succeeded, and the stored generation became 1. This is a single same-process test, not evidence of production multiprocess behavior or middleware correctness. A candidate migration is to fence all old workers before requiring fresh authentication and issuing generation-bearing sessions; seamless acceptance of replayable legacy cookies would undermine revocation. Bootstrap, rollout, availability, in-flight requests and alternative one-time exchange remain undesigned and untested; no migration is implemented.

An additional isolated spawn-process test used two distinct processes and SQLite connections sharing a temporary file. Both observed generation 0, exactly one conditional update committed and the final generation was 1. This tests SQLite CAS in a small model, not production worker deployment, signed cookies or enforcement by old processes; an old process that does not check generation remains unfenced.

Visual theme: authenticated reference dashboard computed background `#161b22` and dark-6/7/8 `#21262d`, `#161b22`, `#0d1117` at 1280 and 390 px. Selectively applied the isolated experiment's dark palette and background without replacing newer CSS or adopting its font. Synthetic in-memory central-session users page showed the same computed values and no document-level horizontal overflow at both sizes; `cd frontend && npm run build` passed with bundler warnings. This narrow computed-style check does not establish full visual, contrast, navigation, other-screen or live-service parity.

On the synthetic users page at both widths, computed header, navbar and first Paper backgrounds are `rgb(22, 27, 34)` with foreground `rgb(201, 209, 217)`; main and table backgrounds are transparent with the same foreground. This confirms selected component application, not a component-by-component reference comparison or a contrast audit.

Authenticated reference `/dashboard/home` AppShell measurement after header load: at 1280 px its header measured 116 px high and no AppShell navbar was present; at 390 px its header was 64 px and the closed navbar measured 300 px wide at x=-300. On the synthetic React users page the header was 60 px at both widths; its navbar was 240 px at desktop and 390 px wide at x=-390 on mobile. These are different pages, and geometry alone does not describe navigation contents, transitions or accessibility. The difference requires a designed navigation comparison rather than blindly changing header heights; no layout change was made in this check.

Reference navigation inspection: desktop header contains Home, Users, Nodes, Config Profiles, Subscription, Tools and Settings links; mobile navbar contains a longer grouped list. The existing React shell instead has a persistent desktop sidebar with VPN bot sections and a mobile burger. An attempt to test the reference mobile burger was intercepted by a modal overlay; open/close behavior was not established and no overlay action was taken. Navigation redesign should preserve all local sections and be checked with an unobstructed reference and synthetic role-specific sessions.

The overlay was identified as a Disclaimer dialog requiring acceptance; it was not accepted. React's mobile burger now exposes `aria-expanded` and `aria-controls` linked to its navigation. Synthetic central desktop/mobile check saw 14 navigation buttons, mobile expansion state change and closure after choosing Promocodes. Other roles, keyboard/screen-reader behavior and reference burger interaction remain unverified.

On the synthetic central mobile session, focusing the burger programmatically and pressing Enter opened it, then Space closed it with focus retained. This does not test tab order, focus management inside the menu, screen readers or other roles. The first browser connection was refused while the local fixture started; the subsequent attempt passed.

Mobile navigation now closes on Escape and returns focus to the burger. Frontend-only Vite browser at 390 px confirmed `aria-expanded=false`, hidden navigation and focus on Меню; at 1280 px navigation remained visible and burger hidden. API requests failed on this standalone fixture, so this is not an authenticated service or role check. Frontend Node suite 16 passed and build succeeded with Mantine warnings.

Actual signed middleware denial tests cover all seven monitoring GET routes for central sessions with branch context and branch-role sessions presenting another branch's valid signed link: each returns 403 on synthetic SQLite. This verifies selected denial paths, not all authorization states or monitoring data correctness.

Closed mobile navigation was found reachable by Tab while off-screen. It is now hidden with a mobile-only visibility rule when closed. Synthetic central browser: at 390 px Tab skips the closed menu and reaches it after opening; at 768 and 1280 px the navbar remains visible with 14 buttons. Screen-reader behavior, other roles and all focus transitions remain unverified.

The same focus check passed for a synthetic branch-role session: at 390 px Tab skips the closed nav and reaches it after opening; at 768 and 1280 px the nav remains visible, with 14 buttons observed in each state. This does not establish role authorization, correct visibility of each item, screen-reader behavior or full focus management.

Calculator-term emoji GET was checked through signed middleware with distinct synthetic values: anonymous 401, invalid signature 403, central signed contexts see their corresponding values, and a branch administrator presenting another branch's valid link sees their own. This is a selected read-path check, not signed-middleware write/CSRF or concurrency coverage.

For the same branch-role session with another branch's signed link, the 30-day emoji PUT now has signed-middleware coverage: absent/invalid CSRF returns 403, foreign branch payload returns 409 with both values unchanged, and valid own-branch write returns 204 leaving the other branch unchanged. Other terms, roles and concurrency are not exhaustively covered by this test.

Status: incomplete, and not a security certification. `/admin/new` uses the legacy login/session; legacy remains available. Some other rows may still require reconciliation with the current implementation.

Payment export test now additionally exercises actual signed middleware with a branch-1 administrator presenting a valid branch-2 link: the generated workbook contains only branch-1 synthetic rows and invalid signature returns 403. Existing desktop/mobile download checks use a separate scenario; this is not signed-link browser verification or a complete data-leak audit.

Skip diagnosis: focused `pytest -q -rs` on monitoring/tracing integration files yielded 2 passed, 6 skipped. `promtool`, Prometheus/Alertmanager, and pinned Collector/Tempo binaries are absent; three Docker integration tests require opt-in, and `docker info` returned permission denied on the local socket. No Docker resources were started; these remain unverified, not failures or passes.

Full regression after recent isolated audits: `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-recovered PYTHON=.venv/bin/python bash ./init.sh` — 1208 passed, 6 skipped, 49 warnings; Python compilation passed. `cd frontend && npm run build` also passed with Mantine directive warnings. This does not demonstrate full functional or visual parity.

| Legacy area | Legacy operations | Role/context | React status |
|---|---|---|---|
| Authentication | login, logout, exit branch context | central / branch | React-native central/branch login, logout and central exit branch context implemented with CSRF; legacy login remains available and signed links remain reusable. Signed cookies are not server-side revoked, and cross-tab/mixed-version races remain open |

Source reconciliation: anonymous `/admin/new` redirects to `/admin/login`; the legacy login clears and writes the signed session for central or branch authentication and redirects to `/admin/users`. React-native login is therefore still missing. Any implementation must preserve both authentication paths and avoid implying it solves the documented late `Set-Cookie`, multi-tab and mixed-legacy session-transition problem. No new implementation or verification was performed for this gap.

Follow-up: `/admin/new` now redirects anonymous users to a React login at `/admin/new/login`. Login uses an anonymous session CSRF token, the existing central credentials or branch authentication, and clears the old session on success; legacy login is unchanged. Synthetic tests with the actual app middleware check missing/invalid CSRF, invalid credentials and central/branch permissions (branch authenticator stubbed). A separate in-memory SessionMiddleware fixture exercised invalid and valid logins at 390 px branch and 1280 px central. This does not revoke copied cookies or solve late responses, multi-tab transitions, rate limiting or mixed-version deployment; actual branch credential storage and signed middleware in the browser are not exercised by these cases.

Full verification after this change: `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-react-login PYTHON=.venv/bin/python bash ./init.sh` completed with 1326 passed, 6 skipped, 53 warnings and successful compilation. The six previously diagnosed external monitoring/tracing skips remain unverified.

Additional API regression uses `DatabaseManager.create_branch` and the real password verifier on temporary SQLite under the actual signed middleware. Missing/invalid login CSRF returns 403, wrong password 401, valid login 204; central-only branch listing is denied, another branch's valid signed link does not change scope, and a referral write without CSRF is denied while a valid own-branch write leaves the other branch unchanged. Focused login/replay suites: 3 passed, 4 warnings. The browser login fixture still stubs branch authentication; this is not a complete role or concurrency audit.

Follow-up browser coverage uses a separate fixture with the actual admin app and signed middleware plus real synthetic branch credentials in in-memory SQLite. At 390 and 1280 px, wrong password was rejected, valid login succeeded, the own-branch referral value was returned and central branch listing denied. Runner `frontend/tests/run-login-browser.mjs` blocks other origins and was verified with a pre-existing cached Chromium; this is selected coverage, not a full role or concurrency audit.

Signed-link login follow-up: anonymous `/admin/new` carries a middleware-validated branch token through its login redirect, and the React login returns with it. Invalid tokens are not forwarded by that redirect. Actual middleware API tests passed, and real-app synthetic browser checks at 390/1280 confirmed a central login retains the intended branch context. Shared-cookie transition races and mixed-version behavior remain unaddressed.

Invalid or empty `branch_access` now returns a no-store 403 at both `/admin/new` and `/admin/new/login` instead of silently falling back or displaying login. Actual signed middleware tests and synthetic real-app browser checks at 390/1280 cover invalid links alongside valid central and branch login; shared-cookie races remain unaddressed.

Authenticated direct `/admin/new/login` now preserves a validated signed branch link on its redirect to `/admin/new`; invalid links remain rejected. Synthetic real-app middleware tests and browser at 390/1280 cover this selected case. Previous full init completed 1328 passed, 6 skipped, 53 warnings and compilation, but began before the later branch-settings and redirect changes; a fresh full init is running.
| Users | list/search/sort, local delete, replace subscription URL, sync | both scoped; sync central | list/search/sort/page, local delete, link replacement and sync implemented; sync and replacement reuse legacy behavior and retain its uncertain-outcome and concurrent-writer risks, with explicit warnings; no idempotency or cross-tab coordination |

Source comparison confirms counterparts for all eight legacy user sort keys, scoped search, subscription fields, totals and pagination. This is not a complete browser or visual parity assessment; sync and URL replacement remain blocked by external-effect coordination.

The user-name column header sort was checked desktop/mobile through actual signed middleware and API against an in-memory two-branch fixture: ascending and descending displayed the expected order and excluded the other branch. This covers central administrator with signed branch context, not every role or sort key. The first browser attempt timed out because its response listener was registered after clicking; the corrected retry passed.

The React users page now explicitly notes that sync and subscription-link replacement are unavailable in the new panel; it does not invoke or link to legacy operations. Frontend build and synthetic desktop/mobile browser checks passed; a real authorized service remains unverified.

React user deletion now includes the loaded list's branch/global context; after CSRF the API rejects mismatches with 409. Synthetic SQLite tests cover branch and global transitions and unchanged records; actual signed middleware tests verify stale context, CSRF and invalid signature. Mocked desktop/mobile browser interception checks the header, 409 message and preserved row without deletion. The header is optional for compatibility, so older clients lack this protection; UI-driven context switching and real service remain unverified.

Isolated React router tests confirm three candidate sync/replacement POST URLs return 404/405; this is not an exhaustive route audit. Legacy sync and replacement routes remain available separately.

The disconnected experimental rotation reservation also fails closed under a synthetic SQLite write lock (7 focused tests). This does not resolve uncertain external revocation or fencing of legacy writers and is not connected to React.

An additional temporary SQLite migration regression confirms that without the experimental table both reservation and unknown-state transition raise SQLite errors and leave no open transaction; explicit table provisioning then permits a new reservation. This checks primitive behavior only: no caller or deployment migration is implemented, and a legacy writer still bypasses it.

Legacy sync synthetic response-loss-after-remote-apply test shows a subsequent sync reports zero errors without retrying the bonus, because the local claim is already marked. The stub demonstrates ambiguity, not actual remote delivery; durable intent and reconciliation are required before connecting React sync.

A disconnected pure recovery policy now explicitly refuses to authorize sending from prepared, dispatching or unknown states. The adapter supports absolute expiry but also changes other fields; without external operation attribution or fencing, matching expiry cannot prove this bonus was applied. This policy is not a durable coordinator or reconciliation implementation.

Disconnected SQLite intent inspection now maps a reopened prepared intent to WAIT and a locally applied intent to RECONCILE, rejecting absent or inconsistent evidence. It does not send, resolve a remote outcome, fence legacy writers, or establish compatibility with a deployed schema; no runtime caller was added.

Inspection additionally rejects malformed or noncanonical target timestamps for local awards, using the experiment's own naive-UTC serialization format. This validates local evidence only; a valid timestamp does not establish remote delivery or provide a recovery decision.

The disconnected experimental schema and repository now support a durable `unknown` marker after local award. A synthetic test commits it before invoking a response-loss stub; reopening yields RECONCILE and does not reapply the local award. The stub is invoked manually, not by a coordinator; the marker alone does not authorize sending, fence legacy processes, identify a remote effect, or migrate previously provisioned experimental tables.

A test-only dispatcher fixture now conditionally invokes a stub after winning the durable marker: response loss followed by retry produces RECONCILE without a second effect; a pre-commit marker failure invokes no stub. This is not a runtime coordinator or permission to call the real adapter; old writers and in-flight effects remain unfenced.

The ordering is now also implemented in `services/experimental_sync_dispatch.py`, disconnected from application callers: a mandatory injected admission check precedes the marker and synthetic send, and even success remains RECONCILE. A SQLite/stub test covers denied admission and response loss/retry. Admission is merely a seam, not a real fence; it does not drain old workers or resolve remote uncertainty, and the component must not call real services.

The admission seam now accepts only literal `True`, rejecting false and other truthy values without changing the intent or calling the stub. This avoids accidental truthiness authorization but still provides no legacy-worker fence.

Actual disconnected dispatcher tests now inject marker commit errors both before and after SQLite commit: neither calls the synthetic sender; on reopen `local_applied` or `unknown` both require RECONCILE. This does not authorize retry, resolve whether a remote effect occurred, or fence old processes.

A two-connection async test pauses the disconnected dispatcher's synthetic sender and invokes a second dispatcher: the second returns RECONCILE without sending; the first then loses its synthetic response and the marker persists. This is same-process cooperating callers, not an atomic admission fence, a multiprocess deployment, or recovery of a real remote result.

Additional temporary SQLite tests race two marker transitions (one winner) and inject commit errors before and after commit. On reopen either `local_applied` or `unknown` requires RECONCILE and neither reapplies the local award. This tests only cooperating experimental callers, not old writers, process termination during dispatch, or remote recovery.

A temporary SQLite test provisions the previous experimental CHECK constraint without `unknown`: the attempted transition raises an integrity error, rolls back and the test's guarded external stub is not called; reopening remains `local_applied`/RECONCILE. This characterizes a migration prerequisite, not an implemented migration or a guarantee for callers that ignore errors.

An explicitly invoked offline experimental migration now accepts only the exact previous table definition, rejects custom indexes/triggers, views and incoming foreign keys, and copies data transactionally to the new constraint. Temporary SQLite tests preserve a local award through migration, mark unknown and reopen to RECONCILE; a custom-index dependency fails without alteration. It is not called on startup; old processes must be fenced separately, and migrations with other dependencies or interruptions have not been exhaustively tested.

Incoming foreign-key rejection is now tested with SQLite foreign-key enforcement both on and off: the old table, prepared intent and dependent row remain after refusal and reopen, with WAIT (not permission to dispatch). This does not establish legacy fencing or external-result recovery.

An injected exception immediately after copying rows also rolls back the experimental migration: after reopening, the original schema and intent remain intact, the temporary table is absent, and inspection requires RECONCILE. This is one simulated exception, not process death, disk failure, or evidence that legacy workers are fenced.

Separately, a subprocess exits immediately after copying rows and before commit: on reopening temporary SQLite the original schema and row remain, no temporary table persists, and recovery reports RECONCILE; a subsequent explicit migration and unknown transition succeed. This does not model power loss or fence legacy workers.

Injected migration commit errors before and after a real commit preserve the synthetic intent on reopen and leave recovery at RECONCILE. With a pre-commit error a subsequent migration succeeds; after commit it rejects the already-changed schema rather than silently rerunning. This is not automatic migration recovery, power-loss testing, or permission to dispatch an external operation.

A two-connection SQLite test holds a synthetic legacy-style subscription write transaction while attempting the offline migration with zero timeout: migration fails locked without an open transaction. After that writer commits, migration succeeds and preserves the intent while the old writer's subscription change remains; the intent still requires RECONCILE. This is a simulated SQL writer, not a legacy process or lasting fence, and highlights that successful migration does not undo conflicting writes.

An explicitly provisioned experimental SQLite intent table and atomic referral-claim/preparation primitive now have isolated concurrency and commit-failure tests; no live schema or caller uses them. They do not atomically award the local subscription, validate rule provenance, coordinate existing webhook intents, reconcile remote effects, or fence legacy writers. React sync remains unavailable.

One isolated concurrency test pits experimental preparation against the existing enabled webhook claim; exactly one claim and associated intent is recorded. This does not test executing awards or interoperability with old writers, nor does it supply atomic local award or cross-intent recovery.

The disconnected experiment now also has a separate transaction that applies the local subscription award and changes the intent to `local_applied` atomically; synthetic concurrent, rollback and ambiguous-commit recovery tests pass. Recovery classifies `local_applied` as requiring reconciliation, not remote retry. This does not connect it to sync, implement external reconciliation, establish rule provenance or fence old writers.

A subprocess crash test additionally exits immediately after committing the experimental local award: reopening temporary SQLite preserves `local_applied` and its target expiry, and reapplying does not extend it again. No remote effect is exercised; this is not end-to-end recovery or fencing.

An invalid existing subscription expiry also fails the experimental local award transaction: the original subscription fields and `prepared` intent remain unchanged on reopen, while the earlier referral claim remains set. This requires manual reconciliation; it is not automatic recovery.

An additional temporary SQLite trigger test forces failure after updating an existing subscription but before recording the intent transition. On reopen every original subscription field and the prepared intent remain unchanged; the earlier referral claim remains set. This verifies rollback for that local path only, not remote recovery.

Experimental intent preparation now checks the referrer's branch and current owner bonus setting under the same SQLite write transaction and freezes the setting. This limited provenance check does not establish safe mixed-version coordination or external reconciliation.

Legacy admin sync source does not check `referral_enabled` before its referral claim and owner bonus; the disconnected experiment similarly does not check it. Webhook behavior is separate. Whether disabled referrals should change sync behavior needs an explicit compatibility decision before integrating a new coordinator; adding a flag check silently would alter legacy behavior.

At zero owner bonus, legacy sync still consumes the referral connection claim but does not award a subscription; experimental preparation rejects zero before claiming and has no equivalent durable no-award path. A temporary SQLite characterization confirms the difference. A future coordinator must decide and implement this case atomically rather than leaving an old connection eligible for a later bonus.

A separate disconnected experimental zero-award path now atomically records the zero rule and claims the referral in an explicitly provisioned experimental table. Temporary SQLite tests cover rollback, concurrent claims, owner/rule validation, and a later rule change. It is not installed in the application schema or called by sync; legacy fencing, disabled-referral semantics, and external recovery remain unresolved.

An additional two-connection temporary SQLite race pits that zero-award primitive against the real legacy referral-claim repository method: exactly one claims the referral, and an experimental record exists only if the experimental path wins. No subscription is created. This tests the claim alone, not a complete legacy sync, old-process fencing, or external effects.

A temporary SQLite characterization demonstrates an old writer can overwrite the subscription after the experimental local award without changing its `local_applied` intent. This is an identified fencing gap, not a supported recovery path.

The actual `DatabaseManager.add_or_update_subscription` method also overwrites an experimental locally awarded subscription while its intent is `unknown`, retaining the original target and RECONCILE state. This isolated temporary SQLite test calls the real method but not a separate old binary or external service; it confirms the coordination gap, not a mitigation.

An isolated test-only SQLite BEFORE UPDATE trigger blocks that actual method for an unknown intent, retaining the subscription and RECONCILE state. It blocks all updates for that user, not just conflicting operations; INSERT, DELETE, other states, external effects, availability, reconciliation and deployment are not covered. The trigger is not installed in the application and is not a compatible production fence.

The same test-only trigger was checked against `DatabaseManager.add_or_update_subscription` in a separate subprocess with its own SQLite connection: the update failed and the original subscription and RECONCILE state persisted. This uses the current code, not an old deployed binary; it does not cover in-flight external effects or other write paths.

A temporary SQLite characterization confirms the UPDATE-only trigger can be bypassed by deleting and reinserting the synthetic subscription; the intent remains unknown/RECONCILE. These are direct fixture SQL operations, not an actual legacy route. They demonstrate that the trigger must not be deployed as complete fencing.

A further test-only three-trigger variant blocks direct INSERT/UPDATE/DELETE for the synthetic unknown-intent user while allowing those operations for another user. This is a limited fixture, not a complete fence: UPDATE changing user_id, other intent states, concurrent in-flight remote operations, operational availability and recovery remain unverified. Nothing is installed in the application.

An additional isolated test shows an UPDATE trigger checking only OLD.user_id permits reassignment into the unknown-intent user when no target subscription exists; a test-only trigger checking both OLD and NEW rejects it. This is fixture SQL, not a complete application fence, and does not address in-flight remote work or safe recovery.

An isolated async characterization pauses the actual legacy sync route inside a stubbed remote renewal, installs a test-only SQLite UPDATE trigger, then releases the stub: its synthetic remote effect still completes. The route's database is mocked separately from the temporary trigger database. This demonstrates in-flight external calls cannot be stopped by installing a local trigger, not a complete deployment or recovery test; no external service is called.

For link rotation, a separate isolated characterization confirms that an active experimental reservation does not stop the unchanged legacy admin route from invoking its stubbed revoke; the reservation remains pending. The route's database dependency was stubbed separately from the temporary reservation database, so this demonstrates missing coordination, not mixed-process deployment behavior. No remote revoke was performed.

The disconnected intent now retains the exact local target expiry atomically with the local award, including after an old writer changes the subscription. This supplies evidence for future reconciliation but does not prove an external operation or fence other writers.

An isolated existing-subscription test confirms the experimental local award, like legacy sync, resets device and traffic limits to 2 and 100. This potentially destructive parity behavior needs an explicit safe design before integration; the experiment remains disconnected.

Additional synthetic failures before and after committing the `unknown` transition leave the reservation blocked on reconnect for both request keys (9 focused reservation tests). Pending versus unknown still requires reconciliation; neither outcome safely recovers an external revoke.

A separate multi-process test now checks four reservations using the same and different request keys after a committed `unknown` state; all require reconciliation and the original reservation stays unchanged. This tests only the disconnected experimental SQLite primitive; it does not fence legacy writers or recover a remote revoke.

An isolated subprocess test also terminates immediately after committing a `pending` reservation. On reopening the temporary database, the same key remains in progress and a different key conflicts. The test makes no remote call and does not determine whether an external action would have started before a real crash.

| Promotions | list/create/toggle/delete | both, scoped | list/create/toggle/delete and scoped Telegram link copying implemented; central creation follows legacy default branch 1; authenticated live check remains |

React promo creation now sends the branch context returned by the list; an explicit stale context is rejected after CSRF validation. Actual signed middleware temporary SQLite test covers stale context, CSRF, invalid signature and correct synthetic creation. Synthetic desktop/mobile browser checks substitute the signed context on POST and confirm 409 and retained drafts; this is not a UI-driven switch. For compatibility the API still accepts older clients that omit the context, so those clients do not receive this stale-form protection.

An isolated branch-session SQLite regression confirms a duplicate promo code produces 409 without altering either an existing own-branch record or an existing foreign-branch record. The schema enforces code uniqueness globally, not per branch. An initial fixture assuming per-branch uniqueness failed before API invocation and was corrected; no live data or external operation was involved. This does not test concurrent creation or complete legacy parity.

An isolated branch-session SQLite comparison of legacy form and React API confirms trimming/uppercasing for selected ASCII codes containing underscore and hyphen, and rejection of a period in a code (legacy 400, React 422). It creates only synthetic records and does not establish full validation parity, browser behavior or live bot redemption.

React central list now builds promo links with each row's validated owning-branch bot username rather than a single global bot; missing or invalid owner username hides the link. This intentionally differs from legacy's global-list link construction. Synthetic scoped API and mocked desktop/mobile two-branch checks passed; real bot links and clipboard are unverified.

Additionally, desktop/mobile browser tests against the actual API and signed middleware with synthetic in-memory SQLite verified both branch-specific links in global context and only the first link in signed branch 1 context. Real Telegram and clipboard remain unverified.

React promo toggle/delete and sale deletion additionally send a list-context header, checked after CSRF. Actual signed middleware SQLite test covers stale DELETE, missing CSRF and invalid signatures. Synthetic desktop/mobile browser deletion tests changed signed branch on intercepted DELETE requests and observed 409 with both branches' records intact; this does not test a UI-driven branch switch. The header remains optional for older clients.
| Branch sales | list/create/delete | branch context | implemented with scoped API, CSRF, validation and tariff terms; further role/visual coverage needed |

React sale creation includes the list's branch context and rejects an explicit stale context; older clients omitting it remain compatible but are not protected by that check. An isolated actual signed-middleware SQLite test covers stale context, CSRF, invalid signature and valid synthetic creation. Synthetic desktop/mobile browser fixtures checked session switching and separately substituted the signed context on POST; both preserve drafts and reject stale requests. Real service remains unverified.

The signed-middleware test now explicitly characterizes the compatibility gap: after reading branch 1, a central client submitting without `branch_id` under signed branch 2 creates the synthetic sale in branch 2; supplying the stale branch 1 yields 409. This is a change of signed request context, not a UI-driven cookie switch or session-fencing mitigation.

An isolated SQLite branch-session comparison confirms both legacy form and React API accept an identical start/end date and identical registration-range endpoints, and both reject a reversed registration range without creating another sale (legacy 400, React 422). Other date formats and sale applicability are not covered.

Actual signed middleware tests also cover promo and sale creation by a branch administrator presenting another branch's valid signed link: GET uses the administrator's own branch, missing CSRF returns 403, foreign explicit branch returns 409 with neither record created, and a valid request creates only in the administrator's branch. Tests use synthetic SQLite; omitted context and other roles/concurrency are not established by this scenario.

The same test now confirms requests omitting the optional `branch_id` also create only in the branch administrator's own branch despite the foreign signed link. Omission remains compatible but does not provide stale-form context protection; this does not cover other roles or concurrency.

`init.sh` runs Python tests and compilation only. Frontend Node tests, including the broadcast audience regression, must currently be run separately with `cd frontend && node --test src/*.test.mjs`; they are not part of the standard script.

React disables the sales submit button during an in-flight mutation; intercepted desktop/mobile checks verified a disabled button and one pending request. This is not durable idempotency and does not make retry after a lost response safe.

Empty React sales lists now show the legacy empty-state message; mocked desktop/mobile checks cover empty and populated lists. No sale was modified.
| Branches and tariffs | list/create/edit/toggle/delete/enter, tariff save/delete | central | branch and tariff lists, CSRF-protected branch creation/enter/toggle/delete, name/slug, non-secret technical fields, own/test classification, finance percentages, Stars exchange rate and test buyer ID, payment method enabled flags and non-Stars recipients, Crypto Pay network and preview flag, purchase pricing rules, subscription traffic limits and subscription open mode editing, tariff creation/edit/deletion implemented for central outside branch context. Write-only editors exist for bot token, shop key, YooKassa Telegram token, Crypto Pay token and Heleket API key; credential changes have different safeguards and are not uniformly safe for in-flight payments. Other parity requires reconciliation; edits do not restart bots. Payment flags and network affect future real payments; recipient settings affect financial accounting; Stars test buyer can make a real payment and extend a subscription |

Tariff creation additionally has actual signed-middleware synthetic SQLite coverage: anonymous 401; absent/invalid CSRF, branch role, signed branch context and invalid signature 403; central global request 201 and other branch unchanged. Separately, built UI with in-memory central session created synthetic tariffs at 390/1280 with POST 201 and refreshed GET 200; browser fixture did not use signed middleware.

Branch creation additionally has actual signed-middleware synthetic SQLite coverage: anonymous 401, absent/invalid CSRF, branch role, central branch context and invalid signature 403 with no branch created; central global request 201 creates the synthetic administrator. Built UI with an in-memory central SessionMiddleware fixture created synthetic branches at 390/1280 with POST 201 and list refresh 200; no actual bot or signed-middleware browser interaction.

Subscription open-mode update additionally has actual signed-middleware synthetic SQLite coverage: anonymous 401, absent/invalid CSRF, branch role, central branch context and invalid signature 403 without changes; central global 204 changes only the target branch. Built UI with an isolated central SessionMiddleware fixture saved miniapp at 390, reopened at 1280 showing miniapp, then saved browser (both 204). This does not test Telegram or actual subscription opening.
| Branch settings/referrals | view/save | branch context | referral, pricing, trial, support, domain and live price preview implemented; broader role and mobile interaction checks needed |

Tariff editing has additional actual signed middleware coverage using synthetic SQLite: anonymous, missing CSRF, branch role, signed branch context and invalid signature are denied, a tariff from another branch returns 404, and a central global edit affects only the intended tariff. This is selected edit coverage, not a full tariff audit.

React referral and branch pricing settings now carry the GET branch context on save and reject a mismatch after CSRF. This check is optional for older API clients. Both have isolated signed-middleware SQLite tests and synthetic desktop/mobile browser tests using intercepted signed-context changes. A UI-driven context switch remains open.

An actual signed-middleware synthetic SQLite test additionally covers pricing for a branch administrator presenting another branch's valid signed link: GET returns the administrator's own context and markup, PUT without CSRF returns 403, a foreign explicit context returns 409 with both markups unchanged, and a matching context saves only the administrator's branch. This is selected coverage, not a complete authorization or concurrency audit.

Branch settings fields are disabled while saving and a synchronous component-local guard blocks overlapping submissions. Desktop/mobile signed synthetic checks issued two immediate submissions with a delayed intercepted 503: one PUT, fields disabled during flight and draft retained on failure. No settings were written. Cross-tab concurrency, ambiguous responses and success-path browser behavior remain unverified.

Preview-parameters GET now also has isolated actual signed-middleware coverage: anonymous request with a valid branch link gets 401, a branch-1 administrator using branch 2's valid link receives branch 1's synthetic pricing and traffic values with no-store, and an invalid signature gets 403. This is a selected read-path test, not a complete role or browser audit.

Preview GET now returns its branch context; React waits for settings context, rejects missing or differing preview context and ignores aborted preview results. Synthetic signed-branch browser at 390/1280 with an intercepted mismatched preview header displayed an error and no preview table; an unmodified real synthetic API response displayed the table at desktop width. This prevents mixing differently labeled responses, not session changes after both responses, UI-driven switching, or complete inter-tab invalidation.

An additional synthetic browser test delayed dispatch of the actual preview GET, changed the shared signed session from branch 1 to branch 2 in a second tab, then released the request. At 390/1280 the actual API returned context 2 and React showed the context error with no preview table. The switch used a fixture route, not legacy UI, and does not cover a change after both responses. A separate API regression verifies the two response contexts across the same session change.

Branch settings loading now publishes settings and their context only after JSON parsing and ignores late success/failure after cancellation. Node regression covers delayed parsing and aborted outcomes; synthetic signed-branch browser shows the regular preview at 390/1280 against the actual API. Browser cancellation and session changes after loading remain unverified; this is not general cross-tab invalidation.

Subsequent synthetic signed-branch browser cancellation checks at 390/1280 delayed JSON completion from the actual settings response, navigated to referrals, then released parsing. No preview GET was observed after cancellation in either run. This covers navigation away and delayed successful parsing, not remount races, a late rejection in the browser or session changes after loading.

Branch settings loader now checks that all five term records have boolean active/round9 and finite numeric discount before publishing settings or context. Node tests reject missing/malformed terms; synthetic signed-branch browser at 390/1280 with intercepted `{}` showed an error and made no preview GET, while desktop actual synthetic API response rendered normally. Other settings fields and malformed response shapes are not exhaustively validated; this is not session invalidation.

The settings loader additionally rejects missing or noncanonical positive decimal branch-context headers before publishing any settings. Node tests cover malformed headers; rebuilt UI and isolated API tests passed. This validates header syntax only, not its authenticity or a subsequent session change.

Subsequent browser verification used the rebuilt UI and actual synthetic in-memory API at 390 and 1280 px. A response header changed to `central` displayed the context error, rendered no settings form and made no preview request; an unmodified response displayed both form and preview. Non-GET API requests were blocked and none were attempted. This is not a session-switch or live-service test.

An isolated API regression checks term settings round-trip at discount bounds -1000 and 100, rejection of missing/extra terms, out-of-range discounts and unexpected nested fields, with no changes to the previously saved settings on rejection. This validates the current API contract, not legacy parity for those boundaries or browser behavior.

Subsequent isolated SQLite comparison submits -1000 and 100 through both actual legacy form and React API handlers and confirms equal persisted values. Legacy source uses the same numeric bounds, but writes sequentially before validation completes; React validates the payload before its atomic save. The test covers successful finite boundaries only, not malformed inputs, browser behavior or complete parity.

Another isolated handler comparison identifies an intentional compatibility distinction worth retaining: saving React branch pricing settings leaves an existing `subscription_data_gb_per_device=250` untouched; posting the legacy settings form without that field resets it to its handler default of 100. Legacy exposes the traffic field in the separate central branch editor, not this form. No legacy behavior was changed; this characterization does not test concurrent edits or live subscriptions.

The successful path was subsequently checked desktop/mobile against the actual API and in-memory SQLite: delayed PUTs returned 204, controls re-enabled and branch 1 values persisted while branch 2 remained unchanged. An initial browser assertion expected 200 rather than 204 and was corrected; its first synthetic write also succeeded. Cross-tab and ambiguous outcomes remain unverified.

Referral fields are disabled while a save is in flight, preventing a successful response from labeling later edits as saved. Desktop/mobile signed-branch synthetic browser tests delayed and intercepted the PUT and observed all six fields disabled, then re-enabled after a mocked success; no settings were written. Failure and overlapping-submit browser cases remain unverified.

Subsequently, desktop/mobile synthetic signed-branch browser checks issued two immediate form submissions while intercepting a delayed 503: exactly one PUT was observed, the edited field was disabled in flight, and after failure it was enabled with its draft retained. The request never reached the API. This only covers same-component overlap, not cross-tab concurrency or ambiguous successful writes.

Separately, desktop/mobile signed central-branch browser checks saved owner connection days through the actual API on in-memory SQLite: PUT 204 and readback confirmed branch 1 values 19 and 20 respectively, while branch 2 read 42 in both checks. Initial attempts had a wrong navigation label and then a browser-test `Response.status()` mistake after one successful synthetic write; corrected checks passed. This does not test accrual or an actual branch-admin session.

An isolated actual signed-middleware test now covers a branch administrator presenting a valid link to another branch: reading remains scoped to the administrator's branch, an explicit other-branch context returns 409 without writes, and matching context saves only the administrator's branch. No accrual or external effects are exercised.

An actual branch-admin signed-session synthetic browser check now saves owner connection days through the real API at 390/1280: PUT 204, in-memory branch 1 values 19/20, branch 2 remains 42. The first automation attempt used the wrong button label and timed out without a PUT; corrected attempt passed. No bonus accrual or external effects; other referral fields, concurrent sessions and actual service remain unverified.

An isolated API regression now saves and reads all six referral settings together, checks the 0 and 36500 boundaries, rejects -1 and 36501 for each day field without modifying the saved values, and checks the second branch remains unchanged. This is API coverage using test session middleware, not browser coverage of every field or an accrual-policy test.

A synchronous in-component guard now rejects overlapping referral submissions before React renders the busy state. Desktop/mobile synthetic signed-branch checks issued two immediate form submissions against an intercepted delayed 503: one PUT was observed, the draft remained and the fields became editable again. This is not cross-tab or durable idempotency.
| Global settings/maintenance | view/save/toggle | central | notification check interval view/save and explicit maintenance on/off implemented for central outside branch context with CSRF; wider role and live checks remain |

Legacy source comparison confirms these two global operations have React counterparts. Isolated SQLite tests cover interval limits 1 and 1440 and repeated explicit maintenance state; the React setter is intentionally not a legacy-style toggle. This is not a full role or visual audit.

Built UI with an isolated in-memory central SessionMiddleware session saved notification intervals at 390 and 1280 px (PUT 204 each; final GET returned 23). Existing global-settings tests include signed middleware and CSRF checks; the browser fixture itself does not. No worker ran or notification was sent.

An additional actual signed-middleware SQLite regression creates separate central session cookies by obtaining independent CSRF tokens. Reusing the first token in the second session returns 403 without changing the interval; its own token succeeds. This tests session-bound CSRF for the interval endpoint only, not revocation or cookie replay.
| Payments | list/filter/export | both scoped | list, filters, pagination and unfiltered context Excel export implemented; broader role and browser export checks remain |

React now displays the legacy empty-payment message and explicitly labels Excel export as unfiltered, including failed and pending. Desktop/mobile tests used actual API and signed central branch contexts with synthetic empty and populated branches; the export itself was not downloaded in this check.

Changing a payment filter clears the previous rows and displays loading; if the new request fails the previous rows stay hidden. Desktop/mobile checks simulated a delayed 503 after an actual synthetic initial load. Pagination transitions and complete race coverage were not evaluated in this check.

Payment pagination now also clears previous rows while loading, and an error offers retry of the same query. Mocked desktop/mobile page-two delayed 503 and successful retry checks passed; no payment was executed. Real API/browser pagination recovery and complete race coverage remain unverified.

The global-only real-payments filter remains visible while results reload or a request fails, using the last successful response's scope without retaining rows. Desktop/mobile synthetic browser checks used actual API for global and signed branch contexts, and intercepted a delayed 503 for the reload; broader session/context switching remains unverified.

Payment export has additional signed middleware coverage: synthetic pending and zero records are included despite filter parameters, foreign-branch records are excluded, anonymous and invalid-signature requests denied. Desktop/mobile downloaded a synthetic workbook through the real API in signed branch context; browser download contents were not independently inspected (the isolated API test inspects workbook rows).

Subsequently a synthetic branch-admin session downloaded the actual API workbook at 390/1280; openpyxl inspection of each downloaded file found all three fixture branch-1 IDs and excluded a distinct branch-2 pending ID. This checks browser download content for that role and fixture, not every status/filter combination, central roles or live service.

React payment rows now display legacy human-readable method names from the shared server mapping while retaining the raw API field. Synthetic SQLite tests cover configured methods and free/unknown/empty fallbacks; desktop/mobile browser checks cover a configured method, free and unknown fallback.

React now displays successful amounts, cost and margin as two-decimal ruble labels generated on the server using the same Python formatting as legacy; raw numeric fields remain available. An isolated test covers an exact tie, missing cost, pending and branch scope; mocked desktop/mobile checks display supplied labels. No payment was performed.

Subsequently, desktop/mobile signed branch browser checks compared the rendered amount, cost and margin cells against the actual synthetic API response for one successful 1.00 ₽ payment with missing cost/margin (—). Other numeric combinations and live payment data were not exercised by this integration check; no payment was performed.

Promo percentage values also use legacy server formatting, including multiple values, while preserving the raw API field. Focused tests and mocked desktop/mobile display passed; real API/browser integration is untested.

Unlike legacy, React returns a per-row invalid-data label for malformed promo percentage text instead of failing the whole list; an isolated synthetic API test covers this case. The malformed-value browser state is untested.

Subsequently, a local central-session browser fixture inserted malformed promo percentage text into one synthetic in-memory payment. At 390 and 1280 px the actual API and built React UI showed «Некорректные данные» in that row and retained another payment row. No payment or external service was invoked; branch-role and other malformed values were not checked.

The shared workbook helper was additionally tested with synthetic formula-like values in eight text fields: after Excel serialization and reload they remain string cells, while amount, cost and margin stay numeric. This is selected export coverage rather than a complete audit.

Legacy/React synthetic SQLite comparison checks test-branch filtering for central global, central branch context and branch role, including real_only=0. The same selected cases were subsequently compared through actual signed middleware; desktop/mobile React browser checks with a synthetic test branch verified the default global filter, disabling it and signed branch visibility. Other filters and full browser parity remain unverified.

An additional branch-session SQLite comparison checks all four combinations of unsuccessful and zero-amount filters against legacy, including a pending zero-amount row. Both endpoints returned the expected synthetic IDs; no payment was initiated. Other status values, roles, pagination and browser behavior are not established by this test.

Actual signed middleware SQLite coverage now also checks payment-list isolation for two branches, anonymous and invalid signatures, and a branch admin presenting another branch's signed link (own records only). This does not establish signed filter parity or a complete permissions audit; no payments were performed.
| Payouts | create | central outside branch context | React local record creation uses transactional idempotency key and browser retry storage; synthetic desktop/mobile, concurrent SQLite connections, reconnect, browser retry and schema upgrade tested; mixed-version deployment remains unverified; no money transfer |
| Statistics | view/filter | both scoped | partial report, date filter and 7/30/90-day ranges, payout record creation and central revenue distribution and funnel pie visualizations implemented; additional role and financial parity tests required. Synthetic central and branch desktop/mobile checks passed; mobile navigation succeeds after opening the menu |

Selected central and branch finance values were compared with legacy on synthetic shared rows and stubbed balances. This does not verify the underlying SQL aggregates or complete financial parity.

Separately, real temporary SQLite queries were tested with synthetic payment records for inclusive start/exclusive end boundaries, pending exclusion, two-branch isolation, promo totals and test-branch exclusion. Other aggregation cases and complete financial parity remain open; no payment was executed.

Actual signed middleware statistics GET tests additionally cover anonymous denial, central signed branch context, invalid signature and a branch administrator using another branch's link; only the authorized branch is returned. This read-only coverage does not establish a complete permissions audit.

Statistics API date tests cover leap day, invalid and reversed dates, and overflow of the exclusive end at 9999-12-31. An isolated SQLite ASGI comparison confirms this maximum date returns 400 from React but 500 from legacy (the latter overflows computing the exclusive end). This is an intentional documented difference in observed behavior, not full date parity; legacy is unchanged.

An isolated branch-session SQLite comparison of payout rows confirms both legacy and React include payouts dated on the first and last day of March and exclude rows immediately outside that period. The test inserts synthetic records directly; it does not create payouts via either application or cover all roles and date formats.

Branch statistics now repeats legacy's notice that advertising-link click statistics are not collected. Frontend build and statistics API tests passed; desktop/mobile browser verification was blocked by fixture connection refusal.

The previously blocked browser check subsequently passed on a synthetic signed branch session: at 390 and 1280 px the actual in-memory API returned 200 and the notice was visible. This does not verify actual advertising-link tracking or full visual parity.

After freeing explicitly identified session test caches, desktop/mobile synthetic actual API checks passed: the notice appeared in signed branch context and not in central global context. The earlier refusal was caused by a full filesystem.

Statistics clears prior report on period change or retry so stale financial figures do not remain after a failed request; date inputs are retained and the same query can be retried. Desktop/mobile signed branch synthetic API test intercepted a delayed 503 and then retried against the real API. Other roles and overlapping requests are not covered by this browser check.

The same delayed-503 and actual API retry scenario was subsequently checked desktop/mobile for a central global synthetic session: the prior report period was hidden while loading and on error, and the selected dates survived retry. Other roles and overlapping requests remain untested by this check.

Separately, desktop/mobile signed-branch synthetic checks delayed the first period request before API dispatch, submitted a second period and loaded it through the actual API, then released the first interception. The newer report remained visible. This checks client cancellation of one overlap, not a delayed response already committed by the server or all races.

A further desktop/mobile signed-branch check fetched the first period successfully from the synthetic API but held its response in the browser interceptor until after the second period loaded; the second report remained visible after release. This covers that cancellation/response ordering only, not all races or roles.

The loaded report now labels its actual inclusive period separately from editable date inputs, following legacy's report-period label. Desktop/mobile synthetic signed branch tests through the real API confirmed editing the input does not relabel old results and submitting a new range updates the label. Other roles and visual parity remain unverified.

The central payout form stays mounted but hidden while a statistics request is pending or fails, retaining an unsent draft without showing stale financial data. Desktop/mobile synthetic global API tests simulated a delayed 503 and verified the draft after actual API retry; no payout was submitted. In-flight payout interaction and context changes are not covered by that browser check.

Subsequently desktop/mobile browser checks intercepted and delayed a synthetic payout POST while changing the statistics period via the actual synthetic API. The retry control stayed disabled during the in-flight request and only one POST was intercepted; the synthetic response restored the confirmation. No payout reached the API. Context switching and multiple tabs remain unverified.

Empty branch promo purchase and payout tables show legacy-equivalent messages, verified in a synthetic signed-branch browser fixture on desktop and mobile. Central desktop/mobile payout checks confirm the empty row spans three columns and disappears when a synthetic in-memory payout is present; no payment or transfer was made.
| Notifications | list/create/delete/test | branch context | list/create/delete and confirmed test send implemented; scoped CSRF and synthetic stubbed desktop/mobile test checked; ambiguous delivery warns against blind retry, no idempotency guarantee. Actual Telegram delivery and broader role checks remain |

Notification list loader now rejects a successful response lacking an `items` array instead of marking an unusable list ready; Node tests cover malformed current responses, missing context and HTTP failure. This is loader-level coverage, not browser verification or validation of each rule's fields.

The notification loader also rejects noncanonical positive-decimal branch context headers before publishing the list. Node regressions and isolated notification API tests passed. Synthetic signed-branch browser tests on the rebuilt UI at 390/1280 px show the error and no form when the actual response header is replaced with `central`; an unmodified response displays the form. Writes were blocked and none attempted. Header syntax validation does not authenticate the context or detect subsequent session changes; no notification was sent.

Built React was subsequently checked at 390 and 1280 px in an isolated signed branch fixture: an intercepted first list response `{}` with HTTP 200 displayed the list-load error; «Повторить» fetched the actual synthetic API, displayed its rule and cleared the error. No notification was sent; other malformed shapes, individual rule fields and other roles were not checked in this browser scenario.

Legacy renders its notification rules on page load; React additionally supports in-place refresh. In an isolated signed branch browser at 390/1280, after loading a real synthetic rule and entering a draft, an intercepted delayed 503 refresh hid the old rule and disabled creation while loading and after failure; retry against the real synthetic API restored the rule and creation control while retaining the draft. No create, delete or send was performed; other roles, session switching and concurrent mutation were not covered.

An actual signed-middleware synthetic SQLite test covers notification rule creation by a branch administrator presenting another branch's valid link: GET returns own branch context; missing CSRF gives 403 and foreign explicit context 409 without a write; valid own context creates only in the administrator's branch. No notification is sent. Omitted context, other roles and concurrency are not established by this scenario.

The same branch-role test now also creates a synthetic rule without the optional context header: it is stored only in the administrator's own branch despite the foreign signed link. This compatibility path does not detect stale-form context; no notification was sent.

In a controlled isolated branch-browser check, an intercepted notification-list GET held during JSON parsing disabled the refresh button until released. Only one request was exercised; this neither reproduces nor rules out stale results after navigation or mutation. No notification was sent.

An additional controlled browser check at 390 and 1280 px delayed the first intercepted list JSON, navigated away and back, loaded a different synthetic list, then released the old JSON. The first request's signal was aborted and the new list remained visible without the old item at both widths. This checks unmount/remount navigation, not an in-place server session/context change or mutation race; responses were substituted and no notification was sent.

Unresolved stale-context defect: on an isolated actual signed-session fixture, at 390 and 1280 px a branch-1 notification response was held during JSON parsing while another tab replaced the session with branch 2. After release the open UI displayed branch 1's rule, while a fresh API GET returned branch 2's rule and context. No notification or write was submitted. SessionMiddleware stores the session in a cookie; a one-time verification request cannot eliminate a subsequent session-change race. A cross-tab/session-change invalidation design and regression coverage are still required; do not treat explicit write context checks as clearing stale displayed data.

Partial mitigation: notification list hides and aborts on window blur or hidden document, reloads on focus/visibility, and publishes branch and parsed list together only if the request remains live. Node regression tests cover aborted late success/error. On the signed-session fixture, synthetic blur/focus events at 390/1280 with an actual second-tab session switch kept the current branch-2 rule after the delayed branch-1 JSON was released. Headless `bringToFront` did not generate the expected blur, so actual browser tab-switch behavior was not verified. Cookie/session changes without focus/visibility events remain undetected; this is not a complete cross-tab session invalidation mechanism.

Follow-up attempted headed Chromium under Xvfb using `/tmp/opencode/remna-visual-tools/notification-headed-check.cjs`: bringing a second tab forward timed out waiting for the first signal to abort (5 seconds). The environment has Xvfb but no identified window manager; this does not establish actual desktop focus behavior. A separate cross-tab mechanism needs to cover legacy login/logout and branch-context changes, not just React-originated signals; HttpOnly cookie changes are not directly observable in client JavaScript. No change to the mitigation was made from this inconclusive attempt.

Actual signed-middleware synthetic SQLite regression now establishes transition points for a future protocol: successful legacy central login, enter branch, exit branch, logout and branch login each return a redirect with a session cookie; subsequent notification reads observe respectively branch 2, no branch (403), unauthenticated (401), and branch 1. Branch authentication is stubbed. This tests server transitions only, not cross-tab detection. A pre-submit notification alone is unsafe because the receiving tab could reload before the POST sets the new cookie; post-transition signalling and failed/interrupted transitions need an explicit design.

An unintegrated prototype in `/tmp/opencode/session-transition-prototype.mjs` models begin/done by opaque transition ID, hides while any operation is pending and remains fail-closed on interruption or uncertain completion. Node tests cover overlapping operations, unrelated completions and interruption. It is not a browser signalling solution: a new tab may miss begin, a sender may terminate without completion, and durable state, cookie-commit ordering, multi-tab concurrency, recovery and legacy/React wiring remain unresolved. Nothing from this prototype is connected to the application.

An additional unintegrated per-transition storage-marker prototype tests simulated new-tab discovery, independent overlapping markers, interrupted transition and inaccessible storage (four Node tests across both prototypes). Its storage is a mock: it does not establish atomicity between checking markers and rendering, actual storage-event delivery, completion after cookie installation, recovery, or legacy integration.

Controlled same-origin browser investigation with an isolated signed-session fixture: another tab received actual localStorage add/remove events, a newly opened tab read a pending marker, and an interrupted marker remained visible to another new tab. A real legacy logout was performed only against the synthetic in-memory app: after its fetch settled, a fresh API request in the second tab returned 401 before the marker was removed. Fetch with `redirect: 'manual'` yielded `opaqueredirect`/status 0, so it cannot itself distinguish success from other redirects. This is one ordered logout experiment, not proof of login/branch transitions, interruption recovery, races, ordinary form navigation or a deployable protocol. No app integration or external effects.

Attempted ordinary-form legacy login and branch enter with localStorage markers on an isolated browser fixture. An initial fixture-only missing database injection caused a 500 on the login destination; after correction logs show successful 303 POST redirects and 200 destination GETs. Playwright navigation waits nevertheless timed out before second-tab cookie/marker assertions. This attempt is inconclusive and establishes no cookie-order guarantee or usable invalidation protocol.

The navigation issue was identified: the legacy branch-enter form uses `target="_blank"`. An isolated fresh browser context using the real form and popup observed central login POST 303, then a second tab's session GET 200 while the login marker remained pending. After branch-enter popup loaded its destination, the second tab's notification GET returned 200 with branch context 2 while the enter marker remained pending. Markers were manually controlled; this verifies only those observed successful orderings, not delivery during interruption, automatic protocol recovery, racing requests, or cookie changes from other mechanisms. No application integration or notification send.

An isolated interrupted-login browser experiment delayed the actual legacy POST response after its handler returned but before the response was delivered. A manually inserted localStorage marker remained pending when the sender tab closed and was readable by a newly opened tab; the other tab's session API returned 401 before and after closure and after release in this run. This covers one pre-response interruption only; it does not prove behavior after cookie headers, automatic marker handling, safe recovery or concurrency. The prototype remains unintegrated.

Another isolated login fixture forwarded the actual POST response headers while delaying its body. The browser observed POST 303 and the second tab's session API returned 200 before and after closing the sender; the manually inserted marker remained pending and was visible in a new tab. Thus interruption after headers can leave a changed session and an unresolved marker. No automated recovery or marker removal was attempted; the test does not prove safe recovery or cover branch transitions or racing responses. The fixture was stopped and the protocol remains unintegrated.

An additional isolated browser recovery counterexample held the real legacy login response while keeping its sender open. The other tab read session 401 with a pending marker; after releasing the response, POST returned 303 and the other tab read session 200 with the same marker. Therefore one session check (or an arbitrary timeout) does not fence an in-flight Set-Cookie response. No recovery was performed; safe recovery needs a mechanism that accounts for outstanding responses and mixed legacy clients, not just re-reading current state.

Separate actual signed-middleware read coverage uses distinct synthetic rules in two branches: anonymous request is 401, invalid signature 403, central signed contexts return only their selected rule, and branch administrator 1 presenting branch 2's valid link receives only branch 1's rule and message. No notifications sent; this does not cover all roles or changes during a request.

Broadcast draft validation additionally has actual signed middleware coverage: anonymous, missing CSRF and invalid signatures are rejected, stale branch payloads conflict, and a branch administrator presenting another signed branch remains scoped to their own. A valid synthetic draft succeeds without creating broadcast history or sending messages. This does not audit the send endpoint.

Broadcast status signed-middleware coverage additionally checks branch administrators presenting another valid branch link: a foreign request is 404 and an own request remains accessible, without returning its message text. Both responses have no-store. Synthetic history only; no delivery.

Notification list condition and scheduling labels now follow legacy's human-readable descriptions, including trial purchase semantics; the editor lists supported HTML placeholders. Desktop/mobile checks used mocked rule responses for positive, negative and zero interval cases. Actual scheduling and visual parity are not established by this display check.

Notification editor now also repeats legacy's GIF `animation.file_id` guidance. Desktop/mobile signed synthetic branch checks displayed the hint via actual read API; no media or notification was sent. Real Telegram file-ID validity remains unverified.

Notification creation fields are disabled while an operation is in progress, preventing later edits from being cleared by an earlier success. Desktop/mobile signed synthetic branch checks intercepted a delayed 503: eleven fields were disabled, the draft survived and editing resumed; no rule was created. Successful response, overlapping submissions and uncertain create outcomes remain unverified.

After a dispatched create fails, the UI now warns that its outcome may be unknown and asks the operator to refresh and check the rule list before retrying. Desktop/mobile signed synthetic branch checks aborted the POST before it reached the API, observed the warning and preserved draft. This is advisory, not idempotency or reconciliation; actual response loss after commit is untested.

The notification list now has a read-only refresh button that preserves the creation draft. Desktop/mobile synthetic signed-branch checks observed a successful real API GET and preserved input. Failed refresh, loading indication, context switching and reconciliation of an actual lost create response remain unverified; old list entries may remain visible on refresh failure.

Follow-up on a separate in-memory branch SessionMiddleware fixture: at 390 px an intercepted refresh GET returned 503; the UI showed an error, hid the rules table, disabled creation and retained the draft. After resizing to 1280 px, those error-state assertions still held; removing interception and retrying produced an actual GET 200, restored the table and enabled creation while retaining the draft. This checks one failure/retry sequence, not a separate desktop failure or signed-middleware browser scenario; no notification was created or sent.

The list now hides old entries and actions during refresh and after failure, showing loading or retry guidance while retaining the creation draft. Desktop/mobile signed-branch synthetic checks intercepted a delayed 503 and retried against the actual API; both states hid the table and the draft survived. Context switching and actual lost-create-response reconciliation remain unverified.

After a dispatched create fails, creation is blocked until a successful list reload and an explicit operator acknowledgement. Desktop/mobile signed synthetic tests aborted the POST before reaching the API and checked the block, actual GET, acknowledgement and preserved draft. This is a component-local guard: reload, navigation, multiple tabs, concurrent sends and actual response loss after commit can bypass or invalidate it; it is not idempotency.

React notification creation now sends its list's branch context; an actual signed middleware SQLite test verifies stale context and CSRF failures without creating a rule. Synthetic desktop/mobile browser checks substituting the signed context on POST returned 409, preserved drafts and created no rules; this is not a UI-driven switch. The check remains optional for older clients. No delivery occurred in these tests.

Notification deletion also checks React's list-context header after CSRF; signed middleware SQLite tests cover stale context, invalid signature, scoped lookup and synthetic deletion. Synthetic desktop/mobile browser checks substituted the signature on DELETE and observed 409 with both rules intact; this is not a UI-driven switch. The header remains optional for older clients.

Notification test-send additionally has signed middleware coverage on temporary SQLite: stale context, missing CSRF, invalid signature and another branch's rule are rejected before delivery; a matching request reaches a stub. No Telegram messages were sent. This is selected security coverage, not a newly migrated operation or complete audit.

React test-send now obtains the branch from the loaded rule list rather than the separate media library. Synthetic desktop/mobile checks with media unavailable and intercepted POST confirmed the list context and CSRF are sent; simulated 409 displays a conservative uncertain-delivery warning. Actual delivery and UI-driven context switching remain unverified.

The UI now distinguishes 409 stale branch (refresh list) from 502/network uncertainty (check recipient before retry). Mocked desktop/mobile 409 and 502 checks passed, with no delivery. First browser connection was refused before fixture startup; retry passed.

| Broadcast | preview/send/history | branch context | scoped history, audience count, draft, HTML check and sending with optional branch-library media, Telegram file ID or HTTP(S) URL implemented; atomic claim and read-only status support reconciliation. Media API and desktop/mobile checked with delivery stub; actual external URL retrieval, file-ID validation, delivery, multiprocess API, multi-tab and Telegram rendering unverified. Media content is not snapshotted and could change during delivery |

Removed obsolete broadcast copy claiming sending and media selection only work in legacy; the legacy link and draft-not-transferred caveat remain. Desktop/mobile signed synthetic context display checked without sending; this is a copy correction, not new delivery functionality.

Broadcast history can now be refreshed without sending or discarding the draft. Old history is hidden while loading and on failure; desktop/mobile signed synthetic branch checks intercepted delayed 503 and successfully retried the actual API. A successful history refresh does not prove an in-flight request cannot commit later; status reconciliation and delivery remain separate.

The history view now states the repository's 50 most recent records limit and API's 180-character message truncation, and warns absence does not prove delivery did not or will not start. Desktop/mobile synthetic signed-branch actual API checks confirmed the notice. This adds no pagination or durable delivery reconciliation.

An actual middleware SQLite test covers history reads for two signed branch contexts, anonymous and invalid signatures, and a branch administrator presenting another branch's valid link (own branch data only). No delivery was performed; this is selected read-access coverage, not a complete authorization audit.

The broadcast audience count for `all` is also checked through actual middleware with two synthetic branches of different sizes, anonymous and invalid signature requests, and a branch administrator presenting another branch's signed link. The result remains scoped to their own branch. Filtered `trial_lapsed` and `active_purchased` counts are now also checked with synthetic subscriptions and a synthetic succeeded-payment row, for central signed branch contexts and a branch administrator presenting another branch's signed link. These read-only checks send no broadcast and execute no payments; a full role audit remains unverified.

Source review of the audience selector shows that its fetch uses AbortController on audience change and clears the count; the message draft is independent state. This alone does not establish that an already-resolving older response cannot overwrite the newer count or branch, nor that draft preservation works across failures. A controlled delayed-response browser test is needed before claiming that behavior; do not send broadcasts during that test.

Synthetic local browser check intercepted audience requests: a delayed trial response was released after the purchased audience displayed 222, then an all-audience request returned 503. The error appeared, count cleared and the synthetic message draft remained. No broadcast was sent. This sequence does not establish the final count immediately after the late response or test a response already resolving inside fetch; stale-response races remain unproven.

An additional controlled browser test delayed JSON parsing after fetch resolved: before the fix the stale response replaced count 222 with 111 for the wrong audience. The audience effect now checks its abort signal before applying either response or error. After rebuilding, synthetic desktop (1280) and mobile (390) retained 222 and the draft after releasing stale JSON (with a different synthetic branch ID). This is a controlled browser scenario, not an automated regression test or proof of all races; no broadcast was sent.

The UI now uses `broadcast-audience.mjs`; its automated Node tests delay JSON parsing and assert stale success cannot replace either count or branch, stale failure is ignored, and a current failure is reported. `node --test src/broadcast-audience.test.mjs` passes two tests. These exercise the actual loader with synthetic fetch, not React lifecycle or a browser integration; the earlier browser check preceded this extraction.

After extraction and rebuild, the synthetic local browser repeated the delayed-JSON scenario at 390 and 1280 px: the selected purchased audience retained count 222 and its draft after a stale response with count 111 and a different branch ID completed. Broadcast writes were blocked by the fixture's fetch override and no send was attempted. Branch state and delayed-error behavior were not separately observed in this browser check.

The audience loader now rejects a response whose audience differs from the requested selection, whose branch is not a positive safe integer, or whose count is not a nonnegative safe integer. Node regressions cover malformed responses; a synthetic browser at 390/1280 displayed an error instead of an intercepted wrong-audience count. A separate fresh browser context received the actual synthetic API response (branch 1, all, count 1); actual display of that response and real delivery were not established in this check. No send occurred. This validation does not establish that the session remains unchanged after counting.

Signed-middleware status regression additionally checks existing, absent and malformed request keys without branch context: anonymous requests all return 401 and central sessions without a branch all return 403. Synthetic SQLite only; no broadcast delivery is invoked. This is not a timing side-channel audit or a complete authorization audit.

Subsequent fresh-context synthetic browser checks at 390/1280 used actual API responses: the all audience showed one recipient and the send control was enabled with a draft; selecting trial_lapsed showed zero and disabled it. No button was clicked and no send occurred. A Node regression separately verifies zero is accepted as a valid count; stale-session and actual delivery remain unverified.

Changing the selected audience now clears the previously returned branch ID together with the count. In synthetic signed-branch browser checks at 390/1280, after an actual successful count, a delayed intercepted 503 for the next audience disabled HTML validation during loading and after failure. No validation or send was invoked. This is a component-state safeguard, not detection of a session change without an audience change; status-reconciliation behavior was not exercised.
| Design/media | view/save, upload/library/read | branch context | scoped text/effect, input placeholder and button caption/color editing, reply-menu, purchase-menu, account-menu, support, trial-available, trial-success, replace-confirm, payment-methods, payment-activated and payment-renewed layout JSON editing, local media upload/list/preview, slot configuration and Telegram file-ID/HTTP(S) URL assignment implemented; support layout has no identified bot consumer; optional MP4 compression exists in React and invokes unsandboxed host FFmpeg with file-protocol access; isolation and resource controls are not verified; URL availability unverified and upload checks signatures, not complete file validity |

React message editor now exposes legacy's variable reference using the shared `DESIGN_VARIABLE_HELP` via the scoped design-text GET. The GET is read-only and does not require CSRF; existing text mutations still require it. Synthetic branch-session API tests verify anonymous/global rejection and shared contents; actual API and built UI displayed 19 entries at 390 and 1280 px on an isolated in-memory fixture. No Telegram messages sent; this does not establish full design parity or signed-link middleware coverage for this addition.

An actual signed-middleware synthetic SQLite test covers welcome-text writes by a branch administrator presenting another branch's signed link: missing/invalid CSRF 403, foreign payload 409 without changes, own payload 204 with other branch unchanged. Separately, built UI and in-memory central-session fixture at 390/1280 retained edited drafts and showed a context error after fixture-driven session switching (PUT 409). The browser fixture does not run signed middleware; other text keys, roles and concurrency remain unverified.

An additional central signed-middleware test switches the signed branch between session token acquisition and text PUT: absent CSRF yields 403, stale branch payload 409 without changing either branch, and matching branch-2 payload 204 changes only branch 2. This is an API test, not a signed-middleware browser interaction or exhaustive concurrency audit.

React sales rows now show registration bounds returned by the existing scoped API and translate subscription/purchase status values; rules and mutations are unchanged. Isolated in-memory branch UI displayed a synthetic row at 390 and 1280 px; focused sales tests include scope and CSRF. No delete or external operation was performed.

Message text headings now use the same labels as legacy, shared in `admin/routers/design.py`; React retains the internal key and displays a live, escaped 400-character source-text excerpt. HTML is intentionally displayed as text, not a Telegram rendering. Isolated branch-session browser checked heading/excerpt at 390 and 1280 and saved a synthetic HTML text at 1280 through actual API/CSRF, with tags displayed as text; focused tests cover existing scope and CSRF paths. This is not full visual parity or a real Telegram preview.

Actual signed-branch middleware upload test denies stale branch-1 upload in branch-2 context with or without CSRF, rejects an invalid signature and creates no temporary media files. This is selected authorization coverage, not validation of complete media contents.

Actual signed-middleware SQLite regression also checks a branch-1 administrator presenting a valid branch-2 link when editing tariff-button emoji: branch-2 payload is rejected (409), missing CSRF is rejected (403), and a matching branch-1 payload saves only branch 1. This tests one button endpoint, not every design field or Telegram emoji validity.

An actual signed-middleware SQLite test separately checks media URL assignment under the same foreign-link scenario: explicit foreign branch is rejected (409), missing CSRF rejected (403), and own-branch assignment leaves the other branch unchanged. The synthetic URL is only saved as text, never fetched; URL availability and other slots are not verified.

Legacy design save field reconciliation confirms the ten active layout keys and calculator-term emoji have React editors; MP4 compression remains unported. `command -v ffmpeg` returned exit 1 in the development environment; file-access isolation and resource limits of an eventual implementation remain unverified.

An automated source-inventory regression now compares both legacy design page and save-handler button key lists against React's `DESIGN_BUTTON_KEYS`; focused inventory, button emoji and text suites passed 15 tests. This guards the enumerated keys only; it does not demonstrate visual parity or browser functionality. Full `PYTHONPYCACHEPREFIX=/tmp/opencode/compile-context-updates PYTHON=.venv/bin/python bash ./init.sh` completed before this added test with 1328 passed, 6 skipped, 53 warnings and successful compilation.

Synthetic SQLite comparison of a partial calculator emoji save confirms React's per-term PUT preserves other term values, while legacy `/admin/branch-design` with absent term fields clears those fields. The test exercises a deliberately partial legacy form, not the normal complete browser form. React does not reproduce that destructive omission side effect; no application change was made.

Legacy design page and save route both enumerate the same ten active layout keys. `account_actions_layout` and `account_link_layout` are older fallback inputs, not separate editors in that page. A synthetic SQLite test confirms that when `account_menu_layout` is absent and both old keys are set, React GET matches the actual legacy `keyboards.account_layout` ordering without writing the primary setting. This is one fallback case, not exhaustive historical-data coverage.

React upload rejects explicit compression requests rather than silently accepting an uncompressed file; a synthetic multipart test verifies 400 and no write. Legacy FFmpeg permits file protocol without filesystem sandbox; ffmpeg and bwrap were not available in the development environment. This does not implement compression or establish legacy isolation.

The React upload form now explicitly warns that MP4 compression is unavailable and files upload uncompressed, with a 20 MB limit. Build and synthetic desktop/mobile display checks passed; media-list response was stubbed and unrelated fixture API console errors occurred. No upload was performed in that browser check.

The same isolated upload test checks that explicit `compress=false` preserves the uploaded synthetic bytes. The full standard suite passed after the guard implementation, before this additional test assertion.
| Monitoring | dashboard, events, groups, stream, health, traces | central | summary, health, basic chart, event/group filters and pagination, local trace, opt-in incremental polling and journal/group refresh implemented for central outside branch context; SSE and chart parity remain; Grafana/Tempo link generation exists but live integration remains unverified; offset pagination can shift on deletion |

Chart visible and accessible descriptions now reflect the selected period and bucket. A synthetic desktop/mobile browser check used mocked timeseries; other monitoring endpoints were disabled. This does not establish chart parity.

Central monitoring now offers the legacy-validated optional Grafana URL, without probing it and with an availability caveat. Isolated tests verify authorization and URL validation; mocked desktop/mobile browser checks cover configured and absent links. API-to-browser integration and live Grafana remain unverified.

API-to-browser integration was subsequently checked desktop/mobile on a synthetic central session: actual health endpoint returned a stubbed Grafana URL and React rendered the same visible href. The monitoring source and URL function were stubbed, so URL validation and live Grafana availability were not exercised by this browser check; the link was not opened.

During that check the unrelated timeseries endpoint returned 500 because the fixture incorrectly stubbed its response as a list instead of the required dictionary. This is a fixture error, not evidence of a production timeseries failure; it also means this check does not establish an error-free monitoring screen.

With that fixture corrected, desktop/mobile central-session initial load returned 200 from health, summary, timeseries, groups and events; the Grafana link matched and no browser pageerror was observed during the check. All monitoring sources remain synthetic stubs: this does not test real data, live Grafana, later polling or every console message.

Support layout use was characterized separately: `handlers/user_commands.py` builds its sole contact button directly and does not read `support_layout`. A stubbed handler test confirms this selected path without sending a message. The React editor's existing caveat remains appropriate; behavior was not changed, and other possible support entry points were not exhaustively audited.

The React caveat now explicitly identifies the checked support-button handler and says it constructs the contact button directly. Its visibility was checked desktop/mobile in a synthetic signed branch session. Other support entry points remain unaudited; no bot behavior changed.

Health endpoint access is additionally checked through actual signed middleware with synthetic summary and resources: anonymous, branch role, signed branch context and invalid signature denied; central global access succeeds. This is selected read-only authorization coverage, not full monitoring role verification.

Incremental events have separate actual middleware coverage with a stub event source: anonymous, branch role, signed branch context and invalid signature are denied without reading events; central global succeeds with cursor and metadata redaction. This does not establish lossless polling or complete monitoring authorization.

React monitoring also displays a local point-in-time process RSS and database disk free snapshot through a shared legacy helper. Isolated tests use synthetic resource readings and error responses; mocked desktop/mobile browser checks cover values and unavailable state. Actual service integration remains unverified.

React trace view and grouped event children now offer optional validated legacy Tempo/Grafana links, with no network probe and an explicit availability caveat. Group correlations use the legacy local batch lookup. Isolated authorization and configuration tests cover the APIs; synthetic desktop/mobile browser checks use mocked trace and group responses. API-to-browser integration and live Grafana remain unverified.

Synthetic grouped lookup failure testing verifies the API remains available with unavailable status and does not expose exception text or private event fields. The UI advises using the event log for this status; that new browser state is unverified. This is selected error-path coverage, not a full security audit.

Individual trace unavailable status also advises using the log; synthetic mocked desktop/mobile browser checks verify the message and absence of a link. Actual Grafana and API-to-browser integration remain unverified.

Unavailable messages were subsequently corrected to distinguish failure to obtain a link from Tempo availability, which is not probed. Corrected trace and grouped wording was checked in desktop/mobile browsers with mocked API responses; actual API-to-browser integration remains unverified.

An isolated mocked legacy synchronization test demonstrates that after a remote renewal timeout the referral is already claimed and a second synchronization does not retry or reconcile the renewal, despite reporting no errors on that later run. The timeout may represent either remote success or failure. The React sync operation remains unavailable; no external request was made by this test.

The unconnected subscription rotation decision prototype validates request and stored identities as nonempty unpadded strings and fails closed on malformed state. This pure decision function provides no durable coordination or authorization and does not make link rotation available.

An isolated experimental SQLite reservation primitive serializes participating connections per user and survives reconnection. Its schema is not applied by the application; legacy writers bypass it, and it has no secure result storage, recovery or authorization. It must not be connected as a safe rotation implementation.

The experimental reservation can conditionally record an unknown outcome for the matching pending key; unknown remains blocked after reconnect, not proof of remote completion. Separately, signed valid and invalid branch contexts were checked through actual middleware against username GET/PUT with and without CSRF, with no credential changes. This is not a complete permissions audit.

Isolated tests simulate interruption before the experimental reservation commits and a successful commit followed by a synthetic error; the former rolls back, and the latter stays reserved after reconnect. These do not test actual storage faults or a remote revoke and do not make rotation safe to expose.

An isolated concurrent SQLite test also covers unknown transition racing a different key. Signed valid and invalid branch contexts through the actual middleware deny technical settings reads and writes for own and other branches, with and without CSRF; synthetic target data remained unchanged. Neither result establishes complete coordination or authorization coverage.

Global settings and maintenance were additionally tested through the actual signed-branch middleware on a temporary database: valid and invalid branch links deny global reads and writes, including writes with and without CSRF; both settings remain unchanged. This is not a complete authorization audit.

Actual middleware tests additionally cover anonymous requests, branch-admin sessions with a valid CSRF token, and central sessions with missing or invalid CSRF for both global setters; both synthetic settings remain unchanged. Central authenticated read succeeds. These are selected role and CSRF cases, not a complete audit.

Broadcast status and stale send were tested after a synthetic session switch from branch 1 to branch 2: the other branch's request is 404, a stale send is 409 with CSRF and 403 without it, and delivery is not invoked. This does not cover signed-link middleware or real Telegram delivery.

An additional synthetic SQLite test now exercises the actual signed-link middleware: branch 1 status succeeds, branch 2 cannot read it, stale send is rejected with and without CSRF, invalid signatures are denied, and the delivery stub is never invoked. Real Telegram delivery and UI-driven switching remain unverified.

Statistics funnel first-stage label matches legacy (“Пользователи в базе”). When counts are not nested, React displays the counts and a warning instead of a misleading circular funnel. This is a presentation correction, not verification of the underlying financial or funnel calculations; synthetic unordered values were checked on desktop/mobile.

Statistics payout visibility was additionally checked with two synthetic branches: each branch sees only its own payout, while central sees both. Existing isolated payout-write tests cover central-only access, missing CSRF and retry idempotency. Branch-one payout display was checked desktop/mobile; this is not a complete finance or security audit.

An isolated concurrent-connection test covers the current legacy and React payout implementations competing for the same balance: only one 70-unit local record succeeds against a 100-unit balance. This does not establish compatibility with older deployed code or idempotency of legacy retries, and does not transfer money.

Payment registry supports legacy 10/20/25 page sizes. The read-only API validates the size and preserves branch scope; synthetic tests cover separate pages and branch/central visibility, and desktop/mobile browsing was checked. Excel export remains unfiltered as in legacy. No CSRF is needed for these read-only operations.

React Excel export was additionally checked with temporary database branch-context switches: each workbook contains only its current branch, invalid or stale contexts are rejected, and a formula-like payment ID is stored as text. Signed-link middleware and browser downloads are not covered by this additional test.

A further isolated test exercises the actual admin middleware with a signed branch-2 link and central session: the React workbook contains only branch-2 payments, and an invalid signature gets 403. Browser download and all other signed-link roles remain unverified.

The same test now also confirms a branch-1 administrator using a valid branch-2 link receives only branch-1 data, while an unauthenticated request gets 401. The link does not grant an unauthenticated session or broaden that branch role; other roles and browser download remain unverified.

Out-of-range payment page requests now clamp to the last available page as in legacy, and React adopts the returned page; focused API checks and build pass. On an isolated fixture, desktop and mobile both returned to page 1 when the stubbed payment count shrank from 31 to 9 on navigation.

User list pagination also clamps to the last page after scoped search and sorting, including page 1 for no results. Synthetic API tests cover branch isolation and both boundary cases; desktop/mobile fixture simulations of a shrinking list returned to page 1 without deleting data. This read-only change does not alter deletion or CSRF handling.

User table displays the branch Remnawave tag, matching the central legacy list; the scoped branch query now also obtains that tag using a left join, so the legacy branch list no longer shows a blank tag for an assigned branch. Synthetic branch isolation tests and desktop/mobile display passed; broader user-field parity remains open.

User creation date is displayed using the same server-side local date formatting as legacy. Synthetic branch API and desktop/mobile display checks passed; this read-only addition does not change role or CSRF handling.

User table also shows legacy start, trial, connection and purchase badges, including accessible yes/no labels. The scoped GET supplies existing trial and purchase flags. Synthetic role-scoped API and desktop/mobile checks passed; the start badge follows legacy's unconditional display.

User subscription device and traffic limits are displayed using legacy's values and zero/absent fallback. Scoped API and synthetic desktop/mobile checks passed; no subscription update is performed.

The user list includes legacy totals for all, active, expired and absent subscriptions, calculated after scoped search and before pagination. Synthetic branch API and desktop/mobile checks passed; this is read-only and does not complete overall user parity.

React user status is now classified once per row per request and reused for sorting, summary and displayed status, avoiding double counting if a subscription expires during response construction. Remaining-time labels are still calculated separately, and this is not a common-time snapshot across all users.

Status and remaining-time labels now also share a single UTC instant for the whole React user-list response. Legacy callers of `_is_active` retain their existing default clock behavior.

User pagination offers legacy 10/20/25 page sizes, resetting to page 1 on change. Scoped API tests cover size validation and last-page clamping; synthetic desktop and mobile pagination passed. No CSRF is required for this read-only GET.

User subscription remaining-time label uses the shared legacy formatter, alongside the existing raw expiry date. Scoped API and synthetic desktop/mobile display were checked; the label is calculated on request, not continuously refreshed.

Synthetic API audit additionally checks central-admin branch-context isolation for user search and summary, including an invalid signed-context parameter. This is a selected read-only path, not a complete authorization or CSRF audit.

An actual signed-middleware synthetic SQLite test now checks identical search text across branches of different sizes: anonymous request 401, invalid signature 403, central signed contexts return only their rows and scoped totals/summary, and branch administrator 1 presenting branch 2's valid link gets only branch 1's row and counts. This covers selected read paths, not all sort keys, subscription states or authorization cases.

An expired central session branch context referencing a nonexistent branch is rejected with 403 in the synthetic user-list test, rather than falling back to all branches. This checks the session-context path only, not every signed-link or middleware path.

Design text stale-editor audit: after an actual synthetic session context switch from branch 1 to 2, saving a payload loaded for branch 1 is rejected (409 with CSRF; 403 without) and neither branch text changes. This covers the text endpoint, not every design operation or a browser multi-tab workflow.

The stale text editor was also checked in two browser tabs sharing an isolated synthetic session: switching the fixture context in the second tab and saving in the first displayed the context-change warning. The warning was present at desktop and mobile viewport sizes; the switch used a fixture endpoint rather than the production navigation.

An isolated session-switch test covers all ten React design layout endpoints: after loading branch 1 and switching to branch 2, a stale layout write returns 409 with CSRF and 403 without it, leaving both settings unchanged. This is API coverage, not a browser check of each layout or a complete security audit.

The same isolated test now checks missing and invalid CSRF tokens before switching context for all ten endpoints: both yield 403 and neither branch setting changes. It exercises a synthetic central session, not every role or the actual signed-link middleware.

All ten layout endpoints additionally have actual signed-link middleware tests with a synthetic central session: missing CSRF and invalid signature return 403, a branch-1 payload submitted in branch 2 returns 409, and neither setting changes. A separate branch-role test with another branch's signed link verifies missing/invalid CSRF 403, a foreign branch payload 409 without writes, and valid own-branch PUT 204 without changing the other branch. Individual layout browser interactions and broader role/concurrency coverage remain incomplete.

Separately, all ten endpoints were checked through actual signed middleware as branch administrator 1 presenting a valid link for branch 2: each loaded payload identified branch 1, rejected a write without CSRF, and saved with CSRF to branch 1 while branch 2's synthetic setting remained unchanged. The saved payloads were loaded defaults, not edited layouts; browser interaction is not covered.

Eight multi-button layouts additionally round-trip an edited reversed order through the React API and legacy `configured_button_rows` reader on synthetic SQLite. Two single-button layouts cannot meaningfully reorder. This test uses a minimal session middleware, not signed-link middleware or browser UI, and does not exercise Telegram delivery.

The shared layout editor disables its JSON textarea during save and synchronously guards overlapping submissions. Desktop/mobile signed synthetic checks for the reply layout intercepted a delayed 503: two immediate submits generated one PUT, the textarea was disabled during flight and its draft survived failure. No write occurred; cross-tab concurrency, actual success and other layouts' browser interactions remain unverified by this check.

The reply-layout success path was subsequently checked desktop/mobile with signed central branch context and the actual API using in-memory SQLite: reversed rows saved with PUT 204, field disabled while delayed and re-enabled after success, and branch-1 readback matched. Branch-2 readback remained the default in both observations, although this check did not independently assert its initial value. Other layouts and cross-tab behavior remain unverified in this browser check.

The input-placeholder editor now disables its field during save, guards same-component simultaneous submits, and clears its success message on editing. Desktop/mobile synthetic signed-central-branch checks held an intercepted 503 (one PUT from two submits, draft retained), then saved via the actual in-memory SQLite API (204 and readback) and verified a later edit clears success. Cross-tab behavior and other roles were not checked.

Its read endpoint is now additionally checked through actual signed middleware with distinct synthetic branch values: anonymous request 401, invalid signature 403, central signed contexts see their own value, and branch administrator with another branch's valid link sees only their own value. This is read-path coverage, not a complete CSRF or write audit.

In a branch-role session presenting another branch's signed link, actual middleware write tests additionally verify missing/invalid CSRF 403, mismatched payload branch 409 without modifying either synthetic value, and valid CSRF/current branch PUT 204 modifying only the owning branch. This is selected write-path coverage, not a complete role or concurrency audit.

For a central session, an additional signed-middleware test switches from branch 1 to branch 2: stale branch-1 payload returns 409, invalid signature returns 403, neither modifies the synthetic values, and a current branch-2 payload returns 204 without changing branch 1. UI-driven switching and concurrent writes are not covered by this API test.

Branch administrator password update now fails closed if there are zero or multiple administrator rows at the time of the update. This does not resolve concurrent legacy creation after the update, duplicate username changes, or mixed-version deployment races.

React administrator username updates likewise require exactly one row and an unused username in one conditional SQL statement; existing duplicates remain untouched. Legacy writers and mixed-version races remain outside this protection.

React administrator username read now also rejects ambiguous accounts with 409 rather than displaying an arbitrary first login. The interface warns and closes any previously open login editor. Scoped and CSRF tests pass; this does not repair duplicates or prevent subsequent legacy writes.

The ambiguous-login read warning and closing of a previously opened other-branch editor were checked against an in-memory duplicate fixture on desktop and mobile. No writes were submitted.

The username editor now discards superseded branch-load responses and closes the prior editor on a new selection. The request-generation helper has a Node unit test; a synthetic desktop/mobile browser check waited for the delayed successful first response after a second branch's ambiguity warning and confirmed the old editor stayed closed. Other editors have not been audited for the same race.

Username save completion also checks selection generation, so a stale success does not close a newly selected editor and a stale error names the originating branch. Synthetic desktop/mobile browser tests intercepted delayed 204/409/500 PUT responses without database writes and confirmed this behavior; submitted writes are not cancelled and mixed-version administrator races remain.

The technical branch editor also ignores superseded GET responses and closes its previous form on selection. Synthetic desktop/mobile browser checks awaited the delayed first response and confirmed the second branch remained selected. Races with pending saves remain unverified; the rest of the editors have not received a complete race audit.

Technical editor save completion is now guarded against closing a newly selected branch editor; stale errors identify their original branch. Already submitted writes are not cancelled. Synthetic desktop/mobile checks intercepted delayed 204 and 500 PUT responses without database writes and verified the new editor stays open. Simultaneous edits and other editors remain unverified.

React login/password forms now warn that a missing or ambiguous account can prevent saving rather than directing operators around the protection through legacy. Synthetic duplicate-account browser checks exercised the login error on desktop and password error on mobile. The revised explanatory form text was rebuilt after those checks, but not separately browser-checked.

The final rebuilt explanatory text for both credential forms was subsequently checked on a synthetic duplicate-account fixture at 1280×800 and 390×844; it states that exactly one administrator is required and existing sessions are not revoked. This check did not submit changes or verify real service accounts.

Monitoring chart API accepts bounded period (1–720 hours) and bucket (1–1440 minutes); React provides selected presets. Synthetic role and range API tests passed; desktop/mobile selectors and corresponding table changes were checked with parameter-dependent synthetic data. Visual chart accuracy with real datasets remains unverified. This read-only operation does not require CSRF.

Monitoring summary supports a bounded 1–720 hour API parameter and React presets; synthetic desktop/mobile response updates and central/branch scope tests passed. This read-only operation does not require CSRF; real monitoring data remains unverified.

Group monitoring now offers 10/20/25 groups per page, retaining the snapshot cursor and resetting the page on size changes. Isolated API tests cover access, limits and disjoint pages; a synthetic multi-page browser fixture confirmed navigation to page 2 on desktop, page 3 on mobile and reset to page 1 on changing size. This is a read-only GET and does not require CSRF.

Expanded grouped events now expose and display timestamp, operation, stage and duration, supplementing their existing type, component and status. The central-only API explicitly excludes route and metadata in these child records; an isolated SQLite test verifies role restrictions, fields and redaction. Mocked desktop/mobile group details displayed the additional fields; other fixture monitoring endpoints returned 503. Real API-to-browser integration and complete monitoring parity remain unverified.

The grouped-details path was subsequently checked end-to-end on desktop and mobile using the real React API and actual middleware backed by a temporary synthetic SQLite event database. The displayed timestamp, operation, stage and duration matched the fixture without intercepting the groups response. This does not establish full monitoring parity or validate external observability services.

React group summaries now distinguish approximate grouping and truncated child lists in addition to incomplete groups, using flags already supplied by the central-only API. Mocked desktop/mobile checks covered flagged and unflagged groups; no API or CSRF behavior changed. Actual flag propagation to the browser remains unverified.

An isolated temporary SQLite test now runs actual grouping and the React API: a 101-child trace has `truncated`/`incomplete` true with 100 returned children, and a no-trace fallback group has `approximate` true; private metadata and route are absent. Correlation lookup is stubbed and this does not test actual flag propagation to the browser, real monitoring data or complete access controls.

The same synthetic grouping through the actual signed-session API and built UI was checked at 390 and 1280 px: the 101-child group displayed «неполная» and «показаны не все события», while the no-trace group displayed «приблизительная группировка». Correlations were stubbed; unrelated monitoring endpoints were not validated and no external observability service was contacted.

Grouped children now provide a validated Trace ID action that populates and opens the existing local trace search without calling external Tempo. Central-only group API includes the trace ID already available in the event API. Synthetic role/redaction tests and mocked desktop/mobile click tests passed, including invalid-ID suppression; end-to-end API/browser and concurrent trace-search ordering remain unverified.

Desktop/mobile group-to-trace clicks now additionally pass against the actual API and signed middleware on temporary synthetic SQLite; signed branch context receives 403 for both group and trace. A generation guard discards superseded trace responses; mocked desktop/mobile delayed-success checks retained the newer result. Full init passed: 1200 passed, 6 skipped. Error races and other roles remain outside this browser check.

The event journal also offers legacy 10/20/25 page sizes, resets to page one on size change, and retains its snapshot cursor. Synthetic desktop and mobile navigation showed IDs 33→23 at size 10 and 33→13 at size 20. The existing central-only events GET and its redaction apply; no CSRF is required for this read-only operation.

Journal rows with valid trace IDs now open the existing local trace search directly. Mocked desktop/mobile clicks verified the selected ID and suppression for an invalid ID; the existing central-only event and trace API tests pass. Browser-to-real-API integration for this journal action remains unverified.

Subsequently the journal action was checked desktop/mobile through the real React API and signed middleware against temporary synthetic SQLite, without HTTP response interception: the selected trace displayed the expected operation and duration. Both journal and trace endpoints denied signed branch context with 403. External services and full permissions coverage remain unverified.

MP4 compression is not yet exposed in React: legacy's FFmpeg helper permits the `file` protocol for untrusted media, so isolation and local-resource access must be assessed before reuse. This is a security concern under investigation, not a demonstrated exploit.

User sync is not a read-only import: legacy `admin/routers/users.py:sync_database` claims a referral connection, commits a local bonus, and then calls `create_or_renew_user` remotely. The claim in `database/repositories/referrals.py:mark_referral_connected_if_needed` commits before either bonus operation. A crash or remote failure can therefore leave a claimed referral without a local or remote bonus, or a local bonus without a confirmed remote bonus; replay skips the claim. The per-user exception counter does not reconcile these states. A safe React transfer needs durable, idempotent bonus intent and reconciliation across local and remote operations, plus concurrency and mixed-version coverage; simply wrapping the legacy route with CSRF does not provide that. This is a code-path assessment, not a tested production incident. No remote calls were made for this review.

Subscription URL replacement remains absent in React. A stubbed client test models a revoke that succeeds remotely but loses its response: `replace_subscription_url` returns `None`, and an immediate retry performs a second revoke. This establishes the failure ambiguity in the client contract, not actual Remnawave behavior. The legacy admin and bot paths can still invoke revocation independently; recovery, coordination and mixed-version handling are needed before safely exposing another writer. No remote request was made.

A second deterministic stub test runs the actual legacy admin and bot handlers concurrently: the simulated second revoke finishes before the first response, and the handlers return different links. This illustrates the need for coordination shared by every writer, not a React-only lock; the test does not establish actual panel ordering or solve recovery.

`services/subscription_rotation_policy.py` defines an unconnected fail-closed decision prototype: same-key pending waits, completed replays a durable result, conflicting keys cannot begin, and unknown outcomes require reconciliation. It is pure policy, not persistence, a lock, a reconciliation implementation or an idempotency guarantee. A completed operation's safe lifecycle, access-controlled result storage, atomic claims, process crashes and unmodified old writers still need a coordinated design and tests before integration.

Recovery constraint: an isolated delayed-POST model shows that reading the current remote link after a timeout can precede completion of the timed-out revoke; such a read alone is not a fence and must not authorize barrier removal or result replay. A durable implementation needs atomic per-user claims and request-key identity, persisted pending/unknown/completed state, protected result handling, and a documented way to prove the remote operation has settled before reconciliation. Old admin/bot processes must be stopped or otherwise fenced; local storage cannot coordinate writers that do not use it. These are requirements, not an implemented recovery protocol or verified Remnawave guarantees.

Promo audit: synthetic tests additionally check missing CSRF on toggle/delete, central branch-context isolation and rejection of forged scope. Branch promo display was inspected on desktop/mobile with two fixture branches. This covers selected paths only, not a full authorization audit.

Notification-rule audit additionally verifies branch and central-in-branch read/delete isolation and missing-CSRF delete rejection on temporary data. Synthetic branch display was inspected desktop/mobile; no messages were sent. Existing delivery tests use a stub, not Telegram.

An additional actual signed-middleware read test isolates notification rules in two synthetic branches, rejects anonymous and invalid-signature requests, and confirms a branch administrator presenting another branch's valid link still receives only their own branch (HTTP 200, not 403). This is read-only coverage, not a complete permissions or CSRF audit.

Monitoring SSE parity remains open. Legacy checks the session/context on connection and then keeps streaming until disconnect; the current React incremental polling rechecks scope on each request. A safe SSE design must bound connection lifetime and force reauthorization on reconnect, handle `Last-Event-ID`, disconnects and backpressure, retain the narrower React event field allowlist, and verify central/branch/context access and reconnect behavior using synthetic events. Signed cookie sessions do not provide server-side revocation, so reconnect alone must not be described as revoking previously issued cookies. No stream was invoked in this assessment.

Additional source reconciliation: legacy monitoring displays last synchronization, a new-event count and a separate “Показать новые” action for its journal; React currently has a separate opt-in 50-row incremental feed and pause control, not those journal controls. React's incremental response contains a cursor but no server time, while legacy incremental returns `server_time`; neither cursor alone proves that retained events were not deleted. A faithful implementation needs explicit snapshot/cursor and bounded-buffer semantics, including overflow and refresh handling, without presenting the count as lossless. No implementation or browser validation was performed for this gap.

Follow-up: React now receives UTC server time from the central-only incremental API, displays the count of received events (initial retained history included, capped at 1000) and offers journal/group snapshot refresh. The separate feed retains 50 rows; a full 50-row batch warns of possible backlog, and a retention caveat is shown. The counter resets when refresh is requested, not after success; refresh failure/races and retention loss remain unverified. Focused API/security suites 8 passed; synthetic central SessionMiddleware browser at 390 used actual 33-event API, at 1280 intercepted 50 events and displayed warning; both refresh GETs returned 200. Final explanatory wording was rebuilt after browser checks. Read-only GETs do not require CSRF; no SSE or lossless guarantee.

Subsequent fix: the captured count is acknowledged only when both journal and group requests succeed; failure or cancellation retains it and events received during refresh remain counted. Synthetic central SessionMiddleware browser: 390 px group GET 503 preserved 33, then successful retry cleared it; at 1280 px a delayed group response and intercepted new event left 1 after completion. This is selected browser coverage, not an automated regression or proof for overlapping refreshes, filter changes, all failure orderings, retention, or signed-middleware browser behavior.

The acknowledgement decision is now an imported helper with four automated Node tests covering both successes, failure/cancellation, superseded revisions, filter cancellation and concurrent arrivals. Synthetic central SessionMiddleware browser checks additionally exercised overlapping refresh clicks at 390 px and a filter change during a delayed refresh at 1280 px (count 33 retained). The helper tests do not mount React, and these selected browser sequences do not prove every response ordering or signed-middleware browser behavior.

`frontend/tests/monitoring-refresh.browser.js` is an executable Playwright page-function regression against the built React UI. Using the external temporary in-memory fixture, both 390 and 1280 px runs kept 33 after intercepted group 503 and acknowledged 0 after overlapping successful retry. The fixture lives outside the repository and Playwright is not installed as a project dependency; this is not integrated into CI and does not cover signed middleware, filter races, or all response orderings.

The fixture is now also provided in `tests/fixtures/monitoring_browser_app.py`, using in-memory SQLite and stub monitoring data. Its localhost startup command is documented in the page-function script; a separate port 18891 run on that fixture passed at 390/1280. Playwright remains an external page runner, not a project dependency or CI integration; the fixture uses SessionMiddleware.

An autonomous runner is now available via `cd frontend && npm run test:monitoring-browser`: it spawns the synthetic fixture on a random loopback port, blocks other browser origins and shuts it down. Playwright is pinned as a development dependency. The new runner has not passed end-to-end here: Chromium was absent and installation failed with ENOSPC. Earlier browser checks used the external runner. This remains outside `init.sh` and uses SessionMiddleware.

Follow-up: the autonomous runner passed using an already cached Chromium binary via `PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH`, with failure/overlap checks at 390 and 1280 px. The cached binary is not the pinned Playwright revision; this is one successful local combination, not a CI or cross-version guarantee. It remains outside `init.sh` and uses SessionMiddleware.

An isolated synthetic SQLite test additionally verifies incremental polling cursor catch-up across pages after branch-role denial and central reauthorization, with private fields excluded. This does not test SSE, browser reconnection, or signed-cookie revocation.

An isolated AUTOINCREMENT SQLite retention test shows a cursor skips deleted IDs and resumes at the next surviving ID. Deleted events cannot be recovered; ID gaps alone cannot prove retention loss. SSE resume semantics, detection of retention loss and behavior after database replacement remain open.

An additional temporary SQLite test runs the real timestamp-based retention cleanup: an older timestamp with a higher ID is deleted after a surviving cursor even though MIN(id) remains unchanged. A minimum-ID boundary alone cannot reliably detect such loss; a durable deletion/generation protocol is still needed.

React live polling now rejects redirects and invalid or nonmonotonic batches before advancing its cursor. A Node test exercises the actual validator; synthetic desktop/mobile browser checks confirm an initial descending batch shows an error and no rows, and a valid-then-invalid sequence preserves the cursor on manual restart. This does not detect retention loss or implement SSE.

Button and calculator-term custom emoji IDs can be read and saved per branch, with CSRF and stale-context checks; synthetic desktop/mobile and API tests passed. Telegram rendering and validity of IDs are not verified.

Calculator-term emoji stale writes were also checked using real signed-link middleware: after switching from branch 1 to 2, a branch-1 payload is rejected with and without CSRF and neither synthetic setting changes. Signed branch access is request-scoped; the signed token was supplied to the write.

Additional legacy inline-button emoji IDs (including trial activation, subscription links, device removal, order and notification buttons) are editable separately without exposing caption edits for those keys. Synthetic API role/CSRF checks and trial-button desktop/mobile save/reopen passed; Telegram rendering is unverified.

Clearing the React welcome media slot does not clear older global `media_type`, `media_file_id`, and `media_url` settings. The bot falls back to those when the slot is empty; React warns and provides separate confirmed, branch-scoped clearing or replacement with a Telegram file ID, HTTP(S) URL or local library file without deleting media files or changing the slot. Synthetic central/branch API and desktop/mobile checks passed; URL retrieval and actual Telegram delivery were not tested.

React layout reads normalize incomplete legacy values using the shared bot logic without modifying storage; account defaults also include the legacy action/link layouts. Trial-success defaults vary between bot call sites, so the editor uses the full legacy design default rather than promising identical row grouping in every flow.

Central branch settings include the limited Crypto Pay mainnet-test flag and buyer ID; the existing release gates and eligibility policy remain in effect. Configuration alone does not perform a payment.

Central branch settings also allow editing the Heleket Merchant ID and write-only replacement of its API key with the existing transactional pending-order guard. Changing credentials affects future payments; synthetic desktop/mobile and scoped API checks passed.

Crypto Pay token replacement is write-only and uses the existing transactional pending-order guard; synthetic role/CSRF and desktop/mobile checks passed. React also has separate write-only bot token, shop key, YooKassa Telegram token and Heleket API key editors; their safeguards must be assessed individually. Tokens must not be logged or read back.

YooKassa lookups use the branch credentials supplied at call time; synthetic SDK-stub testing confirms snapshots taken before and after a shop-key change use different keys. Webhook, background and user verification paths obtain branch credentials for lookups, but compatibility of old pending payments with a new key is not established. The React shop-key endpoint has no pending-payment guard; do not interpret its role/CSRF coverage as safe rotation or real-provider verification.

YooKassa Telegram provider token replacement is write-only and follows the legacy direct-setting behavior, with synthetic role/CSRF and desktop/mobile checks. Unlike Crypto Pay and Heleket, no pending-order barrier was identified for this token; its effect on in-flight invoices is not verified.

The branch SHOP_KEY can be replaced via a write-only central endpoint without overwriting other branch fields; synthetic role/CSRF and desktop/mobile checks passed. The effect on in-flight payments is unverified, as is a pending-order barrier for this credential.

An isolated SQLite regression verifies malformed JSON sent to the SHOP_KEY endpoint returns 400 with `no-store`, does not echo synthetic input or stored value, and leaves the stored value unchanged. This is error-path coverage, not a pending-payment guard, safe rotation, log audit or provider test.

The branch BOT_TOKEN can be replaced via a write-only central endpoint without touching other branch fields; synthetic role/CSRF and desktop/mobile checks passed. Saving does not start or restart a bot; real bot operation and token validity were not tested.

The first branch administrator's username and password can be edited separately by central admin outside branch context; existing sessions are not revoked. An absent administrator can be created with an atomic SQLite conflict check. Synthetic API, desktop/mobile, independent connections and separate React-path processes passed. **Mixed legacy/React creation is unsafe:** a deterministically coordinated cross-process test produced two administrators for one branch because legacy checks before locking; avoid concurrent legacy creation and resolve rollout/schema compatibility before relying on uniqueness.

Temporary SQLite investigation: a unique index on `branch_admins(branch_id)` prevents the stale legacy insert but makes that old process raise `IntegrityError`; index creation fails if duplicates already exist and leaves them untouched. No index or data cleanup has been applied to the working database. Before any rollout, inspect duplicate counts with `SELECT branch_id, COUNT(*) FROM branch_admins GROUP BY branch_id HAVING COUNT(*) > 1` under an authorized maintenance procedure; resolve each duplicate explicitly, account for startup inserts and old-worker errors, and verify deployment coordination. No real database was queried.

The updated legacy admin writer now rechecks its observed target under a SQLite write lock and rejects a concurrent React creation; a coordinated process test covers that ordering. An explicit old-writer model still creates duplicates, so running old versions remain unfenced. Legacy branch edit can commit other fields before reporting the conflict; no schema or duplicate cleanup was applied.

A temporary SQLite route test confirms an admin username conflict returns 400 after committing the changed branch name and Crypto Pay token; the test intentionally documents this defect. Payment credential guards and settings setters currently commit independently, so a surrounding transaction alone cannot make the form atomic.

Crypto Pay and Heleket guards now have internal transaction-participating helpers; their public standalone methods still own their transactions. A temporary SQLite test verified rollback of a Crypto Pay update when a pending Heleket order blocks the second guard. The legacy form still uses the standalone methods and remains non-atomic; a caller must acquire a write lock before using the helpers.

The admin writer now also has an internal caller-transaction primitive; a temporary SQLite test rolled back a credential change after an admin username conflict. This is preparation only: the legacy form remains non-atomic and the combined form/order concurrency scenario has not been tested.

A disconnected database operation now combines prepared branch fields, settings, administrator and both credential guards in one write transaction. Temporary SQLite tests exercise admin-conflict rollback and a pending order committed before a competing save; they do not prove the competing worker had entered SQLite's wait. The legacy route still does not use it, so the form remains non-atomic.

The legacy route now uses the combined transaction. Temporary SQLite route checks cover successful save, admin conflict rollback and both orderings against Crypto Pay and Heleket pending orders using zero-timeout lock failures followed by explicit retries. This does not prove SQLite busy-wait behavior or real provider behavior; browser/security checks remain unverified and old writers remain unfenced.

Blank legacy bot-token and shop-key inputs preserve their values at commit time; a separate-connection SQLite test covers an intervening update. This does not establish safety of explicitly rotating a shop key with pending payments.

Startup/legacy compatibility study: with the candidate index, repeated `init_db` leaves a renamed branch-1 admin intact (`INSERT OR IGNORE`); if branch 1 has no admin it inserts `admin` with an empty hash. The existing legacy edit route catches SQLite integrity errors and returns 409, but branch fields and potentially Crypto Pay/Heleket credentials have already been committed before that conflict. A safe rollout therefore needs a maintenance window or an equivalent write barrier, duplicate inspection and explicit resolution without automatic deletion, a backup/rollback plan, atomic preflight plus index creation, deployment of conflict-aware code across all writers, and post-deploy validation. Index installation remains a proposal, not an applied migration; existing duplicates and authentication behavior must be assessed per environment.

Temporary-SQLite tests model `BEGIN IMMEDIATE` duplicate preflight and rollback (duplicates retained, no index created), and a successful no-duplicate preflight followed by index creation in the same transaction. An independent connection with zero busy timeout receives `database is locked` while the transaction is open; after commit the index rejects a second admin for a branch. These are tests, not a migration tool: waiting/retry behavior, process interruption, production deployment coordination and legacy partial writes remain unverified.

Additional synthetic tests start a competing stale insert with a 10-second SQLite timeout and observe a uniqueness error after index commit; thread scheduling does not prove the insert had entered SQLite's wait before commit. A spawned process creates the index inside an uncommitted transaction and exits abruptly with `os._exit(0)`; a separate connection observes no index and can subsequently write. This tests process exit, not power-loss durability. Existing mixed-version test still shows old code can fail with `IntegrityError`, and legacy branch edits may already be partially committed; safe rollout requires writer coordination and explicit conflict handling.

A further deterministic test observes a zero-timeout competing insert fail on the open migration lock, synchronizes an application-level retry until after index commit, then observes `IntegrityError` and preserved uniqueness. It tests explicit retry after an observed lock, not SQLite's internal busy-wait behavior; no real migration has been installed.

Layout editors additionally provide button-based visual moves, row splitting and desktop drag-and-drop before another button or at the end of a row alongside JSON; synthetic reply-menu desktop drag/save and mobile button move/save tested. Available configured button captions are shown with their keys and refresh after successful save; unavailable captions fall back to keys. Touch dragging, full visual parity and all-layout browser coverage remain; mobile can use movement buttons.

Visual layout rows can also be moved up and down as a whole using buttons. Synthetic reply-menu desktop move/save and mobile reverse/save/reopen were exercised; other layouts use the same component but have not been individually browser-tested for this action.

Actual authorization must be independently verified against router implementations; this inventory describes intended route boundaries, not a security certification. Writes involving payments, Telegram or Remnawave require isolated adapters and must never be exercised against configured external accounts during development.
