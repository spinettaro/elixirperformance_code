defmodule ChapterFive.Concurrency do
  def map_bounded(enumerable, function, options \\ []) do
    options =
      Keyword.merge(
        [
          max_concurrency: System.schedulers_online(),
          ordered: true,
          timeout: 15_000,
          on_timeout: :kill_task
        ],
        options
      )

    enumerable
    |> Task.async_stream(fn item -> apply_safely(function, item) end, options)
    |> Enum.map(fn
      {:ok, {:returned, result}} -> result
      {:ok, {:raised, kind, reason, stacktrace}} -> :erlang.raise(kind, reason, stacktrace)
      {:exit, reason} -> raise "concurrent task failed: #{inspect(reason)}"
    end)
  end

  def map_bounded_chunked(enumerable, function, chunk_size, options \\ []) do
    enumerable
    |> Stream.chunk_every(chunk_size)
    |> map_bounded(fn chunk -> Enum.map(chunk, function) end, options)
    |> Enum.flat_map(& &1)
  end

  def benchmark(enumerable, function, options \\ []) do
    Benchee.run(
      %{
        "sequential" => fn -> Enum.map(enumerable, function) end,
        "bounded tasks" => fn -> map_bounded(enumerable, function, options) end
      },
      time: 5,
      memory_time: 2
    )
  end

  def benchmark_granularity(enumerable, function, chunk_size, options \\ []) do
    if Keyword.get(options, :ordered, true) != true do
      raise ArgumentError, "benchmark_granularity/4 requires ordered results"
    end

    scenarios = [
      {"sequential", fn -> Enum.map(enumerable, function) end},
      {"one task per item", fn -> map_bounded(enumerable, function, options) end},
      {"batches of #{chunk_size}",
       fn -> map_bounded_chunked(enumerable, function, chunk_size, options) end}
    ]

    assert_equivalent_results!(scenarios, enumerable, function)

    Benchee.run(Map.new(scenarios), time: 5, memory_time: 2)
  end

  def benchmark_limits(enumerable, function, chunk_size, limits, options \\ []) do
    if Keyword.get(options, :ordered, true) != true do
      raise ArgumentError, "benchmark_limits/5 requires ordered results"
    end

    scenarios =
      [{"sequential", fn -> Enum.map(enumerable, function) end}] ++
        Enum.map(limits, fn limit ->
          options = Keyword.put(options, :max_concurrency, limit)

          {"batches of #{chunk_size} / max_concurrency #{limit}",
           fn -> map_bounded_chunked(enumerable, function, chunk_size, options) end}
        end)

    assert_equivalent_results!(scenarios, enumerable, function)

    Benchee.run(Map.new(scenarios), time: 5, memory_time: 2)
  end

  defp apply_safely(function, item) do
    try do
      {:returned, function.(item)}
    rescue
      error -> {:raised, :error, error, __STACKTRACE__}
    catch
      kind, reason -> {:raised, kind, reason, __STACKTRACE__}
    end
  end

  defp assert_equivalent_results!(scenarios, enumerable, function) do
    expected = Enum.map(enumerable, function)

    Enum.each(scenarios, fn {name, scenario} ->
      unless scenario.() == expected do
        raise ArgumentError, "#{name} produced results different from sequential mapping"
      end
    end)
  end
end
