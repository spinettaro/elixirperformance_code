# Elixir High Performance - Companion Code

This Mix project contains the runnable examples and benchmarks for the
[Elixir High Performance book](https://github.com/spinettaro/elixirhighperformance).
The examples are organized by chapter under `lib/`.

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

Start the project shell with `iex -S mix`, then run the benchmark for the
chapter you are reading:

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
```

The file-processing examples need a readable file path. The concurrency,
iodata, lookup, and log-report benchmarks build their own sample inputs.
Some benchmarks run for several seconds and print environment and memory
details; check the function being run before starting a long comparison.

## Project layout

| Directory | Examples |
|---|---|
| `lib/chapter_one` | Profiling and Fibonacci |
| `lib/chapter_two` | Lists, lookup, ETS, and `:persistent_term` |
| `lib/chapter_three` | Lazy processing and file streaming |
| `lib/chapter_four` | Bounded concurrency |
| `lib/chapter_five` | Binary and iodata output |
| `lib/chapter_six` | End-to-end log-counting case study |
| `test` | Focused correctness and lifecycle tests |

The book repository contains the Markua manuscript and chapter order. If this
code repository remains private, readers will need access to it to run the
examples directly.
