defmodule DataloaderLazyConnection.TestRepo do
  @moduledoc false

  use Ecto.Repo,
    otp_app: :dataloader_lazy_connection,
    adapter: Ecto.Adapters.Postgres
end
