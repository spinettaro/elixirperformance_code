defmodule ChapterTwo.Lists do
  @moduledoc """
  This module defines some scenarios for lists concatenation
  """

  @doc """
  Lists concatenation using ++ operator
  """
  def naive_concatenation(list1, list2) do
    list1 ++ list2
  end

  @spec inefficient_plus_plus_concatenation(any(), any()) :: any()
  @doc """
  Inefficient list concatenation using ++ to append to a growing accumulator.
  """
  def inefficient_plus_plus_concatenation(list1, list2) do
    Enum.reduce(list1, [], fn elem, acc ->
      acc ++ [elem]
    end) ++ list2
  end

  @doc """
  Linear list concatenation using ++ with a one-element left operand.
  """
  def efficient_plus_plus_concatenation(list1, list2) do
    Enum.reduce(Enum.reverse(list1), list2, fn elem, acc ->
      [elem] ++ acc
    end)
  end

  @doc """
  Linear list concatenation using head-tail consing.
  """
  def head_tail_concatenation(list1, list2) do
    Enum.reduce(Enum.reverse(list1), list2, fn elem, acc ->
      [elem | acc]
    end)
  end
end

defmodule ChapterTwo.Lists.Benchmark do
  @small_list Enum.to_list(1..100)
  @large_list Enum.to_list(1..10_000)

  @inputs %{
    "small left, large right" => {@small_list, @large_list},
    "small right, large left" => {@large_list, @small_list},
    "small right, small left" => {@small_list, @small_list},
    "large right, large left" => {@large_list, @large_list}
  }

  def concatenation() do
    Benchee.run(
      %{
        "naive_concatenation" => fn {left, right} ->
          ChapterTwo.Lists.naive_concatenation(left, right)
        end,
        "inefficient_plus_plus_concatenation" => fn {left, right} ->
          ChapterTwo.Lists.inefficient_plus_plus_concatenation(left, right)
        end,
        "efficient_plus_plus_concatenation" => fn {left, right} ->
          ChapterTwo.Lists.efficient_plus_plus_concatenation(left, right)
        end,
        "head_tail_concatenation" => fn {left, right} ->
          ChapterTwo.Lists.head_tail_concatenation(left, right)
        end
      },
      time: 3,
      inputs: @inputs,
      print: [fast_warning: false]
    )
  end
end
