# Elixir High Performance - Companion Code

This Mix project contains the runnable examples and benchmarks for the
[Elixir High Performance book](https://leanpub.com/elixirhighperformance).
It contains code for the book sections with runnable examples; the
Introduction, Prerequisites, and Appendices do not need companion code.

The numbered code groups under `lib/` follow the book's technical chapter
sequence. Introduction, Prerequisites, and Appendices are not code groups.
Use the map below to find the examples for the chapter you are reading.

## Requirements

* Elixir `~> 1.15`
* Erlang/OTP compatible with your Elixir installation

## Get started

From the project root:

```sh
mix deps.get
mix test
iex -S mix
```

Benchee is included in the development and test environments. Benchmark
results depend on the machine, Elixir, and Erlang/OTP versions; use them to
compare equivalent workloads, not as portable performance guarantees.

## Run the examples

Start the project shell with `iex -S mix`, then run a benchmark for a
code-bearing section. These are selected entry points; not every book
section has a benchmark:

```elixir
ChapterOne.Benchmark.benchmarking_fibonacci()
ChapterTwo.Lists.Benchmark.concatenation()
ChapterTwo.Lookup.Benchmark.mapset_vs_list()
ChapterTwo.Lookup.Benchmark.mapset_vs_list_with_creation()
ChapterThree.Lookup.Benchmark.mapset_vs_list_vs_ets()
ChapterFour.FileProcessing.benchmark_events("path/to/an/events.log")
ChapterFour.FileProcessing.memory_usage("path/to/a/file")
ChapterFive.Concurrency.benchmark(
  1..10_000,
  fn value -> :crypto.hash(:sha256, Integer.to_string(value)) end,
  max_concurrency: System.schedulers_online()
)
ChapterSix.Iodata.benchmark()
ChapterSeven.LogReport.benchmark()
ChapterSeven.LogReport.benchmark(1_000_000)
ChapterSeven.LogReport.benchmark(1_000_000, stations: 413)
ChapterSeven.LogReport.benchmark_parallel(1_000_000)
ChapterSeven.LogReport.profile(:baseline)
```

The file-processing examples need a readable `event_name,non_negative_bytes`
file, with one record per line. The concurrency, iodata, lookup, and
1BRC-style benchmarks build their own sample inputs.
Some benchmarks run for several seconds and print environment and memory
details; check the function being run before starting a long comparison.

## Book-to-code map

| Book section, in reading order | Companion code |
|---|---|
| Introduction | No code; introduces the book's goals |
| Prerequisites | No code; explains requirements and setup |
| Performance fundamentals | `lib/chapter_one` — profiling and Fibonacci |
| Working effectively with Elixir Data Structures | `lib/chapter_two` — list examples and list, MapSet, and map membership benchmarks |
| Lookup Storage: Choosing for Access, Updates, and Lifetime | `lib/chapter_three` — lookup, ETS, and `:persistent_term` examples |
| Streaming Data and Memory Efficiency | `lib/chapter_four` — lazy pipelines and file processing |
| Concurrency and the BEAM | `lib/chapter_five` — bounded concurrency |
| Efficient binaries and iodata | `lib/chapter_six` — binary and iodata output |
| End-to-end optimization case study | `lib/chapter_seven` — 1BRC-style file, aggregation, and report workload with a baseline, profile, and three optimizations |
| Appendices | No code; reference material and checklists |

The `ChapterOne` through `ChapterSeven` module namespaces follow the code
groups and their order in the book.
`test/` contains focused correctness and lifecycle tests for the examples.
Most are collected in `test/elixirperformance_test.exs`, which checks behavior
across chapters, such as equivalent results, edge cases, and resource cleanup.
Run them with `mix test`. These tests check correctness, not benchmark speed;
use the benchmark entry points above to measure performance.

The book repository contains the Markua manuscript and chapter order.
