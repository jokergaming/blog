#!/usr/bin/env bash
set -euo pipefail

log=/var/log/pacman.log
hook=/usr/share/libalpm/hooks/cachyos-reboot-required.hook

if [[ ! -r $log || ! -f $hook ]]; then
    echo '无法判断：pacman 日志不可读，或 CachyOS 重启提示 hook 不存在。' >&2
    exit 2
fi

# shortcut: pacman 日志与 uptime 使用同一系统时区；若运行中更改时区，需按时间戳偏移换算。
boot=$(uptime -s)
boot=${boot/ /T}

awk -v boot="$boot" '
    NR == 1 && substr($0, 2, 19) > boot {
        incomplete = 1
        print "无法判断：pacman 日志没有覆盖本次开机以来的全部时间。" > "/dev/stderr"
        exit 2
    }
    substr($0, 2, 19) >= boot &&
    index($0, "[ALPM-SCRIPTLET] ==> INFO: Reboot is recommended due to the upgrade of core system package(s).") {
        print "需要重启：" substr($0, 2, 19) " pacman 更新触发了 CachyOS 重启提示。"
        found = 1
    }
    END {
        if (incomplete) exit 2
        if (NR == 0) {
            print "无法判断：pacman 日志为空。" > "/dev/stderr"
            exit 2
        }
        if (found) exit 1
        print "无需因本次开机后的 pacman 更新而重启。"
    }
' "$log"
