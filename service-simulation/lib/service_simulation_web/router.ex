defmodule ServiceSimulationWeb.Router do
  use ServiceSimulationWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/api", ServiceSimulationWeb do
    pipe_through :api
  end
end
