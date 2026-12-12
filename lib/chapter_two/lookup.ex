defmodule ChapterTwo.Lookup.Benchmark do
  @membership_inputs %{
    "beginning" => 1,
    "middle" => 50_000,
    "end" => 100_000,
    "missing" => 100_001
  }

  def mapset_vs_list, do: benchmark_membership(false)
  def mapset_vs_list_with_creation, do: benchmark_membership(true)

  def membership_scenarios(list, with_creation \\ false) do
    if with_creation do
      %{
        "list" => fn input -> repeat_lookup(fn -> Enum.member?(list, input) end) end,
        "mapset" => fn input ->
          set = MapSet.new(list)
          repeat_lookup(fn -> MapSet.member?(set, input) end)
        end,
        "map" => fn input ->
          map = Map.new(list, &{&1, true})
          repeat_lookup(fn -> Map.has_key?(map, input) end)
        end
      }
    else
      set = MapSet.new(list)
      map = Map.new(list, &{&1, true})

      %{
        "list" => fn input -> repeat_lookup(fn -> Enum.member?(list, input) end) end,
        "mapset" => fn input -> repeat_lookup(fn -> MapSet.member?(set, input) end) end,
        "map" => fn input -> repeat_lookup(fn -> Map.has_key?(map, input) end) end
      }
    end
  end

  defp benchmark_membership(with_creation) do
    list = Enum.to_list(1..100_000)
    scenarios = membership_scenarios(list, with_creation)

    for {_, input} <- @membership_inputs, {name, scenario} <- scenarios do
      expected = Enum.member?(list, input)

      unless scenario.(input) == expected do
        raise "#{name} returned a different membership result for #{input}"
      end
    end

    Benchee.run(scenarios, time: 5, memory_time: 2, inputs: @membership_inputs)
  end

  defp repeat_lookup(lookup) do
    Enum.reduce(1..100, false, fn _, _ -> lookup.() end)
  end
end
