defmodule ServiceApiPurchase.DataStoreTest do
  use ExUnit.Case, async: true

  alias ServiceApiPurchase.DataStore

  @known_user_id "019dca5c-33f5-7093-b3aa-9e0681ee6f48"
  @known_company_id "019dca63-be3a-7f0f-a2ed-818051f89b6c"
  @unknown_id "00000000-0000-0000-0000-000000000000"

  describe "get_user/1" do
    test "returns a map for a known user id" do
      user = DataStore.get_user(@known_user_id)
      assert is_map(user)
      assert user["id"] == @known_user_id
      assert is_binary(user["full_name"])
      assert is_list(user["interest"])
      assert is_list(user["purchase_range"])
    end

    test "returns nil for an unknown id" do
      assert DataStore.get_user(@unknown_id) == nil
    end
  end

  describe "get_company/1" do
    test "returns a map for a known company id" do
      company = DataStore.get_company(@known_company_id)
      assert is_map(company)
      assert company["id"] == @known_company_id
      assert is_binary(company["name"])
      assert is_binary(company["display_name"])
    end

    test "returns nil for an unknown id" do
      assert DataStore.get_company(@unknown_id) == nil
    end
  end

  describe "user_exists?/1" do
    test "returns true for a known user" do
      assert DataStore.user_exists?(@known_user_id) == true
    end

    test "returns false for an unknown id" do
      assert DataStore.user_exists?(@unknown_id) == false
    end
  end
end
