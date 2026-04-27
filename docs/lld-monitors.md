# Low-Level Design — service-monitors

## Overview

Phoenix 1.8.5 application combining Phoenix LiveView for the browser dashboard with WebSockex-based WebSocket clients that bridge external Phoenix Channel events into local PubSub. No database.

---

## Module Map

```
service-monitors/
├── lib/
│   ├── service_monitors/
│   │   ├── application.ex               Supervisor tree
│   │   ├── purchase_monitor_client.ex   WebSockex client → api-purchase
│   │   └── stocks_monitor_client.ex     WebSockex client → api-purchase_stocks
│   └── service_monitors_web/
│       ├── components/
│       │   ├── core_components.ex       Phoenix core UI components
│       │   └── layouts.ex               Layout wrappers
│       ├── controllers/
│       │   ├── page_controller.ex       GET / → redirect /monitor/users
│       │   ├── session_controller.ex    GET/POST /login, DELETE/GET /logout
│       │   └── session_html/new.html.heex  Login form
│       ├── live/
│       │   ├── users_live.ex            LiveView: /monitor/users
│       │   └── companies_live.ex        LiveView: /monitor/companies
│       ├── plugs/
│       │   └── auth_plug.ex             Session-based authentication gate
│       ├── endpoint.ex                  Phoenix.Endpoint (port 9003)
│       └── router.ex                    Route definitions
└── assets/
    ├── css/app.css                      Tailwind entry point
    ├── js/app.js                        LiveView JS + topbar
    └── vendor/                          DaisyUI, Heroicons
```

---

## Authentication

### `ServiceMonitorsWeb.SessionController`

| Route | Action | Behaviour |
|---|---|---|
| `GET /login` | `new/2` | Renders login form |
| `POST /login` | `create/2` | Checks `username == "monitor" && password == "monitor"` via pattern match; on success sets `session[:authenticated] = true` and redirects to `/monitor/users`; on failure re-renders with flash error |
| `DELETE /logout` | `delete/2` | Clears session, redirects to `/login` |
| `GET /logout` | `delete/2` | Same as DELETE (browser-friendly) |

Credentials are hardcoded — this is a development monitoring tool only.

### `ServiceMonitorsWeb.AuthPlug`

```elixir
def call(conn, _opts) do
  if get_session(conn, :authenticated) do
    conn
  else
    conn |> redirect(to: "/login") |> halt()
  end
end
```

Applied to the `/monitor/*` scope and the root `/` scope via `pipe_through [:browser, :authenticated]`.

---

## WebSocket Clients

Both clients share the same pattern. Implementation details for `PurchaseMonitorClient` — `StocksMonitorClient` is identical with the stocks topic and PubSub topic substituted.

### `ServiceMonitors.PurchaseMonitorClient`

```
@url "ws://localhost:9001/monitor/websocket?vsn=2.0.0"
@heartbeat_interval 30_000
```

**Connection lifecycle**

```mermaid
sequenceDiagram
    participant C as PurchaseMonitorClient
    participant A as service-api-purchase

    C->>A: WebSocket connect vsn=2.0.0
    A-->>C: handle_connect callback
    C->>A: phx_join [nil,"1","monitor:purchases","phx_join",{}]
    A-->>C: phx_reply ok
    loop Every 30 seconds
        C->>A: phx_heartbeat [nil,"hb","phoenix","phx_heartbeat",{}]
        A-->>C: phx_reply ok
    end
    Note over A,C: On Endpoint.broadcast event
    A-->>C: purchase:new frame
    C->>C: PubSub.broadcast live:purchases
```

**Frame handling**

```elixir
handle_frame({:text, raw}, state) do
  case Jason.decode(raw) do
    {:ok, [_join_ref, _ref, "monitor:purchases", "purchase:new", payload]} ->
      Phoenix.PubSub.broadcast(ServiceMonitors.PubSub, "live:purchases", {:new_purchase, payload})
    _ -> :ok
  end
  {:ok, state}
end
```

Unrecognised frames (phx_reply, phx_heartbeat_ok) are silently ignored.

**Disconnect**

```elixir
handle_disconnect(conn_status, state) do
  Logger.warning(...)
  {:reconnect, state}
end
```

WebSockex reconnects automatically — no backoff strategy; reconnects immediately.

---

## LiveView: UsersLive

**Mount path:** `/monitor/users`

**State**

```elixir
%{
  rows:  %{user_id => %{user_id, user_name, company_name, purchased_value,
                        purchased_currency, date_purchased, total}},
  count: integer()   # total events received
}
```

**Event handling**

```elixir
handle_info({:new_purchase, purchase}, socket) do
  user_id  = purchase["user_id"]
  value    = parse_value(purchase["purchased_value"])   # Float.parse
  existing = Map.get(rows, user_id, %{total: 0.0})
  row      = %{...purchase fields..., total: existing.total + value}
  rows     = Map.put(rows, user_id, row)
  {:noreply, assign(socket, rows: rows, count: count + 1)}
end
```

**Render**

```
Columns: User | Company | Value | Currency | Date | Total Purchased
Sort: alphabetical by user_name
Row id: "user-{user_id}"  ← stable key for LiveView DOM diffing
Total: :erlang.float_to_binary(total, [{:decimals, 2}])
```

LiveView diffs the rendered `<tbody>` and patches only the changed `<tr>` when a row is upserted.

---

## LiveView: CompaniesLive

**Mount path:** `/monitor/companies`

Same structure as `UsersLive` with the following differences:

| | UsersLive | CompaniesLive |
|---|---|---|
| PubSub topic | `live:purchases` | `live:stocks` |
| Message | `{:new_purchase, p}` | `{:new_stock, s}` |
| Row key | `user_id` | `company_id` |
| Columns | User, Company, Value, Currency, Date, Total | Company, Last User, Value, Currency, Date, Total |
| Row DOM id | `user-{user_id}` | `company-{company_id}` |
| Sort key | `user_name` | `company_name` |

"Last User" shows the `user_id` from the most recent stock event for each company (user_name is not included in the stock broadcast payload).

---

## Router

```
/ browser pipeline
  GET  /login     → SessionController :new
  POST /login     → SessionController :create
  GET  /logout    → SessionController :delete
  DELETE /logout  → SessionController :delete

/ browser + authenticated pipeline
  GET / → PageController :home (redirects → /monitor/users)

/monitor browser + authenticated pipeline
  live /users     → UsersLive
  live /companies → CompaniesLive
```

---

## PubSub Topology

```mermaid
flowchart TD
    API1["service-api-purchase\nmonitor:purchases channel"]
    API2["service-api-purchase_stocks\nmonitor:stocks channel"]
    PMC["PurchaseMonitorClient\nWebSockex"]
    SMC["StocksMonitorClient\nWebSockex"]
    PubSub["ServiceMonitors.PubSub"]
    UL["UsersLive\n/monitor/users"]
    CL["CompaniesLive\n/monitor/companies"]

    API1 -->|"WS frame purchase:new"| PMC
    API2 -->|"WS frame stock:new"| SMC
    PMC -->|"broadcast live:purchases\n{:new_purchase, payload}"| PubSub
    SMC -->|"broadcast live:stocks\n{:new_stock, payload}"| PubSub
    PubSub -->|"handle_info {:new_purchase}"| UL
    PubSub -->|"handle_info {:new_stock}"| CL
```

The PubSub bus is the internal `ServiceMonitors.PubSub` — separate from the API services' buses. The WebSockex clients act as bridges between the external Phoenix Channel events and this local bus.

---

###### end of lld-monitors
