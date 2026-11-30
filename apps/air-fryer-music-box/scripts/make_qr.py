#!/usr/bin/env python3
"""Draws the "Open on another phone" QR code into index.html (between the
QR-START / QR-END markers) as an inline SVG, so it works offline and in the
single-file build.
   pip install qrcode
   python3 scripts/make_qr.py [url]
"""
import os, re, sys
import qrcode

URL = sys.argv[1] if len(sys.argv) > 1 else 'https://claude.ai/artifact/HKQxGiwMgUp1drt5NEF6ht'
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

qr = qrcode.QRCode(error_correction=qrcode.constants.ERROR_CORRECT_M, border=2)
qr.add_data(URL)
qr.make(fit=True)
m = qr.get_matrix()
n = len(m)
# one path, a 1x1 square per dark module, merged along rows
d = []
for y, row in enumerate(m):
    x = 0
    while x < n:
        if row[x]:
            s = x
            while x < n and row[x]:
                x += 1
            d.append('M%d %dh%dv1h-%dz' % (s, y, x - s, x - s))
        else:
            x += 1
svg = ('<svg class="qr" viewBox="0 0 %d %d" role="img" aria-label="QR code that opens the music box" shape-rendering="crispEdges">'
       '<rect width="%d" height="%d" fill="#fff"/><path fill="#0f1013" d="%s"/></svg>') % (n, n, n, n, ''.join(d))
block = '<!--QR-START-->%s<!--QR-END-->' % svg

p = os.path.join(ROOT, 'index.html')
html = open(p, encoding='utf-8').read()
html, k = re.subn(r'<!--QR-START-->.*?<!--QR-END-->', block, html, flags=re.S)
if k != 1:
    sys.exit('index.html: QR markers not found')
html = re.sub(r'(<a class="qrlink" href=")[^"]*(">)[^<]*(</a>)', lambda mm: mm.group(1) + URL + mm.group(2) + URL.replace('https://', '') + mm.group(3), html)
open(p, 'w', encoding='utf-8').write(html)
print('QR for %s: %dx%d modules' % (URL, n, n))
