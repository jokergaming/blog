---
title: Do I need to reboot after a Linux update?
date: 2026-12-20T13:38:35+08:00
description: The reboot message I found after a late-night update was from that morning. Here’s how I check on CachyOS with check-pacman-reboot.sh, plus the commands for APT, YUM and DNF.
tags: [Linux, pacman, APT, YUM, DNF]
---

Just before midnight on November 15, I updated two packages with pacman.
Did I need to reboot? I checked the log and found this line.

```text
Reboot is recommended due to the upgrade of core system package(s).
```

My update was at 23:55. The message was from 11:05:25 that morning.
Had I rebooted in between?

```text
$ uptime -s
2026-11-15 11:06:52
```

It had. The machine booted **87 seconds** after the message appeared.

## What did I update that night?

Here’s how the day looked once I put the boot time alongside the log entries.

| Time | What happened |
| --- | --- |
| 11:03:49 | `linux-cachyos` went from `7.3.3-1` to `7.3.4-1` |
| 11:05:25 | CachyOS recommended a reboot |
| 11:06:52 | The machine booted |
| 23:55:22 | pacman upgraded `libmodplug` and `timeshift` |

I ran `uname -r` to double-check. I was already running `7.3.4-1-cachyos`,
and neither of the evening updates had triggered another warning. I could
skip the reboot.

Here’s the quick way to check by hand on CachyOS.

```bash
uptime -s
grep -F 'Reboot is recommended' /var/log/pacman.log | tail -1
```

Compare the boot time on the first line with the timestamp of the most
recent recommendation on the second. Remember to check the dates too.

## Let a script check the timestamps on CachyOS

[Download check-pacman-reboot.sh](/blog/scripts/check-pacman-reboot.sh) ·
[Read the source on GitHub](https://github.com/jokergaming/blog/blob/main/public/scripts/check-pacman-reboot.sh)

Run it from the directory where you saved it. The script only reads the
logs. It won’t reboot your machine.

```bash
bash ./check-pacman-reboot.sh
echo $?
```

The messages are in Chinese. Run `echo $?` immediately after the script
to get its exit code.

| Code | Meaning |
| --- | --- |
| `0` | No reboot recommendation found since boot |
| `1` | CachyOS recommended a reboot. The script prints the time of each message. |
| `2` | Inconclusive. Check the log and the CachyOS hook. |

I replayed a few entries from that day with a simulated boot time of
11:04. The script picked up the 11:05 warning. When I switched back to
the actual boot time of 11:06:52, the same log gave me this result.

```text
无需因本次开机后的 pacman 更新而重启。
```

That’s exit code `0`. What if I only keep the two evening entries?
Then there’s no way to tell whether I missed an earlier warning.
If the first entry is newer than the boot time, the script returns `2`.
This can happen after log rotation.

## Why might this fail on another distro with pacman?

My CachyOS install includes `cachyos-hooks`. After certain upgrades,
pacman runs a small program that decides whether to recommend a reboot.
For instance, when `btrfs-progs` gets an update, the program checks
whether I have a Btrfs filesystem mounted. That’s why I look for the
actual message in the log.

Other distros that use pacman may lack this hook. A change to the wording
could also cause the script to miss a warning. It compares local times,
so if you’ve changed time zones since boot, check the UTC offsets in the
log by hand.

## APT on Ubuntu and Debian

Look for a reboot request left by a package.

```bash
if [ -e /run/reboot-required ]; then
    echo 'A package requested a reboot'
    if [ -r /run/reboot-required.pkgs ]; then
        cat /run/reboot-required.pkgs
    fi
else
    echo 'No reboot flag found'
fi
```

Even an empty file counts. The companion `.pkgs` file, if present,
lists the packages that requested the reboot.
[Debian policy](https://www.debian.org/doc/debian-policy/ch-opersys.html#signaling-that-a-reboot-is-required)
puts the flag under `/run`, so it clears on reboot.
[Ubuntu’s unattended upgrades](https://ubuntu.com/server/docs/how-to/software/automatic-updates/#reboots)
also check for it.

Some packages don’t set the flag. If you have
[needrestart](https://manpages.debian.org/trixie/needrestart/needrestart.1.en.html)
installed, you can also check the running kernel and services.

```bash
sudo needrestart -r l
```

That last character is a lowercase `l` for list only. This won’t restart
any services. If the running kernel is older than the one you installed,
plan a reboot. If only services show up, you can handle them individually.

## YUM and DNF

Pick the command for your system.

| System | Check for a reboot recommendation |
| --- | --- |
| [YUM on RHEL 7 or CentOS 7](https://access.redhat.com/solutions/27943) with `yum-utils` | `sudo needs-restarting -r` |
| [DNF 4](https://dnf-plugins-core.readthedocs.io/en/latest/needs_restarting.html) with `dnf-plugins-core` | `sudo dnf needs-restarting -r` |
| [DNF 5](https://dnf5.readthedocs.io/en/latest/dnf5_plugins/needs_restarting.8.html) with `dnf5-plugins` | `sudo dnf5 needs-restarting` |

Run `dnf --version` if you’re unsure which one you have. Without `-r`,
DNF 4 looks for processes that need restarting. DNF 5 checks whether
the whole machine needs a reboot by default.

Read the output before you interpret `echo $?`. If the check completed,
`0` means no reboot recommended and `1` means a reboot is recommended.
A missing plugin or a permissions error can also produce a `1`.

## Does a list of services mean I should reboot?

Say I’ve updated a shared library while my web server was running. The
server may still have the old copy in memory. Restarting the services
that use the old library is usually enough to pick up the new one.
To list services, use `sudo dnf needs-restarting -s` with DNF 4 or
`sudo dnf5 needs-restarting --services` with DNF 5.

A kernel update puts a new kernel on disk. Restarting my web server
won’t load it. I usually need to reboot and select the new kernel.
Once the machine is back up, `uname -r` tells me which one I actually got.
