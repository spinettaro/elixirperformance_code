defmodule ChapterOne.Benchmark do
  @n 40

  def wall_clock_fibonacci do
    Enum.each(1..3, fn _ ->
      wall_clock(fn -> ChapterOne.Fibonacci.fib(@n) end)
    end)
  end

  def wall_clock_opt_fibonacci do
    Enum.each(1..3, fn _ ->
      wall_clock(fn -> ChapterOne.FibonacciOptimized.fib(@n) end)
    end)
  end

  def profile_fibonacci do
    Benchee.run(
      %{
        "fibonacci" => fn -> ChapterOne.Fibonacci.fib(@n) end
      },
      profile_after: true
    )
  end

  def profile_opt_fibonacci do
    Benchee.run(
      %{
        "optimized_fibonacci" => fn -> ChapterOne.FibonacciOptimized.fib(@n) end
      },
      profile_after: true
    )
  end

  def benchmarking_fibonacci do
    Benchee.run(
      %{
        "fibonacci" => fn -> ChapterOne.Fibonacci.fib(@n) end,
        "optimized_fibonacci" => fn -> ChapterOne.FibonacciOptimized.fib(@n) end
      },
      memory_time: 2
    )
  end

  defp wall_clock(function) do
    {microseconds, value} = :timer.tc(function)
    IO.inspect({microseconds / 1_000, value}, label: "milliseconds")
  end
end
