defmodule DataloaderLazyConnection.Connection do
  @moduledoc """
  Generic Dataloader connection builder.

  Provides utilities for building Relay-style connections from Dataloader results,
  and extracting the Dataloader struct from Absinthe resolutions.
  """

  alias Absinthe.Relay.Connection

  @doc """
  Extracts the Dataloader loader from an Absinthe resolution struct.

  ## Examples

      iex> Connection.extract_loader_from_resolution(%{context: %{loader: loader}})
      loader
  """
  def extract_loader_from_resolution(%{context: %{loader: loader}}), do: loader

  def extract_loader_from_resolution(_),
    do: raise("loader not found in Absinthe.Resolution struct")

  @doc """
  Builds a connection struct from records and optional count.

  ## Parameters

  - `records` - List of records (with +1 for pagination detection)
  - `count` - Optional total count (nil if not requested)
  - `args` - Pagination arguments with `:limit` and `:offset`
  - `opts` - Options:
    - `:parent` - Parent record to attach to connection

  ## Returns

  `{:ok, connection}` with edges, page_info, parent, args, and optional count.
  """
  def build_connection(records, count, args, opts) when is_list(records) do
    offset = Map.get(args, :offset, 0)
    limit = Map.get(args, :limit, length(records)) - 1

    connection_opts = [
      has_previous_page: offset > 0,
      has_next_page: length(records) > limit
    ]

    slice = Enum.take(records, limit)

    {:ok, %{} = connection} = Connection.from_slice(slice, offset, connection_opts)

    updated_connection =
      connection
      |> Map.put(:parent, Keyword.get(opts, :parent))
      |> Map.put(:args, args)
      |> Map.put(:count, count)

    {:ok, updated_connection}
  end
end
