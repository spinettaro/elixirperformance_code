defmodule FibonacciMap do

  def fib_memoized(n, memo \\ %{})
  def fib_memoized(0, memo) do
    {0, memo}
  end

  def fib_memoized(1, memo) do
    {1, memo}
  end

  def fib_memoized(n, memo) do
    if Map.has_key?(memo, n) do
      { memo[n], memo }
    else
      {n1, memo1} = fib_memoized(n-1, memo)
      {n2, memo2} = fib_memoized(n-2, memo1)

      value = n1+n2

      {value, Map.merge(memo2, %{n => value})}
    end
  end

  def fib(n) do
    {value, _memo} = fib_memoized(n)
    # IO.inspect(memo)
    value
  end
end

defmodule FibonacciList do

  def fib_memoized(n, memo \\ [])
  def fib_memoized(0, memo) do
    {0, [0 | memo]}
  end

  def fib_memoized(1, memo) do
    {1, memo}
  end

  def fib_memoized(n, memo) do
    value = Enum.at(memo, n-1, false)
    if value do
      {value, memo}
    else
      {n1, memo1} = fib_memoized(n-1, memo)
      {n2, memo2} = fib_memoized(n-2, memo1)

      value = n1+n2

      {value, memo2 ++ [value]}
    end
  end

  def fib(n) do
    {value, _memo} = fib_memoized(n)
    value
  end
end

defmodule FibonacciOptList do

  def fib_memoized(n, memo \\ {0, []})
  def fib_memoized(0, {memocount, memolist}) do
    {0, {memocount,[0 | memolist]}}
  end

  def fib_memoized(1, memo) do
    {1, memo}
  end

  def fib_memoized(n, {memocount, memolist} = memo) do
    value = Enum.at(memolist, memocount-n, false)
    if value do
      {value, memo}
    else
      {n1, memo1} = fib_memoized(n-1, memo)
      {n2, {_memocount, memo2}} = fib_memoized(n-2, memo1)

      value = n1+n2

      {value, {n, [value | memo2]}}
    end
  end

  def fib(n) do
    {value, _memo} = fib_memoized(n)
    value
  end
end

defmodule FibonacciTuples do

  def fib_memoized(n, memo \\ {0, {}})
  def fib_memoized(0, {memocount, memotuples}) do
    {0, {memocount, Tuple.insert_at(memotuples, 0, 0)}}
  end

  def fib_memoized(1, memo) do
    {1, memo}
  end

  def fib_memoized(n, {memocount, memotuples} = memo) do
    if Kernel.tuple_size(memotuples) >= n do
      {Kernel.elem(memotuples, memocount-n), memo}
    else
      {n1, memo1} = fib_memoized(n-1, memo)
      {n2, {_memocount, memo2}} = fib_memoized(n-2, memo1)

      value = n1+n2

      {value, {n, Tuple.insert_at(memo2, 0, value)}}
    end
  end

  def fib(n) do
    {value, _memo} = fib_memoized(n)
    value
  end
end
