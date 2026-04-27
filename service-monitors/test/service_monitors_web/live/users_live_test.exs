defmodule ServiceMonitorsWeb.UsersLiveTest do
  use ServiceMonitorsWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  @user_id "019dca5c-33f5-7093-b3aa-9e0681ee6f48"
  @other_user_id "019dca5c-33f5-7d6b-8434-b47fbd456af9"

  defp authed(conn), do: Plug.Test.init_test_session(conn, %{authenticated: true})

  defp purchase_event(user_id, company, value) do
    %{
      "user_id" => user_id,
      "user_name" => "Richard Garcia",
      "company_name" => company,
      "purchased_value" => value,
      "purchased_currency" => "USD",
      "date_purchased" => "2025-01-01T00:00:00Z"
    }
  end

  describe "authentication" do
    test "redirects unauthenticated requests to /login", %{conn: conn} do
      assert {:error, {:redirect, %{to: "/login"}}} = live(conn, "/monitor/users")
    end

    test "mounts successfully when session is authenticated", %{conn: conn} do
      {:ok, _view, html} = conn |> authed() |> live("/monitor/users")
      assert html =~ "User Purchases"
    end
  end

  describe "initial render" do
    test "shows zero total events on mount", %{conn: conn} do
      {:ok, _view, html} = conn |> authed() |> live("/monitor/users")
      assert html =~ "Total Events: 0"
    end

    test "renders the table headers", %{conn: conn} do
      {:ok, _view, html} = conn |> authed() |> live("/monitor/users")
      assert html =~ "User"
      assert html =~ "Company"
      assert html =~ "Value"
      assert html =~ "Currency"
      assert html =~ "Date"
      assert html =~ "Total Purchased"
    end
  end

  describe "receiving purchase events" do
    test "adds a row for a new user", %{conn: conn} do
      {:ok, view, _html} = conn |> authed() |> live("/monitor/users")

      send(view.pid, {:new_purchase, purchase_event(@user_id, "YM-OC5", "42.00")})

      html = render(view)
      assert html =~ "Richard Garcia"
      assert html =~ "YM-OC5"
      assert html =~ "42.00"
      assert html =~ "Total Events: 1"
    end

    test "increments total events counter on each event", %{conn: conn} do
      {:ok, view, _html} = conn |> authed() |> live("/monitor/users")

      send(view.pid, {:new_purchase, purchase_event(@user_id, "YM-OC5", "10.00")})
      send(view.pid, {:new_purchase, purchase_event(@other_user_id, "FDVE-CC3", "20.00")})

      assert render(view) =~ "Total Events: 2"
    end

    test "upserts row for existing user — does not add a duplicate row", %{conn: conn} do
      {:ok, view, _html} = conn |> authed() |> live("/monitor/users")

      send(view.pid, {:new_purchase, purchase_event(@user_id, "YM-OC5", "40.00")})
      send(view.pid, {:new_purchase, purchase_event(@user_id, "FDVE-CC3", "60.00")})

      html = render(view)
      # The row must exist exactly once (one <tr id="user-...">)
      assert String.split(html, "user-#{@user_id}") |> length() == 2
    end

    test "updates company column to the latest purchase company", %{conn: conn} do
      {:ok, view, _html} = conn |> authed() |> live("/monitor/users")

      send(view.pid, {:new_purchase, purchase_event(@user_id, "YM-OC5", "40.00")})
      send(view.pid, {:new_purchase, purchase_event(@user_id, "FDVE-CC3", "60.00")})

      html = render(view)
      assert html =~ "FDVE-CC3"
    end

    test "accumulates total purchased across multiple events for the same user", %{conn: conn} do
      {:ok, view, _html} = conn |> authed() |> live("/monitor/users")

      send(view.pid, {:new_purchase, purchase_event(@user_id, "YM-OC5", "42.00")})
      send(view.pid, {:new_purchase, purchase_event(@user_id, "FDVE-CC3", "58.00")})

      html = render(view)
      assert html =~ "100.00"
    end

    test "keeps rows for different users independent", %{conn: conn} do
      {:ok, view, _html} = conn |> authed() |> live("/monitor/users")

      send(view.pid, {:new_purchase, purchase_event(@user_id, "YM-OC5", "50.00")})
      send(view.pid, {:new_purchase, purchase_event(@other_user_id, "PN-8GFWA", "30.00")})

      html = render(view)
      assert html =~ "YM-OC5"
      assert html =~ "PN-8GFWA"
      assert html =~ "50.00"
      assert html =~ "30.00"
    end
  end
end
