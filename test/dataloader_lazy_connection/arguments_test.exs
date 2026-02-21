defmodule DataloaderLazyConnection.ArgumentsTest do
  use ExUnit.Case, async: true

  alias DataloaderLazyConnection.Arguments

  describe "add_query_pagination/1" do
    test "adds limit and offset from first argument" do
      args = %{first: 10}
      assert {:ok, %{limit: 11, offset: 0}} = Arguments.add_query_pagination(args)
    end

    test "adds +1 to limit for has_next_page detection" do
      args = %{first: 5}
      {:ok, result} = Arguments.add_query_pagination(args)
      # limit is first + 1 to detect if there are more items
      assert result.limit == 6
    end

    test "preserves existing args alongside pagination" do
      args = %{first: 10, name: "test", status: :active}
      {:ok, result} = Arguments.add_query_pagination(args)
      assert result.name == "test"
      assert result.status == :active
      assert result.limit == 11
      assert result.offset == 0
    end

    test "returns error when last used without before cursor" do
      args = %{last: 5}
      assert {:error, _} = Arguments.add_query_pagination(args)
    end

    test "returns error when neither first nor last provided" do
      args = %{}
      assert {:error, _} = Arguments.add_query_pagination(args)
    end

    test "decodes after cursor to calculate correct offset" do
      cursor = Base.encode64("arrayconnection:19")
      args = %{first: 20, after: cursor}

      assert {:ok, result} = Arguments.add_query_pagination(args)
      assert result.offset == 20
      assert result.limit == 21
    end

    test "returns error for invalid after cursor" do
      args = %{first: 20, after: "invalid_cursor"}
      assert {:error, _} = Arguments.add_query_pagination(args)
    end

    test "decodes before cursor for backward pagination" do
      cursor = Base.encode64("arrayconnection:29")
      args = %{last: 10, before: cursor}

      assert {:ok, result} = Arguments.add_query_pagination(args)
      assert result.offset == 19
      assert result.limit == 11
    end

    test "before cursor with small position caps offset at 0" do
      cursor = Base.encode64("arrayconnection:5")
      args = %{last: 10, before: cursor}

      assert {:ok, result} = Arguments.add_query_pagination(args)
      assert result.offset == 0
      assert result.limit == 6
    end

    test "returns error for invalid before cursor" do
      args = %{last: 10, before: "invalid_cursor"}
      assert {:error, _} = Arguments.add_query_pagination(args)
    end
  end

  describe "remove_pagination_keys/1" do
    test "removes limit, offset, first, last, after, before keys" do
      args = %{
        first: 10,
        after: "cursor",
        limit: 11,
        offset: 0,
        name: "test"
      }

      assert {:ok, %{name: "test"}} = Arguments.remove_pagination_keys(args)
    end

    test "returns empty map when only pagination keys present" do
      args = %{first: 10, last: 5}
      assert {:ok, %{}} = Arguments.remove_pagination_keys(args)
    end

    test "returns unchanged map when no pagination keys present" do
      args = %{name: "test", status: :active}
      assert {:ok, ^args} = Arguments.remove_pagination_keys(args)
    end
  end

  describe "prepare_connection_args/1" do
    test "returns both edges and count args" do
      args = %{first: 10, name: "test"}

      assert {:ok, %{edges: edges_args, count: count_args}} =
               Arguments.prepare_connection_args(args)

      assert edges_args.limit == 11
      assert edges_args.offset == 0
      assert edges_args.first == 10
      assert edges_args.name == "test"

      assert count_args == %{name: "test"}
    end

    test "returns error when pagination args missing" do
      args = %{name: "test"}
      assert {:error, _} = Arguments.prepare_connection_args(args)
    end

    test "works with last and before arguments" do
      cursor = Base.encode64("arrayconnection:20")
      args = %{last: 5, before: cursor, filter: "active"}

      assert {:ok, %{edges: edges_args, count: count_args}} =
               Arguments.prepare_connection_args(args)

      assert edges_args.limit == 6
      assert edges_args.offset == 15
      assert count_args == %{filter: "active"}
    end
  end
end
