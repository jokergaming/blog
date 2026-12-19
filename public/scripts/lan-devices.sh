#!/usr/bin/env bash
# One-shot IPv4 inventory. Run only on a LAN you administer.
# Needs ip, arp-scan, timeout, Python 3.9+ and Nmap's MAC prefix file.
# Optional: avahi-browse and curl. Keep the output private.
set -euo pipefail

OUI_FILE=/usr/share/nmap/nmap-mac-prefixes
route=$(ip -4 route show default | sed -n '1p')
IFACE=$(awk '{for (i=1;i<NF;i++) if ($i=="dev") {print $(i+1); exit}}' <<<"$route")
GW=$(awk '{for (i=1;i<NF;i++) if ($i=="via") {print $(i+1); exit}}' <<<"$route")
[[ -n $IFACE ]] || { echo "no IPv4 default interface" >&2; exit 1; }
CIDR=$(ip -4 -o addr show dev "$IFACE" | awk '{print $4; exit}')
MYIP=${CIDR%/*}

[[ -n $CIDR ]] || { echo "no IPv4 address on $IFACE" >&2; exit 1; }
command -v arp-scan >/dev/null || { echo "need arp-scan" >&2; exit 1; }
[[ -f $OUI_FILE ]] || { echo "need $OUI_FILE (nmap package)" >&2; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if ! arp-scan --localnet --interface="$IFACE" --plain >"$tmp/arp"; then
  echo "arp-scan failed; check the interface and raw socket permissions" >&2
  exit 1
fi
# Keep local, fresh and cached mappings separate so the cache cannot mask a reply.
ip link show "$IFACE" | awk -v ip="$MYIP" '/link\/ether/ {print ip, $2}' >"$tmp/local"
ip -4 neigh show dev "$IFACE" |
  awk '$2 == "lladdr" && $NF != "FAILED" {print $1, $3, $NF}' >"$tmp/neigh"

if command -v avahi-browse >/dev/null; then
  timeout 6 avahi-browse -art --parsable >"$tmp/avahi" 2>/dev/null || true
fi

# gateway page title, best-effort
if [[ $GW =~ ^[0-9.]+$ ]] && command -v curl >/dev/null; then
  curl -q --noproxy '*' -fsS -m 3 --max-filesize 262144 "http://$GW/" -o "$tmp/gw.html" 2>/dev/null || true
fi

# Check only current ARP responders. DNS redirection can make port 53 misleading.
: >"$tmp/ports"
while read -r ip _; do
  [[ $ip =~ ^[0-9.]+$ ]] || continue
  for port in 22 80 445 8080 62078; do
    # The child Bash expands its own positional parameters.
    # shellcheck disable=SC2016
    if timeout 0.4 bash -c ': >"/dev/tcp/$1/$2"' _ "$ip" "$port" 2>/dev/null; then
      echo "$ip $port" >>"$tmp/ports"
    fi
  done
done < <(awk '{print $1}' "$tmp/arp" | sort -u)

export OUI_FILE IFACE MYIP GW
python3 - "$tmp" << 'PY'
import os, re, sys
from pathlib import Path

tmp = Path(sys.argv[1])
oui_path = Path(os.environ["OUI_FILE"])
myip = os.environ["MYIP"]

oui = {}
if oui_path.exists():
    for line in oui_path.read_text(errors="ignore").splitlines():
        m = re.match(r"([0-9A-F]{6})\s+(.*)", line.strip())
        if m:
            oui[m.group(1)] = m.group(2).strip()

def vendor(mac):
    key = mac.replace(":", "").upper()[:6]
    if int(key[:2], 16) & 0x02:
        return "本地管理"
    return oui.get(key, "未知")

hosts = {}
for file, source in [("local", "本机"), ("arp", "ARP 应答"), ("neigh", "邻居缓存")]:
    for line in (tmp / file).read_text(errors="ignore").splitlines():
        parts = line.split()
        if len(parts) < 2 or not re.fullmatch(r"(?:\d+\.){3}\d+", parts[0]):
            continue
        if not re.fullmatch(r"(?:[0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}", parts[1]):
            continue
        label = f"{source} {parts[2]}" if file == "neigh" else source
        hosts.setdefault(parts[0], (parts[1].lower(), label))

names, kde = {}, set()
avahi = tmp / "avahi"
if avahi.exists():
    for line in avahi.read_text(errors="ignore").splitlines():
        if not line.startswith("="):
            continue
        f = line.split(";")
        # =;iface;proto;name;type;domain;hostname;address;port;txt
        if len(f) < 8 or f[1] != os.environ["IFACE"] or f[2] != "IPv4":
            continue
        ip, host, typ, txt = f[7], f[6], f[4], f[9] if len(f) > 9 else ""
        if re.match(r"\d+\.\d+\.\d+\.\d+$", ip):
            names.setdefault(ip, host.removesuffix(".local"))
        if "_kdeconnect._udp" in typ and "type=desktop" in txt:
            kde.add(ip)

ports = {}
for line in (tmp / "ports").read_text().splitlines():
    ip, port = line.split()
    ports.setdefault(ip, set()).add(int(port))

gw_title = ""
html = tmp / "gw.html"
if html.exists():
    text = html.read_text(errors="replace")
    m = re.search(r"<title[^>]*>(.*?)</title>", text, re.I | re.S)
    if m:
        gw_title = re.sub(r"\s+", " ", m.group(1)).strip()

gw = os.environ["GW"]

def clean(text):
    # A page title or mDNS name can contain terminal control characters.
    return "".join(c for c in text if c.isprintable())[:80]

rows = []
for ip in sorted(hosts, key=lambda s: tuple(int(x) for x in s.split("."))):
    mac, source = hosts[ip]
    name = names.get(ip, "")
    op = ports.get(ip, [])
    v = vendor(mac)
    notes = [source]
    if ip == gw:
        notes.append("默认网关")
        if gw_title:
            notes.append(clean(gw_title))
    if ip in kde:
        notes.append("KDE Connect (desktop)")
    if op:
        notes.append("TCP " + ", ".join(map(str, sorted(op))))
    if name:
        notes.append(f"主机名 {clean(name)}")
    rows.append((ip, mac, v, "；".join(notes)))

def dw(s):
    return sum(2 if ord(c) > 127 else 1 for c in s)

head = ("IP", "MAC", "厂商", "来源与线索")
w = [max(dw(r[i]) for r in rows + [head]) for i in range(4)]

def pad(s, n):
    return s + " " * (n - dw(s))

def fmt(cols):
    return "  ".join(pad(c, w[i]) for i, c in enumerate(cols)).rstrip()

print(f"接口 {os.environ['IFACE']}  本机 {myip}  共 {len(rows)} 条记录")
print(fmt(head))
print(fmt(tuple("-" * n for n in w)))
for r in rows:
    print(fmt(r))
PY
