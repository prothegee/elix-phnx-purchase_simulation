defmodule ServiceApiPurchase.Repo do
  use Ecto.Repo,
    otp_app: :service_api_purchase,
    adapter: Ecto.Adapters.Postgres
end
