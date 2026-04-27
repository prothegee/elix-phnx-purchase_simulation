defmodule ServiceApiPurchaseStocksWeb.StockController do
  use ServiceApiPurchaseStocksWeb, :controller

  alias ServiceApiPurchaseStocks.{DataStore, StockContext}

  @purchase_api_origin "http://localhost:9001"

  def create(conn, params) do
    with :ok <- check_auth(conn),
         :ok <- check_origin(conn),
         :ok <- validate_create_params(params),
         {:ok, record} <- save_stock(params) do
      broadcast_stock(record)
      json(conn, %{ok: true, message: "", data: nil})
    else
      {:error, :unauthorized} ->
        conn |> put_status(401) |> json(%{ok: false, message: "unauthorized", data: nil})

      {:error, :forbidden_origin} ->
        conn |> put_status(403) |> json(%{ok: false, message: "forbidden origin", data: nil})

      {:error, :missing_fields, fields} ->
        conn |> put_status(422) |> json(%{ok: false, message: "missing fields: #{Enum.join(fields, ", ")}", data: nil})

      {:error, changeset} ->
        conn |> put_status(422) |> json(%{ok: false, message: format_errors(changeset), data: nil})
    end
  end

  def show(conn, %{"company_name" => company_name} = params) do
    with :ok <- validate_company_exists(company_name),
         :ok <- validate_uuid_v7(params["sid"], "sid"),
         {:ok, date_start} <- parse_date(params["ds"], "ds"),
         {:ok, date_end} <- parse_date(params["de"], "de"),
         :ok <- validate_date_range(date_start, date_end) do
      records = StockContext.list_stocks_by_company(company_name, date_start, date_end)

      if records == [] do
        conn |> put_status(404) |> json(%{ok: false, message: "no records found for the given date range", data: nil})
      else
        json(conn, %{ok: true, message: "", data: format_records(records)})
      end
    else
      {:error, :company_not_found} ->
        conn |> put_status(404) |> json(%{ok: false, message: "company not found", data: nil})

      {:error, :invalid_uuid, field} ->
        conn |> put_status(400) |> json(%{ok: false, message: "#{field} must be a valid UUID v7", data: nil})

      {:error, :invalid_date, field} ->
        conn |> put_status(400) |> json(%{ok: false, message: "#{field} must be YYYY-MM-DD", data: nil})

      {:error, :invalid_range} ->
        conn |> put_status(400) |> json(%{ok: false, message: "ds must be before or equal to de", data: nil})
    end
  end

  defp check_auth(conn) do
    case get_req_header(conn, "authorization") do
      [_ | _] -> :ok
      [] -> {:error, :unauthorized}
    end
  end

  defp check_origin(conn) do
    case get_req_header(conn, "origin") do
      [@purchase_api_origin] -> :ok
      _ -> {:error, :forbidden_origin}
    end
  end

  defp validate_create_params(params) do
    required = ["company_id", "company_name", "user_id", "purchase_value", "purchase_currency"]
    missing = Enum.filter(required, &(is_nil(params[&1]) or params[&1] == ""))

    if missing == [], do: :ok, else: {:error, :missing_fields, missing}
  end

  defp save_stock(params) do
    attrs = %{
      company_id: params["company_id"],
      company_name: params["company_name"],
      user_id: params["user_id"],
      purchased_value: params["purchase_value"],
      purchased_currency: params["purchase_currency"],
      date_purchased: DateTime.utc_now()
    }

    StockContext.insert_stock(attrs)
  end

  defp broadcast_stock(record) do
    ServiceApiPurchaseStocksWeb.Endpoint.broadcast("monitor:stocks", "stock:new", %{
      id: record.id,
      company_id: record.company_id,
      company_name: record.company_name,
      user_id: record.user_id,
      purchased_value: Decimal.to_string(record.purchased_value),
      purchased_currency: record.purchased_currency,
      date_purchased: DateTime.to_iso8601(record.date_purchased)
    })
  end

  defp validate_company_exists(name) do
    if DataStore.company_name_exists?(name), do: :ok, else: {:error, :company_not_found}
  end

  defp validate_uuid_v7(value, field) do
    case Ecto.UUID.cast(value) do
      {:ok, _} -> :ok
      :error -> {:error, :invalid_uuid, field}
    end
  end

  defp parse_date(value, field) when is_binary(value) do
    case Date.from_iso8601(value) do
      {:ok, date} -> {:ok, DateTime.new!(date, ~T[00:00:00], "Etc/UTC")}
      {:error, _} -> {:error, :invalid_date, field}
    end
  end

  defp parse_date(_, field), do: {:error, :invalid_date, field}

  defp validate_date_range(date_start, date_end) do
    if DateTime.compare(date_start, date_end) != :gt, do: :ok, else: {:error, :invalid_range}
  end

  defp format_records(records) do
    Enum.map(records, fn r ->
      %{
        id: r.id,
        company_id: r.company_id,
        company_name: r.company_name,
        user_id: r.user_id,
        purchased_value: r.purchased_value,
        purchased_currency: r.purchased_currency,
        date_purchased: DateTime.to_iso8601(r.date_purchased)
      }
    end)
  end

  defp format_errors(%Ecto.Changeset{} = changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, _opts} -> msg end)
    |> Enum.map(fn {field, msgs} -> "#{field}: #{Enum.join(msgs, ", ")}" end)
    |> Enum.join("; ")
  end
end
