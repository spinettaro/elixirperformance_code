defmodule Elixirperformance do
  @moduledoc """
  Documentation for `Elixirperformance`.
  """

  def enum_grather_than_0() do
    list = Enum.to_list(1..300_000)

    Benchee.run(
      %{
        "enum_count" => fn -> Enum.count(list) > 0 end,
        "empty?" =>     fn -> Enum.empty?(list) end
      },
      time: 10,
      memory_time: 2
    )
  end

  def stream_vs_enum() do
    length = 1_000_000

    Benchee.run(
      %{
        "Stream" => fn -> process_stream(length) end,
        "Enum" =>   fn -> process_enum(length) end
      },
      time: 5,
      memory_time: 2
    )
  end

  def fiblist_vs_fibmap(n) do

    Benchee.run(
      %{
        "fibmap" => fn -> stress_fibonacci(FibonacciMap, n, %{}) end,
        "fiblist" => fn -> stress_fibonacci(FibonacciOptList, n, {0,[]}) end,
        "fibtuples" => fn -> stress_fibonacci(FibonacciTuples, n, {0,{}}) end
      },
      time: 5,
      memory_time: 2
    )
  end

  def list(list) do
    count = Enum.count(list)
    Benchee.run(
      %{
        "head" => fn -> Enum.at(list, 0) end,
        "tail" => fn -> Enum.at(list, count-1) end
      },
      time: 5,
      memory_time: 2
    )
  end

  def insert_and_access(list) do
    Benchee.run(
      %{
        "map" => fn ->
          map = Enum.reduce(list, %{}, fn item, acc ->
            Map.put(acc, item, true)
          end)
          Enum.each(list, fn item ->
            Map.get(map, item)
          end)
        end,
        "list" => fn ->
          Enum.each(list, fn item ->
            # Enum.reduce_while(list, nil, fn _list_item, _acc ->
            #   {:cont, nil}
            # end)
            Enum.find(list, nil, fn list_item -> item == list_item end)
          end)
        end
      },
      time: 5,
      memory_time: 2
    )
  end

  def head_tail_vs_plus_plus(list1, list2) do
    Benchee.run(
      %{
        "head_tail" => fn ->
          Enum.reduce(list2, list1, fn item, acc ->
            [item | acc]
          end)
          |> Enum.reverse()
        end,
        "plus_plus" => fn -> list2 ++ list1 end
      },
      time: 5,
      memory_time: 2
    )
  end

  def stress_fibonacci(module, n, memo) do
    :timer.tc(fn ->
      Enum.reduce(1..1_000_000, memo, fn _, acc ->
        {_value, new_memo} = Kernel.apply(module, :fib_memoized, [n,acc] )
        new_memo
      end)
      :ok
    end)
    |> IO.inspect(label: "Module #{module}")
  end

  def process_stream(length) do
    1..length
    |> Stream.map(&:math.sqrt(&1))
    |> Stream.map(&:math.pow(&1, 2))
    |> Stream.map(&:math.sqrt(&1))
    |> Stream.map(&:math.pow(&1, 2))
    |> Stream.map(&:math.sqrt(&1))
    |> Stream.map(&:math.pow(&1, 2))
    |> Stream.run()
  end

  def process_enum(length) do
    1..length
    |> Enum.map(&:math.sqrt(&1))
    |> Enum.map(&:math.pow(&1, 2))
    |> Enum.map(&:math.sqrt(&1))
    |> Enum.map(&:math.pow(&1, 2))
    |> Enum.map(&:math.sqrt(&1))
    |> Enum.map(&:math.pow(&1, 2))
  end

  def count_efficiency() do
    list = Enum.to_list(1..100_000)
    Benchee.run(
      %{
        "efficient" => fn -> Enum.empty?(list) end,
        "non-efficient" => fn -> Enum.count(list) > 0 end
      },
      time: 5,
      memory_time: 2
    )
  end

  def count_string_efficiency() do
    string = String.duplicate("a", 100_000)
    Benchee.run(
      %{
        "efficient" => fn -> string == "" end,
        "non-efficient" => fn -> String.length(string) > 0 end
      },
      time: 5,
      memory_time: 2
    )
  end


  def mapset_vs_list() do
    list = Enum.to_list(1..100_000)
    Benchee.run(
      %{
        "mapset" => fn input ->
          mapset= MapSet.new(list)
          Enum.each(1..100, fn _item -> MapSet.member?(mapset, input) end)

        end,
        "list" => fn input ->
          Enum.each(1..100, fn _item -> Enum.member?(list, input) end)

        end
      },
      time: 5,
      profile_after: true,
      memory_time: 2,
      inputs: %{
        "beginning" => 100,
        "middle" => 50_000,
        "end" => 100_000,
      }
    )
  end

  def smart_mapset_approach_vs_list() do
    list = Enum.to_list(1..10_000)
    mapset= MapSet.new(list)
    Benchee.run(
      %{
        "mapset" => fn input ->

          Enum.each(1..100, fn _item -> MapSet.member?(mapset, input) end)

        end,
        "list" => fn input ->
          Enum.each(1..100, fn _item -> Enum.member?(list, input) end)

        end
      },
      time: 5,
      memory_time: 2,
      inputs: %{
        "beginning" => 100,
        "middle" => 5_000,
        "end" => 10_000,
      }
    )
  end

end
