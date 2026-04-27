defmodule ServiceSimulation.SimulationServer do
  use GenServer
  require Logger

  alias ServiceSimulation.DataLoader

  @purchase_api_url "http://localhost:9001"

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, :ok, name: __MODULE__)
  end

  @impl true
  def init(:ok) do
    config = DataLoader.load_config()
    users = DataLoader.load_users()
    companies = DataLoader.load_companies()

    state = %{
      min_range: get_in(config, ["simulation", "min_range"]),
      max_range: get_in(config, ["simulation", "max_range"]),
      users: users,
      companies: companies
    }

    schedule_tick(state)
    {:ok, state}
  end

  @impl true
  def handle_info(:tick, state) do
    run_round(state)
    schedule_tick(state)
    {:noreply, state}
  end

  defp run_round(%{users: users, companies: companies}) do
    rand_users_will_purchase = Enum.random(0..100)
    Logger.info("Simulation round: #{rand_users_will_purchase} users will purchase")

    if rand_users_will_purchase > 0 do
      selected_users = Enum.take_random(users, min(rand_users_will_purchase, length(users)))

      Enum.each(selected_users, fn user ->
        Task.start(fn -> dispatch_purchase(user, companies) end)
      end)
    end
  end

  defp dispatch_purchase(user, companies) do
    [range_min, range_max] = user["purchase_range"]
    rand_user_purchase_value = Enum.random(range_min..range_max)

    interest = user["interest"]
    rand_user_purchase_interest = Enum.random(interest)

    company = Enum.at(companies, rand_user_purchase_interest)

    body = %{
      "id" => user["id"],
      "full_name" => user["full_name"],
      "company_id" => company["id"],
      "purchase_value" => rand_user_purchase_value,
      "purchase_currency" => user["currency"]
    }

    case Req.post("#{@purchase_api_url}/api/purchase",
           json: body,
           headers: [{"authorization", "Bearer simulation"}]
         ) do
      {:ok, %{status: status}} when status in 200..299 ->
        Logger.debug("Purchase submitted: #{user["full_name"]} → #{company["name"]}")

      {:ok, %{status: status, body: resp_body}} ->
        Logger.warning("Purchase rejected (#{status}): #{inspect(resp_body)}")

      {:error, reason} ->
        Logger.warning("Purchase request failed: #{inspect(reason)}")
    end
  end

  defp schedule_tick(%{min_range: min_range, max_range: max_range}) do
    rand_simulation_countdown = Enum.random(min_range..max_range)
    Process.send_after(self(), :tick, rand_simulation_countdown)
  end
end
