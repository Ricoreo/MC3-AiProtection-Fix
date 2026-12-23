#!/bin/sh
# Copyright (C) 2026 Ricoreo
# SPDX-License-Identifier: GPL-3.0-only
PATH=/sbin:/bin:/usr/sbin:/usr/bin:/koolshare/bin:/koolshare/mc3/bin
export PATH
umask 077
d=/tmp/aipfix-state
# Merlin may omit stat and id. Check the opened directory, even on reuse.
state_error(){ echo "aipfix: 无法验证私有运行目录 $d" >&2; exit 1; }
[ -d "$d" ] || mkdir "$d" 2>/dev/null || [ -d "$d" ] || state_error
[ ! -L "$d" ] && cd -P "$d" || state_error
[ "$(pwd -P)" = "$d" ] || state_error
euid=$(awk '/^Uid:/{print $3;exit}' "/proc/$$/status") || state_error
case "$euid" in ''|*[!0-9]*) state_error;; esac
LC_ALL=C ls -ldn . 2>/dev/null | awk -v u="$euid" '
  $1 ~ /^drwx------/ && $3 ~ /^[0-9]+$/ && $3==u { ok=1 }
  END {exit !ok}' || state_error
case "$1" in stop|stop_nat) exit 0;; esac
# PID plus process birth time distinguishes a reused PID from a live lock.
birth(){ awk '{print $22}' "/proc/$1/stat" 2>/dev/null; }
mine="$$ $(birth $$)"
echo "$mine" > owner.$$
trap 'if [ "$(cat lock 2>/dev/null)" = "$mine" ]; then rm -f lock; fi; rm -f owner.$$' 0
trap 'exit 1' 1 2 15
if ! ln owner.$$ lock 2>/dev/null; then
    read p t <lock || exit 1
    case "$p" in ''|*[!0-9]*) exit 1;; esac
    if [ -n "$t" ] && [ "$(birth "$p")" = "$t" ]; then echo BUSY; exit 2; fi
    mkdir reclaim 2>/dev/null || exit 2
    [ "$(cat lock)" = "$p $t" ] && rm -f lock "owner.$p"
    ln owner.$$ lock 2>/dev/null; result=$?
    rmdir reclaim
    [ "$result" = 0 ] || exit 2
fi
# One short deadline for each firmware utility. No dependency on timeout or mktemp.
bounded(){
    "$@" &
    child=$!
    (
      trap '[ -z "$clock" ] || kill "$clock" 2>/dev/null; exit 0' 15
      sleep 5 & clock=$!
      wait "$clock"
      if kill -0 "$child" 2>/dev/null; then
        echo "$1" > expired
        kill -TERM "$child" 2>/dev/null
        sleep 1
        kill -KILL "$child" 2>/dev/null
      fi
    ) </dev/null >/dev/null 2>&1 &
    alarm=$!
    wait "$child" 2>/dev/null; rc=$?
    kill "$alarm" 2>/dev/null
    wait "$alarm" 2>/dev/null
    return "$rc"
}
rm -f expired
event(){
    echo "$(date '+%m-%d %H:%M:%S') $*" >> events
    tail -12 events > recent && mv recent events
}
finish(){
    [ ! -s expired ] || set -- "超时 · $(cat expired)，等待下次检查"
    [ "$(cat state 2>/dev/null)" = "$*" ] || event "$*"
    echo "$*" > state
    date '+%m-%d %H:%M:%S' > checked
    echo "$*"
    exit 0
}
bad(){ finish "检查异常 · $*"; }
idle(){ finish "待机 · $*"; }
db(){ bounded dbus get "$1"; }
fw(){ bounded "$tool" -t mangle "$@"; }
job=AipfixMonitor
schedule='* * * * * /bin/sh /koolshare/scripts/aipfix_run.sh tick >/dev/null 2>&1'
target(){ fw "$@" -j TPROXY --on-ip "$addr" --on-port "$port" --tproxy-mark 0x2333/0xffffffff; }
pair(){
    own=$tool.$proto
    if [ "$mode" = clean ]; then
        [ -f "$own" ] || return 0
        if fw -C mc3_divert "$@" -j RETURN 2>/dev/null; then fw -D mc3_divert "$@" -j RETURN || bad 清理失败; fi
        if target -C mc3 "$@" 2>/dev/null; then target -D mc3 "$@" || bad 清理失败; fi
        [ ! -s expired ] || bad 清理超时
        rm -f "$own"
        return
    fi
    a=0; b=0
    target -C mc3 "$@" 2>/dev/null && a=1
    fw -C mc3_divert "$@" -j RETURN 2>/dev/null && b=1
    [ ! -s expired ] || bad 读取超时
    if [ ! -f "$own" ]; then
        [ "$a$b" = 00 ] || bad "存在同类规则，请核对来源"
        if [ "$mode" = apply ]; then echo "$lan $port" > "$own" || bad 无法记录规则; fi
    fi
    if [ "$mode" = apply ] && [ "$a$b" != 11 ]; then
        if [ "$a" = 0 ]; then target -I mc3 1 "$@" || bad "$tool $proto TPROXY"; fi
        if [ "$b" = 0 ] && ! fw -I mc3_divert 1 "$@" -j RETURN; then
            [ "$a" = 1 ] || target -D mc3 "$@"
            bad "$tool $proto RETURN"
        fi
        target -C mc3 "$@" && fw -C mc3_divert "$@" -j RETURN || bad 复核失败
        event "已补齐 $tool $proto"
        date '+%m-%d %H:%M:%S' > repaired
        a=1; b=1
    fi
    echo "$a$b" > "$own.status"
    [ "$a$b" = 11 ] || missing=1
}
family(){
    tool=$1; addr=$2; pool=$3
    proto=tcp
    pair -i "$lan" -d "$pool" -p tcp -m conntrack --ctstate ESTABLISHED
    proto=udp
    pair -i "$lan" -d "$pool" -p udp --dport 443 -m conntrack --ctstate NEW,ESTABLISHED
}
# Real-IP support. Do not send traffic directly from divert to the listener.
# Re-enter the original policy chain first. Only original-direction flows that
# MC3 selected twice (NEW and ESTABLISHED) are eligible for this path.
bit=0x80000000
real_spec(){
    which_rule=$1
    shift
    set -- "$@" -i "$lan"
    if [ "$dns" = fake-ip ]; then set -- "$@" ! -d "$pool"; fi
    set -- "$@" -p "$proto"
    if [ "$proto" = udp ]; then set -- "$@" --dport 443
    elif [ "$which_rule" = write ]; then set -- "$@" --syn; fi
    if [ "$which_rule" = write ]; then
        fw "$@" -m conntrack --ctstate NEW --ctdir ORIGINAL -m mark --mark 0x2333 -j CONNMARK --or-mark "$bit"
    else
        set -- "$@" -m conntrack --ctstate ESTABLISHED --ctdir ORIGINAL -m connmark --mark "$bit/$bit"
        if [ "$which_rule" = pass ]; then fw "$@" -j RETURN
        else target "$@"; fi
    fi
}
# Require one save, a NEW MARK immediately before it, and both native
# TPROXY rules after it. Count only -A lines (not the chain declaration).
slot(){
    fw -S mc3 | awk '
      $1=="-A" && $2=="mc3" {
        n++
        if ($0 ~ / -j MARK / && $0 ~ /--ctstate NEW /) m=n
        if ($0 ~ / -j CONNMARK --save-mark( |$)/) {s=n; saves++}
        if ($0 ~ / -j TPROXY / && $0 ~ / -m mark --mark 0x2333( |\/)/) {
          if ($0 ~ / -p tcp /) t=n
          if ($0 ~ / -p udp /) u=n
        }
      }
      END{if(saves==1 && m>0 && s==m+1 && t>s && u>s)print s+1;else exit 1}'
}
real_check(){
    w=0; r=0; x=0
    real_spec write -C mc3 2>/dev/null && w=1 || { [ "$?" = 1 ] || bad "$tool 标记规则不可用"; }
    real_spec pass -C mc3_divert 2>/dev/null && r=1 || { [ "$?" = 1 ] || bad "$tool 分流规则不可用"; }
    real_spec send -C mc3 2>/dev/null && x=1 || { [ "$?" = 1 ] || bad "$tool 转发规则不可用"; }
    [ ! -s expired ] || bad 规则读取超时
}
real_remove(){
    # Never remove another owner's rule just by line number.
    [ -f "$record" ] || return 0
    real_check
    if [ "$r" = 1 ]; then real_spec pass -D mc3_divert || bad 分流清理失败; fi
    if [ "$w" = 1 ]; then real_spec write -D mc3 || bad 标记清理失败; fi
    if [ "$x" = 1 ]; then real_spec send -D mc3 || bad 转发清理失败; fi
    [ ! -s expired ] || bad 清理超时
    rm -f "$record"
}
real_cleanup(){
    for tool in iptables ip6tables; do
        if [ "$tool" = iptables ]; then addr=127.0.0.1; pool=198.18.0.0/16
        else addr=::1; pool=fdfe:dcba:9876::/64; fi
        for proto in tcp udp; do
            record=$tool.$proto.real
            [ -f "$record" ] || continue
            read lan port dns < "$record" || bad 记录异常
            real_remove
        done
    done
}
real_install(){
    # Install receiver first and enable the divert exception last.
    if [ "$x" = 0 ]; then real_spec send -I mc3 1 || return 1; fi
    if [ "$w" = 0 ]; then
        pos=$(slot) || return 1
        real_spec write -I mc3 "$pos" || return 1
    fi
    if [ "$r" = 0 ]; then real_spec pass -I mc3_divert 1 || return 1; fi
    real_check
    [ "$w$r$x" = 111 ]
}
verify_order(){
    fw -S mc3 | awk '
      $1=="-A" && $2=="mc3" {
        n++
        if (/ -j CONNMARK --save-mark/) s=n
        if (/ -j CONNMARK / && /0x80000000/ && / -m mark --mark 0x2333/) {
          if(!s || native) fail=1
          writers++
        }
        if (/ -j TPROXY / && / -m mark --mark 0x2333/) native++
        if (/ -j TPROXY / && / -m connmark / && /0x80000000/) {
          if(s) fail=1
          readers++
        }
      }
      END{exit !(writers==2 && readers==2 && !fail)}' || return 1
    fw -S mc3_divert | awk '
      / -j CONNMARK --restore-mark/{save=1}
      / -m connmark / && /0x80000000/ && / -j RETURN/ && !save {r++}
      END{exit !(r==2 && save)}'
}
real_family(){
    tool=$1; addr=$2; pool=$3
    slot >/dev/null || bad "$tool 不兼容的 MC3 规则顺序"
    both=1
    for proto in tcp udp; do
        record=$tool.$proto.real
        real_check
        if [ ! -f "$record" ]; then
            [ "$w$r$x" = 000 ] || bad "$tool $proto 检测到同类规则"
            if [ "$mode" = apply ]; then echo "$lan $port $dns" > "$record" || bad 无法记录; fi
        fi
        if [ "$w$r$x" != 111 ] && [ "$mode" = apply ]; then
            if ! real_install; then
                real_remove
                bad "$tool $proto 增强规则安装失败"
            fi
            event "已补齐 $tool $proto 真实 IP"
            date '+%m-%d %H:%M:%S' > repaired
        fi
        if [ "$w$r$x" = 111 ]; then echo 11 > "$record.status"
        else echo 00 > "$record.status"; both=0; missing=1; fi
    done
    if [ "$both" = 1 ] && ! verify_order; then
        rm -f "$tool.tcp.real.status" "$tool.udp.real.status"
        if [ "$mode" = apply ]; then
            for proto in tcp udp; do record=$tool.$proto.real; real_remove; done
        fi
        bad "$tool 增强规则顺序异常"
    fi
}
# First activation only. Subsequent traffic may legitimately have our bit.
# Count only the relevant protocols, not ICMP or IGMP. No addresses logged.
screen_marks(){
    [ -r /proc/net/nf_conntrack ] || bad 无法检查连接标记
    awk '($3=="tcp" || ($3=="udp" && $9=="dport=443")) {
      for(i=1;i<=NF;i++)if($i~/^mark=/ && substr($i,6)+0>=2147483648)exit 1
    }' /proc/net/nf_conntrack || bad "现有连接占用最高位，未扩展规则"
}

cleanup(){
 real_cleanup
 mode=clean
 for file in iptables.tcp iptables.udp ip6tables.tcp ip6tables.udp; do
    [ -f "$file" ] || continue
    read lan port < "$file" || bad 记录异常
    case "$file" in iptables.*) family iptables 127.0.0.1 198.18.0.0/16;; *) family ip6tables ::1 fdfe:dcba:9876::/64;; esac
 done
}
rm -f *.status
case "$1" in
 off)
    cleanup
    bounded cru d "$job" 2>/dev/null || :
    if bounded cru l | grep -F "#$job#" >/dev/null; then bad 定时任务清理失败; fi
    bounded dbus set aipfix_enable=0 || bad 关闭失败
    echo 0 > switch
    finish 已关闭;;
 on) bounded dbus set aipfix_enable=1 || bad 启用失败;;
esac
enabled=$(db aipfix_enable) || bad 读取开关失败
echo "$enabled" > switch
[ "$enabled" = 1 ] || finish 已关闭
case "$1" in
 status) mode=inspect;;
 *) mode=apply
    if ! bounded cru l | grep -F "#$job#" >/dev/null; then bounded cru a "$job" "$schedule" || bad 定时任务失败; fi;;
esac
pidof clash >/dev/null || idle 核心未运行
[ "$(db mc3_enable)" = 1 ] || idle MC3未启用
[ "$(db mc3_ipt_closeproxy_sw)" != 1 ] || idle 透明代理已关闭
[ "$(db mc3_ipt_tproxy_type)" = tcpudp ] || idle 需要TProxy双协议模式
name=$(db mc3_set_yamlsel_start)
case "$name" in ''|*/*) idle 配置名无效;; esac
cfg=/koolshare/mc3/yaml_use/$name.yaml
[ -r "$cfg" ] || idle 等待运行配置
now=$(date +%s)
if [ "$1" = tick ] && [ -f lan.cache ]; then
    read until_time lan < lan.cache
    case "$until_time" in ''|*[!0-9]*) until_time=0;; esac
    [ "$now" -lt "$until_time" ] && [ "$((until_time-now))" -le 300 ] && [ -d "/sys/class/net/$lan" ] || lan=''
else lan=''; fi
if [ -z "$lan" ]; then
    lan=$(bounded nvram get lan_ifname) || bad LAN读取失败
    echo "$((now+300)) $lan" > lan.cache
fi
case "$lan" in ''|*[!a-zA-Z0-9_.-]*) bad LAN无效;; esac
readval(){ bounded yq eval "$1" "$cfg" 2>/dev/null; }
dns=$(readval '.dns.enhanced-mode')
case "$dns" in fake-ip|redir-host) ;; *) idle 需要Fake-IP或Redir-Host;; esac
port=$(readval '.tproxy-port')
case "$port" in ''|0*|*[!0-9]*) idle '未找到 TProxy 端口' ;; esac
[ "$port" -le 65535 ] || idle '端口无效'
v6=$(db mc3_ipt_ipv6_sw) || bad IPv6读取失败
if [ "$dns" = fake-ip ]; then
case "$(readval '.dns.fake-ip-range')" in
  198.18.0.1/16|198.18.0.0/16) ;;
  *) idle 'IPv4 地址池不匹配' ;;
esac
if [ "$v6" = 1 ]; then
    case "$(readval '.dns.fake-ip-range6')" in
      fdfe:dcba:9876::1/64|fdfe:dcba:9876::/64) ;;
      *) idle 'IPv6 地址池不匹配' ;;
    esac
fi
fi
check_chains(){
    tool=$1
    path=$(fw -S PREROUTING) || return 1
    for proto in tcp udp; do
        printf '%s\n' "$path" | awk -v p="$proto" '
        $0=="-A PREROUTING -p "p" -j mc3_divert"{a=NR}
        $0=="-A PREROUTING -p "p" -j mc3_PREROUTING"{b=NR}
        END{exit !(a && b>a)}' || return 1
        fw -C mc3 -p "$proto" -m mark --mark 0x2333 -j TPROXY --on-ip "$2" --on-port "$port" || return 1
    done
    fw -C mc3_divert -j CONNMARK --restore-mark || return 1
    fw -C mc3 -j CONNMARK --save-mark || return 1
    fw -C mc3 -m conntrack --ctstate NEW -j MARK --set-mark 0x2333 || return 1
    fw -S mc3_PREROUTING | grep -q ' -j mc3$' || return 1
}
check_chains iptables 127.0.0.1 || bad 'IPv4 MC3 chains / -C'
if [ "$v6" = 1 ]; then check_chains ip6tables ::1 || bad 'IPv6 MC3 chains / -C'; fi
[ ! -s expired ] || bad 查询超时

# Reconcile previously owned rules if the operating profile changed.
change=0
for k in iptables ip6tables; do
 for pr in tcp udp; do
    f=$k.$pr
    if [ -f "$f" ]; then
        [ "$(cat "$f")" = "$lan $port" ] && [ "$dns" = fake-ip ] || change=1
    fi
    if [ -f "$f.real" ]; then
        [ "$(cat "$f.real")" = "$lan $port $dns" ] || change=1
    fi
    if [ "$k" = ip6tables ] && [ "$v6" != 1 ] && { [ -f "$f" ] || [ -f "$f.real" ]; }; then change=1; fi
 done
done
if [ "$change" = 1 ]; then
    [ "$mode" = apply ] || finish 配置变化，等待修复
    keep_lan=$lan; keep_port=$port; keep_dns=$dns; keep_mode=$mode
    cleanup
    lan=$keep_lan; port=$keep_port; dns=$keep_dns; mode=$keep_mode
fi
missing=0
if [ "$dns" = fake-ip ]; then
    family iptables 127.0.0.1 198.18.0.0/16
    if [ "$v6" = 1 ]; then family ip6tables ::1 fdfe:dcba:9876::/64; fi
else
    for f in iptables.tcp iptables.udp ip6tables.tcp ip6tables.udp; do echo na > "$f.status"; done
fi
if [ "$v6" != 1 ]; then
    for f in ip6tables.tcp ip6tables.udp ip6tables.tcp.real ip6tables.udp.real; do echo off > "$f.status"; done
fi
if [ "$mode" = apply ] && [ ! -f iptables.tcp.real ] && [ ! -f iptables.udp.real ]; then screen_marks; fi
real_family iptables 127.0.0.1 198.18.0.0/16
if [ "$v6" = 1 ]; then real_family ip6tables ::1 fdfe:dcba:9876::/64; fi
[ "$missing" = 0 ] || finish 等待修复
finish "规则齐全 · $dns · $lan · $port"
