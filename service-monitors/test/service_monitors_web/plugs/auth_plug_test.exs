defmodule ServiceMonitorsWeb.AuthPlugTest do
  use ServiceMonitorsWeb.ConnCase, async: true

  alias ServiceMonitorsWeb.AuthPlug

  describe "call/2" do
    test "passes through when session is authenticated", %{conn: conn} do
      conn =
        conn
        |> Plug.Test.init_test_session(%{authenticated: true})
        |> AuthPlug.call([])

      refute conn.halted
    end

    test "redirects to /login and halts when session is not authenticated", %{conn: conn} do
      conn =
        conn
        |> Plug.Test.init_test_session(%{})
        |> AuthPlug.call([])

      assert conn.halted
      assert redirected_to(conn) == "/login"
    end

    test "redirects to /login when session has authenticated: false", %{conn: conn} do
      conn =
        conn
        |> Plug.Test.init_test_session(%{authenticated: false})
        |> AuthPlug.call([])

      assert conn.halted
      assert redirected_to(conn) == "/login"
    end
  end
end
