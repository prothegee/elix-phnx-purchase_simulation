defmodule ServiceApiPurchaseWeb.Router do
  use ServiceApiPurchaseWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/api", ServiceApiPurchaseWeb do
    pipe_through :api

    post "/purchase", PurchaseController, :create
    get "/purchased/:user_id", PurchaseController, :show
  end
end
