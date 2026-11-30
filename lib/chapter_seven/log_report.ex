defmodule ChapterSeven.LogReport do
  @stations ~w(Hamburg Berlin London Tokyo Sydney Auckland Lima Oslo Paris Cairo Mumbai Nairobi)
  @chunk_size 64 * 1024

  def write_fixture(path, count \\ 100_000)

  def write_fixture(path, 0) do
    File.write!(path, "")
    path
  end

  def write_fixture(path, count) when is_integer(count) and count >= 0 do
    File.open!(path, [:write, :binary], fn device ->
      Enum.each(1..count, fn id ->
        station = Enum.at(@stations, rem(id - 1, length(@stations)))
        tenths = rem(id * 37, 500) - 250
        temperature = format_temperature(tenths)
        IO.binwrite(device, [station, ";", temperature, "\n"])
      end)
    end)

    path
  end

  def baseline(input_path, output_path) do
    measurements =
      input_path
      |> File.stream!([], :line)
      |> Enum.reduce(%{}, fn line, acc ->
        [station, temperature] = String.split(String.trim(line), ";", parts: 2)
        tenths = String.to_float(temperature) |> Kernel.*(10) |> round()
        update(acc, station, tenths)
      end)

    write_report(output_path, measurements)
  end

  def optimized(input_path, output_path) do
    measurements =
      input_path
      |> File.stream!([], :line)
      |> Enum.reduce(%{}, fn line, acc ->
        line = strip_line_ending(line)
        separator = :binary.match(line, ";")

        case separator do
          {station_size, 1} ->
            station = binary_part(line, 0, station_size)
            temperature = binary_part(line, station_size + 1, byte_size(line) - station_size - 1)
            update(acc, station, temperature_tenths(temperature))

          :nomatch ->
            raise ArgumentError, "measurement is missing a separator"
        end
      end)

    write_report(output_path, measurements)
  end

  def chunked(input_path, output_path) do
    {measurements, carry} =
      input_path
      |> File.stream!([], @chunk_size)
      |> Enum.reduce({%{}, <<>>}, fn chunk, {measurements, carry} ->
        parse_chunk(carry <> chunk, measurements)
      end)

    measurements =
      if carry == <<>> do
        measurements
      else
        parse_line(carry, measurements)
      end

    write_report(output_path, measurements)
  end

  def parallel(input_path, output_path) do
    measurements =
      input_path
      |> File.stream!([], :line)
      |> Stream.chunk_every(25_000)
      |> Task.async_stream(
        fn lines ->
          Enum.reduce(lines, %{}, fn line, acc -> parse_line(line, acc) end)
        end,
        ordered: false,
        max_concurrency: System.schedulers_online(),
        timeout: :infinity
      )
      |> Enum.reduce(%{}, fn
        {:ok, partial}, measurements -> merge_measurements(measurements, partial)
        {:exit, reason}, _measurements -> raise "worker failed: #{inspect(reason)}"
      end)

    write_report(output_path, measurements)
  end

  def verify(input_path) do
    baseline_path = input_path <> ".baseline"
    optimized_path = input_path <> ".optimized"
    chunked_path = input_path <> ".chunked"
    parallel_path = input_path <> ".parallel"

    try do
      baseline(input_path, baseline_path)
      optimized(input_path, optimized_path)
      chunked(input_path, chunked_path)
      parallel(input_path, parallel_path)

      baseline_report = File.read!(baseline_path)

      case baseline_report == File.read!(optimized_path) and
             baseline_report == File.read!(chunked_path) and
             baseline_report == File.read!(parallel_path) do
        true -> {:ok, baseline_report}
        false -> {:error, "baseline and optimized reports differ"}
      end
    after
      File.rm(baseline_path)
      File.rm(optimized_path)
      File.rm(chunked_path)
      File.rm(parallel_path)
    end
  end

  def benchmark(count \\ 100_000) do
    with_fixture(count, fn input_path, output_path ->
      {:ok, report} = verify(input_path)

      IO.inspect(%{
        records: count,
        input_bytes: File.stat!(input_path).size,
        stations: map_size(parse_report(report)),
        output_bytes: byte_size(report)
      })

      Benchee.run(
        %{
          "text parsing baseline" => fn -> baseline(input_path, output_path) end,
          "binary parsing optimized" => fn -> optimized(input_path, output_path) end,
          "64 KB chunk parsing" => fn -> chunked(input_path, output_path) end,
          "parallel 25k-row chunks" => fn -> parallel(input_path, output_path) end
        },
        time: 5,
        memory_time: 2
      )
    end)
  end

  # eprof only follows the calling process, so the parallel variant is excluded.
  def profile(implementation \\ :baseline, count \\ 1_000_000)
      when implementation in [:baseline, :optimized, :chunked] do
    with_fixture(count, fn input_path, output_path ->
      Benchee.run(
        %{
          "#{implementation}" => fn ->
            apply(__MODULE__, implementation, [input_path, output_path])
          end
        },
        warmup: 0,
        time: 0.1,
        memory_time: 0,
        profile_after: true,
        formatters: [],
        print: [benchmarking: false, configuration: false]
      )
    end)
  end

  defp with_fixture(count, fun) do
    input_path =
      Path.join(System.tmp_dir!(), "elixir-1brc-#{System.unique_integer([:positive])}.txt")

    output_path = input_path <> ".report"

    try do
      write_fixture(input_path, count)
      fun.(input_path, output_path)
    after
      File.rm(input_path)
      File.rm(output_path)
    end
  end

  defp parse_chunk(data, measurements) when data == <<>>, do: {measurements, <<>>}

  defp parse_chunk(data, measurements) do
    parts = :binary.split(data, "\n", [:global])

    if :binary.last(data) == 10 do
      parts = Enum.drop(parts, -1)
      measurements = Enum.reduce(parts, measurements, &parse_line/2)
      {measurements, <<>>}
    else
      carry = List.last(parts)
      complete = Enum.drop(parts, -1)
      measurements = Enum.reduce(complete, measurements, &parse_line/2)
      {measurements, carry}
    end
  end

  defp parse_line(line, measurements) do
    line = strip_line_ending(line)

    case :binary.match(line, ";") do
      {station_size, 1} ->
        station = binary_part(line, 0, station_size)
        temperature = binary_part(line, station_size + 1, byte_size(line) - station_size - 1)
        update(measurements, station, temperature_tenths(temperature))

      :nomatch ->
        raise ArgumentError, "measurement is missing a separator"
    end
  end

  defp merge_measurements(left, right) do
    Enum.reduce(right, left, fn {station, {minimum, maximum, sum, count}}, measurements ->
      case measurements do
        %{^station => {other_minimum, other_maximum, other_sum, other_count}} ->
          Map.put(
            measurements,
            station,
            {
              min(minimum, other_minimum),
              max(maximum, other_maximum),
              sum + other_sum,
              count + other_count
            }
          )

        %{} ->
          Map.put(measurements, station, {minimum, maximum, sum, count})
      end
    end)
  end

  defp update(acc, station, tenths) do
    case acc do
      %{^station => {minimum, maximum, sum, count}} ->
        Map.put(
          acc,
          station,
          {min(minimum, tenths), max(maximum, tenths), sum + tenths, count + 1}
        )

      %{} ->
        Map.put(acc, station, {tenths, tenths, tenths, 1})
    end
  end

  defp strip_line_ending(line) do
    line
    |> strip_suffix(?\n)
    |> strip_suffix(?\r)
  end

  defp strip_suffix(<<>> = line, _byte), do: line

  defp strip_suffix(line, byte) do
    if :binary.last(line) == byte do
      binary_part(line, 0, byte_size(line) - 1)
    else
      line
    end
  end

  defp temperature_tenths(<<"-", rest::binary>>) do
    -parse_positive_temperature(rest, 0)
  end

  defp temperature_tenths(temperature) do
    parse_positive_temperature(temperature, 0)
  end

  defp parse_positive_temperature(<<>>, value), do: value

  defp parse_positive_temperature(<<".", rest::binary>>, value),
    do: parse_positive_temperature(rest, value)

  defp parse_positive_temperature(<<digit, rest::binary>>, value)
       when digit >= ?0 and digit <= ?9,
       do: parse_positive_temperature(rest, value * 10 + digit - ?0)

  defp write_report(path, measurements) do
    rows =
      measurements
      |> Enum.sort_by(fn {station, _} -> station end)
      |> Enum.map(fn {station, {minimum, maximum, sum, count}} ->
        mean = Float.round(sum / (count * 10), 1)

        [
          station,
          "=",
          format_temperature(minimum),
          "/",
          format_temperature(maximum),
          "/",
          :erlang.float_to_binary(mean, decimals: 1),
          "\n"
        ]
      end)

    File.write!(path, rows)
  end

  defp format_temperature(tenths) when tenths < 0 do
    "-" <> format_positive_temperature(-tenths)
  end

  defp format_temperature(tenths) do
    format_positive_temperature(tenths)
  end

  defp format_positive_temperature(tenths) do
    "#{div(tenths, 10)}.#{rem(tenths, 10)}"
  end

  defp parse_report(report) do
    report
    |> String.split("\n", trim: true)
    |> Enum.map(fn line ->
      [station | _] = String.split(line, "=", parts: 2)
      station
    end)
    |> Map.new(&{&1, true})
  end
end
