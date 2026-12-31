# Wexcom Mobile — change log

Newest entries at the top. See [AGENTS.md](AGENTS.md) for how this file is maintained.

## [Unreleased] — 2026-12-31 — Major

**Summary:** Client transactions can move wallets; cash on hand is the wallet sum; filters, wallet history, Text import, login presets, and phone layout are production-ready.

**Plan:** Finance UX production readiness

**In scope:**
- Optional wallet on client debt/payment (payment +, debt −); DB v17 `account_id`; bulk `@` lines honor `w:`
- Cash on hand headline; Period flow label (gains − expenses); net worth remains wallets + clients
- PF editor Quick/Full/Text; Quick shows wallet chips; Text embeds the importer
- All-time period; Wrap filter chips; multi-select PF categories and transaction tags
- Wallet history period totals, opening/closing, source filters
- Up to 3 removable cloud login presets (URL + username)
- Safe-area sheet padding; fewer dividers; JSON/CSV export include transaction wallet id

**Not in scope:** Cloud protocol rewrite; JSON backup version bump; PF/import favorites unification; new dependencies

## [Unreleased] — 2026-12-06 — Minor

**Summary:** Import from text — flag autocomplete, relative `d:` dates, quick recent/favorite shortcuts with confirm sheet.

**Plan:** Import text UX

**In scope:**
- Compose autocomplete for `@`, `cat:`, `w:`, `d:`; keywords `yesterday`, `today`, `lw`, etc.
- Quick add: merged recent entries + line-template favorites (DB v16); editable confirm before save
- Recent count setting (3–10, default 5) on import screen; star preview rows / long-press recent to favorite

**Not in scope:** JSON backup for import favorites; PF favorites unification

## [Unreleased] — 2026-11-15 — Minor

**Summary:** Bulk text import — paste or load `.txt`, preview parsed expenses/gains/client txs, then save.

**Plan:** Bulk text import (paste / file)

**In scope:**
- Line grammar: amount + title; flags `d:` `cat:` `w:`; `@` client lines; sign rules for personal/client
- More tab section with examples + **Open import**; Finance AppBar shortcut; route `/finance/bulk-import`
- Compose → preview (edit/remove rows) → confirm batch save via ledger repository
- Parser unit tests in `test/finance_bulk_line_parser_test.dart`

**Not in scope:** Foreign currency per line; client tags/due dates; persisted drafts

## [Unreleased] — 2026-11-15 — Minor

**Summary:** Fix red-screen assertion when saving a new Finance expense/gain after the editor sheet closes.

**Plan:** Finance editor dispose timing

**In scope:**
- Defer `TextEditingController.dispose` until after the modal sheet unmounts (`disposeTextControllersAfterSheet` in `scrollable_form_sheet.dart`)
- Personal finance editor + wishlist/subscription sheets on Finance tab use the helper

**Not in scope:** Other modal editors elsewhere in the app (same pattern can be applied if needed)

## [Unreleased] — 2026-10-01 — Major

**Summary:** Cashflow Home dashboard, 4-tab navigation (Home · Clients · Finance · More), "They pay you / I pay them" wording, and a rebuilt wallet with coloured Add / Remove / Set history.

**Plan:** Home dashboard and 4-tab navigation (Phase 1 + Phase 2)

**In scope:**
- Bottom nav reduced to Home · Clients · Finance · More; Ledger, Tags and Settings are pushed pages (More tab links to them); notification / widget launches land on Home then push
- Balance copy: positive balance = "They pay you" (green), negative = "I pay them" (red); dashboard chart replay and Analytics labels corrected
- Home rebuilt: onboarding checklist, attention strip (slow payers, bills due ≤ 3 days, budgets ≥ 90%), client split, quick add (Expense / Gain / Client tx), this month expenses vs gains with category split, spending pulse (last 7 days and last week vs previous), wallet hub, upcoming bills + month calendar sheet, budgets, savings goals, recent clients and recent finance
- Wallet: Set records the real delta (`amountMinor = |new − old|`) and shows amber; Add green, Remove red; set dialog previews before → after; unified history sub-window (all accounts or one, period filters, day groups)
- Category totals bar + chips on Finance Expenses / Gains
- Android quick widget shows They pay you / I pay them / Wallet line; refreshed when clients or wallets change
- Removed unused `DashboardScreen` and the Home exchange-rates card

**Not in scope:**
- Persisting onboarding "Hide" across restarts (session only; no migration)
- Wallet total converted across currencies on the widget (default-currency accounts only)
- Forecasting / projected balance

## [Unreleased] — 2026-08-07 — Major

**Summary:** New LAN-only Express + Electron cloud host (`cloud_host/`) with desktop UI, QR setup, and Flutter sync compatibility fix.

**Plan:** Express Electron Cloud Host

**In scope:**
- `cloud_host/` — Express server matching Dart `cloud_server` v2 API (snapshots, clients, v9 data routes)
- Electron UI: start/stop, settings, logs, QR code, Windows Firewall prompt, snapshot management
- `CloudSyncService` parses `latest_snapshot` / `snapshot` response objects
- Correct SQLite column names (`full_name`, `archived_at`) for data endpoints

**Not in scope:**
- Internet/public access, HTTPS, port forwarding
- Replacing Dart `cloud_server/` (kept as fallback)
- Periodic sync migration off legacy `SyncService`

## Version index

| Version | Date | Type |
|---------|------|------|
| [Finance System Overhaul](#unreleased--2026-08-06--major) | 2026-08-06 | Major |
| [Finance Analytics Depth](#unreleased--2026-06-16--minor) | 2026-06-16 | Minor |
| [Unreleased](#unreleased--2026-06-15--minor) | 2026-06-15 | Minor (polish backlog) |
| Finance UX Phase 2 | 2026-06-15 | Major |

---

## [Unreleased] — 2026-08-06 — Major

**Summary:** Account-linked expenses/gains with Pocket default, period-based history, quick logging, favorites, wallet history, sticky form sheets.

**Plan:** Finance System Overhaul

**In scope:**
- `accountId` on personal finance entries; auto wallet balance sync on add/edit/delete
- Rename default wallet Cash → Pocket (`wallet-cash`)
- Period filters: Last 7 days, Last week; history list follows selected period
- Analytics tracking start date (`financeTrackingStartAt`) — stats only, history unchanged
- Quick \| Full toggle in expense/gain drop-up (amount required; category + note optional in Quick)
- Personal finance favorites — one-tap chips
- Daily finance logging reminder notification + Settings toggle/time
- Full wallet account history screen (`/finance/wallet/:accountId`)
- Shared sticky-footer bottom sheet on all add/edit forms
- DB schema v15 (`personal_finance_favorites`, `notif_finance_daily_*`)

**Not in scope:**
- App UX Phase 2 (nav cleanup, global search, sync unification, ledger filter parity)

---

## [Unreleased] — 2026-06-16 — Minor

**Summary:** In-depth Expenses & Gains analytics, flexible budget periods, subscription rolling warnings + badge counts.

**Plan:** Finance Analytics Depth

**In scope:**
- Enhanced period selector: This Week / This Month / Last Month / Custom date range on both Expenses and Gains tabs
- Stat row: Period total, Daily avg, Weekly avg cards
- Trend card: current period vs previous same-length window (↑/↓ %)
- Expenses vs Gains comparison bar with net balance
- Category breakdown list: amount + % fill bar per category, replaces plain FilterChip row
- Category detail sheet: mini chart + entry list per category (tap → filter, chevron → sheet)
- Top category highlight card
- Budget period per category: Weekly / Monthly / Custom N-day rolling window (schema v14 migration)
- Budget bar label shows the active window ("this week", "this month", "last Nd")
- Subscription rolling warning state: amber border + "Needs logging" chip when overdue
- "Due soon" chip when within `warnBeforeDays` window
- `warnBeforeDays` field added to subscription editor
- Per-subscription scheduled warning notifications via `NotificationService`
- Finance tab badge count (overdue + due-soon subscriptions) on bottom nav
- App icon badge count via `flutter_app_badger` (Android)
- DB schema bumped to v14 (new columns: `budget_period`, `budget_custom_days`, `warn_before_days`)

**Not in scope:**
- Cumulative chart, bulk delete, search/sort/quick-recategorize, recurring auto-repeat

---

## [Unreleased] — 2026-06-15 — Minor

**Summary:** Polish pass — wishlist edit, notification tap routing, unified wallet tab, subscription due reminders, rate history chart.

**Plan:** Polish backlog suggestions

**In scope:**
- Wishlist item edit (`updateWishlistItem` + UI)
- Notification taps navigate via go_router (`/settings`, `/finance`, etc.)
- Wallet tab shows net worth + savings goals; removed orphaned `WalletPreviewStrip`
- Daily subscription due/overdue reminder (tap → Finance → Wishlist & Subs)
- Exchange rate history sparkline on Tags → Currencies

**Not in scope:**
- iOS widget parity
- Budget overrun notifications
- Auto-log subscriptions on due date

---

## Finance UX Phase 2 — 2026-06-15 — Major

**Summary:** Unified foreign-currency entry, JSON backup reminders, expanded audit log, and subscriptions on the Wishlist tab.

**Plan:** Finance UX Phase 2

**In scope:**
- Shared `CurrencyAmountInput` on monetary forms (transactions, finance, wishlist, wallet)
- JSON backup reminder notifications + `lastJsonExportAt` tracking
- Broader `logAction` coverage + audit log filters (Finance, Wallet, Currency, Settings, Subscriptions)
- `subscription_items` table (schema v13), schedule helpers, CRUD, manual log → expense
- Wishlist tab split: Wishlist + Subscriptions; JSON v3 export/import for subscriptions

**Not in scope:**
- Auto-charge on due date
- Subscription due push notifications (added later in polish pass)
- Cross-wallet FX transfers
- iOS widgets
