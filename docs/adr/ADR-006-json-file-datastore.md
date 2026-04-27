# ADR-006 — JSON File Data Store for Users and Companies

**Status:** Accepted
**Date:** 2025-04

---

## Context

The simulation requires a fixed set of users (100) and companies (10) that are referenced across multiple services:

- `service-simulation` reads users and companies to construct purchase requests.
- `service-api-purchase` looks up companies to validate `company_id` and resolve `company_name`.
- `service-api-purchase_stocks` looks up companies to validate `company_name`.

Options considered:

1. **Seed tables in each database** — insert users/companies as rows in the respective schemas.
2. **Shared database table** — a common `users` and `companies` table accessed by all services.
3. **JSON files in `priv/data/`** — each service ships a copy of the same JSON files.

---

## Decision

Store users and companies as JSON files (`dummy-users.json`, `dummy-companies.json`) in `priv/data/` of each service that needs them. `DataStore` modules read these files at call time using `Application.app_dir/2`.

---

## Rationale

- **No migration needed:** The data set is fixed for the simulation. JSON files eliminate the need to run seeds or manage migrations.
- **Service independence:** Each service reads its own copy without a shared database dependency. The purchase API can validate users independently of the stocks API.
- **Simplicity:** `DataStore` is ~20 lines of pure Elixir. No Ecto schema, no Repo, no migrations.
- **Simulation context:** The user/company roster doesn't change at runtime. File I/O cost is acceptable for 100 users / 10 companies.

---

## Consequences

- If the user or company roster needs to change, all services must update their `priv/data/` copies and be restarted.
- No search/filter capabilities beyond linear scan — acceptable for 100 users and 10 companies.
- `DataStore` re-reads the file on every call. This could be optimised with ETS caching if needed; at current scale it is not necessary.
- The same JSON files are replicated in `service-simulation/priv/data/`, `service-api-purchase/priv/data/`, and `service-api-purchase_stocks/priv/data/`. Changes must be applied to all three.

---
