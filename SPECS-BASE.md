# SPECS BASE

## Goal

Create simulation where users (from dummy-users.json) that has probability to make transaction
from their "interest" key/field (each indexes is represent their interest from dummy-companies.json index).

Each simulation start based on config-simulation.json,
where the rng start from min_range to max_range. When simulation happen,
It will take number 0-100 (numeric round/unsigned integer). The result will determine a range of how many users will be purchased,
after that take their range of "purchased_range" and "interest". These two values determined their how many they want to purchase from "purchased_range" as their range at the moment of summlation happened. Then, the user will pick on from "intereset" then make a purchase.

The next round will reset the simulation time and take new min_range and max_range then wait until the count will happen.

Flow:
```
1. Simluation start from 1000-3000 ms, got 1200, assume variable name is `rand_simulation_countdown`
2. Start the countdown.
3. When countdown finish, get random number from 0-100, assume variable name is `rand_users_will_purchase`.
4. Get random users, the total range is from `rand_users_will_purchase`.
5. After get the `rand_users_will_purchase` get each of users from their "purchase_range" from index 0 to 1, assume variable name is `rand_user_purchase_value`.
6. Then get one value from each of users, assume variable name is `rand_user_purchase_intereset`.
7. Submit their purchase to service-api-purchase.
8. service-api-purchase, upon confirmed purchase, internally submits the record to service-api-purchase_stocks.
9. Back to number 1.
```

## Data files

| File | Description |
| :-   | :-          |
| `config-simulation.json` | Simulation config: `min_range` and `max_range` for the countdown RNG (ms) |
| `dummy-users.json` | 100 users. Each has `id`, `full_name`, `purchase_range` [min, max], `currency`, and `interest` (array of company indices 0–9). All `interest` arrays are pre-filled — none are empty. |
| `dummy-companies.json` | 10 companies (indices 0–9). `name` is the stock ticker used in DB records; `display_name` is the human-readable label. |

<br>

---

## Project directories

| Dir Name | Description | Stack | Note |
| :-       | :-          | :-    | :-   |
| `docs` | Documentation dir | n/a | n/a |
| `service-db-purchase` | Database for users purchased record | PostgreSQL | read: `specs: service-db-purchase` |
| `service-db-purchase_stocks_record` | Database for purchased stocks record | PostgreSQL | read `specs: service-db-purchase_stocks` |
| `service-simulation` | Simulation flow | Elixir, Phoenix | read `specs: service-simulation` |
| `service-api-purchase` | Backend API to handle users purchase | Elixir, Phoenix | read: `specs: service-api-purchase` |
| `service-api-purchase_stocks` | Backend API to handle purchase stocks | Elixir, Phoenix | read `specs: service-api-purchase_stocks` |
| `service-monitors` | Full-Stack monitors for users purchased and stocks status | Elixir, Phoenix | read `specs: service-monitor` |

<br>

---

## Specs.

### specs: service-db-purchase

Container: docker/podman

Db Engine: PostgreSQL
Db Version: 18.x.x
Db Name: elix_phnx_ps_sdbp 

User: postgres
Pswd: n/a (mean empty)

Expose used ports:
- 5434

Schema: `sdbp`

Tables:
- `purchased`
```sql
/*
company_name:
- Represent actual "name" from dummy-companies.json
- Not "display_name"
*/
create table if not exists sdbp.purchased (
    id                  uuid        unique primary key default uuidv7(),
    user_id             uuid        not null,
    user_name           text        not null,
    company_id          uuid        not null,
    company_name        text        not null,
    purchased_value     decimal     not null,
    purchased_currency  text        not null,
    date_purchased      timestamp   not null default now()
);

create index idx_purchased_user_id on sdbp.purchased (user_id);
create index idx_purchased_user_name on sdbp.purchased (user_name);
```

compose.yml probability:
```yml
services:
  elix-phnx-sdbp:
    image: registry.hub.docker.com/library/postgres:18.1
    container_name: elix-phnx-sdbp
    environment:
      POSTGRES_DB: elix_phnx_ps_sdbp
      POSTGRES_USER: postgres
    ports:
      - "5434:5432"
    volumes:
      - ./data:/var/lib/postgresql
    networks:
      - core_podman_network
    restart: unless-stopped

networks:
    core_podman_network:
      external: true
```

Extra:
- Create cache shared_buffers or replica for read-only from existing data for monitoring service:
    - Split the volumes images besides `data` dir if applicable.

NOTE (for engineers):
- You may use restart with always if need it.

<br>

### specs: service-db-purchase_stocks_record

Container: docker/podman

Db Engine: PostgreSQL
Db Version: 18.x.x
Db Name: elix_phnx_ps_sdbpsr 

User: postgres
Pswd: n/a (mean empty)

Expose used ports:
- 5435

Schema: `sdbpsr`

Tables:
- `purchased_stocks`
```sql
/*
company_id:
- Actual "id" from dummy-companies.json

company_name:
- Represent actual "name" from dummy-companies.json
- Not "display_name"

user_id:
- Represent actual "id" from dummy-users.json
*/
create table if not exists sdbpsr.purchased_stocks (
    id                  uuid        not null unique primary key default uuidv7(),
    company_id          uuid        not null,
    company_name        text        not null,
    user_id             uuid        not null,
    purchased_value     decimal     not null,
    purchased_currency  text        not null,
    date_purchased      timestamp   not null default now()
);

create index idx_sdbpsr_purchased_stock_company_name on sdbpsr.purchased_stocks (company_name);
```

compose.yml probability:
```yml
services:
  elix-phnx-sdbpsr:
    image: registry.hub.docker.com/library/postgres:18.1
    container_name: elix-phnx-sdbpsr
    environment:
      POSTGRES_DB: elix_phnx_ps_sdbpsr
      POSTGRES_USER: postgres
    ports:
      - "5435:5432"
    volumes:
      - ./data:/var/lib/postgresql
    networks:
      - core_podman_network
    restart: unless-stopped

networks:
    core_podman_network:
      external: true
```

Extra:
- Create cache shared_buffers or replica for read-only from existing data for monitoring service:
    - Split the volumes images besides `data` dir if applicable.

NOTE (for engineers):
- You may use restart with always if need it.

<br>

### specs: service-simulation

Based on `__*Goal*__` and the `__Flow__` section.

If applicable:
- Used port 9000.

Depends on:
- service-api-purchase:
    - To saved purchased history.

<br>

### specs: service-api-purchase

Backend only.

Based on `__*Goal*__` and the `__Flow__` section.

Must:
- Used port 9001.

Endpoint:
- `/api/purchase`:
    - POST:
        - Required headers:
            - Authorization:
                - Mandatory but ok for dummy
        - Required request body data:
        ```
        // Mostly from dummy-users.json and from sdbp.purchased table relation. 
        {
          "id": <their_id>, // string
          "full_name": <their_user_name>, // string
          "company_id": <company_id_from_dummy_companies_json>, // string
          "purchase_value": <the_purchased_value>, // numeric
          "purchase_currency": <available_currency_id> // mostly "USD", string
        }
        ```
        - Response expected:
        ```
        // If required request body data not fullfil, reject with proper status code and message
        {
          "ok": <true_or_false>, // true if ok, bool
          "message": <explain>, // empty if ok, otherwise explain the error, string
          "data": <data_if_applicable> // can be array or object, depend on endpoint purpose, mostly null analyze this endpoint purpose first
        }
        ```
        ---

- `/api/purchased/:user-id`:
    - GET:
        - Paths:
            - `:user-id`:
                - Actual user id from dummy-users.json.
                - Reject if doesn't exists with proper status code and message.
        - Required params:
            - `sid`:
                - Session-id as purpose:
                    - Assume all uuid v7 is acceptable.
                    - Otherwise reject it with proper status code and message.
            - `ds`:
                - Date start:
                    - At least YYYY-MM-DD
                    - Reject if out of bound records with proper status code and message.
            - `de`:
                - Date end:
                    - At least YYYY-MM-DD
                    - Reject if out of bound records with proper status code and message.
        - Response expected:
        ```
        // If required request body data not fullfil, reject with proper status code and message
        {
          "ok": <true_or_false>, // true if ok, bool
          "message": <explain>, // empty if ok, otherwise explain the error, string
          "data": <data_if_ok> // array object, depend on endpoint purpose, analyze this endpoint purpose
        }
        ```

- `/monitor`:
    - WebSocket:
        - Get all transaction record from shared_buffers or replica read-only for eachs actual users.
    - Important:
        - Only allow access from service-monitors.

<br>

### specs: service-api-purchase_stocks

Backend only.

Based on `__*Goal*__` and the `__Flow__` section.

Must:
- Used port 9002.

Endpoint:
- `/api/purchase-stock`:
    - POST:
        - Required headers:
            - Authorization:
                - Mandatory but ok for dummy
            - Origin:
                - Only from service-api-purchase host/domain
        - Required request body data:
        ```
        {
          "company_id": <their_id>, // string act as uuid v7
          "company_name": <their_user_name>, // string
          "user_id": <actual_user_id>, // string act as uuid v7
          "purchase_value": <the_purchased_value>, // numeric
          "purchase_currency": <available_currency_id> // mostly "USD", string
        }
        ```
        - Response expected:
        ```
        // If required request body data not fullfil, reject with proper status code and message
        {
          "ok": <true_or_false>, // true if ok, bool
          "message": <explain>, // empty if ok, otherwise explain the error, string
          "data": <data_if_applicable> // can be array or object, depend on endpoint purpose, mostly null analyze this endpoint purpose first
        }
        ```
        ---

- `/api/purchased/:company-name`:
    - GET:
        - Paths:
            - `:company-name`:
                - Actual compnay name from dummy-companies.json.
                - Reject if doesn't exists with proper status code and message.
        - Required params:
            - `sid`:
                - Session-id as purpose:
                    - Assume all uuid v7 is acceptable.
                    - Otherwise reject it with proper status code and message.
            - `ds`:
                - Date start:
                    - At least YYYY-MM-DD
                    - Reject if out of bound records with proper status code and message.
            - `de`:
                - Date end:
                    - At least YYYY-MM-DD
                    - Reject if out of bound records with proper status code and message.
        - Response expected:
        ```
        // If required request body data not fullfil, reject with proper status code and message
        {
          "ok": <true_or_false>, // true if ok, bool
          "message": <explain>, // empty if ok, otherwise explain the error, string
          "data": <data_if_ok> // array object, depend on endpoint purpose, analyze this endpoint purpose
        }
        ```

- `/monitor`:
    - WebSocket:
        - Get all transaction record from shared_buffers or replica read-only for eachs actual companies.
    - Important:
        - Only allow access from service-monitors.

<br>

### specs: service-monitors

Fullstack (Mostly Frontend as the prior).

Must:
- Used port 9003.

Monitoring internal data.

Required login:
- uname: monitor
- pswrd: monitor

Endpoint:
- `/monitor/users`:
    - Request websocket connection from service-api-purchase as their respective specs.
    ---

- `/monitor/companies`:
    - Request websocket connection from service-api-purchase_stocks as their respective specs.
    ---

Depends on:
- service-api-purchase
- service-api-purchase_stocks

<br>

---

## Notes

For engineers:
- Check your docker/podman network, you may/not need to modify `networks` in each `compose.yml` property.

<br>

---

###### end of specs base
