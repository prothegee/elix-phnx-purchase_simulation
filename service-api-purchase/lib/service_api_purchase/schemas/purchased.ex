defmodule ServiceApiPurchase.Schemas.Purchased do
  use Ecto.Schema
  import Ecto.Changeset

  @schema_prefix "sdbp"
  @primary_key {:id, :binary_id, autogenerate: false}
  @foreign_key_type :binary_id

  schema "purchased" do
    field :user_id, :binary_id
    field :user_name, :string
    field :company_id, :binary_id
    field :company_name, :string
    field :purchased_value, :decimal
    field :purchased_currency, :string
    field :date_purchased, :utc_datetime
  end

  def changeset(struct, params) do
    struct
    |> cast(params, [:user_id, :user_name, :company_id, :company_name, :purchased_value, :purchased_currency, :date_purchased])
    |> validate_required([:user_id, :user_name, :company_id, :company_name, :purchased_value, :purchased_currency])
  end
end
