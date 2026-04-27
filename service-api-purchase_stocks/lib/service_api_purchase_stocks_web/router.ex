defmodule ServiceApiPurchaseStocksWeb.Router do
  use ServiceApiPurchaseStocksWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/api", ServiceApiPurchaseStocksWeb do
    pipe_through :api

    post "/purchase-stock", StockController, :create
    get "/purchased/:company_name", StockController, :show
  end
end
