# service-api-purchase_stocks

Purchase-stock record API. Receives relayed purchase events from `service-api-purchase`, persists them as stock records to PostgreSQL, and broadcasts real-time events to the monitor dashboard.

**Port:** `9002`
**Database:** `elix_phnx_ps_sdbpsr` on `localhost:5435`

---

## Dependencies

| Dependency | Role |
|---|---|
| `service-db-purchase_stocks_record` | PostgreSQL for stock records (must be up before starting) |
| `service-api-purchase` | Only accepted origin for `POST /api/purchase-stock` |
| `service-monitors` | Subscribes to WebSocket channel for live events |

---

## Setup

```sh
mix deps.get
```

---

## Running

```sh
mix phx.server
```

---

## API Endpoints

### POST `/api/purchase-stock`

Record a new stock purchase entry. This endpoint is internal — it only accepts requests originating from `service-api-purchase`.

**Headers**

| Header | Required | Value |
|---|---|---|
| `Authorization` | Yes | Any non-empty value |
| `Origin` | Yes | `http://localhost:9001` (exact match) |
| `Content-Type` | Yes | `application/json` |

**Body**

```json
{
  "company_id": "<company_uuid_v7>",
  "company_name": "<stock_ticker>",
  "user_id": "<user_uuid_v7>",
  "purchase_value": 42,
  "purchase_currency": "USD"
}
```

All fields are required.

**Responses**

| Status | Condition |
|---|---|
| `200` | Stock record saved and broadcast |
| `401` | Missing Authorization header |
| `403` | Origin header missing or not `http://localhost:9001` |
| `422` | Missing fields or changeset validation failure |

---

### GET `/api/purchased/:company_name`

Query stock records for a company within a date range. `:company_name` is the stock ticker (e.g. `YM-OC5`).

**Query Parameters**

| Param | Format | Required |
|---|---|---|
| `sid` | UUID v7 | Yes |
| `ds` | `YYYY-MM-DD` | Yes |
| `de` | `YYYY-MM-DD` | Yes |

`company_name` must exist in `priv/data/dummy-companies.json`.
`ds` must be ≤ `de`.

**Response `200`**

```json
{
  "ok": true,
  "message": "",
  "data": [
    {
      "id": "...",
      "company_id": "...",
      "company_name": "YM-OC5",
      "user_id": "...",
      "purchased_value": "99.00",
      "purchased_currency": "USD",
      "date_purchased": "2025-01-01T00:00:00Z"
    }
  ]
}
```

| Status | Condition |
|---|---|
| `200` | Records found |
| `400` | Invalid UUID or date format, or `ds > de` |
| `404` | Company not found, or no records in range |

---

## WebSocket Monitor Channel

- **Endpoint:** `/monitor/websocket?vsn=2.0.0`
- **Topic:** `monitor:stocks`
- **Event:** `stock:new`
- **Allowed Origins:** `localhost:9003`, `127.0.0.1:9003`

---

## Configuration

`config/dev.exs`

```elixir
config :service_api_purchase_stocks, ServiceApiPurchaseStocksWeb.Endpoint,
  http: [port: 9002]

config :service_api_purchase_stocks, ServiceApiPurchaseStocks.Repo,
  hostname: "localhost",
  port: 5435,
  database: "elix_phnx_ps_sdbpsr",
  username: "postgres"
```

---

## Testing

**Requires:** both DB containers running (`service-db-purchase_stocks_record` on port 5435).

```sh
mix test
```

Tests use the Ecto SQL sandbox — all DB writes are rolled back after each test case.

| Test file | Covers |
|---|---|
| `test/service_api_purchase_stocks/data_store_test.exs` | Company lookup from JSON |
| `test/service_api_purchase_stocks/stock_context_test.exs` | DB insert and query |
| `test/service_api_purchase_stocks_web/controllers/stock_controller_test.exs` | HTTP request/response contracts, Origin enforcement |

---

###### end of readme
