defmodule DataloaderLazyConnectionTest do
  use ExUnit.Case
  doctest DataloaderLazyConnection

  test "greets the world" do
    assert DataloaderLazyConnection.hello() == :world
  end
end
