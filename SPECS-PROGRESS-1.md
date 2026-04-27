# SPECS-PROGRESS-1

Progress record covering the full debugging and improvement cycle from initial WebSocket errors
through UI row-update behavior and the total-amount column addition.

---

## 1. Initial Problem — WebSocket 1011 Disconnect Loop

**Symptom**

`service-monitors` WebSockex clients (`PurchaseMonitorClient`, `StocksMonitorClient`) kept
disconnecting and reconnecting. Both API services logged a continuous stream of errors, and the
browser dashboard showed no data even after the simulation was running.

**Observed error in API service logs**

```
[error] GenServer #PID<...> terminating
** (FunctionClauseError) no function clause matching in
   ServiceApiPurchaseWeb.MonitorChannel.handle_info/2
    (phoenix 1.8.5) ...
    message: %Phoenix.Socket.Broadcast{topic: "monitor:purchases", event: "purchase:new", ...}
```

The same pattern appeared in `service-api-purchase_stocks` for `monitor:stocks`.

**Root cause**

The original `MonitorChannel.join/3` called `Phoenix.PubSub.subscribe/2` manually for the same
topic that Phoenix already subscribes internally via its fastlane mechanism. This caused the
channel process to receive `%Phoenix.Socket.Broadcast{}` messages a second time through the
manual subscription. There was no `handle_info/2` clause matching that struct, so the channel
process crashed → the WebSocket connection closed with code 1011 → WebSockex reconnected →
crash repeated.

**Fix applied**

Removed `Phoenix.PubSub.subscribe/2` and the `handle_info({:new_purchase, record}, socket)`
callback from both channel modules. The channels are now minimal join-only handlers:

```elixir
# service-api-purchase/.../monitor_channel.ex
defmodule ServiceApiPurchaseWeb.MonitorChannel do
  use Phoenix.Channel

  @impl true
  def join("monitor:purchases", _params, socket), do: {:ok, socket}
  def join(_topic, _params, _socket), do: {:error, %{reason: "unauthorized"}}
end

# service-api-purchase_stocks/.../monitor_channel.ex
defmodule ServiceApiPurchaseStocksWeb.MonitorChannel do
  use Phoenix.Channel

  @impl true
  def join("monitor:stocks", _params, socket), do: {:ok, socket}
  def join(_topic, _params, _socket), do: {:error, %{reason: "unauthorized"}}
end
```

Broadcasting to clients is done from the controllers via `Endpoint.broadcast/3`, which goes
through Phoenix's fastlane directly — no secondary PubSub subscription needed in the channel.

---

## 2. Decimal JSON Encoding Error

**Symptom**

`service-api-purchase` raised a `Protocol.UndefinedError` when forwarding a purchase to
`service-api-purchase_stocks` via `Req.post`.

**Observed error**

```
** (Protocol.UndefinedError) protocol Jason.Encoder not implemented
   for %Decimal{...}, a Decimal.Decimal struct
```

**Root cause**

`submit_to_stocks/2` in `purchase_controller.ex` passed `record.purchased_value` (an Ecto
`Decimal` struct) directly into the JSON body map. Jason does not have a built-in encoder for
the `Decimal` type.

**Fix applied**

Changed `purchase_controller.ex` to convert the Decimal value before encoding:

```elixir
"purchase_value" => Decimal.to_float(record.purchased_value),
```

The broadcast payload uses `Decimal.to_string/1` (produces a string like `"100.50"`) because
the monitor display only needs to render it, not do arithmetic.

---

## 3. Missing WebSocket Heartbeat

**Symptom**

After the 1011/PubSub fix the connections stabilised initially but then Phoenix timed them out
after ~60 seconds of idle, producing reconnect cycles logged as warnings/errors in both API
services.

**Root cause**

Phoenix requires periodic `phx_heartbeat` messages to keep a WebSocket connection alive.
Neither WebSockex client sent them.

**Fix applied**

Added heartbeat scheduling to both clients using `Process.send_after/3`:

```elixir
@heartbeat_interval 30_000

def handle_info(:join, state) do
  Process.send_after(self(), :heartbeat, @heartbeat_interval)
  msg = Jason.encode!([nil, "1", "monitor:purchases", "phx_join", %{}])
  {:reply, {:text, msg}, state}
end

def handle_info(:heartbeat, state) do
  Process.send_after(self(), :heartbeat, @heartbeat_interval)
  msg = Jason.encode!([nil, "hb", "phoenix", "phx_heartbeat", %{}])
  {:reply, {:text, msg}, state}
end
```

Every 30 seconds both clients send a heartbeat on the `phoenix` topic, preventing Phoenix from
closing the connection.

---

## 4. inotify-tools Warning (Cosmetic)

**Symptom**

`service-monitors` printed a warning at startup about `inotify-tools` not being available.

**Root cause**

`service-monitors` depends on `phoenix_live_reload` which uses the `file_system` library
(version 1.1.1). On Linux, `file_system` tries to use `inotifywait` (provided by
`inotify-tools`) for efficient file-watching. If the binary is absent it falls back to polling
automatically — no functional impact.

**Resolution**

Install once on Arch Linux:

```sh
sudo pacman -S inotify-tools
```

No code change required.

---

## 5. Critical Fix — Phoenix Serializer Version Mismatch (V1 vs V2)

**Symptom**

Even after fixes 1–3 and full service restarts, both API services continued logging errors every
time `service-monitors` started:

```
** (RuntimeError) V1 JSON Serializer expected a map,
   got [nil, "1", "monitor:purchases", "phx_join", %{}]
   (phoenix 1.8.5) lib/phoenix/socket/serializers/v1_json_serializer.ex:38
       Phoenix.Socket.V1.JSONSerializer.decode!/2
```

The same error appeared for `monitor:stocks`. The disconnect loop persisted and no data reached
the browser.

**Root cause**

Both WebSockex client URLs contained `vsn=1.0.0`:

```elixir
@url "ws://localhost:9001/monitor/websocket?vsn=1.0.0"
```

Phoenix 1.8.5 maps `vsn=1.0.0` to `Phoenix.Socket.V1.JSONSerializer`, which expects messages
as a JSON **object/map** (`{"join_ref":…,"ref":…,"topic":…,"event":…,"payload":…}`).

The WebSockex clients were sending messages as a JSON **array**
(`[null,"1","monitor:purchases","phx_join",{}]`), which is the **V2 wire protocol** format
handled by `Phoenix.Socket.V2.JSONSerializer`.

The mismatch caused every inbound message to raise a RuntimeError, which crashed the channel
process and closed the WebSocket with code 1011.

**Fix applied**

Changed both client module URLs from `vsn=1.0.0` to `vsn=2.0.0`:

```elixir
# purchase_monitor_client.ex
@url "ws://localhost:9001/monitor/websocket?vsn=2.0.0"

# stocks_monitor_client.ex
@url "ws://localhost:9002/monitor/websocket?vsn=2.0.0"
```

`V2.JSONSerializer` natively handles the array format the clients already send and the array
format they already expect when decoding incoming frames:

```elixir
{:ok, [_join_ref, _ref, "monitor:purchases", "purchase:new", payload]} ->
  Phoenix.PubSub.broadcast(...)
```

Only `service-monitors` needed a restart after this change.

---

## 6. cleanup-debug.sh

Created `cleanup-debug.sh` (executable, mode 0755) at the project root.

**What it does**

1. Auto-detects `docker compose` or `podman compose`.
2. Prints a summary of all targets that will be affected.
3. Requires explicit `Yes` or `y` input to proceed; anything else exits cleanly.
4. Stops `elix-phnx-sdbp` and `elix-phnx-sdbpsr` containers via `compose down`.
5. Removes `service-db-purchase/data/18` and `service-db-purchase_stocks_record/data/18`
   (PostgreSQL data directories including shared_buffers, WAL, and replica state) using
   `sudo rm -rf` since files are owned by the postgres uid inside the container.
6. Deletes all `*.log` files in the project, excluding `deps/`, `_build/`, and `.git/`.
7. Restarts both databases with `compose up -d`; PostgreSQL re-runs the init SQL scripts
   automatically on a fresh data directory.

---

## 7. UI — Row-Based Upsert and Total Purchased Column

**Previous behavior**

`/monitor/users` and `/monitor/companies` appended every incoming event as a new row, so the
same user or company appeared on multiple rows and the page grew indefinitely.

**New behavior**

### `/monitor/users` (`users_live.ex`)

State changed from an append-only list to a map keyed by `user_id`:

```elixir
{:ok, assign(socket, rows: %{}, count: 0)}
```

On each `{:new_purchase, purchase}` event:
- If the user already has a row, the existing row is updated in-place (company, value,
  currency, date reflect the latest purchase).
- If the user is new, a row is inserted.
- `total` accumulates across all purchases for that user.

```elixir
existing = Map.get(socket.assigns.rows, user_id, %{total: 0.0})
row = %{..., total: existing.total + parse_value(purchase["purchased_value"])}
rows = Map.put(socket.assigns.rows, user_id, row)
```

Each `<tr>` carries `id={"user-#{row.user_id}"}` so Phoenix LiveView's DOM diffing patches
only the changed row without touching others.

Columns: **User | Company | Value | Currency | Date | Total Purchased**

### `/monitor/companies` (`companies_live.ex`)

Same pattern, keyed by `company_id`.

On each `{:new_stock, stock}` event the company row is upserted; `total` accumulates.

Columns: **Company | Last User | Value | Currency | Date | Total Purchased**

"Last User" shows the `user_id` from the most recent stock event for that company (user_name
is not included in the stock broadcast payload).

`Total Purchased` is formatted to 2 decimal places:

```elixir
defp format_total(total), do: :erlang.float_to_binary(total, [{:decimals, 2}])
```

### `/` root redirect

`PageController.home/2` now redirects to `/monitor/users` instead of rendering the static
home template.

---

## Summary Table

| #  | Problem | File(s) changed | Outcome |
| :- | :-      | :-              | :-      |
| 1  | PubSub.subscribe in channel crashed on broadcast | `monitor_channel.ex` (both APIs) | 1011 loop eliminated |
| 2  | Decimal struct not JSON-encodable | `purchase_controller.ex` | `submit_to_stocks` works |
| 3  | No heartbeat → Phoenix timeout | `purchase_monitor_client.ex`, `stocks_monitor_client.ex` | Connections stay alive |
| 4  | inotify-tools warning | — (system package) | Cosmetic; install inotify-tools |
| 5  | vsn=1.0.0 (V1 serializer) vs array-format messages (V2 protocol) | `purchase_monitor_client.ex`, `stocks_monitor_client.ex` | Root 1011 cause resolved |
| 6  | No clean reset script | `cleanup-debug.sh` (new) | One-command DB + log reset |
| 7  | Full-list re-render, no per-user/company aggregation | `users_live.ex`, `companies_live.ex`, `page_controller.ex` | Row upsert, total column, root redirect |
