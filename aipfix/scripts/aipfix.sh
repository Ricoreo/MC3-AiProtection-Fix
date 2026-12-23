#!/bin/sh
# Copyright (C) 2026 Ricoreo
# SPDX-License-Identifier: GPL-3.0-only
export KSROOT=/koolshare
. /koolshare/scripts/base.sh
case "$2" in on|off|status|repair) action=$2;; *) http_response ERR; exit 1;; esac
/bin/sh /koolshare/scripts/aipfix_run.sh "$action" >/dev/null 2>&1 || { http_response BUSY; exit 1; }
cd /tmp/aipfix-state || exit 1
result=$({
 for k in switch state checked repaired iptables.tcp.status iptables.udp.status ip6tables.tcp.status ip6tables.udp.status iptables.tcp.real.status iptables.udp.real.status ip6tables.tcp.real.status ip6tables.udp.real.status; do
    if [ -s "$k" ]; then head -1 "$k"; else echo '-'; fi
 done
 tail -8 events
} | base64 | tr -d '\r\n')
http_response "OK$result"
