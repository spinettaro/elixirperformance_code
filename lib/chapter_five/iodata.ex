defmodule ChapterFive.Iodata do
  def sample_records(count \\ 10_000)

  def sample_records(0), do: []

  def sample_records(count) when is_integer(count) and count > 0 do
    Enum.map(1..count, fn id -> {id, "customer_#{id}"} end)
  end

  def render_binary(records) do
    records
    |> Enum.map(fn {id, name} -> "#{id}\t#{name}\n" end)
    |> IO.iodata_to_binary()
  end

  def render_iodata(records) do
    Enum.map(records, fn {id, name} -> [Integer.to_string(id), "\t", name, "\n"] end)
  end

  def write_records(path, records) do
    File.open!(path, [:write, :binary], fn device ->
      Enum.each(records, fn record ->
        :ok = IO.binwrite(device, row_iodata(record))
      end)
    end)
  end

  def write_iodata(path, iodata) do
    File.open!(path, [:write, :binary], fn device ->
      :ok = IO.binwrite(device, iodata)
    end)
  end

  def benchmark do
    records = sample_records()
    expected_bytes = byte_size(render_binary(records))
    IO.inspect(%{record_count: length(records), output_bytes: expected_bytes})

    Benchee.run(
      %{
        "binary output" => fn -> render_binary(records) end,
        "iodata output" => fn -> render_iodata(records) end,
        "iodata flattened to binary" => fn ->
          records
          |> render_iodata()
          |> IO.iodata_to_binary()
        end
      },
      time: 5,
      memory_time: 2
    )
  end

  defp row_iodata({id, name}) do
    [Integer.to_string(id), "\t", name, "\n"]
  end
end
