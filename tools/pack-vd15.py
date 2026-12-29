#!/usr/bin/env python3
"""Build the local arm64 full variant from the official ZIP and the committed Git tree."""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import sys
import tempfile
import time
import zipfile

ROOT = Path(__file__).resolve().parents[1]
UPSTREAM = 'd60369661af58af11b7e8426660874c4f25c7a014f05ca19fb0b5afd70f84d26'
SEED = 'vdlu/baseline.json'
OVERLAY = ['scripts', 'webroot', 'etc', 'customize.sh', 'post-fs-data.sh', 'service.sh', 'uninstall.sh']


def git(*args):
    return subprocess.check_output(['git', *args], cwd=ROOT)


def require(ok, detail):
    if not ok:
        raise ValueError(detail)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def sidecar(name, data):
    return f'{sha(data)}  {PurePosixPath(name).name}\n'.encode()


def check_archive(archive):
    names = archive.namelist()
    require(len(names) == len(set(names)) and archive.testzip() is None, 'duplicate or bad CRC')
    payload = {}
    for entry in archive.infolist():
        name = entry.filename
        p = PurePosixPath(name)
        require(not p.is_absolute() and '..' not in p.parts and '\\' not in name
                and str(p) == name.rstrip('/'), name)
        if entry.is_dir():
            continue
        require(stat.S_ISREG(entry.external_attr >> 16), name)
        if name.endswith('.sha256'):
            require(name[:-7] in names, name)
            continue
        data = archive.read(name)
        require(archive.read(name + '.sha256') == sidecar(name, data), name)
        payload[name] = data
    seed = json.loads(payload[SEED])
    require(seed['module'] == 'vdbackup' and seed['version'] == 103000 and seed['version_name'] == 'v1.30'
            and not seed['sig'] and not seed['key_id'], 'unexpected VDLU install seed')
    paths = set()
    for row in seed['files']:
        name = row['path']
        mode = stat.S_IMODE(archive.getinfo(name).external_attr >> 16)
        require(name not in paths and sha(payload[name]) == row['sha256'] and len(payload[name]) == row['size']
                and int(row['mode'], 8) == mode, name)
        paths.add(name)
    print(f'ZIP CRC OK, {len(payload)} payloads + exact companions, {len(paths)} VDLU entries')
    return payload, paths


def provenance(payload):
    base = 'bin/arm64-v8a/'
    prov = base + 'PROVENANCE.json'
    rows = json.loads(payload[prov])['files']
    require({base + f['path'] for f in rows} == {p for p in payload if p.startswith(base) and p != prov}, prov)
    for f in rows:
        data = payload[base + f['path']]
        require(len(data) == f['bytes'] and sha(data) == f['sha256'], f['path'])
    summary = json.loads(payload['vdlu/verify/PROVENANCE.json'])['binaries']
    for abi, old in summary.items():
        directory = f'vdlu/verify/{abi}/'
        entry, = json.loads(payload[directory + 'PROVENANCE.json'])['binaries']
        data = payload[directory + 'ed25519-mini']
        require(entry['file'] == 'ed25519-mini' and sha(data) == entry['sha256'], abi)
        if sha(data) != old['sha256'] or len(data) != old['bytes']:
            print(f'WARNING: stale upstream aggregate for {abi}, per-ABI record matches {sha(data)}')
    print(f'Provenance OK for {len(rows)} arm64 files and {len(summary)} per-ABI verifiers')


def pack(src, output, label='VD15'):
    require(sha(src.read_bytes()) == UPSTREAM, 'expected official v1.30 arm64-v8a-full release')
    require(re.fullmatch(r'VD[0-9]+', label), 'expected a build label such as VD16')
    commit = git('rev-parse', 'HEAD').decode().strip()
    epoch = int(git('log', '-1', '--format=%ct', commit))
    target = output / f'VD-Backup-v1.30-arm64-v8a-{label}-{commit[:7]}.zip'
    with zipfile.ZipFile(src) as archive:
        original, old_paths = check_archive(archive)
        info = {e.filename: e for e in archive.infolist()}
    provenance(original)
    files = original.copy()
    tree = git('ls-tree', '-rz', commit + ':module', '--', *OVERLAY)
    for record in tree.split(b'\0')[:-1]:
        meta, name = record.decode().split('\t', 1)
        mode, kind, obj = meta.split()
        require(kind == 'blob' and mode in ('100644', '100755') and not name.endswith('.sha256'), name)
        files[name] = git('cat-file', 'blob', obj)
        if name not in info:
            z = zipfile.ZipInfo(name, time.gmtime(epoch)[:6])
            z.external_attr = int(mode, 8) << 16
            z.compress_type = zipfile.ZIP_DEFLATED
            info[name] = z
    require(b'CredentialBridge' in files['etc/vdbackup_helper.dex'] and 'scripts/scheduler-service.sh' in files,
            'missing credential bridge or scheduler service')
    with tempfile.TemporaryDirectory(dir=output) as temp:
        tmp = Path(temp)
        root = tmp / 'module'
        for name, data in files.items():
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            path.chmod(stat.S_IMODE(info[name].external_attr >> 16))
        # The upstream seed is keyless. Regenerate it with the tag's own exclusions and classes.
        tool = tmp / 'vdlu-pack'
        tool.write_bytes(git('show', commit + ':.github/scripts/vdlu-pack'))
        subprocess.run([sys.executable, tool, root, tmp / 'bl', 'vdbackup', '103000',
                        '--version-name', 'v1.30', '--channel', 'stable'], check=True,
                       env={**os.environ, 'SOURCE_DATE_EPOCH': str(epoch)})
        files[SEED] = (tmp / 'bl/manifest.json').read_bytes()
        result = tmp / target.name
        with zipfile.ZipFile(result, 'w') as package:
            for name, z in info.items():
                if z.is_dir():
                    package.writestr(z, b'')
            for name, data in sorted(files.items()):
                package.writestr(info[name], data)
                companion = zipfile.ZipInfo(name + '.sha256', time.gmtime(epoch)[:6])
                companion.external_attr = 0o100644 << 16
                package.writestr(companion, sidecar(name, data), compress_type=zipfile.ZIP_DEFLATED)
        clean = tmp / 'clean'
        with zipfile.ZipFile(result) as package:
            packed, paths = check_archive(package)
            require(packed == files and paths == old_paths.union(files.keys() - original.keys()), 'payload mismatch')
            package.extractall(clean)
        for name, data in files.items():
            require((clean / name).read_bytes() == data, name)
        gate = subprocess.check_output(['sh', clean / '.vd/sha256-gate.sh'],
                                       env={**os.environ, 'MODPATH': str(clean)}, text=True)
        require(f'integrity verified (.sha256, {len(files)} files)' in gate, gate)
        print(gate.strip())
        print('Preserved', sum(files[n] == data for n, data in original.items()), 'original files')
        print('Built from', commit)
        checksum = sidecar(target.name, result.read_bytes())
        print(checksum.decode().strip(), result.stat().st_size, 'bytes')
        sum_name = target.name + '.sha256'
        (tmp / sum_name).write_bytes(checksum)
        subprocess.run(['sha256sum', '-c', sum_name], cwd=tmp, check=True)
        result.replace(target)
        (tmp / sum_name).replace(output / sum_name)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('official_zip', type=Path)
    parser.add_argument('output_directory', type=Path)
    parser.add_argument('--label', default='VD15', help='local build label for the output filename')
    args = parser.parse_args()
    pack(args.official_zip, args.output_directory, args.label)
