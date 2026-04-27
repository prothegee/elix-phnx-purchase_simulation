# High-Level Design — elix-phnx-purchase_simulation

## Purpose

A self-contained simulation system that generates synthetic purchase activity, persists it across two isolated PostgreSQL databases, and renders real-time monitoring dashboards via Phoenix LiveView.

---

## System Overview

```mermaid
flowchart TD
    Browser["Browser\n/monitor/users · /monitor/companies"]
    SM["service-monitors\nPhoenix LiveView · port 9003"]
    SAP["service-api-purchase\nport 9001"]
    SAPS["service-api-purchase_stocks\nport 9002"]
    SDB1[("service-db-purchase\nsdbp · port 5434")]
    SDB2[("service-db-purchase_stocks_record\nsdbpsr · port 5435")]
    SIM["service-simulation\nport 9000"]

    Browser <-->|"LiveView HTTP + WebSocket"| SM
    SM <-->|"WS vsn=2.0.0"| SAP
    SM <-->|"WS vsn=2.0.0"| SAPS
    SAP -.->|"HTTP POST /api/purchase-stock\nasync fire-and-forget"| SAPS
    SAP -->|"Repo.insert"| SDB1
    SAPS -->|"Repo.insert"| SDB2
    SIM -->|"HTTP POST /api/purchase\nBearer simulation"| SAP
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

```mermaid
sequenceDiagram
    participant Sim as SimulationServer
    participant PC as PurchaseController
    participant DB1 as sdbp.purchased
    participant Ch1 as monitor:purchases
    participant PMC as PurchaseMonitorClient
    participant UL as UsersLive
    participant SC as StockController
    participant DB2 as sdbpsr.purchased_stocks
    participant Ch2 as monitor:stocks
    participant SMC as StocksMonitorClient
    participant CL as CompaniesLive

    Sim->>PC: POST /api/purchase
    PC->>PC: validate auth + params + company
    PC->>DB1: Repo.insert
    PC->>Ch1: Endpoint.broadcast purchase:new
    Ch1-->>PMC: WebSocket frame
    PMC->>UL: PubSub broadcast live:purchases
    PC-)SC: Task.start POST /api/purchase-stock (async)
    SC->>SC: validate auth + origin + params
    SC->>DB2: Repo.insert
    SC->>Ch2: Endpoint.broadcast stock:new
    Ch2-->>SMC: WebSocket frame
    SMC->>CL: PubSub broadcast live:stocks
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
