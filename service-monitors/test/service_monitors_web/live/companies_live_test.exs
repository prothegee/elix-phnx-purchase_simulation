defmodule ServiceMonitorsWeb.CompaniesLiveTest do
  use ServiceMonitorsWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  @company_id "019dca63-be3a-7f0f-a2ed-818051f89b6c"
  @other_company_id "019dca63-be3a-7d55-a983-b46c0a0baf7e"
  @user_id "019dca5c-33f5-7093-b3aa-9e0681ee6f48"

  defp authed(conn), do: Plug.Test.init_test_session(conn, %{authenticated: true})

  defp stock_event(company_id, company_name, user_id, value) do
    %{
      "company_id" => company_id,
      "company_name" => company_name,
      "user_id" => user_id,
      "purchased_value" => value,
      "purchased_currency" => "USD",
      "date_purchased" => "2025-01-01T00:00:00Z"
    }
  end

  describe "authentication" do
    test "redirects unauthenticated requests to /login", %{conn: conn} do
      assert {:error, {:redirect, %{to: "/login"}}} = live(conn, "/monitor/companies")
    end

    test "mounts successfully when session is authenticated", %{conn: conn} do
      {:ok, _view, html} = conn |> authed() |> live("/monitor/companies")
      assert html =~ "Company Stocks"
    end
  end

  describe "initial render" do
    test "shows zero total events on mount", %{conn: conn} do
      {:ok, _view, html} = conn |> authed() |> live("/monitor/companies")
      assert html =~ "Total Events: 0"
    end

    test "renders the table headers", %{conn: conn} do
      {:ok, _view, html} = conn |> authed() |> live("/monitor/companies")
      assert html =~ "Company"
      assert html =~ "Last User"
      assert html =~ "Value"
      assert html =~ "Currency"
      assert html =~ "Date"
      assert html =~ "Total Purchased"
    end
  end

  describe "receiving stock events" do
    test "adds a row for a new company", %{conn: conn} do
      {:ok, view, _html} = conn |> authed() |> live("/monitor/companies")

      send(view.pid, {:new_stock, stock_event(@company_id, "YM-OC5", @user_id, "99.00")})

      html = render(view)
      assert html =~ "YM-OC5"
      assert html =~ "99.00"
      assert html =~ "Total Events: 1"
    end

    test "increments total events counter on each event", %{conn: conn} do
      {:ok, view, _html} = conn |> authed() |> live("/monitor/companies")

      send(view.pid, {:new_stock, stock_event(@company_id, "YM-OC5", @user_id, "10.00")})
      send(view.pid, {:new_stock, stock_event(@other_company_id, "FDVE-CC3", @user_id, "20.00")})

      assert render(view) =~ "Total Events: 2"
    end

    test "upserts row for existing company — does not add a duplicate row", %{conn: conn} do
      {:ok, view, _html} = conn |> authed() |> live("/monitor/companies")

      send(view.pid, {:new_stock, stock_event(@company_id, "YM-OC5", @user_id, "50.00")})
      send(view.pid, {:new_stock, stock_event(@company_id, "YM-OC5", @user_id, "75.00")})

      html = render(view)
      assert String.split(html, "company-#{@company_id}") |> length() == 2
    end

    test "accumulates total purchased across multiple events for the same company", %{conn: conn} do
      {:ok, view, _html} = conn |> authed() |> live("/monitor/companies")

      send(view.pid, {:new_stock, stock_event(@company_id, "YM-OC5", @user_id, "50.00")})
      send(view.pid, {:new_stock, stock_event(@company_id, "YM-OC5", @user_id, "50.00")})

      html = render(view)
      assert html =~ "100.00"
    end

    test "keeps rows for different companies independent", %{conn: conn} do
      {:ok, view, _html} = conn |> authed() |> live("/monitor/companies")

      send(view.pid, {:new_stock, stock_event(@company_id, "YM-OC5", @user_id, "100.00")})
      send(view.pid, {:new_stock, stock_event(@other_company_id, "FDVE-CC3", @user_id, "200.00")})

      html = render(view)
      assert html =~ "YM-OC5"
      assert html =~ "FDVE-CC3"
      assert html =~ "100.00"
      assert html =~ "200.00"
    end
  end
end
