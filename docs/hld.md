# High-Level Design — elix-phnx-purchase_simulation

## Purpose

A self-contained simulation system that generates synthetic purchase activity, persists it across two isolated PostgreSQL databases, and renders real-time monitoring dashboards via Phoenix LiveView.

---

## System Overview

```
┌─────────────────────────────────────────────────────────────────────┐
│                          Browser (port 9003)                        │
│                    /monitor/users  /monitor/companies               │
└───────────────────────────────┬─────────────────────────────────────┘
                                │ LiveView (HTTP + WebSocket)
                                ▼
                    ┌───────────────────────┐
                    │   service-monitors    │  port 9003
                    │   (Phoenix LiveView)  │
                    └──────┬─────────┬──────┘
                           │WS       │WS
              vsn=2.0.0    │         │  vsn=2.0.0
                           ▼         ▼
         ┌─────────────────────┐  ┌─────────────────────────┐
         │  service-api-       │  │  service-api-           │
         │  purchase           │  │  purchase_stocks        │
         │  (port 9001)        │  │  (port 9002)            │
         └──────┬──────────────┘  └───────────┬─────────────┘
                │ HTTP POST (async)            │
                │ /api/purchase-stock          │
                └──────────────────────────────┘
                │ Repo.insert                  │ Repo.insert
                ▼                              ▼
   ┌────────────────────┐        ┌──────────────────────────┐
   │  service-db-       │        │  service-db-             │
   │  purchase          │        │  purchase_stocks_record  │
   │  (port 5434)       │        │  (port 5435)             │
   │  schema: sdbp      │        │  schema: sdbpsr          │
   └────────────────────┘        └──────────────────────────┘
                ▲
                │ HTTP POST /api/purchase
                │ (Bearer simulation)
   ┌────────────────────┐
   │  service-          │
   │  simulation        │
   │  (port 9000)       │
   └────────────────────┘
```

---

## Services

| Service | Port | Technology | Role |
|---|---|---|---|
| `service-simulation` | 9000 | Phoenix + Req | Generates synthetic purchase traffic |
| `service-api-purchase` | 9001 | Phoenix + Ecto + Bandit | Persists purchases, broadcasts events, relays to stocks API |
| `service-api-purchase_stocks` | 9002 | Phoenix + Ecto + Bandit | Persists stock records, broadcasts events |
| `service-monitors` | 9003 | Phoenix LiveView + WebSockex | Real-time dashboard |
| `service-db-purchase` | 5434 | PostgreSQL 18 | Purchase history storage |
| `service-db-purchase_stocks_record` | 5435 | PostgreSQL 18 | Stock record storage |

---

## Data Flow

### Purchase event end-to-end

```
SimulationServer
  │
  │  POST /api/purchase
  │  {id, full_name, company_id, purchase_value, purchase_currency}
  │  Headers: Authorization: Bearer simulation
  ▼
PurchaseController
  ├─ validate auth + params
  ├─ lookup company from JSON DataStore
  ├─ Repo.insert → sdbp.purchased
  ├─ Endpoint.broadcast("monitor:purchases", "purchase:new", payload)
  │     └─ fastlane → WebSocket clients (service-monitors)
  └─ Task.start → POST /api/purchase-stock (async, fire-and-forget)
                  Headers: Authorization + Origin: http://localhost:9001

StockController
  ├─ validate auth + origin + params
  ├─ Repo.insert → sdbpsr.purchased_stocks
  └─ Endpoint.broadcast("monitor:stocks", "stock:new", payload)
        └─ fastlane → WebSocket clients (service-monitors)

service-monitors (PurchaseMonitorClient / StocksMonitorClient)
  ├─ receives WebSocket frame
  └─ Phoenix.PubSub.broadcast → "live:purchases" / "live:stocks"

UsersLive / CompaniesLive
  ├─ handle_info({:new_purchase, _} / {:new_stock, _})
  ├─ upsert row in assigns.rows map (keyed by user_id / company_id)
  └─ LiveView diff patch → browser DOM update (single row)
```

---

## Real-Time Architecture

Phoenix Channels are used in place of HTTP polling. The monitor service maintains two persistent WebSocket connections (one per API service) using the WebSockex client library. Events flow through Phoenix's fastlane PubSub mechanism directly to connected WebSocket clients without hitting the full channel process.

Within `service-monitors`, events are redistributed via a local Phoenix PubSub bus to the LiveView processes. LiveView's DOM diffing ensures only changed rows are sent to the browser.

---

## Security Boundaries

| Boundary | Mechanism |
|---|---|
| Simulation → Purchase API | `Authorization` header (any non-empty value; effectively a shared-secret marker) |
| Purchase API → Stocks API | `Authorization` + `Origin: http://localhost:9001` (exact match enforced by `StockController`) |
| Browser → Monitor dashboard | Session cookie with `authenticated: true` flag (login: monitor / monitor) |
| Monitor WS clients → API services | `Origin: http://localhost:9003` header |

---

## Startup Order

Services must start in this order:

1. `service-db-purchase` (PostgreSQL)
2. `service-db-purchase_stocks_record` (PostgreSQL)
3. `service-api-purchase` (depends on DB 1)
4. `service-api-purchase_stocks` (depends on DB 2)
5. `service-simulation` (depends on API 1)
6. `service-monitors` (depends on both APIs; auto-reconnects if they are not yet up)

---

## Technology Stack

| Layer | Choice |
|---|---|
| Language | Elixir 1.19 / Erlang OTP 28 |
| Web framework | Phoenix 1.8.5 |
| HTTP adapter | Bandit 1.5 |
| Database ORM | Ecto 3.13 + Postgrex |
| Database | PostgreSQL 18.1 |
| Real-time (server) | Phoenix Channels (V2 JSON wire protocol) |
| Real-time (client) | WebSockex 0.4.3 |
| Frontend | Phoenix LiveView 1.1.0 + Tailwind CSS + DaisyUI |
| HTTP client | Req 0.5 |
| Container runtime | Docker / Podman with Compose |

---

###### end of hld
