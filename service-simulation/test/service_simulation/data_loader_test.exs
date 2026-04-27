defmodule ServiceSimulation.DataLoaderTest do
  use ExUnit.Case, async: true

  alias ServiceSimulation.DataLoader

  describe "load_users/0" do
    test "returns a non-empty list" do
      users = DataLoader.load_users()
      assert is_list(users)
      assert length(users) > 0
    end

    test "each user has required fields" do
      users = DataLoader.load_users()

      Enum.each(users, fn user ->
        assert is_binary(user["id"]),            "id must be a string"
        assert is_binary(user["full_name"]),     "full_name must be a string"
        assert is_binary(user["currency"]),      "currency must be a string"
        assert is_list(user["purchase_range"]),  "purchase_range must be a list"
        assert length(user["purchase_range"]) == 2
        assert is_list(user["interest"]),        "interest must be a list"
        assert length(user["interest"]) > 0
      end)
    end

    test "purchase_range values are integers in ascending order" do
      users = DataLoader.load_users()

      Enum.each(users, fn user ->
        [min, max] = user["purchase_range"]
        assert is_integer(min)
        assert is_integer(max)
        assert min <= max
      end)
    end
  end

  describe "load_companies/0" do
    test "returns a non-empty list" do
      companies = DataLoader.load_companies()
      assert is_list(companies)
      assert length(companies) > 0
    end

    test "each company has required fields" do
      companies = DataLoader.load_companies()

      Enum.each(companies, fn company ->
        assert is_binary(company["id"]),           "id must be a string"
        assert is_binary(company["name"]),         "name (ticker) must be a string"
        assert is_binary(company["display_name"]), "display_name must be a string"
        assert is_integer(company["starting"]),    "starting must be an integer"
      end)
    end
  end

  describe "load_config/0" do
    test "returns a map with simulation keys" do
      config = DataLoader.load_config()
      assert is_map(config)
      assert is_map(config["simulation"])
    end

    test "simulation has valid min_range and max_range" do
      config = DataLoader.load_config()
      sim = config["simulation"]
      assert is_integer(sim["min_range"])
      assert is_integer(sim["max_range"])
      assert sim["min_range"] > 0
      assert sim["min_range"] <= sim["max_range"]
    end
  end
end
