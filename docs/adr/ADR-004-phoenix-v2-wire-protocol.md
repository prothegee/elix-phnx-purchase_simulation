# ADR-004 — Phoenix V2 JSON Wire Protocol for WebSocket Clients

**Status:** Accepted
**Date:** 2025-04

---

## Context

Phoenix supports two JSON wire protocol versions for WebSocket connections, selected via the `vsn` query parameter:

- **V1** (`vsn=1.0.0`): Messages are JSON objects — `{"join_ref": ..., "ref": ..., "topic": ..., "event": ..., "payload": ...}`
- **V2** (`vsn=2.0.0`): Messages are JSON arrays — `[join_ref, ref, topic, event, payload]`

The WebSockex clients in `service-monitors` send and receive messages as JSON arrays.

A bug was discovered where both clients initially connected with `vsn=1.0.0`, causing Phoenix 1.8.5's `V1.JSONSerializer.decode!/2` to raise a RuntimeError on every inbound message (`"V1 JSON Serializer expected a map, got [nil, ...]"`), crashing the channel process and producing a continuous 1011 disconnect loop.

---

## Decision

Connect with `vsn=2.0.0` in both WebSockex client URLs:

```elixir
@url "ws://localhost:9001/monitor/websocket?vsn=2.0.0"
@url "ws://localhost:9002/monitor/websocket?vsn=2.0.0"
```

---

## Rationale

- The WebSockex clients encode messages as JSON arrays, which is the V2 format. Connecting with `vsn=2.0.0` selects `V2.JSONSerializer`, which correctly handles this format for both encoding and decoding.
- V2 is the current Phoenix default for the JavaScript client (`phoenix.js`) and is the preferred format for new connections.
- V1 compatibility is retained in Phoenix for legacy clients only.

---

## Consequences

- Both API services must support V2 connections — they do by default in Phoenix 1.8.5.
- Frame decoding in `handle_frame/2` correctly pattern-matches on the array format:
  ```elixir
  {:ok, [_join_ref, _ref, "monitor:purchases", "purchase:new", payload]}
  ```
- Any future WebSocket client for these API services should use `vsn=2.0.0`.

---
