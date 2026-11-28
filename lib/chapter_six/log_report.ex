defmodule ChapterSix.LogReport do
  @error_marker " severity=ERROR "

  def sample_logs(count \\ 100_000)

  def sample_logs(0), do: []

  def sample_logs(count) when is_integer(count) and count > 0 do
    Enum.map(1..count, fn id ->
      severity = if rem(id, 10) == 0, do: "ERROR", else: "INFO"
      "request=#{id} severity=#{severity} duration_ms=#{rem(id, 250)}"
    end)
  end

  def count_errors_baseline(logs) do
    logs
    |> Enum.map(&String.split/1)
    |> Enum.filter(fn fields -> Enum.member?(fields, "severity=ERROR") end)
    |> length()
  end

  def count_errors_single_pass(logs) do
    Enum.count(logs, fn log -> :binary.match(log, @error_marker) != :nomatch end)
  end

  def benchmark do
    logs = sample_logs()
    expected_errors = div(length(logs), 10)
    baseline_result = count_errors_baseline(logs)
    optimized_result = count_errors_single_pass(logs)

    if baseline_result != expected_errors or optimized_result != expected_errors do
      raise "log counters returned unexpected results"
    end

    IO.inspect(%{
      records: length(logs),
      error_records: expected_errors,
      target: "same result with lower runtime and allocation"
    })

    Benchee.run(
      %{
        "split and filter" => fn -> count_errors_baseline(logs) end,
        "single-pass count" => fn -> count_errors_single_pass(logs) end
      },
      time: 5,
      memory_time: 2,
      profile_after: true
    )
  end
end
