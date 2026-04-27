defmodule ServiceApiPurchase.DataStore do
  @users_file "priv/data/dummy-users.json"
  @companies_file "priv/data/dummy-companies.json"

  def get_user(id) do
    users()
    |> Enum.find(fn u -> u["id"] == id end)
  end

  def get_company(id) do
    companies()
    |> Enum.find(fn c -> c["id"] == id end)
  end

  def user_exists?(id), do: get_user(id) != nil

  defp users do
    :service_api_purchase
    |> Application.app_dir(@users_file)
    |> File.read!()
    |> Jason.decode!()
  end

  defp companies do
    :service_api_purchase
    |> Application.app_dir(@companies_file)
    |> File.read!()
    |> Jason.decode!()
  end
end
