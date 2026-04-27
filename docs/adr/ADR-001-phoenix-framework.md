# ADR-001 — Phoenix as the Web Framework for All Services

**Status:** Accepted
**Date:** 2025-04

---

## Context

The project requires multiple networked services: two HTTP APIs, a real-time monitoring dashboard, and a simulation engine. Each service needs HTTP handling, and two of them need WebSocket support. The monitoring dashboard needs real-time UI updates.

---

## Decision

Use Phoenix 1.8.5 for all four Elixir services (`service-api-purchase`, `service-api-purchase_stocks`, `service-simulation`, `service-monitors`), with Bandit as the HTTP adapter.

---

## Rationale

- Phoenix provides HTTP routing, WebSocket (Phoenix Channels), and LiveView in a single cohesive framework, avoiding integration work between separate libraries.
- Phoenix Channels and Phoenix LiveView have a shared real-time infrastructure (PubSub, fastlane) that makes cross-service event delivery straightforward.
- Bandit is a modern, OTP-native HTTP/1.1 and HTTP/2 server that replaces Cowboy with better concurrency characteristics under BEAM.
- All services share the same technology stack, reducing cognitive overhead when switching between them.

---

## Consequences

- Even `service-simulation`, which has no user-facing routes, carries a Phoenix application. The overhead is minimal (one GenServer + endpoint) and simplifies operational consistency.
- `service-monitors` can use Phoenix LiveView for server-rendered real-time UI without introducing a separate frontend framework.
- Upgrades to Phoenix or Elixir/OTP must be coordinated across all four services.

---
