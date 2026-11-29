"""Regenerate the app icon set: bigger G and barbell (v2.5.3), small gap between the plates (v2.5.4), thicker bar (v2.5.5).

Reads the D1 source (current_icon_D1.svg), scales the barbell about the centre and
draws the G larger, then writes assets/icon/{icon,foreground}.svg and the PNGs.
Run from the repo root: python3 tools/icons/bigger_art.py
"""
import re, subprocess, sys
from PIL import Image, ImageDraw

BAR = float(sys.argv[1]) if len(sys.argv) > 1 else 1.06   # barbell scale
G = float(sys.argv[2]) if len(sys.argv) > 2 else 0.95     # G scale (was 0.838)
FG = float(sys.argv[3]) if len(sys.argv) > 3 else 0.68    # adaptive foreground scale (was 0.62)
OUT = sys.argv[4] if len(sys.argv) > 4 else 'assets/icon'
T = float(sys.argv[5]) if len(sys.argv) > 5 else 1.5        # bar thickness (v2.5.5: 1.5)

GAP = 7  # space between the two plates on each side (icon units of 1024)
src = open('tools/icons/current_icon_D1.svg').read()
path = re.search(r'<path d="([^"]+)"', src).group(1)

def rr(x, y, w, h):
    return f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{min(w, h)/2:.1f}" fill="#181B1F"/>'

# Barbell: bar, then on each side a collar, the big plate, a small gap and the small plate.
# A thicker bar also makes the plates a little chunkier.
pw, ph = 1 + (T - 1) * 0.18, 1 + (T - 1) * 0.45
wi, hi, wo, ho, wc, hc = 66 * pw, 250 * ph, 48 * pw, 176 * ph, 22 * pw, 92 * ph
bh = 38 * T
edge = 227.0                 # inner face of the big plate (left side)
outer_x = edge - wi - GAP - wo
bar_x = outer_x - 26
rects = rr(bar_x, 512 - bh / 2, 1024 - 2 * bar_x, bh)
for flip in (False, True):
    for x, w, h in ((edge - 6, wc, hc), (edge - wi, wi, hi), (outer_x, wo, ho)):
        rects += rr(1024 - x - w if flip else x, 512 - h / 2, w, h)
# glyph centre in font units: x 233.5, y 350 -> keep it on the icon centre (512, 512)
gpath = (f'<path d="{path}" fill="#EDEFEA" stroke="#E5383B" stroke-width="40.6" stroke-linejoin="round" '
         f'paint-order="stroke" transform="translate({512 - G * 233.5:.1f},{512 + G * 350:.1f}) scale({G:.4f},-{G:.4f})"/>')
art = f'<g transform="translate(512 512) scale({BAR}) translate(-512 -512)">{rects}</g>{gpath}'
icon = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"><rect width="1024" height="1024" fill="#E5383B"/>{art}</svg>'
fg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">'
      f'<g transform="translate(512 512) scale({FG}) translate(-512 -512)">{art}</g></svg>')
open(f'{OUT}/icon.svg', 'w').write(icon)
open(f'{OUT}/foreground.svg', 'w').write(fg)
def png(svgf, out, size):
    subprocess.run(['rsvg-convert', '-w', str(size), '-h', str(size), svgf, '-o', out], check=True)
png(f'{OUT}/icon.svg', f'{OUT}/icon.png', 1024)
png(f'{OUT}/foreground.svg', f'{OUT}/foreground.png', 1024)
png(f'{OUT}/icon.svg', f'{OUT}/mark.png', 256)
Image.open(f'{OUT}/icon.png').convert('RGB').save(f'{OUT}/icon.png')
Image.open(f'{OUT}/mark.png').convert('RGB').save(f'{OUT}/mark.png')
# splash: the icon as a rounded square (480 px, radius 100) centred on a 768 transparent canvas
tile = Image.open(f'{OUT}/icon.png').convert('RGBA').resize((480, 480), Image.LANCZOS)
mask = Image.new('L', (480, 480), 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, 479, 479), 100, fill=255)
tile.putalpha(mask)
canvas = Image.new('RGBA', (768, 768), (0, 0, 0, 0))
canvas.paste(tile, (144, 144), tile)
canvas.save(f'{OUT}/splash.png')
print('done', BAR, G, FG)
