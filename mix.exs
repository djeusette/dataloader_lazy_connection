defmodule DataloaderLazyConnection.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/djeusette/dataloader_lazy_connection"

  def project do
    [
      app: :dataloader_lazy_connection,
      version: @version,
      elixir: "~> 1.14",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      package: package(),
      description: description(),
      docs: docs(),
      name: "DataloaderLazyConnection"
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:absinthe, "~> 1.7"},
      {:absinthe_relay, "~> 1.5"},
      {:dataloader, "~> 2.0"},
      {:ecto, "~> 3.10"},
      {:ecto_sql, "~> 3.10", only: :test},
      {:postgrex, ">= 0.0.0", only: :test},
      {:ex_doc, "~> 0.31", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
    ]
  end

  defp description do
    "Optimized GraphQL connection resolvers with lazy field detection for Absinthe + Dataloader"
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url},
      maintainers: ["David Jeusette"]
    ]
  end

  defp docs do
    [
      main: "DataloaderLazyConnection",
      source_url: @source_url,
      extras: ["README.md"]
    ]
  end

  defp aliases do
    [
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"]
    ]
  end
end
