defmodule MainModule do
  @moduledoc """
  Documentation for `MainModule`.
  """
  use Application

  def start(_type, _args) do
    # Elixirperformance.stream_vs_enum()
    # Elixirperformance.list_or_map_access()
    # Elixirperformance.fiblist_vs_fibmap(100_000)

    # Elixirperformance.insert_and_access(1..100_00 |> Enum.to_list)

    # Elixirperformance.list(1..1_000_000 |> Enum.to_list)

    # Elixirperformance.head_tail_vs_plus_plus(Enum.to_list(1..100_000), Enum.to_list(1..50_000))

    # Elixirperformance.stress_fibonacci(FibonacciMap, 100_000, %{})
    # Elixirperformance.stress_fibonacci(FibonacciOptList, 100_000, {0,[]})
    # Elixirperformance.stress_fibonacci(FibonacciTuples, 100_000, {0,{}})

    # FibonacciMap.fib(100) |> IO.inspect()
    # FibonacciOptList.fib(100) |> IO.inspect()
    # FibonacciTuples.fib(100) |> IO.inspect()
    {:ok, self()}
  end
end
