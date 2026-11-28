import math, subprocess
G = open('/home/claude/icons/glyph_G.txt').read()
FLOOR, MAT, STEEL, RIM, CHALK = '#181B1F', '#21262B', '#2C3238', '#3A4249', '#EDEFEA'
RED, BLUE, YEL, GRN = '#E5383B', '#3A7BEA', '#F4C430', '#2FB36A'

def glyph(cx, cy, h, color):
    # glyph bounds x 34..433, y -8..708 (font units, y up)
    s = h / 716.0
    w = 399 * s
    tx = cx - w / 2 - 34 * s
    ty = cy + h / 2 - 8 * s  # baseline so that glyph is vertically centred
    return f'<path d="{G}" fill="{color}" transform="translate({tx:.1f},{ty:.1f}) scale({s:.4f},{-s:.4f})"/>'

def svg(body, bg):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"><rect width="1024" height="1024" fill="{bg}"/>{body}</svg>'

def arc(cx, cy, r, a0, a1):
    p = lambda a: (cx + r * math.sin(math.radians(a)), cy - r * math.cos(math.radians(a)))
    x0, y0 = p(a0); x1, y1 = p(a1)
    large = 1 if (a1 - a0) % 360 > 180 else 0
    return f'M{x0:.1f} {y0:.1f} A{r} {r} 0 {large} 1 {x1:.1f} {y1:.1f}'

opts = {}
# A: bumper plate with G
opts['a_plate'] = svg(
    f'<circle cx="512" cy="512" r="420" fill="{RED}"/>'
    f'<circle cx="512" cy="512" r="420" fill="none" stroke="#C92F32" stroke-width="18"/>'
    f'<circle cx="512" cy="512" r="345" fill="none" stroke="#C92F32" stroke-width="10"/>'
    f'<circle cx="512" cy="512" r="300" fill="#D33437"/>'
    + glyph(512, 512, 430, CHALK), FLOOR)

# B: barbell end with plates descending (red, blue, yellow, green)
plates = [(RED, 640, 118), (BLUE, 560, 104), (YEL, 470, 92), (GRN, 380, 80)]
x = 300
parts = [f'<rect x="96" y="486" width="832" height="52" rx="26" fill="{CHALK}"/>',  # bar
         f'<rect x="240" y="440" width="44" height="144" rx="12" fill="{CHALK}"/>']  # collar
for c, h, w in plates:
    parts.append(f'<rect x="{x}" y="{512 - h/2}" width="{w}" height="{h}" rx="22" fill="{c}"/>')
    parts.append(f'<rect x="{x + w*0.18:.0f}" y="{512 - h/2 + 26}" width="{w*0.12:.0f}" height="{h - 52}" rx="6" fill="#000" opacity="0.12"/>')
    x += w + 14
parts.append(f'<rect x="{x + 6}" y="456" width="40" height="112" rx="12" fill="{CHALK}"/>')  # outer collar
opts['b_plates'] = svg(''.join(parts), FLOOR)

# C: rest-timer ring with G
opts['c_timer'] = svg(
    f'<circle cx="512" cy="512" r="330" fill="none" stroke="{STEEL}" stroke-width="104"/>'
    f'<path d="{arc(512, 512, 330, 0, 270)}" fill="none" stroke="{RED}" stroke-width="104"/>'
    f'<circle cx="512" cy="512" r="262" fill="none" stroke="{RIM}" stroke-width="6"/>'
    + glyph(512, 512, 330, CHALK), FLOOR)

# D: chalk G on red with a barbell through it
opts['d_monogram'] = svg(
    glyph(512, 512, 600, CHALK)
    + f'<rect x="70" y="490" width="884" height="44" rx="22" fill="{FLOOR}"/>'
    + f'<rect x="120" y="402" width="56" height="220" rx="16" fill="{FLOOR}"/>'
    + f'<rect x="190" y="432" width="40" height="160" rx="12" fill="{FLOOR}"/>'
    + f'<rect x="848" y="402" width="56" height="220" rx="16" fill="{FLOOR}"/>'
    + f'<rect x="794" y="432" width="40" height="160" rx="12" fill="{FLOOR}"/>', RED)

for k, v in opts.items():
    open(f'/home/claude/icons/{k}.svg', 'w').write(v)
    subprocess.run(['rsvg-convert', '-w', '512', '-h', '512', f'/home/claude/icons/{k}.svg', '-o', f'/home/claude/icons/{k}.png'], check=True)
print(list(opts))
