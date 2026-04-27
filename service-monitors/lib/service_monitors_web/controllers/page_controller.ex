defmodule ServiceMonitorsWeb.PageController do
  use ServiceMonitorsWeb, :controller

  def home(conn, _params) do
    redirect(conn, to: "/monitor/users")
  end
end
