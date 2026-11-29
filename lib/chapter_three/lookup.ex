defmodule ChapterThree.Lookup.Benchmark do
  def mapset_vs_list() do
    list = Enum.to_list(1..100_000)
    mapset = MapSet.new(list)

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
      profile_after: true,
      memory_time: 2,
      inputs: %{
        "beginning" => 100,
        "middle" => 50_000,
        "end" => 100_000
      }
    )
  end

  def mapset_vs_list_with_creation() do
    list = Enum.to_list(1..100_000)

    Benchee.run(
      %{
        "mapset" => fn input ->
          mapset = MapSet.new(list)
          Enum.each(1..100, fn _item -> MapSet.member?(mapset, input) end)
        end,
        "list" => fn input ->
          list = Enum.to_list(1..100_000)
          Enum.each(1..100, fn _item -> Enum.member?(list, input) end)
        end
      },
      time: 5,
      profile_after: true,
      memory_time: 2,
      inputs: %{
        "beginning" => 100,
        "middle" => 50_000,
        "end" => 100_000
      }
    )
  end

  def mapset_vs_list_vs_ets() do
    {list_setup_us, list} = :timer.tc(fn -> Enum.to_list(1..100_000) end)
    persistent_key = {__MODULE__, :lookup_data, make_ref()}
    persistent_before = :persistent_term.info()

    {ets_table_setup_us, table} = :timer.tc(&ChapterThree.KeyValueStore.start/0)

    try do
      {mapset_setup_us, mapset} = :timer.tc(fn -> MapSet.new(list) end)

      {ets_setup_us, _} =
        :timer.tc(fn ->
          Enum.each(list, fn item -> ChapterThree.KeyValueStore.put(table, item, true) end)
        end)

      {persistent_map_setup_us, persistent_map} =
        :timer.tc(fn -> Map.new(list, &{&1, true}) end)

      {persistent_put_us, :ok} =
        :timer.tc(fn -> :persistent_term.put(persistent_key, persistent_map) end)

      persistent_after = :persistent_term.info()

      IO.inspect(%{
        setup_time_microseconds: %{
          list: list_setup_us,
          mapset: mapset_setup_us,
          ets_table: ets_table_setup_us,
          ets_inserts: ets_setup_us,
          persistent_map: persistent_map_setup_us,
          persistent_term_put: persistent_put_us
        },
        ets_memory_bytes: ChapterThree.KeyValueStore.memory_bytes(table),
        persistent_term_info_before: persistent_before,
        persistent_term_info_after: persistent_after
      })

      Benchee.run(
        %{
          "list" => fn input ->
            Enum.reduce(1..100, false, fn _, _ -> Enum.member?(list, input) end)
          end,
          "mapset" => fn input ->
            Enum.reduce(1..100, false, fn _, _ -> MapSet.member?(mapset, input) end)
          end,
          "ets" => fn input ->
            Enum.reduce(1..100, false, fn _, _ -> ChapterThree.KeyValueStore.get(table, input) end)
          end,
          "persistent_term map" => fn input ->
            Enum.reduce(1..100, false, fn _, _ ->
              data = :persistent_term.get(persistent_key)
              Map.fetch!(data, input)
            end)
          end
        },
        time: 3,
        inputs: %{
          "first" => 1,
          "middle" => 50_000,
          "last" => 100_000
        }
      )
    after
      :persistent_term.erase(persistent_key)
      ChapterThree.KeyValueStore.stop(table)
    end
  end
end
