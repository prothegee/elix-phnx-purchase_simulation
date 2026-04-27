defmodule ServiceMonitorsWeb.SessionController do
  use ServiceMonitorsWeb, :controller

  @username "monitor"
  @password "monitor"

  def new(conn, _params) do
    render(conn, :new)
  end

  def create(conn, %{"username" => @username, "password" => @password}) do
    conn
    |> put_session(:authenticated, true)
    |> redirect(to: "/monitor/users")
  end

  def create(conn, _params) do
    conn
    |> put_flash(:error, "Invalid credentials")
    |> render(:new)
  end

  def delete(conn, _params) do
    conn
    |> clear_session()
    |> redirect(to: "/login")
  end
end
