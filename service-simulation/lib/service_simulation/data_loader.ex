defmodule ServiceSimulation.DataLoader do
  @users_file "priv/data/dummy-users.json"
  @companies_file "priv/data/dummy-companies.json"
  @config_file "priv/data/config-simulation.json"

  def load_users do
    read_json(@users_file)
  end

  def load_companies do
    read_json(@companies_file)
  end

  def load_config do
    read_json(@config_file)
  end

  defp read_json(relative_path) do
    :service_simulation
    |> Application.app_dir(relative_path)
    |> File.read!()
    |> Jason.decode!()
  end
end
