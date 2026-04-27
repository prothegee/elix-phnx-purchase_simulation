defmodule ServiceApiPurchaseStocks.StockContext do
  import Ecto.Query

  alias ServiceApiPurchaseStocks.Repo
  alias ServiceApiPurchaseStocks.Schemas.PurchasedStock

  def insert_stock(attrs) do
    %PurchasedStock{}
    |> PurchasedStock.changeset(attrs)
    |> Repo.insert()
  end

  def list_stocks_by_company(company_name, date_start, date_end) do
    Repo.all(
      from s in PurchasedStock,
        where: s.company_name == ^company_name,
        where: s.date_purchased >= ^date_start,
        where: s.date_purchased <= ^date_end,
        order_by: [desc: s.date_purchased]
    )
  end
end
