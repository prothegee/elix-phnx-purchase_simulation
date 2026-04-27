# ADR-002 — Separate PostgreSQL Databases per Domain

**Status:** Accepted
**Date:** 2025-04

---

## Context

Two types of records need persistent storage: purchase history (owned by `service-api-purchase`) and stock records (owned by `service-api-purchase_stocks`). A decision was needed on whether to use a shared database or separate databases.

---

## Decision

Provision two separate PostgreSQL 18 instances, each in its own Docker/Podman container:

- `service-db-purchase` (port 5434) — schema `sdbp`, table `sdbp.purchased`
- `service-db-purchase_stocks_record` (port 5435) — schema `sdbpsr`, table `sdbpsr.purchased_stocks`

Each API service owns exactly one database and has no knowledge of the other's schema.

---

## Rationale

- Enforces service boundary at the data layer — `service-api-purchase_stocks` cannot accidentally read or write purchase records via a shared Ecto.Repo.
- Each service can be reset, wiped, or migrated independently without affecting the other.
- Reflects the domain separation: purchases and stock records are logically distinct aggregates.
- Separate containers allow different tuning, backup schedules, or even different DB versions per domain in the future.

---

## Consequences

- Two containers to start and manage instead of one.
- `cleanup-debug.sh` must target both containers independently.
- Cross-domain queries (e.g. joining purchase and stock records) are not possible via SQL — any such aggregation must happen at the application layer.
- Ecto SQL sandbox in tests must configure two repos independently (currently each service only has its own repo, so this is transparent).

---
