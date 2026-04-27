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

```
n = Enum.random(0..100)       # users that will purchase this round
Logger.info(...)
if n > 0 do
  selected = Enum.take_random(users, min(n, length(users)))
  Enum.each(selected, fn user ->
    Task.start(fn -> dispatch_purchase(user, companies) end)
  end)
end
```

Each dispatch is an independent, unlinked Task — failures do not affect the loop or other dispatches.

**`dispatch_purchase/2`** (private)

```
[min, max] = user["purchase_range"]
value      = Enum.random(min..max)
idx        = Enum.random(user["interest"])
company    = Enum.at(companies, idx)

body = %{
  "id"               => user["id"],
  "full_name"        => user["full_name"],
  "company_id"       => company["id"],
  "purchase_value"   => value,
  "purchase_currency" => user["currency"]
}

Req.post("http://localhost:9001/api/purchase",
  json: body,
  headers: [{"authorization", "Bearer simulation"}]
)
→ {:ok, %{status: 2xx}} → Logger.debug
→ {:ok, %{status: other, body: _}} → Logger.warning
→ {:error, reason} → Logger.warning
```

**`schedule_tick/1`** (private)

```
delay = Enum.random(min_range..max_range)
Process.send_after(self(), :tick, delay)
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
