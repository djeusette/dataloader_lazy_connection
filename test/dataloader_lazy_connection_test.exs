defmodule DataloaderLazyConnectionTest do
  use DataloaderLazyConnection.DataCase, async: true

  import Ecto.Query

  # Module that uses the macro
  defmodule TestLazyConnection do
    @moduledoc false

    use DataloaderLazyConnection, repo: DataloaderLazyConnection.TestRepo
  end

  setup do
    author = TestRepo.insert!(%Author{name: "Author 1"})

    posts =
      for i <- 1..3 do
        TestRepo.insert!(%Post{title: "Post #{i}", author_id: author.id})
      end

    {:ok, author: author, posts: posts}
  end

  describe "field_requested?/2" do
    test "returns true when field is in selections" do
      resolution = mock_resolution(["edges", "count"])

      assert DataloaderLazyConnection.field_requested?(resolution, "edges") == true
      assert DataloaderLazyConnection.field_requested?(resolution, "count") == true
    end

    test "returns false when field is not in selections" do
      resolution = mock_resolution(["edges"])

      assert DataloaderLazyConnection.field_requested?(resolution, "count") == false
    end

    test "returns false when resolution is nil" do
      assert DataloaderLazyConnection.field_requested?(nil, "count") == false
    end

    test "returns false when resolution is empty map" do
      assert DataloaderLazyConnection.field_requested?(%{}, "count") == false
    end
  end

  describe "from_query/5 - both edges and count requested" do
    test "returns edges and count", %{posts: _posts} do
      queryable = from(p in Post, order_by: [desc: p.inserted_at])
      args = %{first: 2}
      resolution = mock_resolution(["edges", "count"])

      assert {:ok, result} =
               DataloaderLazyConnection.from_query(
                 queryable,
                 &TestRepo.all/1,
                 args,
                 resolution,
                 repo: TestRepo
               )

      assert length(result.edges) == 2
      assert result.count == 3
      assert result.page_info.has_next_page == true
      assert result.page_info.has_previous_page == false
      assert result.queryable != nil
    end
  end

  describe "from_query/5 - only edges requested" do
    test "returns edges without count", %{posts: _posts} do
      queryable = from(p in Post, order_by: [desc: p.inserted_at])
      args = %{first: 2}
      resolution = mock_resolution(["edges"])

      assert {:ok, result} =
               DataloaderLazyConnection.from_query(
                 queryable,
                 &TestRepo.all/1,
                 args,
                 resolution,
                 repo: TestRepo
               )

      assert length(result.edges) == 2
      assert result[:count] == nil
      assert result.queryable != nil
    end
  end

  describe "from_query/5 - only count requested" do
    test "returns count with empty edges", %{posts: _posts} do
      queryable = from(p in Post, order_by: [desc: p.inserted_at])
      args = %{first: 0}
      resolution = mock_resolution(["count"])

      assert {:ok, result} =
               DataloaderLazyConnection.from_query(
                 queryable,
                 &TestRepo.all/1,
                 args,
                 resolution,
                 repo: TestRepo
               )

      assert result.count == 3
      assert result.edges == []
      assert result.page_info.start_cursor == nil
      assert result.page_info.end_cursor == nil
      assert result.page_info.has_next_page == false
      assert result.page_info.has_previous_page == false
    end
  end

  describe "from_query/5 - only pageInfo requested" do
    test "executes pagination for pageInfo", %{posts: _posts} do
      queryable = from(p in Post, order_by: [desc: p.inserted_at])
      args = %{first: 2}
      resolution = mock_resolution(["pageInfo"])

      assert {:ok, result} =
               DataloaderLazyConnection.from_query(
                 queryable,
                 &TestRepo.all/1,
                 args,
                 resolution,
                 repo: TestRepo
               )

      assert length(result.edges) == 2
      assert result.page_info.has_next_page == true
      assert result[:count] == nil
    end
  end

  describe "from_query/5 - nothing requested" do
    test "returns empty shell without executing query", %{posts: _posts} do
      queryable = from(p in Post, order_by: [desc: p.inserted_at])
      args = %{first: 2}
      resolution = mock_resolution(["__typename"])

      assert {:ok, result} =
               DataloaderLazyConnection.from_query(
                 queryable,
                 &TestRepo.all/1,
                 args,
                 resolution,
                 repo: TestRepo
               )

      assert result.edges == []
      assert result.page_info.has_next_page == false
      assert result[:count] == nil
      assert result.queryable != nil
    end
  end

  describe "from_query/5 - custom count function" do
    test "uses count_fn when provided", %{posts: _posts} do
      queryable = from(p in Post, order_by: [desc: p.inserted_at])
      args = %{first: 2}
      resolution = mock_resolution(["edges", "count"])
      custom_count_fn = fn _queryable -> 999 end

      assert {:ok, result} =
               DataloaderLazyConnection.from_query(
                 queryable,
                 &TestRepo.all/1,
                 args,
                 resolution,
                 count_fn: custom_count_fn
               )

      assert result.count == 999
    end
  end

  describe "from_query/5 - cursor pagination" do
    test "paginates with after cursor", %{posts: _posts} do
      queryable = from(p in Post, order_by: [desc: p.inserted_at])
      resolution = mock_resolution(["edges"])

      {:ok, first_page} =
        DataloaderLazyConnection.from_query(
          queryable,
          &TestRepo.all/1,
          %{first: 1},
          resolution,
          repo: TestRepo
        )

      cursor = List.first(first_page.edges).cursor

      {:ok, second_page} =
        DataloaderLazyConnection.from_query(
          queryable,
          &TestRepo.all/1,
          %{first: 1, after: cursor},
          resolution,
          repo: TestRepo
        )

      assert length(second_page.edges) == 1
      assert second_page.page_info.has_previous_page == true
    end
  end

  describe "from_query/5 - empty results" do
    test "handles no records" do
      queryable = from(p in Post, order_by: [desc: p.inserted_at])
      args = %{first: 10}
      resolution = mock_resolution(["edges", "count"])

      # No posts inserted in this test
      TestRepo.delete_all(Comment)
      TestRepo.delete_all(Post)

      assert {:ok, result} =
               DataloaderLazyConnection.from_query(
                 queryable,
                 &TestRepo.all/1,
                 args,
                 resolution,
                 repo: TestRepo
               )

      assert result.edges == []
      assert result.count == 0
      assert result.page_info.has_next_page == false
    end
  end

  describe "__using__ macro" do
    test "generates from_query/5 with configured repo", %{posts: _posts} do
      queryable = from(p in Post, order_by: [desc: p.inserted_at])
      args = %{first: 2}
      resolution = mock_resolution(["edges", "count"])

      assert {:ok, result} =
               TestLazyConnection.from_query(queryable, &TestRepo.all/1, args, resolution)

      assert length(result.edges) == 2
      assert result.count == 3
    end

    test "generates from_resolution/1 convenience wrapper", %{posts: _posts} do
      resolution = mock_resolution(["edges", "count"])

      callback = TestLazyConnection.from_resolution(resolution)
      assert is_function(callback, 4)

      queryable = from(p in Post, order_by: [desc: p.inserted_at])
      assert {:ok, result} = callback.(queryable, &TestRepo.all/1, %{first: 2}, [])

      assert length(result.edges) == 2
      assert result.count == 3
    end
  end

  # Helper to create a mock resolution with specific field selections
  defp mock_resolution(field_names) do
    selections =
      Enum.map(field_names, fn name ->
        %{name: name}
      end)

    %{
      definition: %{
        selections: selections
      }
    }
  end
end
