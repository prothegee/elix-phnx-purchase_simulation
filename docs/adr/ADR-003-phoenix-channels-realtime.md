# ADR-003 — Phoenix Channels for Real-Time Event Delivery

**Status:** Accepted
**Date:** 2025-04

---

## Context

The monitoring dashboard needs to receive purchase and stock events as they occur, with minimal latency. The alternatives considered were:

1. HTTP polling from the browser to the API services
2. Server-Sent Events (SSE)
3. Phoenix Channels (WebSocket)

---

## Decision

Use Phoenix Channels over WebSocket for real-time event delivery between API services and `service-monitors`. The monitor service maintains persistent WebSocket connections (via WebSockex) to both API services, receives events, and re-distributes them via local PubSub to LiveView processes.

---

## Rationale

- **Bidirectional protocol:** WebSocket allows the monitor client to send join and heartbeat messages, enabling Phoenix's built-in channel lifecycle management.
- **Phoenix fastlane:** When broadcasting with `Endpoint.broadcast/3`, Phoenix delivers messages directly to connected WebSocket clients via the fastlane path — no channel process involved, low overhead.
- **Phoenix PubSub compatibility:** The same PubSub infrastructure used for channel delivery can be reused to distribute events within the monitor service to LiveView processes.
- **HTTP polling** would introduce latency and unnecessary load; SSE is unidirectional and wouldn't support the heartbeat protocol Phoenix expects.

---

## Consequences

- `service-monitors` must maintain long-lived WebSocket connections and handle reconnection.
- Phoenix WebSocket connections require periodic heartbeats (every 30 seconds) to prevent server-side timeouts.
- CORS origin validation is enforced on the WebSocket upgrade — monitor clients must send `Origin: http://localhost:9003`.
- Channel processes are minimal (join-only) — no application logic lives in the channel layer.

---
