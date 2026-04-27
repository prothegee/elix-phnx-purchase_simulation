# SPECS-PROGRESS-2

Progress record covering the work done after mark #1 (`SPECS-PROGRESS-1.md`): test coverage for all services, per-service README specifications, High-Level and Low-Level design documents, Architecture Decision Records, and the updated root README.

---

## 1. Test Coverage

All tests use ExUnit. Fixtures are drawn from the actual `dummy-users.json` and `dummy-companies.json` data files shipped in each service's `priv/data/`. DB-touching tests use the Ecto SQL sandbox (`async: false`, `shared: true`) so writes are rolled back after each test.

### Procedure Notes

| Service | DB required | Command |
|---|---|---|
| `service-api-purchase` | `service-db-purchase` on port 5434 | `cd service-api-purchase && mix test` |
| `service-api-purchase_stocks` | `service-db-purchase_stocks_record` on port 5435 | `cd service-api-purchase_stocks && mix test` |
| `service-simulation` | None | `cd service-simulation && mix test` |
| `service-monitors` | None | `cd service-monitors && mix test` |

Both DB containers must be up and their init SQL must have run before executing tests for the two API services. `service-simulation` and `service-monitors` have no external dependencies at test time.

---

### `service-api-purchase` — 3 new test files

#### `test/service_api_purchase/data_store_test.exs`

Unit tests for `ServiceApiPurchase.DataStore`. No DB, no sandbox.

- `get_user/1` — returns a map for a known id; returns `nil` for an unknown id
- `get_company/1` — returns a map for a known id; returns `nil` for an unknown id
- `user_exists?/1` — true for known id, false for unknown id

#### `test/service_api_purchase/purchase_context_test.exs`

Integration tests for `ServiceApiPurchase.PurchaseContext` against the live sandbox DB.

- `insert_purchase/1`
  - inserts a valid record and verifies all field values including `Decimal` equality
  - returns changeset error when all required fields are missing
  - returns changeset error when individual fields are missing (`purchased_currency`, `purchased_value`)
- `list_purchases_by_user/3`
  - returns records within the date range for the correct user
  - returns empty list when no records exist in the given date range
  - returns empty list for a different `user_id`
  - returns results ordered by `date_purchased` descending

#### `test/service_api_purchase_web/controllers/purchase_controller_test.exs`

HTTP contract tests using `ConnCase` + Ecto sandbox.

POST `/api/purchase`:
- 200 with valid params and Authorization header
- 401 when Authorization header is missing
- 422 when required fields are missing
- 422 when `purchase_value` is missing
- 404 when `company_id` is not in the DataStore

GET `/api/purchased/:user_id`:
- 200 with records when query matches (uses `setup` to pre-insert a record)
- 404 when `user_id` does not exist in the DataStore
- 400 when `user_id` is not a valid UUID
- 400 when `sid` is not a valid UUID
- 400 when `ds` is an invalid date format
- 400 when `de` is an invalid date format
- 400 when `ds` is after `de`
- 404 when no records exist in the given date range

---

### `service-api-purchase_stocks` — 3 new test files

#### `test/service_api_purchase_stocks/data_store_test.exs`

Unit tests for `ServiceApiPurchaseStocks.DataStore`.

- `get_company_by_name/1` — returns a map for a known ticker; `nil` for unknown
- `company_name_exists?/1` — true / false

#### `test/service_api_purchase_stocks/stock_context_test.exs`

Integration tests for `ServiceApiPurchaseStocks.StockContext`.

- `insert_stock/1`
  - inserts a valid record and verifies all field values
  - returns changeset error when all fields are missing
  - returns changeset error when `purchased_currency` is missing
- `list_stocks_by_company/3`
  - returns records within the date range for the correct company
  - returns empty list when no records in range
  - returns empty list for a different `company_name`
  - returns results ordered by `date_purchased` descending

#### `test/service_api_purchase_stocks_web/controllers/stock_controller_test.exs`

HTTP contract tests covering the internal-only nature of this API.

POST `/api/purchase-stock`:
- 200 with valid params, Authorization, and `Origin: http://localhost:9001`
- 401 when Authorization is missing
- 403 when Origin header is missing
- 403 when Origin header is any value other than `http://localhost:9001`
- 422 when required fields are missing
- 422 when `purchase_value` is missing

GET `/api/purchased/:company_name`:
- 200 with records when query matches
- 404 when `company_name` does not exist in the DataStore
- 400 when `sid` is not a valid UUID
- 400 when `ds` is an invalid date format
- 400 when `de` is an invalid date format
- 400 when `ds` is after `de`
- 404 when no records exist in the given date range

---

### `service-simulation` — 1 new test file

#### `test/service_simulation/data_loader_test.exs`

Unit tests for `ServiceSimulation.DataLoader`. No external dependencies.

- `load_users/0` — returns a non-empty list; all users have `id`, `full_name`, `currency`, `purchase_range` (2-element list), `interest` (non-empty list); `purchase_range` values are integers with `min <= max`
- `load_companies/0` — returns a non-empty list; all companies have `id`, `name`, `display_name`, `starting` (integer)
- `load_config/0` — returns a map with a `"simulation"` sub-map; `min_range` and `max_range` are positive integers with `min_range <= max_range`

> `SimulationServer` is not unit-tested. Its behaviour is purely side-effectful (random scheduling + async HTTP). Correctness is verified through integration runs with the full system.

---

### `service-monitors` — 4 new test files

#### `test/service_monitors_web/controllers/session_controller_test.exs`

- `GET /login` — renders the login form (200)
- `POST /login` with correct credentials (`monitor` / `monitor`) — redirects to `/monitor/users`
- `POST /login` with wrong username — re-renders form with `"Invalid credentials"`
- `POST /login` with wrong password — re-renders form with `"Invalid credentials"`
- `GET /logout` — clears session and redirects to `/login`
- `DELETE /logout` — clears session and redirects to `/login`

#### `test/service_monitors_web/plugs/auth_plug_test.exs`

- Passes through when `session[:authenticated] == true`
- Halts and redirects to `/login` when session has no `:authenticated` key
- Halts and redirects to `/login` when `session[:authenticated] == false`

#### `test/service_monitors_web/live/users_live_test.exs`

Uses `Phoenix.LiveViewTest`. Session seeded with `Plug.Test.init_test_session/2`.

Authentication:
- Unauthenticated request returns `{:error, {:redirect, %{to: "/login"}}}`
- Authenticated request mounts successfully

Initial render:
- Shows `"Total Events: 0"` on mount
- Renders all column headers including `"Total Purchased"`

Receiving events (via `send(view.pid, {:new_purchase, payload})`):
- Adds a row for a new user; total events counter increments
- Counter increments correctly for each distinct user event
- Upserts rather than duplicates: the row `id="user-{user_id}"` appears exactly once after two events for the same user
- Company column updates to the latest purchase company on upsert
- Total accumulates correctly across multiple events for the same user (`42.00 + 58.00 = 100.00`)
- Rows for different users are independent

#### `test/service_monitors_web/live/companies_live_test.exs`

Same structure as `UsersLiveTest` for the companies view.

- Auth gate
- Initial render (`"Total Events: 0"`, all column headers)
- Adds a row for a new company
- Upserts rather than duplicates (row `id="company-{company_id}"` appears once)
- Total accumulates correctly
- Rows for different companies are independent

---

## 2. Service README Files

All four Phoenix service READMEs were replaced (they previously contained only Phoenix boilerplate). Two new READMEs were created for the database services.

| File | Status | Key sections |
|---|---|---|
| `service-api-purchase/README.md` | Replaced | Purpose, port, dependencies, setup, API endpoints (POST + GET), WebSocket channel, config, testing procedure |
| `service-api-purchase_stocks/README.md` | Replaced | Same structure; includes Origin enforcement detail |
| `service-simulation/README.md` | Replaced | Purpose, port, dependencies, simulation behaviour description, config file reference, testing procedure |
| `service-monitors/README.md` | Replaced | Purpose, port, dependencies, login credentials, page descriptions (per-entity upsert, total column), WebSocket client table, testing procedure |
| `service-db-purchase/README.md` | New | Container name, port, DB name, schema + table DDL summary, setup, data persistence layout, reset instructions |
| `service-db-purchase_stocks_record/README.md` | New | Same structure for the stocks DB |

---

## 3. High-Level Design

**`docs/hld.md`**

Covers the entire system:

- System purpose
- ASCII component diagram showing data flow from `service-simulation` through both APIs, both DBs, and up through `service-monitors` to the browser
- Services table (name, port, technology, role)
- End-to-end purchase event trace (step-by-step through all six services)
- Real-time architecture explanation (Phoenix Channels fastlane + PubSub bridge)
- Security boundary summary (auth header, Origin enforcement, session cookie, WebSocket origin)
- Startup order (1 → DBs, 2 → APIs, 3 → simulation, 4 → monitors)
- Technology stack table

---

## 4. Low-Level Designs

One LLD per Phoenix service.

### `docs/lld-api-purchase.md`

- Full module map (directory tree)
- `DataStore` — function signatures, re-read-on-call behaviour
- `Schemas.Purchased` — schema prefix, primary key strategy, all fields + required status
- `PurchaseContext` — function signatures + Ecto query shape
- `PurchaseController` — `create/2` step-by-step pipeline; `show/2` pipeline; why `Decimal.to_string` vs `Decimal.to_float` are used in different paths
- Request/response contracts (all status codes and messages)
- Database config
- Error handling strategy (with-chain, Task.start fire-and-forget, changeset formatting)

### `docs/lld-api-purchase-stocks.md`

- Same structure; additionally documents the exact `check_origin/1` pattern-match mechanism
- Notes the GET endpoint uses `:company_name` (ticker string), not a UUID

### `docs/lld-simulation.md`

- Module map
- `DataLoader` — three functions, re-read-on-call rationale
- `SimulationServer` state shape
- `init/1`, `handle_info(:tick)`, `run_round/1`, `dispatch_purchase/2`, `schedule_tick/1` — all documented with pseudocode
- `dummy-users.json` and `dummy-companies.json` schema
- Timing behaviour explanation (burst size 0–100, interval 1–3s)

### `docs/lld-monitors.md`

- Full module map
- `SessionController` — route table with exact behaviour per action
- `AuthPlug` — full function body documented
- `PurchaseMonitorClient` — connection lifecycle sequence, frame handling, reconnect strategy
- `UsersLive` — state shape, `handle_info` upsert logic, render column list, row DOM id, LiveView diff mechanism
- `CompaniesLive` — diff table vs `UsersLive` (different key, columns, sort)
- Router scope summary
- PubSub topology diagram

---

## 5. Architecture Decision Records

8 ADRs created in `docs/adr/`. Each follows the format: **Status / Date / Context / Decision / Rationale / Consequences**.

| ADR | Decision |
|---|---|
| ADR-001 | Phoenix 1.8.5 + Bandit for all four services |
| ADR-002 | Two separate PostgreSQL databases (one per domain) |
| ADR-003 | Phoenix Channels (WebSocket) over HTTP polling for real-time delivery |
| ADR-004 | `vsn=2.0.0` (V2 JSON wire protocol) for all WebSocket clients |
| ADR-005 | WebSockex as the WebSocket client library in `service-monitors` |
| ADR-006 | JSON files in `priv/data/` as the user/company data store |
| ADR-007 | Per-entity `Map` state in LiveView (upsert) over append-only list |
| ADR-008 | Async `Task.start` + `Req.post` for purchase → stock relay (fire-and-forget) |

`docs/adr/README.md` provides an index table of all 8 ADRs.

---

## 6. Root README

`README.md` at the project root was replaced (previously a TBD placeholder). Now contains:

- Project description
- Services table with port, description, and link to each service's README
- Quick-start commands (network, DB containers, `mix deps.get`, service startup, browser URL)
- Reset section (`cleanup-debug.sh`)
- Documentation table linking to `hld.md`, all four `lld-*.md` files, and `steps-to-run.md`
- ADR table linking to all 8 ADR files
- Progress log links (`SPECS-BASE.md`, `SPECS-PROGRESS-1.md`)
- Testing summary table (which service needs which DB, command per service)

---

## Summary Table

| # | What | Scope | Output |
|---|---|---|---|
| 1 | Unit tests — DataStore | api-purchase, api-purchase_stocks | 2 new test files |
| 2 | Integration tests — Context | api-purchase, api-purchase_stocks | 2 new test files |
| 3 | HTTP contract tests — Controllers | api-purchase, api-purchase_stocks | 2 new test files |
| 4 | Unit tests — DataLoader | simulation | 1 new test file |
| 5 | Controller tests — Session | monitors | 1 new test file |
| 6 | Unit tests — AuthPlug | monitors | 1 new test file |
| 7 | LiveView tests — UsersLive + CompaniesLive | monitors | 2 new test files |
| 8 | Service READMEs | all 6 services | 4 replaced + 2 new |
| 9 | High-Level Design | system-wide | `docs/hld.md` |
| 10 | Low-Level Designs | 4 Phoenix services | `docs/lld-*.md` ×4 |
| 11 | Architecture Decision Records | system-wide | `docs/adr/ADR-00{1..8}.md` + index |
| 12 | Root README | project root | `README.md` fully rewritten |
