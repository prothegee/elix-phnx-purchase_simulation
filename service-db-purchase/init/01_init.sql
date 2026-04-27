create schema if not exists sdbp;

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
