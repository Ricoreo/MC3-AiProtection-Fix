#!/bin/sh
# Copyright (C) 2026 Ricoreo
# SPDX-License-Identifier: GPL-3.0-only
export KSROOT=/koolshare
. /koolshare/scripts/base.sh
[ "$(dbus get aipfix_enable)" != 1 ] || exit 1
cru d AipfixMonitor 2>/dev/null
for n in N S V; do
 h=/koolshare/init.d/${n}160aipfix.sh
 [ "$(readlink "$h")" != /koolshare/scripts/aipfix_run.sh ] || rm -f "$h"
done
rm -f /koolshare/scripts/aipfix.sh /koolshare/scripts/aipfix_run.sh /koolshare/webs/Module_aipfix.asp /koolshare/res/icon-aipfix.png
dbus remove aipfix_enable
rm -rf /tmp/aipfix-state
rm -f /koolshare/scripts/uninstall_aipfix.sh
