# DataloaderLazyConnection

Optimized GraphQL connection resolvers for [Absinthe](https://github.com/absinthe-graphql/absinthe) with lazy field detection and [Dataloader](https://github.com/absinthe-graphql/dataloader) integration.

Only executes the queries you need:
- **COUNT** query runs only when `count` field is requested
- **Edges** query runs only when `edges` or `pageInfo` field is requested

## Installation

Add `dataloader_lazy_connection` to your dependencies in `mix.exs`:

    def deps do
      [
        {:dataloader_lazy_connection, "~> 0.1.0"}
      ]
    end

## Setup

Create a module in your app:

    defmodule MyApp.LazyConnection do
      use DataloaderLazyConnection, repo: MyApp.Repo
    end

## Usage

### Root-Level Queries

    def list_categories(_parent, args, res) do
      Categories.list_categories(MyApp.LazyConnection.from_resolution(res), args)
    end

### Schema Count Field

    connection(node_type: :category) do
      import MyApp.LazyConnection
      lazy_count_field()
    end

### Dataloader-Backed (Parent-Child)

    def list_comments(%Post{id: post_id} = parent, args, res) do
      with {:ok, %{edges: edges_args, count: count_args}} <-
             DataloaderLazyConnection.Arguments.prepare_connection_args(args) do
        batch_key = {:many, Comment, query_fun: {&CommentsQuery.apply/2, %{filters: edges_args}}}
        item_key = [post_id: post_id]

        DataloaderLazyConnection.Connection.extract_loader_from_resolution(res)
        |> DataloaderLazyConnection.Resolver.run_connection(
          MyDataloaderSource,
          batch_key,
          item_key,
          res,
          parent: parent,
          args: edges_args
        )
      end
    end

## License

MIT
