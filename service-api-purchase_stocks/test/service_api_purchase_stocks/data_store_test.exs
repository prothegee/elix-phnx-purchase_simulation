defmodule ServiceApiPurchaseStocks.DataStoreTest do
  use ExUnit.Case, async: true

  alias ServiceApiPurchaseStocks.DataStore

  @known_company_name "YM-OC5"
  @unknown_company_name "DOES-NOT-EXIST"

  describe "get_company_by_name/1" do
    test "returns a map for a known company name" do
      company = DataStore.get_company_by_name(@known_company_name)
      assert is_map(company)
      assert company["name"] == @known_company_name
      assert is_binary(company["id"])
      assert is_binary(company["display_name"])
    end

    test "returns nil for an unknown company name" do
      assert DataStore.get_company_by_name(@unknown_company_name) == nil
    end
  end

  describe "company_name_exists?/1" do
    test "returns true for a known company name" do
      assert DataStore.company_name_exists?(@known_company_name) == true
    end

    test "returns false for an unknown name" do
      assert DataStore.company_name_exists?(@unknown_company_name) == false
    end
  end
end
