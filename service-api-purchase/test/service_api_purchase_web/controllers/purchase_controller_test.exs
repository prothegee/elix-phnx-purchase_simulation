defmodule ServiceApiPurchaseWeb.PurchaseControllerTest do
  use ServiceApiPurchaseWeb.ConnCase, async: false

  alias ServiceApiPurchase.PurchaseContext

  # Known fixtures from dummy-users.json / dummy-companies.json
  @user_id "019dca5c-33f5-7093-b3aa-9e0681ee6f48"
  @company_id "019dca63-be3a-7f0f-a2ed-818051f89b6c"
  @valid_sid "019dca5c-33f5-7093-b3aa-9e0681ee6f48"

  defp auth(conn), do: put_req_header(conn, "authorization", "Bearer test")

  defp valid_create_params do
    %{
      "id" => @user_id,
      "full_name" => "Richard Garcia",
      "company_id" => @company_id,
      "purchase_value" => 42,
      "purchase_currency" => "USD"
    }
  end

  # ── POST /api/purchase ─────────────────────────────────────────────────────────

  describe "POST /api/purchase" do
    test "returns 200 with valid params", %{conn: conn} do
      conn = conn |> auth() |> post("/api/purchase", valid_create_params())
      assert %{"ok" => true, "data" => nil} = json_response(conn, 200)
    end

    test "returns 401 when Authorization header is missing", %{conn: conn} do
      conn = post(conn, "/api/purchase", valid_create_params())
      assert %{"ok" => false, "message" => "unauthorized"} = json_response(conn, 401)
    end

    test "returns 422 when required fields are missing", %{conn: conn} do
      conn = conn |> auth() |> post("/api/purchase", %{"id" => @user_id})
      assert %{"ok" => false} = json_response(conn, 422)
    end

    test "returns 422 when purchase_value is missing", %{conn: conn} do
      params = Map.delete(valid_create_params(), "purchase_value")
      conn = conn |> auth() |> post("/api/purchase", params)
      assert %{"ok" => false} = json_response(conn, 422)
    end

    test "returns 404 when company_id is unknown", %{conn: conn} do
      params = Map.put(valid_create_params(), "company_id", "00000000-0000-0000-0000-000000000000")
      conn = conn |> auth() |> post("/api/purchase", params)
      assert %{"ok" => false, "message" => "company not found"} = json_response(conn, 404)
    end
  end

  # ── GET /api/purchased/:user_id ────────────────────────────────────────────────

  describe "GET /api/purchased/:user_id" do
    setup do
      attrs = %{
        user_id: @user_id,
        user_name: "Richard Garcia",
        company_id: @company_id,
        company_name: "YM-OC5",
        purchased_value: Decimal.new("42.50"),
        purchased_currency: "USD",
        date_purchased: DateTime.utc_now()
      }

      {:ok, _} = PurchaseContext.insert_purchase(attrs)
      :ok
    end

    test "returns 200 with records when query matches", %{conn: conn} do
      conn = get(conn, "/api/purchased/#{@user_id}?sid=#{@valid_sid}&ds=2025-01-01&de=2099-12-31")
      assert %{"ok" => true, "data" => data} = json_response(conn, 200)
      assert length(data) >= 1
      assert hd(data)["user_id"] == @user_id
    end

    test "returns 404 when user_id does not exist in the user store", %{conn: conn} do
      conn = get(conn, "/api/purchased/00000000-0000-0000-0000-000000000000?sid=#{@valid_sid}&ds=2025-01-01&de=2099-12-31")
      assert %{"ok" => false, "message" => "user not found"} = json_response(conn, 404)
    end

    test "returns 400 when user_id is not a valid UUID", %{conn: conn} do
      conn = get(conn, "/api/purchased/not-a-uuid?sid=#{@valid_sid}&ds=2025-01-01&de=2099-12-31")
      assert %{"ok" => false} = json_response(conn, 400)
    end

    test "returns 400 when sid is not a valid UUID", %{conn: conn} do
      conn = get(conn, "/api/purchased/#{@user_id}?sid=bad-sid&ds=2025-01-01&de=2099-12-31")
      assert %{"ok" => false} = json_response(conn, 400)
    end

    test "returns 400 when ds is an invalid date format", %{conn: conn} do
      conn = get(conn, "/api/purchased/#{@user_id}?sid=#{@valid_sid}&ds=not-a-date&de=2099-12-31")
      assert %{"ok" => false} = json_response(conn, 400)
    end

    test "returns 400 when de is an invalid date format", %{conn: conn} do
      conn = get(conn, "/api/purchased/#{@user_id}?sid=#{@valid_sid}&ds=2025-01-01&de=not-a-date")
      assert %{"ok" => false} = json_response(conn, 400)
    end

    test "returns 400 when ds is after de", %{conn: conn} do
      conn = get(conn, "/api/purchased/#{@user_id}?sid=#{@valid_sid}&ds=2099-12-31&de=2025-01-01")
      assert %{"ok" => false} = json_response(conn, 400)
    end

    test "returns 404 when no records exist in the given date range", %{conn: conn} do
      conn = get(conn, "/api/purchased/#{@user_id}?sid=#{@valid_sid}&ds=2000-01-01&de=2000-01-02")
      assert %{"ok" => false} = json_response(conn, 404)
    end
  end
end
