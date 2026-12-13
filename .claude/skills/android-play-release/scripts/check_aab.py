#!/usr/bin/env python3
"""Check a release .aab before it goes to Google Play.

Usage: python3 check_aab.py app-release.aab

Reports what Play Console warns about: signing, native debug symbols, the R8 mapping
file, 16 KB alignment of 64-bit native libraries, and which libraries are stripped.
Standard library only; works for any engine (Gradle, Capacitor, Godot, Unity, Flutter).
"""
import struct
import sys
import zipfile

SYMBOLS_DIR = 'BUNDLE-METADATA/com.android.tools.build.debugsymbols/'
MAPPING = 'BUNDLE-METADATA/com.android.tools.build.obfuscation/proguard.map'
SIXTY_FOUR_BIT = {'arm64-v8a', 'x86_64'}


def elf_info(data):
    """Return (smallest PT_LOAD alignment, has .symtab) for an ELF file, or None."""
    if data[:4] != b'\x7fELF':
        return None
    is64 = data[4] == 2
    end = '<' if data[5] == 1 else '>'
    if is64:
        phoff, = struct.unpack_from(end + 'Q', data, 0x20)
        shoff, = struct.unpack_from(end + 'Q', data, 0x28)
        phentsize, phnum, shentsize, shnum = struct.unpack_from(end + 'HHHH', data, 0x36)
        align_at, type_at = 0x30, 4
    else:
        phoff, shoff = struct.unpack_from(end + 'II', data, 0x1C)
        phentsize, phnum, shentsize, shnum = struct.unpack_from(end + 'HHHH', data, 0x2A)
        align_at, type_at = 0x1C, 4
    aligns = []
    for i in range(phnum):
        base = phoff + i * phentsize
        p_type, = struct.unpack_from(end + 'I', data, base)
        if p_type == 1:  # PT_LOAD
            fmt = end + ('Q' if is64 else 'I')
            aligns.append(struct.unpack_from(fmt, data, base + align_at)[0])
    has_symtab = False
    for i in range(shnum):
        base = shoff + i * shentsize
        if base + 8 > len(data):
            break
        sh_type, = struct.unpack_from(end + 'I', data, base + type_at)
        if sh_type == 2:  # SHT_SYMTAB
            has_symtab = True
    return (min(aligns) if aligns else 0), has_symtab


def main(path):
    problems = []
    with zipfile.ZipFile(path) as z:
        names = z.namelist()
        sigs = [n for n in names if n.startswith('META-INF/') and n.rsplit('.', 1)[-1] in ('RSA', 'DSA', 'EC')]
        print(f'Bundle: {path}')
        if sigs:
            print(f'  Signed: yes ({", ".join(sigs)})')
        else:
            print('  Signed: NO. Play refuses unsigned bundles: set up release signing.')
            problems.append('unsigned')

        libs = sorted(n for n in names if '/lib/' in n and n.endswith('.so') and not n.startswith('BUNDLE-METADATA/'))
        syms = [n for n in names if n.startswith(SYMBOLS_DIR) and not n.endswith('/')]
        has_mapping = MAPPING in names
        print(f'  R8 mapping inside: {"yes" if has_mapping else "no (fine only if minify is off)"}')

        if not libs:
            print('  Native libraries: none. No native debug symbols needed.')
        else:
            print(f'  Native libraries: {len(libs)}')
            for n in libs:
                abi = n.split('/lib/')[1].split('/')[0]
                info = elf_info(z.read(n))
                if info is None:
                    print(f'    {n}: not an ELF file?')
                    continue
                align, has_symtab = info
                ok16 = align >= 0x4000
                flag = '' if ok16 or abi not in SIXTY_FOUR_BIT else '   <-- NOT 16 KB aligned'
                print(f'    {n}: align 0x{align:x}, {"has symbol table" if has_symtab else "stripped"}{flag}')
                if flag:
                    problems.append(f'16KB:{n}')
            if syms:
                print(f'  Native debug symbols inside: yes ({len(syms)} files). Play will not warn.')
            else:
                print('  Native debug symbols inside: NO. Play will warn "contains native code ... not uploaded debug symbols".')
                print('    Fix: ndk { debugSymbolLevel \'SYMBOL_TABLE\' } in the release buildType, with the NDK installed;')
                print('    for this exact file already uploaded: symbols_from_aab.py, then upload the zip in App bundle explorer.')
                problems.append('no-symbols')
    print('Result:', 'ready for Play' if not problems else 'fix: ' + ', '.join(problems))
    return 1 if problems else 0


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1]))
