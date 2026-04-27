# Low-Level Design — service-api-purchase_stocks

## Overview

Phoenix 1.8.5 HTTP API with Bandit adapter. Accepts internal stock-record submissions from `service-api-purchase`, persists them to PostgreSQL via Ecto, and emits real-time WebSocket events via Phoenix Channels.

---

## Module Map

```
service-api-purchase_stocks/
├── lib/
│   ├── service_api_purchase_stocks/
│   │   ├── application.ex           Supervisor tree
│   │   ├── data_store.ex            In-memory JSON lookups (companies only)
│   │   ├── stock_context.ex         Ecto operations (insert, query)
│   │   ├── repo.ex                  Ecto.Repo (PostgreSQL)
│   │   └── schemas/
│   │       └── purchased_stock.ex   Ecto schema for sdbpsr.purchased_stocks
│   └── service_api_purchase_stocks_web/
│       ├── channels/
│       │   ├── monitor_channel.ex   Phoenix Channel (topic: monitor:stocks)
│       │   └── monitor_socket.ex    Phoenix Socket (path: /monitor/websocket)
│       ├── controllers/
│       │   └── stock_controller.ex  POST /api/purchase-stock, GET /api/purchased/:company_name
│       ├── endpoint.ex              Phoenix.Endpoint (port 9002)
│       └── router.ex                Route definitions
```

---

## Key Modules

### `ServiceApiPurchaseStocks.DataStore`

Reads `dummy-companies.json` from `priv/data/` on every call. Lookup is by `name` (stock ticker), not `id`.

```elixir
get_company_by_name(name :: String.t()) :: map() | nil
company_name_exists?(name :: String.t()) :: boolean()
```

### `ServiceApiPurchaseStocks.Schemas.PurchasedStock`

Ecto schema for the `sdbpsr.purchased_stocks` table.

```
schema_prefix: "sdbpsr"
primary_key:   {:id, :binary_id, autogenerate: false}  # DB generates via uuidv7()

Fields:
  company_id        :binary_id    required
  company_name      :string       required
  user_id           :binary_id    required
  purchased_value   :decimal      required
  purchased_currency :string      required
  date_purchased    :utc_datetime optional (DB default: now())
```

### `ServiceApiPurchaseStocks.StockContext`

```elixir
insert_stock(attrs :: map()) :: {:ok, PurchasedStock.t()} | {:error, Ecto.Changeset.t()}
list_stocks_by_company(company_name, date_start, date_end) :: [PurchasedStock.t()]
  # WHERE company_name = ^company_name
  # AND date_purchased >= ^date_start
  # AND date_purchased <= ^date_end
  # ORDER BY date_purchased DESC
```

### `ServiceApiPurchaseStocksWeb.StockController`

**`create/2` — POST /api/purchase-stock**

```mermaid
flowchart TD
    A([POST /api/purchase-stock]) --> B{check_auth}
    B -- unauthorized --> R401[401 unauthorized]
    B -- ok --> C{check_origin\nOrigin == localhost:9001}
    C -- forbidden --> R403[403 forbidden origin]
    C -- ok --> D{validate_create_params}
    D -- missing fields --> R422[422 missing fields]
    D -- ok --> E{save_stock}
    E -- changeset error --> R422b[422 validation error]
    E -- ok --> F[broadcast_stock\nEndpoint.broadcast stock:new]
    F --> R200[200 ok]
```

`broadcast_stock` serialises to a plain map:
- `purchased_value` → `Decimal.to_string/1`
- `date_purchased` → `DateTime.to_iso8601/1`

**`show/2` — GET /api/purchased/:company_name**

```mermaid
flowchart TD
    A([GET /api/purchased/:company_name]) --> B{validate_company_exists}
    B -- not found --> R404a[404 company not found]
    B -- ok --> C{validate_uuid_v7 sid}
    C -- invalid --> R400a[400 invalid UUID]
    C -- ok --> D{parse_date ds}
    D -- invalid --> R400b[400 invalid date]
    D -- ok --> E{parse_date de}
    E -- invalid --> R400c[400 invalid date]
    E -- ok --> F{validate_date_range\nds <= de}
    F -- ds > de --> R400d[400 invalid range]
    F -- ok --> G[list_stocks_by_company]
    G -- empty --> R404b[404 no records]
    G -- records --> R200[200 with data]
```

### `ServiceApiPurchaseStocksWeb.MonitorChannel`

```elixir
join("monitor:stocks", _params, socket) → {:ok, socket}
join(_topic, _params, _socket)          → {:error, %{reason: "unauthorized"}}
```

---

## Request / Response Contracts

### POST /api/purchase-stock

```
Request
  Headers:  Authorization: <any>, Origin: http://localhost:9001
  Body:     { company_id, company_name, user_id, purchase_value, purchase_currency }

Response 200:  { ok: true,  message: "",                data: null }
Response 401:  { ok: false, message: "unauthorized",    data: null }
Response 403:  { ok: false, message: "forbidden origin", data: null }
Response 422:  { ok: false, message: "missing fields: ...", data: null }
```

### GET /api/purchased/:company_name

```
Request
  Path:    :company_name  (stock ticker string, e.g. "YM-OC5")
  Query:   sid (UUID v7), ds (YYYY-MM-DD), de (YYYY-MM-DD)

Response 200:  { ok: true, data: [{ id, company_id, company_name, user_id,
                                    purchased_value, purchased_currency, date_purchased }] }
Response 400:  { ok: false, message: "sid must be a valid UUID v7" }
               { ok: false, message: "<field> must be YYYY-MM-DD" }
               { ok: false, message: "ds must be before or equal to de" }
Response 404:  { ok: false, message: "company not found" }
               { ok: false, message: "no records found for the given date range" }
```

---

## Origin Enforcement Detail

`check_origin/1` reads the `origin` request header and compares it to the atom `@purchase_api_origin "http://localhost:9001"` using an exact-match pattern:

```elixir
case get_req_header(conn, "origin") do
  [@purchase_api_origin] -> :ok
  _ -> {:error, :forbidden_origin}
end
```

Any missing, extra, or mismatched Origin header results in `403`. This prevents external callers from writing stock records directly.

---

## Database

- **Host:** `localhost:5435`
- **Database:** `elix_phnx_ps_sdbpsr`
- **User:** `postgres` (trust auth, no password)
- **Schema:** `sdbpsr`
- **Pool size:** 10

---

###### end of lld-api-purchase-stocks
