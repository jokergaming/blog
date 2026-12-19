---
title: Which devices are on my home network? A small Linux script
date: 2026-12-19
description: Why does a sleeping laptop still show up? A missing row in lan-devices.sh taught me what ARP replies, cached addresses and hostnames can tell me.
tags: [Linux, Bash, Python, Networking]
---

I wanted to know how many devices were on my home network and which IP
belonged to which machine. The first time around, I ran a handful of
commands and pieced together a table. I put them in a script for next time,
ran it, and promptly lost a device. Where did that row go?

Here's what the script prints now. I used made-up addresses and names for
this run. The script prints its labels in Chinese.

```text
接口 eth0  本机 192.0.2.10  共 4 条记录
IP          MAC                厂商      来源与线索
----------  -----------------  --------  ----------------------------------------
192.0.2.1   02:00:00:00:00:01  本地管理  ARP 应答；默认网关；Demo Gateway；TCP 80
192.0.2.10  02:00:00:00:00:10  本地管理  本机
192.0.2.20  02:00:00:00:00:20  本地管理  ARP 应答；TCP 445；主机名 demo-nas
192.0.2.30  02:00:00:00:00:30  本地管理  邻居缓存 STALE
```

[Download lan-devices.sh](/blog/scripts/lan-devices.sh) ·
[Read the source on GitHub](https://github.com/jokergaming/blog/blob/main/public/scripts/lan-devices.sh)

## Four rows, but how many devices are online?

`.10` is the machine running the script (`本机`). Both `.1` and `.20`
answered an ARP request (`ARP 应答`). For `.30`, all I have is an entry in
this computer's neighbor cache (`邻居缓存`).

Here's how to see what Linux remembers.

```bash
ip -4 neigh
```

If I connect to a laptop on the same LAN, my computer remembers its IP and
MAC address for a while. That entry can stick around after I close the lid
and the laptop goes to sleep. `STALE` means Linux hasn't confirmed recently
that the neighbor is reachable. The laptop could just as easily be awake
while I haven't talked to it in a while.

To ask again, I first need to pick a network interface.

```bash
ip -4 route show default
```

Suppose the first line reads `default via 192.0.2.1 dev eth0`. My gateway
is `192.0.2.1` and my interface is `eth0`. Substitute your own interface
name below. Only run these commands on a LAN you manage or have permission
to check.

```bash
IFACE=eth0
ip -4 -o addr show dev "$IFACE"
ip link show "$IFACE"
arp-scan --localnet --interface="$IFACE" --plain
```

The two `ip` commands give me my own IPv4 and MAC addresses. The last
command uses the interface address and netmask to work out which IPs to
ask about. For each one it asks, “Who has this IP?” Each ARP reply gives
me an IP and a MAC.

The script combines all three sources. That's why the first line counts
**four records**. Calling all four devices online would be a guess about
`.30`.

## How a space cost me a row

I could still see the missing IP in the neighbor table. I tried feeding
two lines to the parser on their own. You can reproduce the problem
offline.

```bash
printf '192.0.2.20\t02:00:00:00:00:20\n192.0.2.30 02:00:00:00:00:30\n' |
  awk -F '\t' '{print NF}'
```

`NF` is the number of fields `awk` found. It prints two for the first line
and one for the second.

Look closely at the gap after each IP. The first line has a tab (`\t`),
just like the output from `arp-scan`. The row I added from the neighbor
table had a space. Splitting on tabs alone left the second row without a
MAC field, so the parser dropped it.

Remove `-F '\t'` and try again. Both lines have two fields. The script uses
the default field splitting in `awk` and `line.split()` in Python. Both
handle tabs and spaces.

I found another wrinkle while preparing the script for this post. Compare
the output with and without an interface filter.

```text
$ ip -4 neigh
192.0.2.30 dev eth0 lladdr 02:00:00:00:00:30 STALE

$ ip -4 neigh show dev eth0
192.0.2.30 lladdr 02:00:00:00:00:30 STALE
```

Without `dev eth0` in the output, the MAC moves from field five to field
three. The downloadable script uses the second format.

```bash
ip -4 neigh show dev "$IFACE" |
  awk '$2 == "lladdr" && $NF != "FAILED" {print $1, $3, $NF}'
```

## Two rows for one IP. Which one do I keep?

If `.20` changed network adapters and the cache still has the old MAC,
I'd trust the fresh reply. Bash saves each command's output to a separate
temporary file. Python reads the local machine first, then fresh ARP
replies, then cached entries. This line keeps the first entry for each IP.

```python
hosts.setdefault(parts[0], (parts[1].lower(), label))
```

`parts[0]` holds the IP, `parts[1]` holds the MAC, and `label` says where
the row came from. An old cache entry can't overwrite a fresh reply.
Bash removes the temporary directory on exit.

## Which IP belongs to my file server?

The most useful clue in the row for `.20` is the name at the end,
`demo-nas`. Here's where it comes from.

```bash
timeout 6 avahi-browse -art --parsable
```

Some devices advertise their names and services over mDNS. If Avahi
resolves `demo-nas.local` to `192.0.2.20` on the selected interface, the
script strips `.local` and adds `demo-nas` to that row. It waits up to six
seconds and leaves out any names it couldn't find.

TCP port 445 is common for file sharing. Seeing that next to a name
containing `nas`, I'd check my file server first. Jumping straight to
Windows on the strength of port 445 would be risky. Samba on Linux uses
it too.

The script checks two more things.

- **Adapter vendor (厂商)**. It looks up the first three bytes of the MAC
  in Nmap's vendor file. All the sample addresses start with `02`, so
  they're locally administered (`本地管理`). Phones using private addresses
  and virtual machines can both do this. I can't reliably infer a brand.
- **Gateway page title**. The script uses `curl` to fetch the default
  gateway's HTTP home page and reads its `<title>` without logging in.
  If that fails, the row still says default gateway (`默认网关`).

## Why did so many devices seem to be running DNS?

On my first pass, I could connect to port 53 on several unrelated devices.
It looked as if I had DNS servers all over the house.

It turned out that my computer's DNS traffic was being redirected.
Connections to different IPs could end up at the same service. That made
port 53 useless for telling devices apart, so I dropped it.

These are the TCP ports I kept.

| Port | Common use |
| --- | --- |
| 22 | SSH |
| 80, 8080 | Web pages or admin panels |
| 445 | SMB file sharing |
| 62078 | Apple device syncing |

A proxy also affected my Nmap results, so I switched the connection check
to Bash's `/dev/tcp`. The script only tries addresses that answered ARP
this time. It waits up to 0.4 seconds per connection and records the port
number on success. A proxy can still affect Bash connections, so I treat
these numbers as clues.

## Run it yourself

The script takes the first IPv4 default route. If you're on a VPN or have both
Ethernet and Wi-Fi connected, check which interface follows `dev` first.
Check the size of the subnet too. `--localnet` covers the whole thing.

You'll need Bash, iproute2, awk, GNU coreutils, arp-scan, Python 3.9 or
later, and `/usr/share/nmap/nmap-mac-prefixes` from the Nmap package.
Without `avahi-browse` or `curl` you'll miss names or the gateway title.

Download the script, read through it, then run it from its directory.

```bash
bash ./lan-devices.sh
```

If `arp-scan` reports a permission error, check its raw socket permissions.
If a device is missing, check that it's on the same subnet and that Wi-Fi
client isolation is off.

If I think `.30` is the laptop with the lid closed, I'd wake it up, let it
join Wi-Fi, then run the script again. I'd look for the row that changed
from a cache entry to an ARP reply and compare the IP with the one on
the laptop.

Before sharing output online, replace the IPs, MAC addresses, hostnames
and gateway title.
