defmodule ChapterSix.Iodata do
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

  def render_binary_appended(records) do
    Enum.reduce(records, "", fn {id, name}, report ->
      report <> Integer.to_string(id) <> "\t" <> name <> "\n"
    end)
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

  def write_binary(path, binary) when is_binary(binary) do
    File.open!(path, [:write, :binary], fn device ->
      :ok = IO.binwrite(device, binary)
    end)
  end

  def benchmark do
    records = sample_records()
    expected = render_binary(records)

    ^expected = render_binary_appended(records)
    ^expected = records |> render_iodata() |> IO.iodata_to_binary()

    IO.inspect(%{record_count: length(records), output_bytes: byte_size(expected)})

    Benchee.run(
      %{
        "binary rows, then flattened" => fn -> render_binary(records) end,
        "binary appended with <>" => fn -> render_binary_appended(records) end,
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

  def benchmark_files do
    records = sample_records()
    expected = render_binary(records)
    path = Path.join(System.tmp_dir!(), "iodata-benchmark-#{System.unique_integer([:positive])}")

    writers = %{
      "one IO.binwrite per row" => fn -> write_records(path, records) end,
      "one IO.binwrite with iodata" => fn ->
        write_iodata(path, render_iodata(records))
      end,
      "one IO.binwrite with binary rows, flattened" => fn ->
        write_binary(path, render_binary(records))
      end,
      "one IO.binwrite with binary appended" => fn ->
        write_binary(path, render_binary_appended(records))
      end,
      "File.write! with iodata" => fn -> File.write!(path, render_iodata(records)) end
    }

    try do
      for {name, write} <- writers do
        write.()
        ^expected = File.read!(path)
        IO.puts("#{name}: wrote #{byte_size(expected)} bytes")
      end

      Benchee.run(writers, time: 5, memory_time: 2)
    after
      File.rm(path)
    end
  end

  defp row_iodata({id, name}) do
    [Integer.to_string(id), "\t", name, "\n"]
  end
end
