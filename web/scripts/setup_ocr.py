#!/usr/bin/env python3
"""Install pinned, verified browser OCR assets. Existing matching files are reused."""
import argparse, hashlib, io, json, pathlib, tarfile, urllib.request
root = pathlib.Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--check', action='store_true', help='Verify assets without downloading')
parser.add_argument('--output', type=pathlib.Path, default=root/'dist/vendor/ocr')
args = parser.parse_args()
manifest = json.loads((root/'ocr-manifest.json').read_text())
args.output.mkdir(parents=True, exist_ok=True)
archives = {}
for name, spec in manifest.items():
    target = args.output/name
    if target.exists() and hashlib.sha256(target.read_bytes()).hexdigest() == spec['sha256']:
        continue
    if args.check:
        raise SystemExit('Missing or modified OCR asset: '+name+'. Run python3 scripts/setup_ocr.py')
    if 'member' in spec:
        if spec['url'] not in archives:
            with urllib.request.urlopen(spec['url'], timeout=90) as response:
                archives[spec['url']] = response.read()
        with tarfile.open(fileobj=io.BytesIO(archives[spec['url']]), mode='r:gz') as archive:
            data = archive.extractfile(spec['member']).read()
    else:
        with urllib.request.urlopen(spec['url'], timeout=90) as response:
            data = response.read()
    if hashlib.sha256(data).hexdigest() != spec['sha256']:
        raise SystemExit('Checksum mismatch: '+name+'; existing file was not replaced.')
    temporary = target.with_suffix(target.suffix+'.tmp')
    temporary.write_bytes(data)
    temporary.replace(target)
print('Verified '+str(len(manifest))+' local OCR assets.')
