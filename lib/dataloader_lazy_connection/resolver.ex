defmodule DataloaderLazyConnection.Resolver do
  @moduledoc """
  Dataloader-backed connection resolver with lazy field detection.

  Only loads edges batch when `edges` or `pageInfo` field is requested.
  Only loads count batch when `count` field is requested.

  ## Usage

      def list_relationships(user, args, res) do
        batch_key = {:many, Relationship, query_fun: {...}}
        item_key = [user_id: user.id]

        DataloaderLazyConnection.Connection.extract_loader_from_resolution(res)
        |> DataloaderLazyConnection.Resolver.run_connection(GenericEcto, batch_key, item_key, res,
             parent: user
           )
      end

  ## Count Configuration

  By default, count uses the same source and batch_key as edges, with a derived
  item_key following the `{{:field, :count}, value}` convention.

  For custom count queries, pass the `:count` option:

      DataloaderLazyConnection.Resolver.run_connection(loader, source, batch_key, item_key, res,
        parent: user,
        count: [
          source: GenericKv,
          batch_key: {:kv, %{query_fun: ...}},
          item_key: user.id
        ]
      )
  """

  import Absinthe.Resolution.Helpers, only: [on_load: 2]

  alias DataloaderLazyConnection.Connection

  @doc """
  Builds a connection with lazy edge/count loading via Dataloader.

  Inspects the GraphQL resolution to determine which fields are requested,
  then conditionally loads edges and/or count.

  ## Parameters

  - `loader` - Dataloader struct
  - `source` - Dataloader source (e.g., GenericEcto)
  - `batch_key` - Batch key for edges query
  - `item_key` - Item key for edges query
  - `resolution` - Absinthe resolution struct
  - `opts` - Options:
    - `:parent` - Parent record (required)
    - `:args` - Pagination args for connection building
    - `:count` - Count configuration (optional):
      - `:source` - Dataloader source for count (defaults to edges source)
      - `:batch_key` - Batch key for count (defaults to edges batch_key)
      - `:item_key` - Item key for count (defaults to derived from edges item_key)

  ## Returns

  Absinthe middleware tuple for deferred resolution via `on_load`.
  """
  def run_connection(loader, source, batch_key, item_key, resolution, opts \\ []) do
    edges_requested? = DataloaderLazyConnection.field_requested?(resolution, "edges")
    count_requested? = DataloaderLazyConnection.field_requested?(resolution, "count")
    page_info_requested? = DataloaderLazyConnection.field_requested?(resolution, "pageInfo")

    need_edges? = edges_requested? or page_info_requested?
    need_count? = count_requested?

    {count_source, count_batch_key, count_item_key} =
      resolve_count_config(source, batch_key, item_key, opts)

    args = extract_args_from_opts(opts)

    loader
    |> maybe_load(need_edges?, source, batch_key, item_key)
    |> maybe_load(need_count?, count_source, count_batch_key, count_item_key)
    |> on_load(fn loaded_loader ->
      build_result(
        loaded_loader,
        %{source: source, batch_key: batch_key, item_key: item_key},
        %{source: count_source, batch_key: count_batch_key, item_key: count_item_key},
        need_edges?,
        need_count?,
        args,
        opts
      )
    end)
  end

  @doc """
  Resolves count configuration from options, applying defaults.

  ## Returns

  Tuple of `{count_source, count_batch_key, count_item_key}`.
  """
  def resolve_count_config(source, batch_key, item_key, opts) do
    count_opts = Keyword.get(opts, :count, [])

    count_source = Keyword.get(count_opts, :source, source)
    count_batch_key = Keyword.get(count_opts, :batch_key, batch_key)

    count_item_key =
      Keyword.get_lazy(count_opts, :item_key, fn ->
        derive_count_item_key(item_key)
      end)

    {count_source, count_batch_key, count_item_key}
  end

  @doc """
  Derives count item key from edges item key.

  Transforms `[user_id: id]` to `[{{:user_id, :count}, id}]` following
  the Dataloader convention for count queries.

  ## Examples

      iex> Resolver.derive_count_item_key([user_id: "abc"])
      [{{:user_id, :count}, "abc"}]

      iex> Resolver.derive_count_item_key("simple-id")
      "simple-id"
  """
  def derive_count_item_key(item_key) when is_list(item_key) do
    Enum.map(item_key, fn {field, value} ->
      {{field, :count}, value}
    end)
  end

  def derive_count_item_key(item_key), do: item_key

  # Private functions

  defp maybe_load(loader, false, _source, _batch_key, _item_key), do: loader

  defp maybe_load(loader, true, source, batch_key, item_key) do
    Dataloader.load(loader, source, batch_key, item_key)
  end

  defp build_result(
         loader,
         edges_config,
         count_config,
         need_edges?,
         need_count?,
         args,
         opts
       ) do
    edges_records =
      if need_edges? do
        Dataloader.get(loader, edges_config.source, edges_config.batch_key, edges_config.item_key)
      else
        []
      end

    count =
      if need_count? do
        raw_count =
          Dataloader.get(
            loader,
            count_config.source,
            count_config.batch_key,
            count_config.item_key
          )

        case raw_count do
          [single_count] when is_integer(single_count) -> single_count
          single_count when is_integer(single_count) -> single_count
          _ -> raw_count
        end
      else
        nil
      end

    Connection.build_connection(edges_records, count, args, opts)
  end

  defp extract_args_from_opts(opts) do
    Keyword.get(opts, :args, %{})
  end
end
