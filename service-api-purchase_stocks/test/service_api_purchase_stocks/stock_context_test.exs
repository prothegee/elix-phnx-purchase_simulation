defmodule ServiceApiPurchaseStocks.StockContextTest do
  use ServiceApiPurchaseStocks.DataCase, async: false

  alias ServiceApiPurchaseStocks.StockContext

  @company_id "019dca63-be3a-7f0f-a2ed-818051f89b6c"
  @company_name "YM-OC5"
  @user_id "019dca5c-33f5-7093-b3aa-9e0681ee6f48"

  defp valid_attrs do
    %{
      company_id: @company_id,
      company_name: @company_name,
      user_id: @user_id,
      purchased_value: Decimal.new("99.00"),
      purchased_currency: "USD",
      date_purchased: DateTime.utc_now()
    }
  end

  describe "insert_stock/1" do
    test "inserts a record with valid attributes" do
      assert {:ok, record} = StockContext.insert_stock(valid_attrs())
      assert record.company_id == @company_id
      assert record.company_name == @company_name
      assert record.user_id == @user_id
      assert record.purchased_currency == "USD"
      assert Decimal.equal?(record.purchased_value, Decimal.new("99.00"))
      assert record.id != nil
    end

    test "returns changeset error when required fields are missing" do
      assert {:error, changeset} = StockContext.insert_stock(%{})
      errors = errors_on(changeset)
      assert errors[:company_id] != nil
      assert errors[:company_name] != nil
      assert errors[:user_id] != nil
      assert errors[:purchased_value] != nil
      assert errors[:purchased_currency] != nil
    end

    test "returns changeset error when purchased_currency is missing" do
      attrs = Map.delete(valid_attrs(), :purchased_currency)
      assert {:error, changeset} = StockContext.insert_stock(attrs)
      assert errors_on(changeset)[:purchased_currency] != nil
    end
  end

  describe "list_stocks_by_company/3" do
    setup do
      {:ok, record} = StockContext.insert_stock(valid_attrs())
      %{record: record}
    end

    test "returns records within the date range", %{record: _record} do
      date_start = DateTime.utc_now() |> DateTime.add(-3600, :second)
      date_end = DateTime.utc_now() |> DateTime.add(3600, :second)
      records = StockContext.list_stocks_by_company(@company_name, date_start, date_end)
      assert length(records) >= 1
      assert Enum.all?(records, &(&1.company_name == @company_name))
    end

    test "returns empty list when no records in the given range" do
      date_start = ~U[2000-01-01 00:00:00Z]
      date_end = ~U[2000-01-02 00:00:00Z]
      records = StockContext.list_stocks_by_company(@company_name, date_start, date_end)
      assert records == []
    end

    test "returns empty list for a different company name" do
      date_start = DateTime.utc_now() |> DateTime.add(-3600, :second)
      date_end = DateTime.utc_now() |> DateTime.add(3600, :second)
      records = StockContext.list_stocks_by_company("FDVE-CC3", date_start, date_end)
      assert records == []
    end

    test "returns results ordered by date_purchased descending" do
      {:ok, _} = StockContext.insert_stock(valid_attrs())
      date_start = DateTime.utc_now() |> DateTime.add(-3600, :second)
      date_end = DateTime.utc_now() |> DateTime.add(3600, :second)
      records = StockContext.list_stocks_by_company(@company_name, date_start, date_end)
      dates = Enum.map(records, & &1.date_purchased)
      assert dates == Enum.sort(dates, {:desc, DateTime})
    end
  end
end
