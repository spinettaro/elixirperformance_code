defmodule ElixirHighPerformance.Utilities do

  def wall_clock_time(fun, print \\ true) do
    fun
    |> :timer.tc()
    |> Kernel.then(fn {time, value} = result -> if time > 0, do: {time/1000, value}, else: result end) # always in ms
    |> Kernel.tap( & if print, do: IO.inspect(&1))
  end

end
