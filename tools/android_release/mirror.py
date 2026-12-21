"""Stage only public GitHub release bytes. No upload, no credentials in output."""
import argparse
import base64
import hashlib
import json
import re
import shutil
import subprocess
from pathlib import Path


def require(ok, message):
    if not ok:
        raise ValueError(message)


def sha256(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1048576), b''):
            digest.update(block)
    return digest.hexdigest()


def encode(data):
    return base64.b64encode(data).decode('ascii')


def stage(source, out, key):
    repo = 'Ic3Ma0/My-Gym'
    data = json.loads(subprocess.check_output(['gh', 'api', f'repos/{repo}/releases/latest']))
    tag = data['tag_name']
    require(not data['draft'] and not data['prerelease'] and
            re.fullmatch(r'v[0-9]+\.[0-9]+\.[0-9]+', tag), 'Invalid release')
    fields = ['draft', 'prerelease', 'tag_name', 'body']
    manifest = {k: data[k] for k in fields}
    assets = manifest['assets'] = []
    for item in data['assets']:
        name = item['name']
        if not name.endswith(('.apk', '.bin')):
            continue
        url = f'https://github.com/{repo}/releases/download/{tag}/{name}'
        require(re.fullmatch(r'My-Gym-[1-9][0-9]*(?:\.apk|-(?:arm64-v8a|armeabi-v7a|x86_64)\.bin)', name)
                and item['browser_download_url'] == url and 0 < item['size'] <= 512 * 1048576, name)
        assets.append({k: item[k] for k in ('name', 'browser_download_url', 'digest', 'size')})
    require(sum(a['name'].endswith('.apk') for a in assets) == 1 and
            len({a['name'] for a in assets}) == len(assets) and
            len({re.search('[0-9]+', a['name'])[0] for a in assets}) == 1, 'Inconsistent assets')
    payload = json.dumps(manifest, separators=(',', ':')).encode()
    signature = subprocess.check_output(['openssl', 'dgst', '-sha256', '-sign', key], input=payload)
    public = subprocess.check_output(['openssl', 'rsa', '-in', key, '-pubout', '-outform', 'DER'])
    envelope = json.dumps(dict(payload=encode(payload), signature=encode(signature)))
    require(len(envelope) <= 512000, 'Manifest too large')
    out.mkdir()
    dest = out / tag
    dest.mkdir()
    for asset in assets:
        name = asset['name']
        path = dest / name
        shutil.copyfile(source / name, path)
        require(path.stat().st_size == asset['size'] and
                'sha256:' + sha256(path) == asset['digest'], 'Digest mismatch: ' + name)
        print(name, asset['digest'])
    (out / 'latest.json').write_text(envelope)
    print('manifestKey', encode(public))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('out', type=Path)
    parser.add_argument('key', type=Path)
    stage(**vars(parser.parse_args()))
