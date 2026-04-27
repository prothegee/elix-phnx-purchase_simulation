defmodule ServiceApiPurchaseStocks.Repo do
  use Ecto.Repo,
    otp_app: :service_api_purchase_stocks,
    adapter: Ecto.Adapters.Postgres
end
