defmodule DataloaderLazyConnection.Arguments do
  @moduledoc """
  Pagination argument helpers for GraphQL connections.

  Transforms Relay-style cursor arguments into limit/offset
  for Ecto queries, and splits args for edges vs count queries.
  """

  alias Absinthe.Relay.Connection

  @pagination_keys [:first, :last, :after, :before, :limit, :offset]

  @doc """
  Adds query pagination (limit/offset) from Relay-style arguments.

  Transforms `first`/`after` or `last`/`before` into `limit`/`offset`.
  Adds +1 to limit for has_next_page/has_previous_page detection,
  matching the behavior of `Absinthe.Relay.Connection.from_query/4`.

  ## Examples

      iex> Arguments.add_query_pagination(%{first: 10})
      {:ok, %{first: 10, limit: 11, offset: 0}}
  """
  def add_query_pagination(args) do
    with {:ok, offset, limit} <- Connection.offset_and_limit_for_query(args, []) do
      {:ok, Map.merge(args, %{offset: offset, limit: limit + 1})}
    end
  end

  @doc """
  Removes pagination keys from arguments map.

  Useful for count queries where pagination doesn't apply.

  ## Examples

      iex> Arguments.remove_pagination_keys(%{first: 10, name: "test"})
      {:ok, %{name: "test"}}
  """
  def remove_pagination_keys(args) when is_map(args) do
    {:ok, Map.drop(args, @pagination_keys)}
  end

  @doc """
  Prepares connection arguments for both edges and count queries.

  Returns a map with:
  - `:edges` - Args with pagination (limit/offset added)
  - `:count` - Args without pagination keys (for count queries)

  ## Examples

      iex> Arguments.prepare_connection_args(%{first: 10, name: "test"})
      {:ok, %{edges: %{first: 10, name: "test", limit: 11, offset: 0}, count: %{name: "test"}}}
  """
  def prepare_connection_args(args) do
    with {:ok, edges_args} <- add_query_pagination(args),
         {:ok, count_args} <- remove_pagination_keys(edges_args) do
      {:ok, %{edges: edges_args, count: count_args}}
    end
  end
end
