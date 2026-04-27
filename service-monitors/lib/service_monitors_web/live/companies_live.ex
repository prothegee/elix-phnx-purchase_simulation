defmodule ServiceMonitorsWeb.CompaniesLive do
  use ServiceMonitorsWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(ServiceMonitors.PubSub, "live:stocks")
    end

    {:ok, assign(socket, rows: %{}, count: 0)}
  end

  @impl true
  def handle_info({:new_stock, stock}, socket) do
    company_id = stock["company_id"]
    value = parse_value(stock["purchased_value"])
    existing = Map.get(socket.assigns.rows, company_id, %{total: 0.0})

    row = %{
      company_id: company_id,
      company_name: stock["company_name"],
      user_id: stock["user_id"],
      purchased_value: stock["purchased_value"],
      purchased_currency: stock["purchased_currency"],
      date_purchased: stock["date_purchased"],
      total: existing.total + value
    }

    rows = Map.put(socket.assigns.rows, company_id, row)
    {:noreply, assign(socket, rows: rows, count: socket.assigns.count + 1)}
  end

  defp parse_value(str) do
    case Float.parse(str || "0") do
      {v, _} -> v
      :error -> 0.0
    end
  end

  defp sorted_rows(rows), do: rows |> Map.values() |> Enum.sort_by(& &1.company_name)

  defp format_total(total), do: :erlang.float_to_binary(total, [{:decimals, 2}])

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-4">
      <div class="flex items-center justify-between mb-4">
        <h1 class="text-2xl font-bold">Company Stocks</h1>
        <div class="flex gap-4 items-center">
          <span class="badge badge-secondary badge-lg">Total Events: <%= @count %></span>
          <a href="/monitor/users" class="btn btn-sm btn-outline">Users</a>
          <a href="/logout" class="btn btn-sm btn-ghost">Logout</a>
        </div>
      </div>

      <div class="overflow-x-auto">
        <table class="table table-zebra w-full">
          <thead>
            <tr>
              <th>Company</th>
              <th>Last User</th>
              <th>Value</th>
              <th>Currency</th>
              <th>Date</th>
              <th>Total Purchased</th>
            </tr>
          </thead>
          <tbody>
            <tr :for={row <- sorted_rows(@rows)} id={"company-#{row.company_id}"}>
              <td><%= row.company_name %></td>
              <td><%= row.user_id %></td>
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
