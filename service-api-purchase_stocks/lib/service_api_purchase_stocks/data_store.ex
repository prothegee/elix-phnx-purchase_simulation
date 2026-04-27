defmodule ServiceApiPurchaseStocks.DataStore do
  @companies_file "priv/data/dummy-companies.json"

  def get_company_by_name(name) do
    companies()
    |> Enum.find(fn c -> c["name"] == name end)
  end

  def company_name_exists?(name), do: get_company_by_name(name) != nil

  defp companies do
    :service_api_purchase_stocks
    |> Application.app_dir(@companies_file)
    |> File.read!()
    |> Jason.decode!()
  end
end
