# Low-Level Design — service-simulation

## Overview

Phoenix 1.8.5 application with a single GenServer that drives continuous synthetic purchase traffic. No database, no API routes consumed by other services. The HTTP port (9000) is present only because Phoenix requires an endpoint — no routes are used.

---

## Module Map

```
service-simulation/
├── lib/
│   ├── service_simulation/
│   │   ├── application.ex         Supervisor tree (starts SimulationServer)
│   │   ├── data_loader.ex         JSON file loading (users, companies, config)
│   │   └── simulation_server.ex   GenServer — simulation loop
│   └── service_simulation_web/
│       └── endpoint.ex            Phoenix.Endpoint (port 9000, unused routes)
└── priv/
    └── data/
        ├── dummy-users.json       100 synthetic users
        ├── dummy-companies.json   10 synthetic companies
        └── config-simulation.json Timing config
```

---

## Key Modules

### `ServiceSimulation.DataLoader`

Reads JSON files from `priv/data/` relative to the OTP application directory. Each function re-reads the file on every call — appropriate for startup-time loading used by `SimulationServer.init/1`.

```elixir
load_users()    :: [map()]   # dummy-users.json
load_companies() :: [map()]  # dummy-companies.json
load_config()   :: map()     # config-simulation.json
```

### `ServiceSimulation.SimulationServer`

A named GenServer (`__MODULE__`) started by the application supervisor.

**State**

```elixir
%{
  min_range: integer(),   # minimum ms between rounds
  max_range: integer(),   # maximum ms between rounds
  users: [map()],         # full user list loaded at init
  companies: [map()]      # full company list loaded at init
}
```

**`init/1`**

1. Loads config, users, and companies via `DataLoader`.
2. Builds initial state map.
3. Calls `schedule_tick/1` to queue the first `:tick` message.
4. Returns `{:ok, state}`.

**`handle_info(:tick, state)`**

1. Calls `run_round/1`.
2. Calls `schedule_tick/1` to queue the next tick.
3. Returns `{:noreply, state}`.

**`run_round/1`** (private)

```mermaid
flowchart TD
    A([handle_info :tick]) --> B[run_round]
    B --> C["n = Enum.random(0..100)"]
    C -->|n == 0| D[schedule_tick]
    C -->|n > 0| E["select n random users\nEnum.take_random"]
    E --> F["Task.start dispatch_purchase\nfor each selected user"]
    F --> D
    D --> G([wait min..max ms])
    G -->|:tick| A
```

Each dispatch is an independent, unlinked Task — failures do not affect the loop or other dispatches.

**`dispatch_purchase/2`** (private)

```mermaid
flowchart TD
    A([dispatch_purchase]) --> B["pick random value\nin user purchase_range"]
    B --> C["pick random company\nfrom user interest indices"]
    C --> D["POST /api/purchase\nAuthorization: Bearer simulation"]
    D -->|"2xx"| E[Logger.debug]
    D -->|"other status"| F[Logger.warning]
    D -->|"error"| G[Logger.warning]
```

**`schedule_tick/1`** (private)

```mermaid
flowchart LR
    A([schedule_tick]) --> B["delay = random\nmin_range..max_range ms"]
    B --> C["Process.send_after\n:tick after delay"]
```

---

## Data File Schemas

### `dummy-users.json`

```json
[
  {
    "id": "<uuid_v7>",
    "full_name": "<string>",
    "purchase_range": [<min_int>, <max_int>],
    "currency": "USD",
    "interest": [<company_index_0..9>, ...]
  }
]
```

100 users. `interest` is a non-empty list of indices into `dummy-companies.json` (0-based).

### `dummy-companies.json`

```json
[
  {
    "id": "<uuid_v7>",
    "name": "<stock_ticker>",
    "starting": 100,
    "display_name": "<human_readable>"
  }
]
```

10 companies. `name` (ticker) is the value stored in the DB and broadcast as `company_name`.

### `config-simulation.json`

```json
{ "simulation": { "min_range": 1000, "max_range": 3000 } }
```

---

## Timing Behaviour

Round scheduling is purely random within the configured range. There is no fixed interval — `schedule_tick` runs *after* the current round's tasks have been started, so the actual throughput depends on both the configured range and network latency to the purchase API.

With the default 1000–3000 ms range and 0–100 concurrent users per round, the purchase API receives bursts of 0–100 requests every 1–3 seconds.

---

###### end of lld-simulation
