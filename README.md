# elix-phnx-purchase_simulation

A self-contained purchase simulation system built with Elixir and Phoenix. Generates synthetic purchase traffic, persists records across two isolated PostgreSQL databases, and renders real-time monitoring dashboards via Phoenix LiveView.

**Tested on:**
```
Erlang/OTP 28 [erts-16.3.1] [64-bit] [smp:12:12]
Elixir 1.19.5 (compiled with Erlang/OTP 28)
```

**Screenshot:**
![SS-1](./docs/img/ss-20260427-111429.png)<br>
![SS-1](./docs/img/ss-20260427-111433.png)<br>
![SS-1](./docs/img/ss-20260427-111436.png)<br>

<br>

---

## Services

| Service | Port | Description | README |
|---|---|---|---|
| `service-db-purchase` | 5434 | PostgreSQL — purchase history | [README](service-db-purchase/README.md) |
| `service-db-purchase_stocks_record` | 5435 | PostgreSQL — stock records | [README](service-db-purchase_stocks_record/README.md) |
| `service-simulation` | 9000 | Simulation loop — generates purchase traffic | [README](service-simulation/README.md) |
| `service-api-purchase` | 9001 | Purchase API + WebSocket monitor channel | [README](service-api-purchase/README.md) |
| `service-api-purchase_stocks` | 9002 | Stocks API + WebSocket monitor channel | [README](service-api-purchase_stocks/README.md) |
| `service-monitors` | 9003 | Live dashboard (Phoenix LiveView) | [README](service-monitors/README.md) |

---

## Quick Start

See **[docs/steps-to-run.md](docs/steps-to-run.md)** for full setup and startup instructions.

```sh
# 1. Create container network
docker network create core_podman_network

# 2. Start databases
cd service-db-purchase              && docker compose up -d && cd ..
cd service-db-purchase_stocks_record && docker compose up -d && cd ..

# 3. Install deps
for svc in service-api-purchase service-api-purchase_stocks service-simulation service-monitors; do
  (cd $svc && mix deps.get)
done
(cd service-monitors && mix assets.setup)

# 4. Start services (each in its own terminal, in order)
cd service-api-purchase             && mix phx.server
cd service-api-purchase_stocks      && mix phx.server
cd service-simulation               && mix phx.server
cd service-monitors                 && mix phx.server

# 5. Open dashboard
open http://localhost:9003/login    # monitor / monitor
```

---

## Reset

```sh
./cleanup-debug.sh   # wipes DB data + logs, restarts containers fresh
```

---

## Documentation

### Architecture

| Document | Description |
|---|---|
| [docs/hld.md](docs/hld.md) | High-Level Design — system overview, data flow, technology stack |
| [docs/lld-api-purchase.md](docs/lld-api-purchase.md) | Low-Level Design — service-api-purchase |
| [docs/lld-api-purchase-stocks.md](docs/lld-api-purchase-stocks.md) | Low-Level Design — service-api-purchase_stocks |
| [docs/lld-simulation.md](docs/lld-simulation.md) | Low-Level Design — service-simulation |
| [docs/lld-monitors.md](docs/lld-monitors.md) | Low-Level Design — service-monitors |
| [docs/steps-to-run.md](docs/steps-to-run.md) | Step-by-step setup and running guide |

### Architecture Decision Records

| ADR | Title |
|---|---|
| [ADR-001](docs/adr/ADR-001-phoenix-framework.md) | Phoenix as the Web Framework for All Services |
| [ADR-002](docs/adr/ADR-002-separate-databases.md) | Separate PostgreSQL Databases per Domain |
| [ADR-003](docs/adr/ADR-003-phoenix-channels-realtime.md) | Phoenix Channels for Real-Time Event Delivery |
| [ADR-004](docs/adr/ADR-004-phoenix-v2-wire-protocol.md) | Phoenix V2 JSON Wire Protocol for WebSocket Clients |
| [ADR-005](docs/adr/ADR-005-websockex-client.md) | WebSockex as WebSocket Client in service-monitors |
| [ADR-006](docs/adr/ADR-006-json-file-datastore.md) | JSON File Data Store for Users and Companies |
| [ADR-007](docs/adr/ADR-007-liverview-map-state.md) | Phoenix LiveView with Per-Entity Map State for Dashboard |
| [ADR-008](docs/adr/ADR-008-async-http-relay.md) | Async HTTP Relay from Purchase API to Stocks API |

### Progress Log

| Document | Description |
|---|---|
| [SPECS-BASE.md](SPECS-BASE.md) | System specification — goals, schemas, API contracts |
| [SPECS-PROGRESS-1.md](SPECS-PROGRESS-1.md) | Debug log — WebSocket errors through UI improvements |

---

## Testing

Each service with a database requires the relevant container running.

| Service | DB required | Command |
|---|---|---|
| `service-api-purchase` | `service-db-purchase` (5434) | `cd service-api-purchase && mix test` |
| `service-api-purchase_stocks` | `service-db-purchase_stocks_record` (5435) | `cd service-api-purchase_stocks && mix test` |
| `service-simulation` | None | `cd service-simulation && mix test` |
| `service-monitors` | None | `cd service-monitors && mix test` |

---

###### end of readme
