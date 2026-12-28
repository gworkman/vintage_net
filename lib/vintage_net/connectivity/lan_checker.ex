# SPDX-FileCopyrightText: 2021 Frank Hunleth
#
# SPDX-License-Identifier: Apache-2.0
#
defmodule VintageNet.Connectivity.LANChecker do
  @moduledoc """
  This GenServer monitors a network interface for LAN connectivity

  Currently LAN connectivity simply looks to see if it's possible to
  send a packet on the interface. This means that the interface is up and
  has an IP address. The packet might or might not get to the
  desired destination on the LAN, but it won't obviously fail.

  This is an alternative to the InternetConnectivityChecker that
  actively monitors reachability to a host.
  """

  use GenServer

  alias VintageNet.Connectivity.Inspector
  alias VintageNet.RouteManager

  @doc """
  Start the connectivity checker GenServer
  """
  @spec start_link(VintageNet.ifname()) :: GenServer.on_start()
  def start_link(ifname) do
    GenServer.start_link(__MODULE__, ifname)
  end

  @impl GenServer
  def init(ifname) do
    state = %{ifname: ifname}
    {:ok, state, {:continue, :continue}}
  end

  @impl GenServer
  def handle_continue(:continue, %{ifname: ifname} = state) do
    VintageNet.subscribe(["interface", ifname, "lower_up"])
    VintageNet.subscribe(["interface", ifname, "addresses"])
    report_connectivity(ifname)

    {:noreply, state}
  end

  @impl GenServer
  def handle_info(
        {VintageNet, ["interface", ifname, property], _old_value, _new_value, _meta},
        %{ifname: ifname} = state
      )
      when property in ["lower_up", "addresses"] do
    report_connectivity(ifname)
    {:noreply, state}
  end

  defp report_connectivity(ifname) do
    if Inspector.ready?(ifname) do
      RouteManager.set_connection_status(ifname, :lan, "ifup")
    else
      RouteManager.set_connection_status(ifname, :disconnected, "ifdown")
    end
  end
end
