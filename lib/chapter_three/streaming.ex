defmodule ChapterThree.Streaming do
  @delay_interval 100

  def first_delayed_orders_eager(order_ids, limit \\ 10) do
    order_ids
    |> Enum.map(&build_order/1)
    |> Enum.filter(& &1.delayed?)
    |> Enum.take(limit)
  end

  def first_delayed_orders_stream(order_ids, limit \\ 10) do
    order_ids
    |> Stream.map(&build_order/1)
    |> Stream.filter(& &1.delayed?)
    |> Enum.take(limit)
  end

  defp build_order(id) do
    %{id: id, delayed?: rem(id, @delay_interval) == 0}
  end
end
