defmodule ServiceApiPurchaseStocks.Schemas.PurchasedStock do
  use Ecto.Schema
  import Ecto.Changeset

  @schema_prefix "sdbpsr"
  @primary_key {:id, :binary_id, autogenerate: false}
  @foreign_key_type :binary_id

  schema "purchased_stocks" do
    field :company_id, :binary_id
    field :company_name, :string
    field :user_id, :binary_id
    field :purchased_value, :decimal
    field :purchased_currency, :string
    field :date_purchased, :utc_datetime
  end

  def changeset(struct, params) do
    struct
    |> cast(params, [:company_id, :company_name, :user_id, :purchased_value, :purchased_currency, :date_purchased])
    |> validate_required([:company_id, :company_name, :user_id, :purchased_value, :purchased_currency])
  end
end
