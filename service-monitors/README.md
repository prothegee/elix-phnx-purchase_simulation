# service-monitors

Real-time monitoring dashboard. Maintains persistent WebSocket connections to both API services, receives broadcast events over Phoenix Channels, and renders live-updating tables for user purchases and company stocks via Phoenix LiveView.

**Port:** `9003`

---

## Dependencies

| Dependency | Role |
|---|---|
| `service-api-purchase` | WebSocket source for `monitor:purchases` events |
| `service-api-purchase_stocks` | WebSocket source for `monitor:stocks` events |

No database is required.

---

## Setup

```sh
mix deps.get
mix assets.setup
```

---

## Running

```sh
mix phx.server
```

---

## Access

Open `http://localhost:9003/login` in a browser.

| Field | Value |
|---|---|
| Username | `monitor` |
| Password | `monitor` |

After login, `/` redirects to `/monitor/users`.

---

## Pages

### `/monitor/users`

Live table of user purchase activity.

- One row per unique user (`user_id`).
- Incoming purchase events upsert the matching row in-place (company, value, currency, date update without touching other rows).
- **Total Purchased** column accumulates the running sum for each user.
- Rows are sorted alphabetically by user name.

### `/monitor/companies`

Live table of company stock activity.

- One row per unique company (`company_id`).
- Incoming stock events upsert the matching row in-place.
- **Total Purchased** column accumulates the running sum for each company.
- Rows are sorted alphabetically by company name.

---

## WebSocket Clients

Both clients connect with `vsn=2.0.0` (Phoenix V2 JSON wire protocol) and send a `phx_heartbeat` every 30 seconds to keep the connection alive.

| Client | Connects to | PubSub topic | LiveView |
|---|---|---|---|
| `PurchaseMonitorClient` | `ws://localhost:9001/monitor/websocket` | `live:purchases` | `UsersLive` |
| `StocksMonitorClient` | `ws://localhost:9002/monitor/websocket` | `live:stocks` | `CompaniesLive` |

Clients reconnect automatically on disconnect.

---

## Testing

No database or external services required. Tests use the Ecto SQL sandbox is not configured (no DB).

```sh
mix test
```

| Test file | Covers |
|---|---|
| `test/service_monitors_web/controllers/session_controller_test.exs` | Login / logout flows |
| `test/service_monitors_web/plugs/auth_plug_test.exs` | Authentication gate |
| `test/service_monitors_web/live/users_live_test.exs` | UsersLive mount, event upsert, total accumulation |
| `test/service_monitors_web/live/companies_live_test.exs` | CompaniesLive mount, event upsert, total accumulation |

> `PurchaseMonitorClient` and `StocksMonitorClient` are not unit-tested in isolation because their behaviour depends on live WebSocket connections. Correctness is verified through integration runs with the full system.

---

###### end of readme
