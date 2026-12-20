---
title: Linux 更新完，要不要重启？
date: 2026-12-20T13:38:35+08:00
description: 晚上更新完，翻出一条上午的重启提示。用 check-pacman-reboot.sh 查 CachyOS 这次开机后的更新，再看看用 APT、YUM 和 DNF 怎么查。
tags: [Linux, pacman, APT, YUM, DNF]
---

11 月 15 日晚上快 12 点，我用 pacman 更新了两个包。要不要重启？翻了下日志，还真有这么一句。

```text
Reboot is recommended due to the upgrade of core system package(s).
```

可我更新完是 23:55，这条提示的时间却是上午 11:05:25。中间重启过没有？

```text
$ uptime -s
2026-11-15 11:06:52
```

还真重启过。提示出来 **87 秒后**，电脑就重新开机了。

## 晚上那次更新了什么？

把当天的记录按时间排一下就清楚了。

| 时间 | 发生了什么 |
| --- | --- |
| 11:03:49 | `linux-cachyos` 从 `7.3.3-1` 升到 `7.3.4-1` |
| 11:05:25 | CachyOS 提示建议重启 |
| 11:06:52 | 这次开机 |
| 23:55:22 | 更新了 `libmodplug` 和 `timeshift` |

我又敲了个 `uname -r`，当时跑的已经是 `7.3.4-1-cachyos`。晚上那两个包更新完，没再出过重启提示。可以省一次重启了。

下次想查，在 CachyOS 上敲这两条就行。

```bash
uptime -s
grep -F 'Reboot is recommended' /var/log/pacman.log | tail -1
```

第一条看这次什么时候开机，第二条找最近一次提示。两条都精确到秒，日期也得一起看。

## 在 CachyOS 上，让脚本替我对时间

[下载 check-pacman-reboot.sh](/blog/scripts/check-pacman-reboot.sh) ·
[在 GitHub 看源码](https://github.com/jokergaming/blog/blob/main/public/scripts/check-pacman-reboot.sh)

保存后在下载目录里跑。它只查这次开机以来 CachyOS 有没有提示过重启，不会替你重启。

```bash
bash ./check-pacman-reboot.sh
echo $?
```

`echo $?` 得紧接着敲，显示的是上一条命令的退出码。

| 退出码 | 怎么看 |
| --- | --- |
| `0` | 这次开机以来，日志里没找到重启提示 |
| `1` | 找到了，脚本会把提示时间也打出来 |
| `2` | 判断不了。先看报错，可能缺了日志或提示重启的钩子 |

我把那天的几条记录单独拿出来，模拟了一次上午 11:04 开机，脚本就能找到 11:05 的提示。
换回实际的开机时间 11:06:52，同一份记录，结果就变了。

```text
无需因本次开机后的 pacman 更新而重启。
```

要是日志只剩晚上那两条呢？从开机到晚上这段时间里有没有提示，已经看不出来了。
所以脚本发现第一条记录比开机还晚，就会报“无法判断”。哪怕只是刚轮换过日志，也一样。

## 都用 pacman，为什么换台机器就查不了？

我这台 CachyOS 装了 `cachyos-hooks`。升级某些包后，pacman 会调用其中的一个小程序，决定要不要提醒我重启。
比如升级了 `btrfs-progs`，它还会看看机器上有没有挂载 Btrfs 分区。所以脚本找的是最后打出来的那句英文提示。

别的发行版即使用 pacman，也未必有这个钩子。提示改了措辞，脚本也可能漏掉。
它按本地时间比对，开机后换过时区的话，还得对照日志里的时区偏移量自己算。

## 用 APT 的 Ubuntu 和 Debian 怎么查？

先看看有没有包留下重启标记。

```bash
if [ -e /run/reboot-required ]; then
    echo '有软件包请求重启'
    if [ -r /run/reboot-required.pkgs ]; then
        cat /run/reboot-required.pkgs
    fi
else
    echo '没找到重启标记'
fi
```

这里看的是文件在不在，哪怕是个空文件也算。旁边的 `.pkgs` 文件如果有，打开就能看到哪些包提了这个要求。
[Debian 约定](https://www.debian.org/doc/debian-policy/ch-opersys.html#signaling-that-a-reboot-is-required)把标记放在 `/run` 下，重启后就清掉了。[Ubuntu 的自动更新](https://ubuntu.com/server/docs/how-to/software/automatic-updates/#reboots)也会查它。

有些包不会留标记。如果装了 [needrestart](https://manpages.debian.org/trixie/needrestart/needrestart.1.en.html)，还可以再查一下内核和正在运行的服务。

```bash
sudo needrestart -r l
```

最后是小写字母 `l`，只列出来，不动服务。
如果它提示正在跑的内核比装好的旧，通常就得安排重启了。如果只列了几个服务，可以单独处理。

## 用 YUM 或 DNF 怎么查？

这几条命令挑自己那一行跑就行。

| 系统 | 判断整机要不要重启 |
| --- | --- |
| [RHEL 7、CentOS 7 上的 YUM](https://access.redhat.com/solutions/27943)（需 `yum-utils`） | `sudo needs-restarting -r` |
| [DNF 4](https://dnf-plugins-core.readthedocs.io/en/latest/needs_restarting.html)（需 `dnf-plugins-core`） | `sudo dnf needs-restarting -r` |
| [DNF 5](https://dnf5.readthedocs.io/en/latest/dnf5_plugins/needs_restarting.8.html)（需 `dnf5-plugins`） | `sudo dnf5 needs-restarting` |

可以先跑 `dnf --version` 看版本。第 4 版漏掉 `-r`，查的就是哪些进程需要重启。
到了第 5 版，默认就告诉你整台机器要不要重启。

看完输出也可以紧接着敲 `echo $?`。正常完成检查时，`0` 表示没建议重启，`1` 表示建议重启。
要是报了找不到插件、权限不足之类的错，先解决报错。命令执行失败也可能返回 `1`。

## 列了一堆服务，就得重启电脑吗？

比如只更新了一个共享库，网站还在跑，Web 服务可能一直用着内存里的旧版本。
这时把用到旧库的服务重启一下，就能用上新版。
用 DNF 4 可以跑 `sudo dnf needs-restarting -s` 看服务名单，
DNF 5 用 `sudo dnf5 needs-restarting --services`。

换成内核就不同了。新内核装到了硬盘上，重启 Web 服务也换不了正在跑的内核。
通常得重启电脑，选新内核启动。开机后再敲一次 `uname -r`，就知道这回到底用上了哪个版本。
