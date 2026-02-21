import Config

config :dataloader_lazy_connection, DataloaderLazyConnection.TestRepo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "dataloader_lazy_connection_test",
  pool: Ecto.Adapters.SQL.Sandbox

config :dataloader_lazy_connection,
  ecto_repos: [DataloaderLazyConnection.TestRepo]

config :logger, level: :warning
