defmodule ServiceMonitorsWeb.Router do
  use ServiceMonitorsWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {ServiceMonitorsWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :authenticated do
    plug ServiceMonitorsWeb.AuthPlug
  end

  scope "/", ServiceMonitorsWeb do
    pipe_through :browser

    get "/login", SessionController, :new
    post "/login", SessionController, :create
    delete "/logout", SessionController, :delete
    get "/logout", SessionController, :delete
  end

  scope "/monitor", ServiceMonitorsWeb do
    pipe_through [:browser, :authenticated]

    live "/users", UsersLive
    live "/companies", CompaniesLive
  end

  scope "/", ServiceMonitorsWeb do
    pipe_through [:browser, :authenticated]

    get "/", PageController, :home
  end

  if Application.compile_env(:service_monitors, :dev_routes) do
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: ServiceMonitorsWeb.Telemetry
    end
  end
end
