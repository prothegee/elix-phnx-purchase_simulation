# ADR-005 — WebSockex as WebSocket Client in service-monitors

**Status:** Accepted
**Date:** 2025-04

---

## Context

`service-monitors` needs to maintain persistent WebSocket client connections to the two API services to receive broadcast events. Elixir options considered:

1. **WebSockex** — a dedicated Elixir WebSocket client library built on top of GenServer
2. **Mint.WebSocket** — low-level HTTP/WebSocket client
3. **Phoenix.Channel client** — using Phoenix's own client-side channel infrastructure

---

## Decision

Use `WebSockex ~> 0.4.3` for both `PurchaseMonitorClient` and `StocksMonitorClient`.

---

## Rationale

- WebSockex wraps a GenServer with WebSocket lifecycle callbacks (`handle_connect`, `handle_frame`, `handle_disconnect`, `handle_info`), making it straightforward to implement the Phoenix Channel handshake (join message, heartbeat) in familiar OTP patterns.
- Automatic reconnection via `{:reconnect, state}` from `handle_disconnect/2` requires no additional supervision logic.
- The monitor clients are supervised directly by the application supervisor, so a crash-restart strategy is inherited from OTP without custom code.
- Mint.WebSocket would require more boilerplate to manage state, framing, and reconnection manually.
- Phoenix's own channel client library is primarily designed for JavaScript; the Elixir equivalent would add unnecessary abstraction for a client that only needs to join one channel per connection.

---

## Consequences

- WebSockex reconnects immediately on disconnect with no exponential backoff. For this simulation context this is acceptable; in a production system a backoff strategy would be advisable.
- The heartbeat must be implemented manually in `handle_info/2` using `Process.send_after/3` — WebSockex does not provide built-in heartbeat support.
- WebSockex connections must use the correct Phoenix wire protocol version (`vsn=2.0.0`) — see ADR-004.

---
