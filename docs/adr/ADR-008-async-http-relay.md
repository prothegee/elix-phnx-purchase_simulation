# ADR-008 — Async HTTP Relay from Purchase API to Stocks API

**Status:** Accepted
**Date:** 2025-04

---

## Context

When a purchase is recorded by `service-api-purchase`, a corresponding stock record must be created in `service-api-purchase_stocks`. The relay mechanism options considered were:

1. **Synchronous HTTP call** — `Req.post` inline in the request handler; wait for response before replying to the caller.
2. **Async HTTP call via `Task.start`** — fire-and-forget; the purchase API responds immediately regardless of the stocks API state.
3. **Shared message queue** — e.g. RabbitMQ or a DB-backed queue.
4. **Direct Ecto write to the stocks DB** — the purchase API writes directly to `sdbpsr`.

---

## Decision

Use `Task.start/1` wrapping `Req.post` to relay purchase events to the stocks API asynchronously. Failures are logged as warnings but do not affect the purchase API's response.

```elixir
Task.start(fn ->
  Req.post("http://localhost:9002/api/purchase-stock", json: body, headers: [...])
end)
```

---

## Rationale

- **Decoupling:** The purchase API's response time and reliability are not affected by the stocks API's availability. If the stocks service is down, purchases still succeed.
- **Simplicity:** A single `Task.start` requires no additional infrastructure. A message queue would add operational complexity (broker setup, consumer management) that is not justified for this simulation scale.
- **Service boundary:** A direct Ecto write from the purchase API to the stocks DB would violate service ownership of its schema. The HTTP relay keeps the boundary clean.
- **Consistency trade-off:** Fire-and-forget means a failed relay is not retried. For a simulation context this is acceptable — the monitor and DB may temporarily diverge, but the simulation does not require exactly-once delivery guarantees.

---

## Consequences

- If `service-api-purchase_stocks` is unreachable, stock records are silently dropped for that request. The warning log is the only indication.
- The `Origin: http://localhost:9001` header is required on the stock relay request — the stocks API enforces this as an origin guard (see ADR-002).
- `purchased_value` must be converted from `Decimal` to `float` (`Decimal.to_float/1`) before encoding the relay body as JSON, because Jason cannot encode the `Decimal` struct directly.
- No retry or dead-letter mechanism exists. If this becomes a requirement, the relay should be replaced with a persistent queue or outbox pattern.

---
