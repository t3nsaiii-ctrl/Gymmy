"""Regenerate the app icon set with a bigger G and barbell (v2.5.3).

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

src = open('tools/icons/current_icon_D1.svg').read()
rects = ''.join(re.findall(r'<rect x=[^>]*/>', src))
path = re.search(r'<path d="([^"]+)"', src).group(1)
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
