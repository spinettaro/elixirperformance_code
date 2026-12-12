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

  test "membership benchmark scenarios agree for hits, misses, and duplicate or empty input" do
    for list <- [[], [1, 2, 1]], with_creation <- [false, true] do
      scenarios = ChapterTwo.Lookup.Benchmark.membership_scenarios(list, with_creation)

      assert Map.keys(scenarios) |> Enum.sort() == ["list", "map", "mapset"]

      for input <- [1, 2, 3], {_name, scenario} <- scenarios do
        assert scenario.(input) == Enum.member?(list, input)
      end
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

  test "whole-file, streaming, and chunked event summaries return matching results" do
    path = temporary_path("file-processing")

    contents_by_expected_summary =
      [
        {"", %{}},
        {"upload,12", %{"upload" => {1, 12}}},
        {"upload,12\n", %{"upload" => {1, 12}}},
        {"upload,12\ndelete,3", %{"upload" => {1, 12}, "delete" => {1, 3}}},
        {"upload,12\r\ndelete,3\r\n", %{"upload" => {1, 12}, "delete" => {1, 3}}},
        {"upload,12\nupload,8", %{"upload" => {2, 20}}}
      ]

    try do
      Enum.each(contents_by_expected_summary, fn {contents, expected} ->
        File.write!(path, contents)

        assert ChapterFour.FileProcessing.summarize_events_eager(path) == expected
        assert ChapterFour.FileProcessing.summarize_events_stream(path) == expected
        assert ChapterFour.FileProcessing.summarize_events_chunked(path) == expected
      end)

      contents = "upload,12\n" <> String.duplicate("download,", 8_000)
      File.write!(path, contents)

      for implementation <- [
            &ChapterFour.FileProcessing.summarize_events_eager/1,
            &ChapterFour.FileProcessing.summarize_events_stream/1,
            &ChapterFour.FileProcessing.summarize_events_chunked/1
          ] do
        assert_raise ArgumentError, fn -> implementation.(path) end
      end

      boundary_contents =
        String.duplicate("x", 65_535) <> ",1\nupload,7\nfinished,4"

      File.write!(path, boundary_contents)

      long_event = String.duplicate("x", 65_535)

      expected = %{
        long_event => {1, 1},
        "upload" => {1, 7},
        "finished" => {1, 4}
      }

      assert ChapterFour.FileProcessing.summarize_events_eager(path) == expected
      assert ChapterFour.FileProcessing.summarize_events_stream(path) == expected
      assert ChapterFour.FileProcessing.summarize_events_chunked(path) == expected

      for invalid <- ["\n", "upload,\n", ",12\n", "upload,-1\n", "upload,1.5\n"] do
        File.write!(path, invalid)

        for implementation <- [
              &ChapterFour.FileProcessing.summarize_events_eager/1,
              &ChapterFour.FileProcessing.summarize_events_stream/1,
              &ChapterFour.FileProcessing.summarize_events_chunked/1
            ] do
          assert_raise ArgumentError, fn -> implementation.(path) end
        end
      end

      File.write!(path, "upload,12\nupload,8")
      memory = ChapterFour.FileProcessing.memory_usage(path)
      assert memory.event_count == 1
      assert memory.record_count == 2
      assert memory.eager_sampled_process_memory_bytes > 0
      assert memory.line_stream_sampled_peak_process_memory_bytes > 0
      assert memory.chunked_sampled_peak_process_memory_bytes > 0

      assert_raise File.Error, fn ->
        ChapterFour.FileProcessing.summarize_events_eager(path <> "-missing")
      end

      assert_raise File.Error, fn ->
        ChapterFour.FileProcessing.summarize_events_stream(path <> "-missing")
      end

      assert_raise File.Error, fn ->
        ChapterFour.FileProcessing.summarize_events_chunked(path <> "-missing")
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

    assert_raise ArgumentError, "benchmark_limits/5 requires ordered results", fn ->
      ChapterFive.Concurrency.benchmark_limits([:item], & &1, 1, [1], ordered: false)
    end
  end

  test "a task stream never runs more tasks than max_concurrency" do
    active = :atomics.new(1, [])
    peak = :atomics.new(1, [])

    work = fn item ->
      now_active = :atomics.add_get(active, 1, 1)
      :atomics.put(peak, 1, max(:atomics.get(peak, 1), now_active))
      Process.sleep(5)
      :atomics.sub(active, 1, 1)
      item
    end

    assert ChapterFive.Concurrency.map_bounded(1..40, work, max_concurrency: 3) ==
             Enum.to_list(1..40)

    assert :atomics.get(peak, 1) in 2..3
  end

  test "a stalled consumer stops the stream from admitting more work" do
    started = :counters.new(1, [])

    stream =
      Task.async_stream(
        1..1_000,
        fn item ->
          :counters.add(started, 1, 1)
          item
        end,
        max_concurrency: 4
      )

    Enum.reduce_while(stream, nil, fn _result, _acc ->
      Process.sleep(100)
      {:halt, :counters.get(started, 1)}
    end)
    |> then(fn started_while_stalled -> assert started_while_stalled == 4 end)
  end

  test "ordered results are buffered behind a slow first item, unordered are not" do
    finished = :counters.new(1, [])

    work = fn
      1 ->
        Process.sleep(200)
        1

      item ->
        :counters.add(finished, 1, 1)
        item
    end

    finished_when_first_arrives = fn options ->
      :counters.put(finished, 1, 0)

      1..20
      |> Task.async_stream(work, [max_concurrency: 4] ++ options)
      |> Enum.reduce_while(nil, fn {:ok, first}, _ ->
        {:halt, {first, :counters.get(finished, 1)}}
      end)
    end

    assert finished_when_first_arrives.(ordered: true) == {1, 19}
    assert {first, finished_count} = finished_when_first_arrives.(ordered: false)
    assert first != 1
    assert finished_count < 19
  end

  test "limiting input upstream starts less work than taking results downstream" do
    started = :counters.new(1, [])

    work = fn item ->
      :counters.add(started, 1, 1)
      Process.sleep(20)
      item
    end

    upstream =
      1..100 |> Stream.take(10) |> Task.async_stream(work, max_concurrency: 4) |> Enum.to_list()

    assert length(upstream) == 10
    assert :counters.get(started, 1) == 10

    :counters.put(started, 1, 0)
    downstream = 1..100 |> Task.async_stream(work, max_concurrency: 4) |> Enum.take(10)
    assert length(downstream) == 10
    assert :counters.get(started, 1) > 10
  end

  test "a stalled receiver's mailbox grows without a bound" do
    parent = self()

    receiver =
      spawn(fn ->
        send(parent, {:ready, self()})

        receive do
          :release -> :stopped
        end
      end)

    assert_receive {:ready, ^receiver}
    Enum.each(1..1_000, &send(receiver, {:work, &1}))
    assert {:message_queue_len, 1_000} = Process.info(receiver, :message_queue_len)
    send(receiver, :release)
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

  test "1BRC-style workload matches a hand-computed report" do
    input_path = temporary_path("elixir-1brc-expected")

    try do
      # Covers negative values, a CRLF line, and a final line without a newline.
      File.write!(input_path, "Hamburg;12.0\nBerlin;-3.4\nHamburg;-5.6\r\nBerlin;0.0\nOslo;-0.4")

      assert ChapterSeven.LogReport.verify(input_path) ==
               {:ok, "Berlin=-3.4/0.0/-1.7\nHamburg=-5.6/12.0/3.2\nOslo=-0.4/-0.4/-0.4\n"}
    after
      File.rm(input_path)
    end
  end

  test "1BRC-style implementations agree across chunk and batch boundaries" do
    input_path = temporary_path("elixir-1brc-large")

    try do
      # About 700 KB: several 64 KB reads and three 25,000-row parallel batches.
      ChapterSeven.LogReport.write_fixture(input_path, 60_000)
      assert {:ok, report} = ChapterSeven.LogReport.verify(input_path)
      assert length(String.split(report, "\n", trim: true)) == 12
    after
      File.rm(input_path)
    end
  end

  test "1BRC-style optimized parsers reject records outside the one-decimal format" do
    input_path = temporary_path("elixir-1brc-malformed")

    try do
      for line <- ["Oslo;5", "Oslo;1.23", "Oslo;12.0 ", "Oslo;-", "Oslo;", "Oslo 12.0", ""] do
        File.write!(input_path, "Oslo;1.0\n" <> line <> "\n")
        output_path = input_path <> ".report"

        for implementation <- [:optimized, :chunked] do
          assert_raise ArgumentError, fn ->
            apply(ChapterSeven.LogReport, implementation, [input_path, output_path])
          end
        end
      end
    after
      File.rm(input_path)
      File.rm(input_path <> ".report")
    end
  end

  test "1BRC-style implementations agree with many stations and custom parallel settings" do
    input_path = temporary_path("elixir-1brc-stations")
    output_path = input_path <> ".report"

    try do
      ChapterSeven.LogReport.write_fixture(input_path, 20_000, stations: 413)
      assert {:ok, report} = ChapterSeven.LogReport.verify(input_path)
      assert length(String.split(report, "\n", trim: true)) == 413

      ChapterSeven.LogReport.parallel(input_path, output_path,
        batch_size: 1_000,
        max_concurrency: 2
      )

      assert File.read!(output_path) == report
    after
      File.rm(input_path)
      File.rm(output_path)
    end
  end

  test "1BRC-style fixture supports an empty input" do
    input_path = temporary_path("elixir-1brc-empty")

    try do
      ChapterSeven.LogReport.write_fixture(input_path, 0)
      assert {:ok, report} = ChapterSeven.LogReport.verify(input_path)
      assert report == ""

      ChapterSeven.LogReport.write_fixture(input_path, 0, stations: 0)
      assert File.read!(input_path) == ""
    after
      File.rm(input_path)
    end
  end

  test "1BRC-style fixture rejects non-positive stations only when records are requested" do
    input_path = temporary_path("elixir-1brc-no-stations")

    for stations <- [0, -1] do
      assert_raise ArgumentError,
                   "stations must be a positive integer when count is greater than zero, got: #{stations}",
                   fn ->
                     ChapterSeven.LogReport.write_fixture(input_path, 1, stations: stations)
                   end
    end
  end

  defp temporary_path(prefix) do
    name = "#{prefix}-#{System.unique_integer([:positive])}"
    Path.join(System.tmp_dir!(), name)
  end
end
