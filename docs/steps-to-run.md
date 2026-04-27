# Steps to Run

## Prerequisites

- Elixir 1.15+, Erlang/OTP 26+
- Docker or Podman with Compose support
- A container network named `core_podman_network`

---

## 1. Create the Container Network

If the network does not exist yet:

```bash
docker network create core_podman_network
# or
podman network create core_podman_network
```

---

## 2. Start the Databases

Each DB service has its own `compose.yml`. Start them independently:

```bash
# Purchase history DB (port 5434)
cd service-db-purchase
docker compose up -d
# or: podman compose up -d

# Purchase stocks DB (port 5435)
cd ../service-db-purchase_stocks_record
docker compose up -d
```

The init scripts in each `init/` directory run automatically on first start and create the schema and tables.

---

## 3. Install Dependencies

Run once in each Phoenix service directory:

```bash
cd service-simulation         && mix deps.get
cd ../service-api-purchase    && mix deps.get
cd ../service-api-purchase_stocks && mix deps.get
cd ../service-monitors        && mix deps.get && mix assets.setup
```

---

## 4. Start the Services

Start in this order — each service depends on the ones above it.

### service-api-purchase (port 9001)

```bash
cd service-api-purchase
mix phx.server
```

### service-api-purchase_stocks (port 9002)

```bash
cd service-api-purchase_stocks
mix phx.server
```

### service-simulation (port 9000)

```bash
cd service-simulation
mix phx.server
```

The simulation loop starts immediately on boot. It will begin sending purchase requests to `service-api-purchase` every 1–3 seconds.

### service-monitors (port 9003)

```bash
cd service-monitors
mix phx.server
```

---

## 5. Access the Monitor

Open your browser at:

```
http://localhost:9003/login
```

Login credentials:
- **Username:** `monitor`
- **Password:** `monitor`

Pages:
- `/monitor/users` — live stream of user purchases
- `/monitor/companies` — live stream of company stock records

---

## Service Summary

| Service | Port | Description |
| :-      | :-   | :-          |
| `service-db-purchase` | 5434 | PostgreSQL — purchase history |
| `service-db-purchase_stocks_record` | 5435 | PostgreSQL — stock records |
| `service-simulation` | 9000 | Simulation loop |
| `service-api-purchase` | 9001 | Purchase API + WebSocket monitor |
| `service-api-purchase_stocks` | 9002 | Stocks API + WebSocket monitor |
| `service-monitors` | 9003 | Dashboard (LiveView) |

---

## API Quick Reference

### POST /api/purchase (port 9001)

```bash
curl -X POST http://localhost:9001/api/purchase \
  -H "Authorization: Bearer any" \
  -H "Content-Type: application/json" \
  -d '{
    "id": "<user_id>",
    "full_name": "<user_name>",
    "company_id": "<company_id>",
    "purchase_value": 42,
    "purchase_currency": "USD"
  }'
```

### GET /api/purchased/:user_id (port 9001)

```bash
curl "http://localhost:9001/api/purchased/<user_id>?sid=<uuid_v7>&ds=2025-01-01&de=2025-12-31"
```

### POST /api/purchase-stock (port 9002)

```bash
curl -X POST http://localhost:9002/api/purchase-stock \
  -H "Authorization: Bearer any" \
  -H "Origin: http://localhost:9001" \
  -H "Content-Type: application/json" \
  -d '{
    "company_id": "<company_id>",
    "company_name": "<company_name>",
    "user_id": "<user_id>",
    "purchase_value": 42,
    "purchase_currency": "USD"
  }'
```

### GET /api/purchased/:company_name (port 9002)

```bash
curl "http://localhost:9002/api/purchased/<company_name>?sid=<uuid_v7>&ds=2025-01-01&de=2025-12-31"
```

---

## Notes

- The simulation reads `config-simulation.json`, `dummy-users.json`, and `dummy-companies.json` from its own `priv/data/` directory.
- `service-monitors` auto-reconnects to the API WebSocket channels if they are not yet available at startup.
- No database migrations are needed — schemas and tables are created by the Docker init scripts.

<br>

---

###### end of steps-to-run
