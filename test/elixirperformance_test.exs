defmodule ElixirPerformanceTest do
  use ExUnit.Case

  test "recursive and optimized Fibonacci implementations return matching values" do
    for n <- 0..30 do
      assert ChapterOne.Fibonacci.fib(n) == ChapterOne.FibonacciOptimized.fib(n)
    end

    assert ChapterOne.Fibonacci.fib(40) == 102_334_155
  end

  test "list concatenation strategies preserve order and contents" do
    inputs = [
      {[], []},
      {[], [1, 2]},
      {[1, 2], []},
      {[1, 2, 1], [3, 4]}
    ]

    strategies = [
      &ChapterTwo.Lists.naive_concatenation/2,
      &ChapterTwo.Lists.inefficient_plus_plus_concatenation/2,
      &ChapterTwo.Lists.efficient_plus_plus_concatenation/2,
      &ChapterTwo.Lists.head_tail_concatenation/2
    ]

    for {left, right} <- inputs, strategy <- strategies do
      assert strategy.(left, right) == left ++ right
    end
  end

  test "ETS key-value storage can be read, updated, measured, and deleted" do
    table = ChapterThree.KeyValueStore.start()

    assert ChapterThree.KeyValueStore.get(table, :missing) == nil
    assert ChapterThree.KeyValueStore.put(table, :answer, 42) == :ok
    assert ChapterThree.KeyValueStore.get(table, :answer) == 42
    assert ChapterThree.KeyValueStore.put(table, :answer, 43) == :ok
    assert ChapterThree.KeyValueStore.get(table, :answer) == 43
    assert ChapterThree.KeyValueStore.memory_bytes(table) > 0
    assert ChapterThree.KeyValueStore.stop(table)
    assert :ets.info(table) == :undefined
  end

  test "ETS tables are deleted when their owner exits" do
    parent = self()

    {owner, monitor} =
      spawn_monitor(fn ->
        table = ChapterThree.KeyValueStore.start()
        send(parent, {:created, table})
      end)

    assert_receive {:created, table}
    assert_receive {:DOWN, ^monitor, :process, ^owner, :normal}
    assert :ets.info(table) == :undefined
  end

  test "whole-file, streaming, and chunked processing return matching counts" do
    path = temporary_path("file-processing")

    contents_by_expected_count =
      [
        {"", 0},
        {"last line", 1},
        {"last line\n", 1},
        {"first line\n\nlast line", 3},
        {"first line\n\nlast line\n", 3}
      ]

    try do
      Enum.each(contents_by_expected_count, fn {contents, expected} ->
        File.write!(path, contents)

        assert ChapterFour.FileProcessing.count_lines_eager(path) == expected
        assert ChapterFour.FileProcessing.count_lines_stream(path) == expected
        assert ChapterFour.FileProcessing.count_records_chunked(path) == expected
        assert ChapterFour.FileProcessing.count_bytes_eager(path) == byte_size(contents)
        assert ChapterFour.FileProcessing.count_bytes_chunked(path) == byte_size(contents)
      end)

      contents = "first line\n\n" <> String.duplicate("x", 70_000)
      File.write!(path, contents)

      assert ChapterFour.FileProcessing.count_records_chunked(path) == 3
      assert ChapterFour.FileProcessing.count_lines_eager(path) == 3
      assert ChapterFour.FileProcessing.count_lines_stream(path) == 3

      memory = ChapterFour.FileProcessing.memory_usage(path)
      assert memory.file_size_bytes == byte_size(contents)
      assert memory.eager_sampled_process_memory_bytes > 0
      assert memory.chunked_sampled_peak_process_memory_bytes > 0

      assert_raise File.Error, fn ->
        ChapterFour.FileProcessing.count_lines_eager(path <> "-missing")
      end
    after
      File.rm!(path)
    end
  end

  test "eager and streaming order searches match, while streaming stops after the limit" do
    parent = self()
    expected = Enum.map(1..10, fn index -> %{id: index * 100, delayed?: true} end)

    lazy_source =
      Stream.map(1..100_000, fn id ->
        if id == 100_000, do: send(parent, :lazy_source_exhausted)
        id
      end)

    assert ChapterFour.Streaming.first_delayed_orders_stream(lazy_source) == expected
    refute_received :lazy_source_exhausted

    eager_source =
      Stream.map(1..100_000, fn id ->
        if id == 100_000, do: send(parent, :eager_source_exhausted)
        id
      end)

    assert ChapterFour.Streaming.first_delayed_orders_eager(eager_source) == expected
    assert_received :eager_source_exhausted
  end

  test "bounded concurrency preserves result order and reports task failures" do
    assert ChapterFive.Concurrency.map_bounded(1..10, &(&1 * 2), max_concurrency: 2) ==
             Enum.map(1..10, &(&1 * 2))

    work = fn {value, delay} ->
      Process.sleep(delay)
      value
    end

    inputs = [{:first, 30}, {:second, 1}]

    assert ChapterFive.Concurrency.map_bounded(inputs, work, max_concurrency: 2) ==
             [:first, :second]

    assert ChapterFive.Concurrency.map_bounded(inputs, work,
             max_concurrency: 2,
             ordered: false
           ) == [:second, :first]

    assert_raise RuntimeError, "boom", fn ->
      ChapterFive.Concurrency.map_bounded([:fail], fn _ -> raise "boom" end, max_concurrency: 1)
    end

    assert catch_throw(
             ChapterFive.Concurrency.map_bounded(
               [:fail],
               fn _ -> throw(:worker_failure) end,
               max_concurrency: 1
             )
           ) == :worker_failure

    assert catch_exit(
             ChapterFive.Concurrency.map_bounded(
               [:fail],
               fn _ -> exit(:worker_failure) end,
               max_concurrency: 1
             )
           ) == :worker_failure
  end

  test "bounded concurrency reports task timeouts" do
    assert_raise RuntimeError, "concurrent task failed: :timeout", fn ->
      ChapterFive.Concurrency.map_bounded(
        [:slow],
        fn _ ->
          Process.sleep(50)
          :finished
        end,
        max_concurrency: 1,
        timeout: 1
      )
    end
  end

  test "a chunked task times out as a whole chunk" do
    assert_raise RuntimeError, "concurrent task failed: :timeout", fn ->
      ChapterFive.Concurrency.map_bounded_chunked(
        [:slow, :fast],
        fn
          :slow ->
            Process.sleep(50)
            :finished

          :fast ->
            :finished
        end,
        2,
        max_concurrency: 1,
        timeout: 1
      )
    end
  end

  test "chunked bounded mapping preserves order and nested results" do
    assert ChapterFive.Concurrency.map_bounded_chunked(
             1..5,
             &(&1 * 2),
             2,
             max_concurrency: 2
           ) == [2, 4, 6, 8, 10]

    nested_results = fn value -> [value, [value]] end

    assert ChapterFive.Concurrency.map_bounded_chunked(
             [:first, :second],
             nested_results,
             2,
             max_concurrency: 2
           ) == Enum.map([:first, :second], nested_results)

    assert ChapterFive.Concurrency.map_bounded_chunked([], & &1, 2) == []
  end

  test "granularity benchmark requires ordered results for equivalence checks" do
    assert_raise ArgumentError, "benchmark_granularity/4 requires ordered results", fn ->
      ChapterFive.Concurrency.benchmark_granularity([:item], & &1, 1, ordered: false)
    end
  end

  test "binary, appended, iodata, and written output contain the same bytes" do
    path = temporary_path("iodata")
    records = ChapterSix.Iodata.sample_records(3)
    expected = "1\tcustomer_1\n2\tcustomer_2\n3\tcustomer_3\n"

    try do
      assert ChapterSix.Iodata.render_binary(records) == expected
      assert ChapterSix.Iodata.render_binary_appended(records) == expected

      iodata = ChapterSix.Iodata.render_iodata(records)
      assert IO.iodata_to_binary(iodata) == expected
      assert :erlang.iolist_size(iodata) == byte_size(expected)
      assert byte_size(expected) == 39

      for write <- [
            fn -> ChapterSix.Iodata.write_records(path, records) end,
            fn -> ChapterSix.Iodata.write_iodata(path, iodata) end,
            fn -> ChapterSix.Iodata.write_binary(path, expected) end
          ] do
        write.()
        assert File.read!(path) == expected
      end
    after
      File.rm(path)
    end
  end

  test "empty reports are empty in every representation" do
    path = temporary_path("iodata-empty")

    try do
      assert ChapterSix.Iodata.render_binary([]) == ""
      assert ChapterSix.Iodata.render_binary_appended([]) == ""
      assert ChapterSix.Iodata.render_iodata([]) == []

      ChapterSix.Iodata.write_iodata(path, ChapterSix.Iodata.render_iodata([]))
      assert File.read!(path) == ""
    after
      File.rm(path)
    end
  end

  test "invalid iodata is rejected by its consumer and partial output remains" do
    path = temporary_path("iodata-invalid")
    records = [{1, "a"}, {2, :not_iodata}]

    try do
      assert [["1", "\t", "a", "\n"], ["2", "\t", :not_iodata, "\n"]] ==
               ChapterSix.Iodata.render_iodata(records)

      assert_raise ArgumentError, fn ->
        records |> ChapterSix.Iodata.render_iodata() |> IO.iodata_to_binary()
      end

      assert_raise ArgumentError, fn ->
        ChapterSix.Iodata.write_iodata(path, ChapterSix.Iodata.render_iodata(records))
      end

      assert File.read!(path) == ""

      assert_raise ArgumentError, fn -> ChapterSix.Iodata.write_records(path, records) end
      assert File.read!(path) == "1\ta\n"
    after
      File.rm(path)
    end
  end

  test "invalid report destinations raise without leaving a temporary file" do
    missing_directory =
      Path.join(System.tmp_dir!(), "iodata-missing-#{System.unique_integer([:positive])}")

    path = Path.join(missing_directory, "report.txt")

    assert_raise File.Error, fn ->
      ChapterSix.Iodata.write_records(path, ChapterSix.Iodata.sample_records(1))
    end

    refute File.exists?(path)
    refute File.exists?(missing_directory)
  end

  test "1BRC-style baseline and optimized workloads produce the same report" do
    input_path = temporary_path("elixir-1brc")

    try do
      ChapterSeven.LogReport.write_fixture(input_path, 1_000)
      assert {:ok, report} = ChapterSeven.LogReport.verify(input_path)
      assert String.contains?(report, "Hamburg=")
      assert String.contains?(report, "Berlin=")
      refute String.starts_with?(report, "\n")
    after
      File.rm(input_path)
    end
  end

  test "1BRC-style fixture supports an empty input" do
    input_path = temporary_path("elixir-1brc-empty")

    try do
      ChapterSeven.LogReport.write_fixture(input_path, 0)
      assert {:ok, report} = ChapterSeven.LogReport.verify(input_path)
      assert report == ""
    after
      File.rm(input_path)
    end
  end

  defp temporary_path(prefix) do
    name = "#{prefix}-#{System.unique_integer([:positive])}"
    Path.join(System.tmp_dir!(), name)
  end
end
