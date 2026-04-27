# service-simulation

Simulation engine. Drives synthetic purchase traffic by continuously selecting random users and submitting purchase requests to `service-api-purchase` at randomised intervals.

**Port:** `9000` (HTTP health check only — no API routes used by other services)

---

## Dependencies

| Dependency | Role |
|---|---|
| `service-api-purchase` | Target of all simulated purchase POST requests |

No database is required.

---

## Setup

```sh
mix deps.get
```

---

## Running

```sh
mix phx.server
```

The simulation loop starts immediately on boot. No separate command is needed.

---

## Behaviour

Each simulation **round**:

1. Picks a random count `n` between `0` and `100`.
2. Selects `n` random users from `priv/data/dummy-users.json`.
3. For each selected user, starts an async task that:
   - Picks a random purchase value within the user's `purchase_range [min, max]`.
   - Picks a random company from the user's `interest` indices (indexes into `dummy-companies.json`).
   - Sends `POST http://localhost:9001/api/purchase` with `Authorization: Bearer simulation`.
4. Waits a random delay between `min_range` and `max_range` milliseconds (from `config-simulation.json`), then repeats.

Purchase requests are fire-and-forget. Failures are logged as warnings but do not stop the loop.

---

## Configuration

`priv/data/config-simulation.json`

```json
{
  "simulation": {
    "min_range": 1000,
    "max_range": 3000
  }
}
```

`min_range` / `max_range` control the delay in milliseconds between rounds.

---

## Testing

No database or external services required.

```sh
mix test
```

| Test file | Covers |
|---|---|
| `test/service_simulation/data_loader_test.exs` | JSON data loading and schema validation |

> `SimulationServer` is not unit-tested in isolation because its behaviour is purely side-effectful (HTTP calls + random scheduling). Functional correctness is verified through end-to-end simulation runs.

---

###### end of readme
