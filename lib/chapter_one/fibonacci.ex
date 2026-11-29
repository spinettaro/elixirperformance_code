defmodule ChapterOne.Fibonacci do
  def fib(0), do: 0
  def fib(1), do: 1
  def fib(n) when n > 1, do: fib(n - 1) + fib(n - 2)
end

defmodule ChapterOne.FibonacciOptimized do
  def fib(n) when n >= 0 do
    fib(n, {0, 1})
  end

  defp fib(0, {a, _}), do: a

  defp fib(n, {a, b}) when n > 0 do
    fib(n - 1, {b, a + b})
  end
end
