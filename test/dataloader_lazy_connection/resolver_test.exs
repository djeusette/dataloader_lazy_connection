defmodule DataloaderLazyConnection.ResolverTest do
  use ExUnit.Case, async: true

  alias DataloaderLazyConnection.Resolver

  describe "derive_count_item_key/1" do
    test "transforms keyword list to count format" do
      item_key = [user_id: "abc-123"]

      result = Resolver.derive_count_item_key(item_key)

      assert result == [{{:user_id, :count}, "abc-123"}]
    end

    test "handles multiple keys" do
      item_key = [user_id: "abc", thread_id: "def"]

      result = Resolver.derive_count_item_key(item_key)

      assert result == [{{:user_id, :count}, "abc"}, {{:thread_id, :count}, "def"}]
    end

    test "passes through non-list item keys unchanged" do
      item_key = "simple-id"

      result = Resolver.derive_count_item_key(item_key)

      assert result == "simple-id"
    end

    test "handles integer values" do
      item_key = [post_id: 42]

      result = Resolver.derive_count_item_key(item_key)

      assert result == [{{:post_id, :count}, 42}]
    end
  end

  describe "resolve_count_config/4" do
    test "uses defaults when no count opts provided" do
      source = :default_source
      batch_key = {:many, Schema, []}
      item_key = [user_id: "123"]

      {count_source, count_batch_key, count_item_key} =
        Resolver.resolve_count_config(source, batch_key, item_key, [])

      assert count_source == :default_source
      assert count_batch_key == {:many, Schema, []}
      assert count_item_key == [{{:user_id, :count}, "123"}]
    end

    test "uses custom source when specified" do
      {count_source, _, _} =
        Resolver.resolve_count_config(
          :edges_source,
          {:many, Schema, []},
          [id: "1"],
          count: [source: :custom_source]
        )

      assert count_source == :custom_source
    end

    test "uses custom batch_key when specified" do
      custom_batch_key = {:many, OtherSchema, query_fun: {&Function.identity/1, %{}}}

      {_, count_batch_key, _} =
        Resolver.resolve_count_config(
          :source,
          {:many, Schema, []},
          [id: "1"],
          count: [batch_key: custom_batch_key]
        )

      assert count_batch_key == custom_batch_key
    end

    test "uses custom item_key when specified" do
      {_, _, count_item_key} =
        Resolver.resolve_count_config(
          :source,
          {:many, Schema, []},
          [id: "1"],
          count: [item_key: "custom-key"]
        )

      assert count_item_key == "custom-key"
    end

    test "allows overriding all count config at once" do
      {source, batch_key, item_key} =
        Resolver.resolve_count_config(
          :edges_source,
          {:many, EdgesSchema, []},
          [id: "edges"],
          count: [
            source: :count_source,
            batch_key: {:many, CountSchema, []},
            item_key: "count-item"
          ]
        )

      assert source == :count_source
      assert batch_key == {:many, CountSchema, []}
      assert item_key == "count-item"
    end
  end

  describe "run_connection/6" do
    test "returns middleware tuple for on_load processing" do
      loader = Dataloader.new()
      source = :test_source
      batch_key = {:many, TestSchema, []}
      item_key = [user_id: "123"]

      # When neither edges nor count are requested, no load calls
      resolution = %{
        definition: %{
          selections: [%{name: "__typename"}]
        }
      }

      result =
        Resolver.run_connection(
          loader,
          source,
          batch_key,
          item_key,
          resolution,
          parent: %{id: "parent"}
        )

      assert {:middleware, Absinthe.Middleware.Dataloader, _} = result
    end
  end
end
