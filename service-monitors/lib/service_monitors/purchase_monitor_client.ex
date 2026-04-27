defmodule ServiceMonitors.PurchaseMonitorClient do
  use WebSockex
  require Logger

  @url "ws://localhost:9001/monitor/websocket?vsn=2.0.0"
  @heartbeat_interval 30_000

  def start_link(_opts) do
    WebSockex.start_link(@url, __MODULE__, %{},
      name: __MODULE__,
      extra_headers: [{"Origin", "http://localhost:9003"}]
    )
  end

  @impl true
  def handle_connect(_conn, state) do
    send(self(), :join)
    {:ok, state}
  end

  @impl true
  def handle_info(:join, state) do
    Process.send_after(self(), :heartbeat, @heartbeat_interval)
    msg = Jason.encode!([nil, "1", "monitor:purchases", "phx_join", %{}])
    {:reply, {:text, msg}, state}
  end

  @impl true
  def handle_info(:heartbeat, state) do
    Process.send_after(self(), :heartbeat, @heartbeat_interval)
    msg = Jason.encode!([nil, "hb", "phoenix", "phx_heartbeat", %{}])
    {:reply, {:text, msg}, state}
  end

  @impl true
  def handle_frame({:text, raw}, state) do
    case Jason.decode(raw) do
      {:ok, [_join_ref, _ref, "monitor:purchases", "purchase:new", payload]} ->
        Phoenix.PubSub.broadcast(ServiceMonitors.PubSub, "live:purchases", {:new_purchase, payload})

      _ ->
        :ok
    end

    {:ok, state}
  end

  @impl true
  def handle_disconnect(conn_status, state) do
    Logger.warning("PurchaseMonitorClient disconnected: #{inspect(conn_status)}, reconnecting...")
    {:reconnect, state}
  end
end
