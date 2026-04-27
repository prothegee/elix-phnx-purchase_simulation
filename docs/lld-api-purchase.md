# Low-Level Design — service-api-purchase

## Overview

Phoenix 1.8.5 HTTP API with Bandit adapter. Handles purchase creation and history retrieval, persists to PostgreSQL via Ecto, and emits real-time WebSocket events via Phoenix Channels.

---

## Module Map

```
service-api-purchase/
├── lib/
│   ├── service_api_purchase/
│   │   ├── application.ex          Supervisor tree
│   │   ├── data_store.ex           In-memory JSON lookups (users + companies)
│   │   ├── purchase_context.ex     Ecto operations (insert, query)
│   │   ├── repo.ex                 Ecto.Repo (PostgreSQL)
│   │   └── schemas/
│   │       └── purchased.ex        Ecto schema for sdbp.purchased
│   └── service_api_purchase_web/
│       ├── channels/
│       │   ├── monitor_channel.ex  Phoenix Channel (topic: monitor:purchases)
│       │   └── monitor_socket.ex   Phoenix Socket (path: /monitor/websocket)
│       ├── controllers/
│       │   └── purchase_controller.ex  POST /api/purchase, GET /api/purchased/:user_id
│       ├── endpoint.ex             Phoenix.Endpoint (port 9001)
│       └── router.ex               Route definitions
```

---

## Key Modules

### `ServiceApiPurchase.DataStore`

Reads `dummy-users.json` and `dummy-companies.json` from `priv/data/` on every call (no caching — files are small, I/O is fast for this simulation scale).

```elixir
get_user(id :: String.t()) :: map() | nil
get_company(id :: String.t()) :: map() | nil
user_exists?(id :: String.t()) :: boolean()
```

### `ServiceApiPurchase.Schemas.Purchased`

Ecto schema for the `sdbp.purchased` table.

```
schema_prefix: "sdbp"
primary_key:   {:id, :binary_id, autogenerate: false}  # DB generates via uuidv7()

Fields:
  user_id           :binary_id    required
  user_name         :string       required
  company_id        :binary_id    required
  company_name      :string       required
  purchased_value   :decimal      required
  purchased_currency :string      required
  date_purchased    :utc_datetime optional (DB default: now())
```

### `ServiceApiPurchase.PurchaseContext`

```elixir
insert_purchase(attrs :: map()) :: {:ok, Purchased.t()} | {:error, Ecto.Changeset.t()}
list_purchases_by_user(user_id, date_start, date_end) :: [Purchased.t()]
  # WHERE user_id = ^user_id
  # AND date_purchased >= ^date_start
  # AND date_purchased <= ^date_end
  # ORDER BY date_purchased DESC
```

### `ServiceApiPurchaseWeb.PurchaseController`

**`create/2` — POST /api/purchase**

```mermaid
flowchart TD
    A([POST /api/purchase]) --> B{check_auth}
    B -- unauthorized --> R401[401 unauthorized]
    B -- ok --> C{validate_create_params}
    C -- missing fields --> R422a[422 missing fields]
    C -- ok --> D{lookup_company}
    D -- not found --> R404[404 company not found]
    D -- ok --> E{save_purchase}
    E -- changeset error --> R422b[422 validation error]
    E -- ok --> F[broadcast_purchase\nEndpoint.broadcast purchase:new]
    F --> G[submit_to_stocks\nTask.start async]
    F --> R200[200 ok]
```

`broadcast_purchase` serialises the Ecto record to a plain map before broadcasting:
- `purchased_value` → `Decimal.to_string/1` (string, safe for JSON)
- `date_purchased` → `DateTime.to_iso8601/1`

`submit_to_stocks` converts `purchased_value` with `Decimal.to_float/1` for the JSON body sent to the stocks API.

**`show/2` — GET /api/purchased/:user_id**

```mermaid
flowchart TD
    A([GET /api/purchased/:user_id]) --> B{validate_uuid_v7\nuser_id}
    B -- invalid --> R400a[400 invalid UUID]
    B -- ok --> C{validate_user_exists}
    C -- not found --> R404a[404 user not found]
    C -- ok --> D{validate_uuid_v7 sid}
    D -- invalid --> R400b[400 invalid UUID]
    D -- ok --> E{parse_date ds}
    E -- invalid --> R400c[400 invalid date]
    E -- ok --> F{parse_date de}
    F -- invalid --> R400d[400 invalid date]
    F -- ok --> G{validate_date_range\nds <= de}
    G -- ds > de --> R400e[400 invalid range]
    G -- ok --> H[list_purchases_by_user]
    H -- empty --> R404b[404 no records]
    H -- records --> R200[200 with data]
```

### `ServiceApiPurchaseWeb.MonitorChannel`

Minimal join-only channel. Phoenix's fastlane PubSub delivers broadcasts to connected WebSocket clients without routing through the channel process.

```elixir
join("monitor:purchases", _params, socket) → {:ok, socket}
join(_topic, _params, _socket)             → {:error, %{reason: "unauthorized"}}
```

### `ServiceApiPurchaseWeb.MonitorSocket`

```elixir
use Phoenix.Socket
channel "monitor:purchases", MonitorChannel
transport :websocket, Phoenix.Transports.WebSocket,
  check_origin: ["//localhost:9003", "//127.0.0.1:9003"]
```

---

## Request / Response Contracts

### POST /api/purchase

```
Request
  Headers:  Authorization: <any>
  Body:     { id, full_name, company_id, purchase_value, purchase_currency }

Response 200:  { ok: true,  message: "",    data: null }
Response 401:  { ok: false, message: "unauthorized", data: null }
Response 404:  { ok: false, message: "company not found", data: null }
Response 422:  { ok: false, message: "missing fields: ...", data: null }
              { ok: false, message: "field: error; ...", data: null }
```

### GET /api/purchased/:user_id

```
Request
  Path:    :user_id  (UUID v7)
  Query:   sid (UUID v7), ds (YYYY-MM-DD), de (YYYY-MM-DD)

Response 200:  { ok: true, data: [{ id, user_id, user_name, company_id, company_name,
                                    purchased_value, purchased_currency, date_purchased }] }
Response 400:  { ok: false, message: "<field> must be a valid UUID v7" }
               { ok: false, message: "<field> must be YYYY-MM-DD" }
               { ok: false, message: "ds must be before or equal to de" }
Response 404:  { ok: false, message: "user not found" }
               { ok: false, message: "no records found for the given date range" }
```

---

## Database

- **Host:** `localhost:5434`
- **Database:** `elix_phnx_ps_sdbp`
- **User:** `postgres` (trust auth, no password)
- **Schema:** `sdbp`
- **Pool size:** 10

---

## Error Handling Strategy

- Auth and param validation use `with`-chain short-circuiting — first failure immediately returns the appropriate HTTP status.
- Changeset errors are traversed and formatted as `"field: message; ..."` strings.
- `submit_to_stocks` runs in `Task.start` so HTTP failures to the stocks API do not affect the purchase API response.
- `broadcast_purchase` runs synchronously before `submit_to_stocks` to ensure the monitor receives the event even if stock relay fails.

---

###### end of lld-api-purchase
