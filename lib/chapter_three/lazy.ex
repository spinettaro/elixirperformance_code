defmodule ChapterThree.LazyFactor do

  def is_prime(1), do: false
  def is_prime(2), do: true
  def is_prime(n) when n < 1, do: false

  def is_prime(n) do
    not Enum.any?(2..floor(:math.sqrt(n)), fn x -> Kernel.rem(n, x) == 0 end)
  end

end

defmodule ChapterThree.LazyFactor.Benchmarking do



end
