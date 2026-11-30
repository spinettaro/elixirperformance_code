defmodule ChapterFour.FileProcessing do
  @chunk_size 64 * 1024

  def count_lines_eager(path) do
    contents = File.read!(path)

    if contents == "" do
      0
    else
      line_count = contents |> String.split("\n") |> length()
      line_count - if(String.ends_with?(contents, "\n"), do: 1, else: 0)
    end
  end

  def count_lines_stream(path) do
    path
    |> File.stream!()
    |> Enum.reduce(0, fn _line, count -> count + 1 end)
  end

  def count_bytes_eager(path) do
    path
    |> File.read!()
    |> byte_size()
  end

  def count_bytes_chunked(path) do
    path
    |> File.stream!([], @chunk_size)
    |> Enum.reduce(0, fn chunk, total -> total + byte_size(chunk) end)
  end

  def count_records_chunked(path) do
    {carry, complete_records} =
      path
      |> File.stream!([], @chunk_size)
      |> Enum.reduce({<<>>, 0}, fn chunk, {carry, total} ->
        combined = carry <> chunk
        parts = :binary.split(combined, "\n", [:global])

        if String.ends_with?(combined, "\n") do
          {<<>>, total + length(parts) - 1}
        else
          remainder = List.last(parts)
          {remainder, total + length(parts) - 1}
        end
      end)

    complete_records + if(carry == "", do: 0, else: 1)
  end

  def memory_usage(path) do
    eager =
      in_isolated_process(fn ->
        contents = File.read!(path)
        {byte_size(contents), process_memory_bytes()}
      end)

    chunked =
      in_isolated_process(fn ->
        path
        |> File.stream!([], @chunk_size)
        |> Enum.reduce({0, 0}, fn chunk, {total, peak_memory} ->
          current_memory = process_memory_bytes()
          {total + byte_size(chunk), max(peak_memory, current_memory)}
        end)
      end)

    {eager_bytes, eager_memory} = eager
    {chunked_bytes, chunked_memory} = chunked

    if eager_bytes != chunked_bytes do
      raise "whole-file and chunked reads returned different byte counts"
    end

    %{
      file_size_bytes: eager_bytes,
      eager_sampled_process_memory_bytes: eager_memory,
      chunked_sampled_peak_process_memory_bytes: chunked_memory
    }
  end

  def benchmark_bytes(path) do
    memory = memory_usage(path)
    IO.inspect(Map.put(memory, :chunk_size_bytes, @chunk_size))

    Benchee.run(
      %{
        "read whole file" => fn -> count_bytes_eager(path) end,
        "stream in 64 KiB chunks" => fn -> count_bytes_chunked(path) end
      },
      time: 5
    )
  end

  def benchmark_records(path) do
    expected = count_records_chunked(path)

    implementations = [
      count_lines_eager: &count_lines_eager/1,
      count_lines_stream: &count_lines_stream/1,
      count_records_chunked: &count_records_chunked/1
    ]

    Enum.each(implementations, fn {name, implementation} ->
      actual = implementation.(path)

      if actual != expected do
        raise "#{name} returned #{actual}, expected #{expected}"
      end
    end)

    IO.inspect(%{record_count: expected, chunk_size_bytes: @chunk_size})

    Benchee.run(
      %{
        "read whole file" => fn -> count_lines_eager(path) end,
        "stream lines" => fn -> count_lines_stream(path) end,
        "stream 64 KiB chunks" => fn -> count_records_chunked(path) end
      },
      time: 5
    )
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
