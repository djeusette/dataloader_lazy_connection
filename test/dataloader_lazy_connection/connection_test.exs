defmodule DataloaderLazyConnection.ConnectionTest do
  use ExUnit.Case, async: true

  alias DataloaderLazyConnection.Connection

  describe "build_connection/4" do
    test "builds connection from records list" do
      records = [%{id: 1}, %{id: 2}, %{id: 3}]
      args = %{limit: 3, offset: 0}
      opts = [parent: %{id: "parent-1"}]

      {:ok, connection} = Connection.build_connection(records, nil, args, opts)

      # limit is 3 so actual page size is 2 (limit - 1), 3 records means has_next_page
      assert length(connection.edges) == 2
      assert connection.page_info.has_next_page == true
      assert connection.page_info.has_previous_page == false
      assert connection.parent == %{id: "parent-1"}
      assert connection.args == args
    end

    test "includes count when provided" do
      records = [%{id: 1}]
      args = %{limit: 2, offset: 0}

      {:ok, connection} = Connection.build_connection(records, 42, args, [])

      assert connection.count == 42
    end

    test "sets count to nil when not provided" do
      records = [%{id: 1}]
      args = %{limit: 2, offset: 0}

      {:ok, connection} = Connection.build_connection(records, nil, args, [])

      assert connection.count == nil
    end

    test "detects has_previous_page when offset > 0" do
      records = [%{id: 1}]
      args = %{limit: 2, offset: 5}

      {:ok, connection} = Connection.build_connection(records, nil, args, [])

      assert connection.page_info.has_previous_page == true
    end

    test "handles empty records list" do
      records = []
      args = %{limit: 11, offset: 0}

      {:ok, connection} = Connection.build_connection(records, 0, args, [])

      assert connection.edges == []
      assert connection.page_info.has_next_page == false
      assert connection.count == 0
    end

    test "defaults limit from records length when not in args" do
      records = [%{id: 1}, %{id: 2}]
      args = %{offset: 0}

      {:ok, connection} = Connection.build_connection(records, nil, args, [])

      # limit defaults to length(records), so limit - 1 = 1
      assert length(connection.edges) == 1
    end
  end

  describe "extract_loader_from_resolution/1" do
    test "extracts loader from resolution context" do
      loader = %Dataloader{}
      resolution = %{context: %{loader: loader}}

      assert ^loader = Connection.extract_loader_from_resolution(resolution)
    end

    test "raises when loader not in context" do
      resolution = %{context: %{}}

      assert_raise RuntimeError, ~r/loader not found/, fn ->
        Connection.extract_loader_from_resolution(resolution)
      end
    end

    test "raises when context is missing" do
      resolution = %{}

      assert_raise RuntimeError, ~r/loader not found/, fn ->
        Connection.extract_loader_from_resolution(resolution)
      end
    end
  end
end
