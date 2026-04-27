defmodule ServiceApiPurchaseWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :service_api_purchase

  @session_options [
    store: :cookie,
    key: "_service_api_purchase_key",
    signing_salt: "zoDe4chP",
    same_site: "Lax"
  ]

  socket "/monitor", ServiceApiPurchaseWeb.MonitorSocket,
    websocket: [
      connect_info: [:peer_data],
      check_origin: ["//localhost:9003", "//127.0.0.1:9003"]
    ],
    longpoll: false

  plug Plug.Static,
    at: "/",
    from: :service_api_purchase,
    gzip: not code_reloading?,
    only: ServiceApiPurchaseWeb.static_paths(),
    raise_on_missing_only: code_reloading?

  if code_reloading? do
    plug Phoenix.CodeReloader
    plug Phoenix.Ecto.CheckRepoStatus, otp_app: :service_api_purchase
  end

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library()

  plug Plug.MethodOverride
  plug Plug.Head
  plug Plug.Session, @session_options
  plug ServiceApiPurchaseWeb.Router
end
