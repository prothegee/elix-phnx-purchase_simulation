# service-api-purchase

Purchase transaction API. Accepts purchase submissions from the simulation service, persists them to PostgreSQL, broadcasts real-time events to the monitor dashboard, and relays each purchase as a stock record to `service-api-purchase_stocks`.

**Port:** `9001`
**Database:** `elix_phnx_ps_sdbp` on `localhost:5434`

---

## Dependencies

| Dependency | Role |
|---|---|
| `service-db-purchase` | PostgreSQL for purchase history (must be up before starting) |
| `service-api-purchase_stocks` | Receives relayed stock records (async HTTP, optional) |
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

### POST `/api/purchase`

Record a new purchase transaction.

**Headers**

| Header | Required | Value |
|---|---|---|
| `Authorization` | Yes | Any non-empty value |
| `Content-Type` | Yes | `application/json` |

**Body**

```json
{
  "id": "<user_uuid_v7>",
  "full_name": "<user_name>",
  "company_id": "<company_uuid_v7>",
  "purchase_value": 42,
  "purchase_currency": "USD"
}
```

All fields are required. `company_id` must exist in `priv/data/dummy-companies.json`.

**Responses**

| Status | Condition |
|---|---|
| `200` | Purchase saved and broadcast |
| `401` | Missing Authorization header |
| `404` | `company_id` not found |
| `422` | Missing fields or changeset validation failure |

---

### GET `/api/purchased/:user_id`

Query purchase history for a user within a date range.

**Query Parameters**

| Param | Format | Required |
|---|---|---|
| `sid` | UUID v7 | Yes |
| `ds` | `YYYY-MM-DD` | Yes |
| `de` | `YYYY-MM-DD` | Yes |

`user_id` must be a valid UUID and must exist in `priv/data/dummy-users.json`.
`ds` must be ≤ `de`.

**Response `200`**

```json
{
  "ok": true,
  "message": "",
  "data": [
    {
      "id": "...",
      "user_id": "...",
      "user_name": "...",
      "company_id": "...",
      "company_name": "...",
      "purchased_value": "42.50",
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
| `404` | User not found, or no records in range |

---

## WebSocket Monitor Channel

- **Endpoint:** `/monitor/websocket?vsn=2.0.0`
- **Topic:** `monitor:purchases`
- **Event:** `purchase:new`
- **Allowed Origins:** `localhost:9003`, `127.0.0.1:9003`

---

## Configuration

`config/dev.exs`

```elixir
config :service_api_purchase, ServiceApiPurchaseWeb.Endpoint,
  http: [port: 9001]

config :service_api_purchase, ServiceApiPurchase.Repo,
  hostname: "localhost",
  port: 5434,
  database: "elix_phnx_ps_sdbp",
  username: "postgres"
```

---

## Testing

**Requires:** both DB containers running (`service-db-purchase` on port 5434).

```sh
mix test
```

Tests use the Ecto SQL sandbox — all DB writes are rolled back after each test case.

| Test file | Covers |
|---|---|
| `test/service_api_purchase/data_store_test.exs` | User/company lookup from JSON |
| `test/service_api_purchase/purchase_context_test.exs` | DB insert and query |
| `test/service_api_purchase_web/controllers/purchase_controller_test.exs` | HTTP request/response contracts |

---

###### end of readme
