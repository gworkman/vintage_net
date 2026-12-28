# SPDX-FileCopyrightText: 2019 Connor Rigby
# SPDX-FileCopyrightText: 2019 Frank Hunleth
#
# SPDX-License-Identifier: Apache-2.0
#
defmodule VintageNet.Interface.Udhcpd do
  @moduledoc false

  @behaviour VintageNet.OSEventDispatcher.UdhcpdHandler
  require Logger

  @impl VintageNet.OSEventDispatcher.UdhcpdHandler
  def lease_update(ifname, lease_file) do
    case parse_leases(lease_file) do
      {:ok, leases} ->
        PropertyTable.put(VintageNet, ["interface", ifname, "dhcpd", "leases"], leases)

      {:error, _} ->
        Logger.error("#{ifname}: Failed to handle lease update from #{lease_file}")

        PropertyTable.delete_matches(VintageNet, ["interface", ifname, "dhcpd", "leases"])
    end
  end

  @doc """
  Parse the leases file from udhcpd
  """
  @spec parse_leases(Path.t()) :: {:ok, [map()]} | {:error, File.posix()}
  def parse_leases(path) do
    case File.read(path) do
      {:ok, <<_timestamp::8-bytes, rest::binary>>} -> do_parse_leases(rest, [])
      {:ok, _truncated} -> {:error, :einval}
      error -> error
    end
  end

  defp do_parse_leases(
         <<leasetime::32, ip1, ip2, ip3, ip4, mac::6-bytes, hostname::20-bytes, _pad::2-bytes,
           rest::binary>>,
         acc
       ) do
    lease = %{
      leasetime: leasetime,
      lease_nip: Enum.join([ip1, ip2, ip3, ip4], "."),
      lease_mac: for(<<byte <- mac>>, do: Base.encode16(<<byte>>)) |> Enum.join(":"),
      hostname: String.trim(hostname, <<0>>)
    }

    do_parse_leases(rest, [lease | acc])
  end

  defp do_parse_leases(<<>>, acc), do: {:ok, acc}
  defp do_parse_leases(_truncated, _acc), do: {:error, :einval}
end
