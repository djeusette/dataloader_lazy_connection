defmodule DataloaderLazyConnection.TestSchemas do
  @moduledoc false

  defmodule Author do
    @moduledoc false

    use Ecto.Schema

    import Ecto.Changeset

    schema "authors" do
      field(:name, :string)
      has_many(:posts, DataloaderLazyConnection.TestSchemas.Post)
      timestamps()
    end

    def changeset(author, attrs) do
      author
      |> cast(attrs, [:name])
      |> validate_required([:name])
    end
  end

  defmodule Post do
    @moduledoc false

    use Ecto.Schema

    import Ecto.Changeset

    schema "posts" do
      field(:title, :string)
      field(:body, :string)
      belongs_to(:author, DataloaderLazyConnection.TestSchemas.Author)
      has_many(:comments, DataloaderLazyConnection.TestSchemas.Comment)
      timestamps()
    end

    def changeset(post, attrs) do
      post
      |> cast(attrs, [:title, :body, :author_id])
      |> validate_required([:title, :author_id])
    end
  end

  defmodule Comment do
    @moduledoc false

    use Ecto.Schema

    import Ecto.Changeset

    schema "comments" do
      field(:body, :string)
      belongs_to(:post, DataloaderLazyConnection.TestSchemas.Post)
      timestamps()
    end

    def changeset(comment, attrs) do
      comment
      |> cast(attrs, [:body, :post_id])
      |> validate_required([:body, :post_id])
    end
  end
end
