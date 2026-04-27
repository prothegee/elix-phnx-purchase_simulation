defmodule ServiceApiPurchase.PurchaseContextTest do
  use ServiceApiPurchase.DataCase, async: false

  alias ServiceApiPurchase.PurchaseContext

  @user_id "019dca5c-33f5-7093-b3aa-9e0681ee6f48"
  @company_id "019dca63-be3a-7f0f-a2ed-818051f89b6c"

  defp valid_attrs do
    %{
      user_id: @user_id,
      user_name: "Richard Garcia",
      company_id: @company_id,
      company_name: "YM-OC5",
      purchased_value: Decimal.new("42.50"),
      purchased_currency: "USD",
      date_purchased: DateTime.utc_now()
    }
  end

  describe "insert_purchase/1" do
    test "inserts a record with valid attributes" do
      assert {:ok, record} = PurchaseContext.insert_purchase(valid_attrs())
      assert record.user_id == @user_id
      assert record.user_name == "Richard Garcia"
      assert record.company_id == @company_id
      assert record.company_name == "YM-OC5"
      assert record.purchased_currency == "USD"
      assert Decimal.equal?(record.purchased_value, Decimal.new("42.50"))
      assert record.id != nil
    end

    test "returns changeset error when required fields are missing" do
      assert {:error, changeset} = PurchaseContext.insert_purchase(%{})
      errors = errors_on(changeset)
      assert errors[:user_id] != nil
      assert errors[:user_name] != nil
      assert errors[:company_id] != nil
      assert errors[:company_name] != nil
      assert errors[:purchased_value] != nil
      assert errors[:purchased_currency] != nil
    end

    test "returns changeset error when purchased_currency is missing" do
      attrs = Map.delete(valid_attrs(), :purchased_currency)
      assert {:error, changeset} = PurchaseContext.insert_purchase(attrs)
      assert errors_on(changeset)[:purchased_currency] != nil
    end

    test "returns changeset error when purchased_value is missing" do
      attrs = Map.delete(valid_attrs(), :purchased_value)
      assert {:error, changeset} = PurchaseContext.insert_purchase(attrs)
      assert errors_on(changeset)[:purchased_value] != nil
    end
  end

  describe "list_purchases_by_user/3" do
    setup do
      {:ok, record} = PurchaseContext.insert_purchase(valid_attrs())
      %{record: record}
    end

    test "returns records within the date range", %{record: _record} do
      date_start = DateTime.utc_now() |> DateTime.add(-3600, :second)
      date_end = DateTime.utc_now() |> DateTime.add(3600, :second)
      records = PurchaseContext.list_purchases_by_user(@user_id, date_start, date_end)
      assert length(records) >= 1
      assert Enum.all?(records, &(&1.user_id == @user_id))
    end

    test "returns empty list when no records exist in the given range" do
      date_start = ~U[2000-01-01 00:00:00Z]
      date_end = ~U[2000-01-02 00:00:00Z]
      records = PurchaseContext.list_purchases_by_user(@user_id, date_start, date_end)
      assert records == []
    end

    test "returns empty list for a different user_id" do
      date_start = DateTime.utc_now() |> DateTime.add(-3600, :second)
      date_end = DateTime.utc_now() |> DateTime.add(3600, :second)
      records = PurchaseContext.list_purchases_by_user("019dca5c-33f5-7d6b-8434-b47fbd456af9", date_start, date_end)
      assert records == []
    end

    test "returns results ordered by date_purchased descending" do
      {:ok, _} = PurchaseContext.insert_purchase(valid_attrs())
      date_start = DateTime.utc_now() |> DateTime.add(-3600, :second)
      date_end = DateTime.utc_now() |> DateTime.add(3600, :second)
      records = PurchaseContext.list_purchases_by_user(@user_id, date_start, date_end)
      dates = Enum.map(records, & &1.date_purchased)
      assert dates == Enum.sort(dates, {:desc, DateTime})
    end
  end
end
