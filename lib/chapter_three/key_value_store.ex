defmodule ChapterThree.KeyValueStore do
  @doc """
  Create an ETS set. The process that calls this function owns the table.
  """
  def start do
    :ets.new(:key_value_table, [:set, :protected, read_concurrency: true])
  end

  @doc """
  Retrieve a value, or nil when the key is absent.
  """
  def get(table, key) do
    case :ets.lookup(table, key) do
      [{^key, value}] -> value
      [] -> nil
    end
  end

  @doc """
  Insert or replace a value. Only the table owner can write to this protected table.
  """
  def put(table, key, value) do
    true = :ets.insert(table, {key, value})
    :ok
  end

  @doc """
  Return the table's allocated memory in bytes.
  """
  def memory_bytes(table) do
    :ets.info(table, :memory) * :erlang.system_info(:wordsize)
  end

  @doc """
  Delete the table.
  """
  def stop(table) do
    :ets.delete(table)
  end
end
