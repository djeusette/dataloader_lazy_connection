{:ok, _} = DataloaderLazyConnection.TestRepo.start_link()
Ecto.Adapters.SQL.Sandbox.mode(DataloaderLazyConnection.TestRepo, :manual)

ExUnit.start()
