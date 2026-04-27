defmodule ServiceApiPurchase.PurchaseContext do
  import Ecto.Query

  alias ServiceApiPurchase.Repo
  alias ServiceApiPurchase.Schemas.Purchased

  def insert_purchase(attrs) do
    %Purchased{}
    |> Purchased.changeset(attrs)
    |> Repo.insert()
  end

  def list_purchases_by_user(user_id, date_start, date_end) do
    Repo.all(
      from p in Purchased,
        where: p.user_id == ^user_id,
        where: p.date_purchased >= ^date_start,
        where: p.date_purchased <= ^date_end,
        order_by: [desc: p.date_purchased]
    )
  end
end
