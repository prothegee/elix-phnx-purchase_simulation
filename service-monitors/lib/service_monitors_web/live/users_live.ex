defmodule ServiceMonitorsWeb.UsersLive do
  use ServiceMonitorsWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(ServiceMonitors.PubSub, "live:purchases")
    end

    {:ok, assign(socket, rows: %{}, count: 0)}
  end

  @impl true
  def handle_info({:new_purchase, purchase}, socket) do
    user_id = purchase["user_id"]
    value = parse_value(purchase["purchased_value"])
    existing = Map.get(socket.assigns.rows, user_id, %{total: 0.0})

    row = %{
      user_id: user_id,
      user_name: purchase["user_name"],
      company_name: purchase["company_name"],
      purchased_value: purchase["purchased_value"],
      purchased_currency: purchase["purchased_currency"],
      date_purchased: purchase["date_purchased"],
      total: existing.total + value
    }

    rows = Map.put(socket.assigns.rows, user_id, row)
    {:noreply, assign(socket, rows: rows, count: socket.assigns.count + 1)}
  end

  defp parse_value(str) do
    case Float.parse(str || "0") do
      {v, _} -> v
      :error -> 0.0
    end
  end

  defp sorted_rows(rows), do: rows |> Map.values() |> Enum.sort_by(& &1.user_name)

  defp format_total(total), do: :erlang.float_to_binary(total, [{:decimals, 2}])

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-4">
      <div class="flex items-center justify-between mb-4">
        <h1 class="text-2xl font-bold">User Purchases</h1>
        <div class="flex gap-4 items-center">
          <span class="badge badge-primary badge-lg">Total Events: <%= @count %></span>
          <a href="/monitor/companies" class="btn btn-sm btn-outline">Companies</a>
          <a href="/logout" class="btn btn-sm btn-ghost">Logout</a>
        </div>
      </div>

      <div class="overflow-x-auto">
        <table class="table table-zebra w-full">
          <thead>
            <tr>
              <th>User</th>
              <th>Company</th>
              <th>Value</th>
              <th>Currency</th>
              <th>Date</th>
              <th>Total Purchased</th>
            </tr>
          </thead>
          <tbody>
            <tr :for={row <- sorted_rows(@rows)} id={"user-#{row.user_id}"}>
              <td><%= row.user_name %></td>
              <td><%= row.company_name %></td>
              <td><%= row.purchased_value %></td>
              <td><%= row.purchased_currency %></td>
              <td><%= row.date_purchased %></td>
              <td><%= format_total(row.total) %></td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
    """
  end
end
