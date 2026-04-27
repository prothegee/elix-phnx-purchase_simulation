defmodule ServiceApiPurchaseWeb.PurchaseController do
  use ServiceApiPurchaseWeb, :controller

  alias ServiceApiPurchase.{DataStore, PurchaseContext}

  @stocks_api_url "http://localhost:9002"

  def create(conn, params) do
    with :ok <- check_auth(conn),
         :ok <- validate_create_params(params),
         {:ok, company} <- lookup_company(params["company_id"]),
         {:ok, record} <- save_purchase(params, company) do
      broadcast_purchase(record)
      submit_to_stocks(record, company)
      json(conn, %{ok: true, message: "", data: nil})
    else
      {:error, :unauthorized} ->
        conn |> put_status(401) |> json(%{ok: false, message: "unauthorized", data: nil})

      {:error, :missing_fields, fields} ->
        conn |> put_status(422) |> json(%{ok: false, message: "missing fields: #{Enum.join(fields, ", ")}", data: nil})

      {:error, :company_not_found} ->
        conn |> put_status(404) |> json(%{ok: false, message: "company not found", data: nil})

      {:error, changeset} ->
        conn |> put_status(422) |> json(%{ok: false, message: format_errors(changeset), data: nil})
    end
  end

  def show(conn, %{"user_id" => user_id} = params) do
    with :ok <- validate_uuid_v7(user_id, "user_id"),
         :ok <- validate_user_exists(user_id),
         :ok <- validate_uuid_v7(params["sid"], "sid"),
         {:ok, date_start} <- parse_date(params["ds"], "ds"),
         {:ok, date_end} <- parse_date(params["de"], "de"),
         :ok <- validate_date_range(date_start, date_end) do
      records = PurchaseContext.list_purchases_by_user(user_id, date_start, date_end)

      if records == [] do
        conn |> put_status(404) |> json(%{ok: false, message: "no records found for the given date range", data: nil})
      else
        json(conn, %{ok: true, message: "", data: format_records(records)})
      end
    else
      {:error, :invalid_uuid, field} ->
        conn |> put_status(400) |> json(%{ok: false, message: "#{field} must be a valid UUID v7", data: nil})

      {:error, :user_not_found} ->
        conn |> put_status(404) |> json(%{ok: false, message: "user not found", data: nil})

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

  defp validate_create_params(params) do
    required = ["id", "full_name", "company_id", "purchase_value", "purchase_currency"]
    missing = Enum.filter(required, &(is_nil(params[&1]) or params[&1] == ""))

    if missing == [], do: :ok, else: {:error, :missing_fields, missing}
  end

  defp lookup_company(company_id) do
    case DataStore.get_company(company_id) do
      nil -> {:error, :company_not_found}
      company -> {:ok, company}
    end
  end

  defp save_purchase(params, company) do
    attrs = %{
      user_id: params["id"],
      user_name: params["full_name"],
      company_id: params["company_id"],
      company_name: company["name"],
      purchased_value: params["purchase_value"],
      purchased_currency: params["purchase_currency"],
      date_purchased: DateTime.utc_now()
    }

    PurchaseContext.insert_purchase(attrs)
  end

  defp broadcast_purchase(record) do
    ServiceApiPurchaseWeb.Endpoint.broadcast("monitor:purchases", "purchase:new", %{
      id: record.id,
      user_id: record.user_id,
      user_name: record.user_name,
      company_id: record.company_id,
      company_name: record.company_name,
      purchased_value: Decimal.to_string(record.purchased_value),
      purchased_currency: record.purchased_currency,
      date_purchased: DateTime.to_iso8601(record.date_purchased)
    })
  end

  defp submit_to_stocks(record, company) do
    body = %{
      "company_id" => company["id"],
      "company_name" => company["name"],
      "user_id" => record.user_id,
      "purchase_value" => Decimal.to_float(record.purchased_value),
      "purchase_currency" => record.purchased_currency
    }

    Task.start(fn ->
      Req.post("#{@stocks_api_url}/api/purchase-stock",
        json: body,
        headers: [
          {"authorization", "Bearer internal"},
          {"origin", "http://localhost:9001"}
        ]
      )
    end)
  end

  defp validate_uuid_v7(value, field) do
    case Ecto.UUID.cast(value) do
      {:ok, _} -> :ok
      :error -> {:error, :invalid_uuid, field}
    end
  end

  defp validate_user_exists(user_id) do
    if DataStore.user_exists?(user_id), do: :ok, else: {:error, :user_not_found}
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
        user_id: r.user_id,
        user_name: r.user_name,
        company_id: r.company_id,
        company_name: r.company_name,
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
