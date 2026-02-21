defmodule DataloaderLazyConnection.DataCase do
  @moduledoc false

  use ExUnit.CaseTemplate

  alias DataloaderLazyConnection.TestRepo
  alias Ecto.Adapters.SQL.Sandbox

  using do
    quote do
      alias DataloaderLazyConnection.TestRepo
      alias DataloaderLazyConnection.TestSchemas.Author
      alias DataloaderLazyConnection.TestSchemas.Comment
      alias DataloaderLazyConnection.TestSchemas.Post

      import Ecto
      import Ecto.Query
    end
  end

  setup tags do
    pid = Sandbox.start_owner!(TestRepo, shared: not tags[:async])
    on_exit(fn -> Sandbox.stop_owner(pid) end)
    :ok
  end
end
