# Elixir High Performance - Companion Code

This Mix project contains the runnable examples and benchmarks for the
[Elixir High Performance book](https://github.com/spinettaro/elixirhighperformance).
It contains code for the book sections with runnable examples; the
Introduction, Prerequisites, and Appendices do not need companion code.

The numbered code groups under `lib/` are not the printed book chapter
numbers. A code group may support more than one book section. Use the map
below to find the examples for the chapter you are reading.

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
ChapterTwo.Lookup.Benchmark.mapset_vs_list_vs_ets()
ChapterThree.FileProcessing.benchmark_bytes("path/to/a/file")
ChapterThree.FileProcessing.memory_usage("path/to/a/file")
ChapterFour.Concurrency.benchmark(
  1..10_000,
  fn value -> :crypto.hash(:sha256, Integer.to_string(value)) end,
  max_concurrency: System.schedulers_online()
)
ChapterFive.Iodata.benchmark()
ChapterSix.LogReport.benchmark()
ChapterSix.LogReport.benchmark(50_000_000)
```

The file-processing examples need a readable file path. The concurrency, iodata, lookup, and 1BRC-style benchmarks build their own
sample inputs.
Some benchmarks run for several seconds and print environment and memory
details; check the function being run before starting a long comparison.

## Book-to-code map

| Book section, in reading order | Companion code |
|---|---|
| Introduction | No code; introduces the book's goals |
| Prerequisites | No code; explains requirements and setup |
| Performance fundamentals | `lib/chapter_one` — profiling and Fibonacci |
| Working effectively with Elixir Data Structures | `lib/chapter_two` — lists and data-structure examples |
| Lookup storage | `lib/chapter_two` — lookup, ETS, and `:persistent_term` examples |
| Streaming Data and Memory Efficiency | `lib/chapter_three` — lazy pipelines and file processing |
| Concurrency and the BEAM | `lib/chapter_four` — bounded concurrency |
| Efficient binaries and iodata | `lib/chapter_five` — binary and iodata output |
| End-to-end optimization case study | `lib/chapter_six` — 1BRC-style file, aggregation, and report workload |
| Appendices | No code; reference material and checklists |

`lib/chapter_two` intentionally supports both the data-structures and lookup
chapters. The `ChapterOne` through `ChapterSix` module namespaces follow these
code groups, not the chapter positions in the book's table of contents.
`test/` contains focused correctness and lifecycle tests for the examples.

The book repository contains the Markua manuscript and chapter order. This
companion repository is private during manuscript work and is planned to
become public when the book is published.
