#!/bin/sh
# Copyright (C) 2026 Ricoreo
# SPDX-License-Identifier: GPL-3.0-only
set -eu
cd "$(dirname "$0")"
for f in aipfix/*.sh aipfix/scripts/*.sh; do sh -n "$f"; done
python3 - <<'PY'
import gzip, hashlib, io, os, pathlib, re, tarfile
P = pathlib.Path
version = re.search(r'^dbus set softcenter_module_aipfix_version=(\d+\.\d+\.\d+)$', P('aipfix/install.sh').read_text(), re.M)[1]
if os.getenv('GITHUB_REF_TYPE') == 'tag' and os.getenv('GITHUB_REF_NAME') != 'v'+version:
    raise SystemExit('Tag and package version disagree')
if 'v'+version+'<' not in P('aipfix/webs/Module_aipfix.asp').read_text():
    raise SystemExit('UI version mismatch')
out = P('dist', 'aipfix_'+version+'.tar.gz')
out.parent.mkdir(exist_ok=True)
files = ['.valid','install.sh','uninstall.sh','scripts/aipfix.sh','scripts/aipfix_run.sh','res/icon-aipfix.png','webs/Module_aipfix.asp','LICENSE','README.md','CHANGELOG.md']
with out.open('wb') as raw, gzip.GzipFile(filename='',fileobj=raw, mode='wb',mtime=0) as gz, tarfile.open(fileobj=gz, mode='w|',format=tarfile.USTAR_FORMAT) as tar:
    for name in ['','scripts/','res/','webs/']+files:
        info=tarfile.TarInfo('aipfix/'+name)
        if name not in files:
            info.type=tarfile.DIRTYPE
            info.mode=0o755
            tar.addfile(info)
            continue
        data=(P(name) if name in ['LICENSE','README.md','CHANGELOG.md'] else P('aipfix',name)).read_bytes()
        info.size=len(data)
        info.mode=0o755 if name.endswith('.sh') else 0o644
        tar.addfile(info,io.BytesIO(data))
digest=hashlib.sha256(out.read_bytes()).hexdigest()
P(str(out)+'.sha256').write_text(digest+'  '+out.name+'\n')
print(out,digest)
PY
