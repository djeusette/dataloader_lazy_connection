defmodule DataloaderLazyConnection do
  @moduledoc """
  Optimized connection resolver that conditionally executes queries based on
  GraphQL field selections.

  Only executes:
  - COUNT query when `count` field is requested
  - Pagination query when `edges` field is requested

  ## Setup

  Create a module in your app that uses DataloaderLazyConnection with your repo:

      defmodule MyApp.LazyConnection do
        use DataloaderLazyConnection, repo: MyApp.Repo
      end

  This generates:
  - `MyApp.LazyConnection.from_query/5` - Runtime function for resolvers
  - `MyApp.LazyConnection.lazy_count_field/0` - Macro for schema definitions
  - `MyApp.LazyConnection.from_resolution/1` - Convenience wrapper

  ## Usage in Resolvers

      def list_categories(args, resolution) do
        Categories.list_categories(
          fn queryable, repo_fun, args, opts ->
            MyApp.LazyConnection.from_query(queryable, repo_fun, args, resolution, opts)
          end,
          args
        )
      end

  Or using the convenience wrapper:

      def list_categories(args, resolution) do
        Categories.list_categories(MyApp.LazyConnection.from_resolution(resolution), args)
      end

  ## Usage in Schemas

      connection(node_type: :category) do
        import MyApp.LazyConnection
        lazy_count_field()
      end
  """

  alias Absinthe.Relay.Connection

  @doc """
  Generates a configured `from_query/5`, `from_resolution/1`, and `lazy_count_field/0`.

  ## Options

  - `:repo` (required) - The Ecto repo module to use for queries

  ## Example

      defmodule MyApp.LazyConnection do
        use DataloaderLazyConnection, repo: MyApp.Repo
      end
  """
  defmacro __using__(opts) do
    repo = Keyword.fetch!(opts, :repo)

    quote do
      @lazy_connection_repo unquote(repo)

      @doc """
      Builds a connection from a queryable with lazy count optimization.

      See `DataloaderLazyConnection.from_query/5` for full documentation.
      """
      def from_query(queryable, repo_fun, args, resolution, opts \\ []) do
        DataloaderLazyConnection.from_query(
          queryable,
          repo_fun,
          args,
          resolution,
          Keyword.put(opts, :repo, @lazy_connection_repo)
        )
      end

      @doc """
      Returns a connection callback function pre-configured with the given resolution.

      Simplifies resolver code by eliminating the need to write the full
      anonymous function each time.

      ## Example

          def list_activities(_parent, args, res) do
            Communities.list_activities(MyApp.LazyConnection.from_resolution(res), args)
          end
      """
      def from_resolution(resolution) do
        fn queryable, repo_fun, args, opts ->
          from_query(queryable, repo_fun, args, resolution, opts)
        end
      end

      @doc """
      Adds a lazy count field to a connection type.

      The count is only computed when explicitly requested in the GraphQL query.
      This macro should be used inside a `connection` block.

      ## Example

          connection(node_type: :category) do
            import MyApp.LazyConnection
            lazy_count_field()
          end
      """
      defmacro lazy_count_field do
        repo = unquote(repo)

        quote do
          @desc "The total count of items in the connection."
          field :count, :integer do
            resolve(fn
              %{count: count}, _args, _resolution when not is_nil(count) ->
                {:ok, count}

              %{queryable: queryable}, _args, _resolution ->
                {:ok, unquote(repo).aggregate(queryable, :count, :id)}

              _, _, _ ->
                {:ok, 0}
            end)
          end
        end
      end
    end
  end

  @doc """
  Intelligent connection builder that inspects resolution to determine
  which queries to execute.

  ## Parameters

  - `queryable` - Ecto queryable (query or schema module)
  - `repo_fun` - Repository function to execute queries (typically `&Repo.all/1`)
  - `args` - Pagination arguments (first, last, after, before, etc.)
  - `resolution` - Absinthe resolution struct for field inspection
  - `opts` - Optional keyword list
    - `:repo` - Repo module for default count
    - `:count_fn` - Custom count function (overrides `:repo` for counting)

  ## Returns

  `{:ok, connection}` with edges, page_info, queryable, and optional count.
  """
  def from_query(queryable, repo_fun, args, resolution, opts \\ []) do
    edges_requested? = field_requested?(resolution, "edges")
    count_requested? = field_requested?(resolution, "count")

    case {edges_requested?, count_requested?} do
      {true, true} ->
        with {:ok, connection} <- Connection.from_query(queryable, repo_fun, args, opts) do
          count = count_records(queryable, opts)

          {:ok,
           connection
           |> Map.put(:queryable, queryable)
           |> Map.put(:count, count)}
        end

      {true, false} ->
        with {:ok, connection} <- Connection.from_query(queryable, repo_fun, args, opts) do
          {:ok, Map.put(connection, :queryable, queryable)}
        end

      {false, true} ->
        count = count_records(queryable, opts)

        {:ok,
         %{
           edges: [],
           page_info: empty_page_info(),
           queryable: queryable,
           count: count
         }}

      {false, false} ->
        if field_requested?(resolution, "pageInfo") do
          fetch_page_info(queryable, repo_fun, args, opts)
        else
          {:ok, %{edges: [], page_info: empty_page_info(), queryable: queryable}}
        end
    end
  end

  @doc """
  Checks if a specific field is present in the GraphQL query selection set.

  Correctly handles fragment spreads by using Absinthe's `Resolution.project/2`
  to flatten all selections before checking for the field.

  ## Parameters

  - `resolution` - Absinthe resolution struct
  - `field_name` - String name of the field to check

  ## Returns

  Boolean indicating if the field was requested.
  """
  def field_requested?(resolution, field_name) do
    resolution
    |> project_fields()
    |> Enum.any?(fn field -> field.name == field_name end)
  end

  defp project_fields(%{definition: %{schema_node: schema_node}} = resolution) do
    type = schema_node.type
    Absinthe.Resolution.project(resolution, type)
  rescue
    _ -> fallback_to_direct_selections(resolution)
  end

  defp project_fields(%{definition: %{selections: selections}}) do
    selections
  end

  defp project_fields(_), do: []

  defp fallback_to_direct_selections(%{definition: %{selections: selections}}), do: selections
  defp fallback_to_direct_selections(_), do: []

  defp count_records(queryable, opts) do
    case Keyword.get(opts, :count_fn) do
      nil ->
        repo = Keyword.fetch!(opts, :repo)
        repo.aggregate(queryable, :count, :id)

      count_fn ->
        count_fn.(queryable)
    end
  end

  defp fetch_page_info(queryable, repo_fun, args, opts) do
    with {:ok, connection} <- Connection.from_query(queryable, repo_fun, args, opts) do
      {:ok, Map.put(connection, :queryable, queryable)}
    end
  end

  defp empty_page_info do
    %{
      start_cursor: nil,
      end_cursor: nil,
      has_previous_page: false,
      has_next_page: false
    }
  end
end
