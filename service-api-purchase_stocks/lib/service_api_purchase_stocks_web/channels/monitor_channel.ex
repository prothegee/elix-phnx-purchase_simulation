defmodule ServiceApiPurchaseStocksWeb.MonitorChannel do
  use Phoenix.Channel

  @impl true
  def join("monitor:stocks", _params, socket) do
    {:ok, socket}
  end

  def join(_topic, _params, _socket), do: {:error, %{reason: "unauthorized"}}
end
