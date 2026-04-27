# ADR-007 — Phoenix LiveView with Per-Entity Map State for Dashboard

**Status:** Accepted
**Date:** 2025-04

---

## Context

The monitoring dashboard needs to display live purchase and stock activity. Two approaches were considered for representing the table data in LiveView state:

1. **Append-only list** — prepend each incoming event as a new row, up to a max cap.
2. **Per-entity map** — maintain one row per user (or company), upserted on each event.

The original implementation used an append-only list. This produced a row for every event, causing the same user to appear on multiple rows and providing no per-entity aggregation.

---

## Decision

Use a `Map` keyed by `user_id` (for `UsersLive`) or `company_id` (for `CompaniesLive`) as the LiveView assigns state. Each incoming event upserts the entity's row in-place and accumulates a running total.

```elixir
# State shape
%{rows: %{entity_id => row_map}, count: integer()}

# Upsert on event
existing = Map.get(rows, entity_id, %{total: 0.0})
row      = %{...latest_fields..., total: existing.total + value}
rows     = Map.put(rows, entity_id, row)
```

Each `<tr>` element carries a stable `id` attribute (`"user-{user_id}"` or `"company-{company_id}"`), which allows Phoenix LiveView's DOM diffing to patch only the changed row.

---

## Rationale

- **Accurate representation:** One row per user/company reflects the business view — "what is the current state of each entity" rather than "what events occurred."
- **Targeted DOM updates:** With stable row ids, LiveView sends minimal DOM patches — only the changed `<tr>` is updated, not the entire table.
- **Running total:** Accumulation in the map state (`total: existing.total + value`) requires no additional DB query or client-side calculation.
- **Bounded memory:** With 100 users and 10 companies the map will never exceed those sizes, making the max-records cap from the old list unnecessary.

---

## Consequences

- The dashboard shows the latest state per entity, not a chronological event log. Historical event replay is not available on the dashboard (use the `GET /api/purchased/:id` endpoints for that).
- The "Last User" column on the companies dashboard shows the `user_id` from the most recent stock event for that company — it is not an aggregate.
- `purchased_value` from the broadcast is a string (`Decimal.to_string/1`); it must be parsed to float (`Float.parse/1`) for accumulation into `total`.
- `Total Purchased` is formatted to 2 decimal places using `:erlang.float_to_binary(total, [{:decimals, 2}])`. Floating-point rounding is acceptable for this display context.

---
