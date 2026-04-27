defmodule ServiceApiPurchaseStocksWeb.StockControllerTest do
  use ServiceApiPurchaseStocksWeb.ConnCase, async: false

  alias ServiceApiPurchaseStocks.StockContext

  @company_id "019dca63-be3a-7f0f-a2ed-818051f89b6c"
  @company_name "YM-OC5"
  @user_id "019dca5c-33f5-7093-b3aa-9e0681ee6f48"
  @valid_sid "019dca5c-33f5-7093-b3aa-9e0681ee6f48"

  defp auth(conn), do: put_req_header(conn, "authorization", "Bearer internal")
  defp internal_origin(conn), do: put_req_header(conn, "origin", "http://localhost:9001")

  defp valid_headers(conn), do: conn |> auth() |> internal_origin()

  defp valid_create_params do
    %{
      "company_id" => @company_id,
      "company_name" => @company_name,
      "user_id" => @user_id,
      "purchase_value" => 99,
      "purchase_currency" => "USD"
    }
  end

  # ── POST /api/purchase-stock ───────────────────────────────────────────────────

  describe "POST /api/purchase-stock" do
    test "returns 200 with valid params and headers", %{conn: conn} do
      conn = conn |> valid_headers() |> post("/api/purchase-stock", valid_create_params())
      assert %{"ok" => true, "data" => nil} = json_response(conn, 200)
    end

    test "returns 401 when Authorization header is missing", %{conn: conn} do
      conn = conn |> internal_origin() |> post("/api/purchase-stock", valid_create_params())
      assert %{"ok" => false, "message" => "unauthorized"} = json_response(conn, 401)
    end

    test "returns 403 when Origin header is missing", %{conn: conn} do
      conn = conn |> auth() |> post("/api/purchase-stock", valid_create_params())
      assert %{"ok" => false, "message" => "forbidden origin"} = json_response(conn, 403)
    end

    test "returns 403 when Origin header is not the purchase API origin", %{conn: conn} do
      conn =
        conn
        |> auth()
        |> put_req_header("origin", "http://attacker.example.com")
        |> post("/api/purchase-stock", valid_create_params())

      assert %{"ok" => false, "message" => "forbidden origin"} = json_response(conn, 403)
    end

    test "returns 422 when required fields are missing", %{conn: conn} do
      conn = conn |> valid_headers() |> post("/api/purchase-stock", %{"company_id" => @company_id})
      assert %{"ok" => false} = json_response(conn, 422)
    end

    test "returns 422 when purchase_value is missing", %{conn: conn} do
      params = Map.delete(valid_create_params(), "purchase_value")
      conn = conn |> valid_headers() |> post("/api/purchase-stock", params)
      assert %{"ok" => false} = json_response(conn, 422)
    end
  end

  # ── GET /api/purchased/:company_name ──────────────────────────────────────────

  describe "GET /api/purchased/:company_name" do
    setup do
      attrs = %{
        company_id: @company_id,
        company_name: @company_name,
        user_id: @user_id,
        purchased_value: Decimal.new("99.00"),
        purchased_currency: "USD",
        date_purchased: DateTime.utc_now()
      }

      {:ok, _} = StockContext.insert_stock(attrs)
      :ok
    end

    test "returns 200 with records when query matches", %{conn: conn} do
      conn = get(conn, "/api/purchased/#{@company_name}?sid=#{@valid_sid}&ds=2025-01-01&de=2099-12-31")
      assert %{"ok" => true, "data" => data} = json_response(conn, 200)
      assert length(data) >= 1
      assert hd(data)["company_name"] == @company_name
    end

    test "returns 404 when company_name does not exist in the company store", %{conn: conn} do
      conn = get(conn, "/api/purchased/UNKNOWN-TICKER?sid=#{@valid_sid}&ds=2025-01-01&de=2099-12-31")
      assert %{"ok" => false, "message" => "company not found"} = json_response(conn, 404)
    end

    test "returns 400 when sid is not a valid UUID", %{conn: conn} do
      conn = get(conn, "/api/purchased/#{@company_name}?sid=bad-sid&ds=2025-01-01&de=2099-12-31")
      assert %{"ok" => false} = json_response(conn, 400)
    end

    test "returns 400 when ds is an invalid date format", %{conn: conn} do
      conn = get(conn, "/api/purchased/#{@company_name}?sid=#{@valid_sid}&ds=not-a-date&de=2099-12-31")
      assert %{"ok" => false} = json_response(conn, 400)
    end

    test "returns 400 when de is an invalid date format", %{conn: conn} do
      conn = get(conn, "/api/purchased/#{@company_name}?sid=#{@valid_sid}&ds=2025-01-01&de=not-a-date")
      assert %{"ok" => false} = json_response(conn, 400)
    end

    test "returns 400 when ds is after de", %{conn: conn} do
      conn = get(conn, "/api/purchased/#{@company_name}?sid=#{@valid_sid}&ds=2099-12-31&de=2025-01-01")
      assert %{"ok" => false} = json_response(conn, 400)
    end

    test "returns 404 when no records exist in the given date range", %{conn: conn} do
      conn = get(conn, "/api/purchased/#{@company_name}?sid=#{@valid_sid}&ds=2000-01-01&de=2000-01-02")
      assert %{"ok" => false} = json_response(conn, 404)
    end
  end
end
