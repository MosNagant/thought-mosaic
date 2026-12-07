#!/usr/bin/env python3
"""Install the pinned browser font, preserving any verified existing copy."""

import argparse
import hashlib
from pathlib import Path
import tempfile
import urllib.request


ROOT = Path(__file__).resolve().parents[1]
FONT_NAME = 'NotoSansSC.ttf'
FONT_URL = (
    'https://raw.githubusercontent.com/google/fonts/'
    '4662aa00aa3cbe69de11428b65ead922c2ab9683/'
    'ofl/notosanssc/NotoSansSC%5Bwght%5D.ttf'
)
FONT_SHA256 = 'a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true',
                        help='Verify the font without downloading or writing files')
    parser.add_argument('--output', type=Path, default=ROOT / 'dist/assets/fonts',
                        help='Font output directory')
    args = parser.parse_args()
    target = args.output / FONT_NAME

    if target.is_file() and hashlib.sha256(target.read_bytes()).hexdigest() == FONT_SHA256:
        print('Verified local font: ' + FONT_NAME)
        return
    if args.check:
        raise SystemExit('Missing or modified font: ' + FONT_NAME
                         + '. Run python3 scripts/setup_fonts.py')

    with urllib.request.urlopen(FONT_URL, timeout=90) as response:
        data = response.read()
    if hashlib.sha256(data).hexdigest() != FONT_SHA256:
        raise SystemExit('Checksum mismatch: ' + FONT_NAME
                         + '; existing file was not replaced.')

    args.output.mkdir(parents=True, exist_ok=True)
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(dir=args.output, prefix=FONT_NAME + '.',
                                         suffix='.tmp', delete=False) as handle:
            temporary = Path(handle.name)
            handle.write(data)
        temporary.chmod(0o644)
        temporary.replace(target)
    finally:
        if temporary is not None and temporary.exists():
            temporary.unlink()
    print('Verified local font: ' + FONT_NAME)


if __name__ == '__main__':
    main()
