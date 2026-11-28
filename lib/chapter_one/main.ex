defmodule ChapterOne do

  alias ElixirHighPerformance.Utilities

  @n 40

  def wall_clock_fibonacci() do
    Utilities.wall_clock_time(fn -> ChapterOne.Fibonacci.fib(@n) end)
    Utilities.wall_clock_time(fn -> ChapterOne.Fibonacci.fib(@n) end)
    Utilities.wall_clock_time(fn -> ChapterOne.Fibonacci.fib(@n) end)
  end

  def wall_clock_opt_fibonacci() do
    Utilities.wall_clock_time(fn -> ChapterOne.FibonacciOptimized.fib(@n) end)
    Utilities.wall_clock_time(fn -> ChapterOne.FibonacciOptimized.fib(@n) end)
    Utilities.wall_clock_time(fn -> ChapterOne.FibonacciOptimized.fib(@n) end)
  end

  def profile_fibonacci() do
    Benchee.run(
      %{
        "fibonacci" => fn -> ChapterOne.Fibonacci.fib(@n) end
      },
      profile_after: true
    )
  end

  def profile_opt_fibonacci() do
    Benchee.run(
      %{
        "optimised_fibonacci" => fn -> ChapterOne.FibonacciOptimized.fib(@n) end
      },
      profile_after: true
    )
  end

  def benchmarking_fibonacci() do
    {_, memo} = FibonacciMap.fib_memoized(@n)
    Benchee.run(
      %{
        "fibonacci" => fn -> ChapterOne.Fibonacci.fib(@n) end,
        "optimised_fibonacci" => fn -> ChapterOne.FibonacciOptimized.fib(@n) end,
        "mem_fibonacci" => fn -> FibonacciMap.fib_memoized(@n, memo) end
      },
      memory_time: 2
    )
  end
end
