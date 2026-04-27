# service-db-purchase_stocks_record

PostgreSQL 18 container for purchase-stock records.

**Container:** `elix-phnx-sdbpsr`
**Host port:** `5435` → container `5432`
**Database:** `elix_phnx_ps_sdbpsr`
**User:** `postgres` (no password, trust auth)

---

## Schema

```
Schema: sdbpsr

Table: sdbpsr.purchased_stocks
  id                uuid        PK  DEFAULT uuidv7()
  company_id        uuid        NOT NULL
  company_name      text        NOT NULL
  user_id           uuid        NOT NULL
  purchased_value   decimal     NOT NULL
  purchased_currency text       NOT NULL
  date_purchased    timestamp   NOT NULL  DEFAULT now()

Indexes:
  idx_sdbpsr_purchased_stock_company_name  ON sdbpsr.purchased_stocks (company_name)
```

Primary keys are generated server-side using the `uuidv7()` function provided by the PostgreSQL image.

---

## Setup

Requires Docker or Podman with Compose, and the `core_podman_network` container network.

```sh
# Create network if it doesn't exist
docker network create core_podman_network
# or
podman network create core_podman_network
```

```sh
# Start (init SQL runs automatically on first boot)
docker compose up -d
# or
podman compose up -d
```

---

## Data persistence

PostgreSQL data is bind-mounted to `./data/`. The directory is created by the container on first start.

```
service-db-purchase_stocks_record/
  data/
    18/            ← PostgreSQL data directory (auto-created)
  init/
    01_init.sql    ← Schema + table creation, runs once on first boot
```

---

## Resetting

Use the project-level `cleanup-debug.sh` script to wipe data and restart fresh:

```sh
cd ..  # project root
./cleanup-debug.sh
```

This removes `data/18/`, which causes the init SQL to re-run on next container start.

---

###### end of readme
