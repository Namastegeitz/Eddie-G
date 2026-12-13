#!/usr/bin/env python3
"""Make the "native debug symbols" zip for a bundle that is already on Google Play.

Usage: python3 symbols_from_aab.py <the exact .aab that was uploaded> <out.zip>

Puts every native library in its ABI folder (arm64-v8a/libfoo.so ...), the layout Play Console
asks for. Taken from the uploaded file itself, so the build IDs match what Play has. If the bundle
already carries symbol files (BUNDLE-METADATA), those are used instead.
Upload: Play Console > Test and release > App bundle explorer > pick the version code >
Downloads tab > Native debug symbols > upload.
"""
import sys
import zipfile

SYMBOLS_DIR = 'BUNDLE-METADATA/com.android.tools.build.debugsymbols/'


def main(src, dst):
    with zipfile.ZipFile(src) as z:
        names = z.namelist()
        picked = {}
        for n in names:  # symbol files the build already made (libfoo.so.sym / .so.dbg)
            if n.startswith(SYMBOLS_DIR) and not n.endswith('/'):
                abi, file = n[len(SYMBOLS_DIR):].split('/', 1)
                picked[f'{abi}/{file}'] = n
        if not picked:
            for n in names:
                if '/lib/' in n and n.endswith('.so') and not n.startswith('BUNDLE-METADATA/'):
                    abi, file = n.split('/lib/')[1].split('/', 1)
                    picked[f'{abi}/{file}'] = n
        if not picked:
            sys.exit('No native libraries in this bundle: Play needs no symbols for it.')
        with zipfile.ZipFile(dst, 'w', zipfile.ZIP_DEFLATED) as out:
            for arc, n in sorted(picked.items()):
                out.writestr(arc, z.read(n))
    print(f'{dst}: {len(picked)} files')
    for arc in sorted(picked):
        print('  ' + arc)


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
