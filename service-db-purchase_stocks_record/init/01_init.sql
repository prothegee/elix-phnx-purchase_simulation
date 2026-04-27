create schema if not exists sdbpsr;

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
