defmodule ServiceApiPurchase.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      ServiceApiPurchaseWeb.Telemetry,
      ServiceApiPurchase.Repo,
      {DNSCluster, query: Application.get_env(:service_api_purchase, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: ServiceApiPurchase.PubSub},
      # Start a worker by calling: ServiceApiPurchase.Worker.start_link(arg)
      # {ServiceApiPurchase.Worker, arg},
      # Start to serve requests, typically the last entry
      ServiceApiPurchaseWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: ServiceApiPurchase.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    ServiceApiPurchaseWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
