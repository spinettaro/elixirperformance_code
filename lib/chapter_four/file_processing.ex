defmodule ChapterFour.FileProcessing do
  @chunk_size 64 * 1024

  def summarize_events_eager(path) do
    contents = File.read!(path)

    records =
      if contents == "" do
        []
      else
        parts = :binary.split(contents, "\n", [:global])
        if List.last(parts) == "", do: List.delete_at(parts, -1), else: parts
      end

    Enum.reduce(records, %{}, &aggregate_record/2)
  end

  def summarize_events_stream(path) do
    path
    |> File.stream!()
    |> Enum.reduce(%{}, fn line, totals ->
      line
      |> strip_line_ending()
      |> aggregate_record(totals)
    end)
  end

  def summarize_events_chunked(path) do
    {carry, totals} =
      path
      |> File.stream!([], @chunk_size)
      |> Enum.reduce({<<>>, %{}}, fn chunk, {carry, totals} ->
        {complete, remainder} = split_complete_records(carry <> chunk)

        totals = Enum.reduce(complete, totals, &aggregate_record/2)
        {remainder, totals}
      end)

    if carry == "", do: totals, else: aggregate_record(carry, totals)
  end

  def memory_usage(path) do
    eager =
      in_isolated_process(fn ->
        contents = File.read!(path)

        records =
          if contents == "" do
            []
          else
            parts = :binary.split(contents, "\n", [:global])
            if List.last(parts) == "", do: List.delete_at(parts, -1), else: parts
          end

        result = Enum.reduce(records, %{}, &aggregate_record/2)
        {result, process_memory_bytes()}
      end)

    line_stream =
      in_isolated_process(fn ->
        path
        |> File.stream!()
        |> Enum.reduce({%{}, 0}, fn line, {totals, peak_memory} ->
          totals = aggregate_record(strip_line_ending(line), totals)
          {totals, max(peak_memory, process_memory_bytes())}
        end)
      end)

    chunked =
      in_isolated_process(fn ->
        path
        |> File.stream!([], @chunk_size)
        |> Enum.reduce({<<>>, %{}, 0}, fn chunk, {carry, totals, peak_memory} ->
          {complete, remainder} = split_complete_records(carry <> chunk)
          totals = Enum.reduce(complete, totals, &aggregate_record/2)
          {remainder, totals, max(peak_memory, process_memory_bytes())}
        end)
        |> then(fn {carry, totals, peak_memory} ->
          totals = if(carry == "", do: totals, else: aggregate_record(carry, totals))
          {totals, max(peak_memory, process_memory_bytes())}
        end)
      end)

    {expected, eager_memory} = eager
    {line_result, line_memory} = line_stream
    {chunked_result, chunked_memory} = chunked

    if expected != line_result or expected != chunked_result do
      raise "event summaries differed between input strategies"
    end

    %{
      event_count: map_size(expected),
      record_count: expected |> Map.values() |> Enum.reduce(0, &(elem(&1, 0) + &2)),
      eager_sampled_process_memory_bytes: eager_memory,
      line_stream_sampled_peak_process_memory_bytes: line_memory,
      chunked_sampled_peak_process_memory_bytes: chunked_memory
    }
  end

  def benchmark_events(path) do
    expected = summarize_events_chunked(path)

    implementations = [
      summarize_events_eager: &summarize_events_eager/1,
      summarize_events_stream: &summarize_events_stream/1,
      summarize_events_chunked: &summarize_events_chunked/1
    ]

    Enum.each(implementations, fn {name, implementation} ->
      actual = implementation.(path)

      if actual != expected do
        raise "#{name} returned #{inspect(actual)}, expected #{inspect(expected)}"
      end
    end)

    IO.inspect(Map.put(memory_usage(path), :chunk_size_bytes, @chunk_size))

    Benchee.run(
      %{
        "read whole file" => fn -> summarize_events_eager(path) end,
        "stream lines" => fn -> summarize_events_stream(path) end,
        "stream 64 KiB chunks" => fn -> summarize_events_chunked(path) end
      },
      time: 5
    )
  end

  defp split_complete_records(combined) do
    parts = :binary.split(combined, "\n", [:global])

    if List.last(parts) == "" do
      {List.delete_at(parts, -1), ""}
    else
      {List.delete_at(parts, -1), List.last(parts)}
    end
  end

  defp strip_line_ending(line) do
    line
    |> String.trim_trailing("\n")
    |> String.trim_trailing("\r")
  end

  defp aggregate_record(record, totals) do
    record = String.trim_trailing(record, "\r")

    case :binary.split(record, ",") do
      [event, byte_text] when event != "" and byte_text != "" ->
        case Integer.parse(byte_text) do
          {bytes, ""} when bytes >= 0 ->
            Map.update(totals, event, {1, bytes}, fn {count, total_bytes} ->
              {count + 1, total_bytes + bytes}
            end)

          _ ->
            raise ArgumentError, "invalid event record: #{inspect(record)}"
        end

      _ ->
        raise ArgumentError, "invalid event record: #{inspect(record)}"
    end
  end

  defp process_memory_bytes do
    {:memory, process_memory} = Process.info(self(), :memory)
    {:binary, binaries} = Process.info(self(), :binary)

    binary_memory =
      Enum.reduce(binaries, 0, fn {_binary, size, _reference_count}, total ->
        total + size
      end)

    process_memory + binary_memory
  end

  defp in_isolated_process(function) do
    parent = self()
    reference = make_ref()

    {pid, monitor} =
      spawn_monitor(fn ->
        send(parent, {reference, function.()})
      end)

    receive do
      {^reference, result} ->
        Process.demonitor(monitor, [:flush])
        result

      {:DOWN, ^monitor, :process, ^pid, reason} ->
        exit(reason)
    end
  end
end
