defmodule ServiceMonitorsWeb.SessionControllerTest do
  use ServiceMonitorsWeb.ConnCase, async: true

  describe "GET /login" do
    test "renders the login form", %{conn: conn} do
      conn = get(conn, "/login")
      assert html_response(conn, 200) =~ "login"
    end
  end

  describe "POST /login" do
    test "redirects to /monitor/users on valid credentials", %{conn: conn} do
      conn = post(conn, "/login", %{"username" => "monitor", "password" => "monitor"})
      assert redirected_to(conn) == "/monitor/users"
    end

    test "re-renders login with error on invalid credentials", %{conn: conn} do
      conn = post(conn, "/login", %{"username" => "wrong", "password" => "wrong"})
      assert html_response(conn, 200) =~ "Invalid credentials"
    end

    test "re-renders login when password is wrong", %{conn: conn} do
      conn = post(conn, "/login", %{"username" => "monitor", "password" => "bad"})
      assert html_response(conn, 200) =~ "Invalid credentials"
    end
  end

  describe "GET /logout" do
    test "clears session and redirects to /login", %{conn: conn} do
      conn =
        conn
        |> Plug.Test.init_test_session(%{authenticated: true})
        |> get("/logout")

      assert redirected_to(conn) == "/login"
    end
  end

  describe "DELETE /logout" do
    test "clears session and redirects to /login", %{conn: conn} do
      conn =
        conn
        |> Plug.Test.init_test_session(%{authenticated: true})
        |> delete("/logout")

      assert redirected_to(conn) == "/login"
    end
  end
end
