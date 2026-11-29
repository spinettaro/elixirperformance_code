defmodule ChapterFour.Concurrency do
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

  defp apply_safely(function, item) do
    try do
      {:returned, function.(item)}
    rescue
      error -> {:raised, :error, error, __STACKTRACE__}
    catch
      kind, reason -> {:raised, kind, reason, __STACKTRACE__}
    end
  end
end
