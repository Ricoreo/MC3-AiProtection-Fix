#!/bin/sh
# Copyright (C) 2026 Ricoreo
# SPDX-License-Identifier: GPL-3.0-only
export KSROOT=/koolshare
. /koolshare/scripts/base.sh
set -e
cd /tmp/aipfix || exit 1
for n in N S V; do
 h=/koolshare/init.d/${n}160aipfix.sh
 if [ -e "$h" ] || [ -L "$h" ]; then
    [ "$(readlink "$h")" = /koolshare/scripts/aipfix_run.sh ] || { echo "启动项冲突 $h"; exit 1; }
 fi
done
put(){
 cp "$1" "$2.new" && chmod "$3" "$2.new" && mv -f "$2.new" "$2" || exit 1
}
put scripts/aipfix_run.sh /koolshare/scripts/aipfix_run.sh 755
put scripts/aipfix.sh /koolshare/scripts/aipfix.sh 755
put uninstall.sh /koolshare/scripts/uninstall_aipfix.sh 755
put webs/Module_aipfix.asp /koolshare/webs/Module_aipfix.asp 644
put res/icon-aipfix.png /koolshare/res/icon-aipfix.png 644
for n in N S V; do
 ln -sf /koolshare/scripts/aipfix_run.sh /koolshare/init.d/${n}160aipfix.sh
done
dbus set softcenter_module_aipfix_name=aipfix
dbus set 'softcenter_module_aipfix_title=MC3 AiProtection Fix'
dbus set 'softcenter_module_aipfix_description=修复 AiProtection 与 MC3 的 透明代理冲突 · Fake-IP 与真实 IP'
dbus set softcenter_module_aipfix_version=1.1.1
dbus set softcenter_module_aipfix_install=1
if [ "$(dbus get aipfix_enable)" = 1 ]; then
 /bin/sh /koolshare/scripts/aipfix_run.sh repair || echo 请在插件页复查
else dbus set aipfix_enable=0; fi
echo 'MC3 AiProtection Fix 1.1.1 安装完成'
