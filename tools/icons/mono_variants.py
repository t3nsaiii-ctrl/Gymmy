import subprocess
G = open('/home/claude/icons/glyph_G.txt').read()
FLOOR, CHALK, RED = '#181B1F', '#EDEFEA', '#E5383B'

def glyph(cx, cy, h, color, stroke=None, sw=0):
    s = h / 716.0
    w = 399 * s
    tx = cx - w / 2 - 34 * s
    ty = cy + h / 2 - 8 * s
    st = f' stroke="{stroke}" stroke-width="{sw / s:.1f}" stroke-linejoin="round" paint-order="stroke"' if stroke else ''
    return f'<path d="{G}" fill="{color}"{st} transform="translate({tx:.1f},{ty:.1f}) scale({s:.4f},{-s:.4f})"/>'

def barbell(cx, cy, length, scale=1.0, color=FLOOR):
    """Rounded barbell: pill plates, rounded collars, round bar ends."""
    s = scale
    bar_h = 38 * s
    out = f'<rect x="{cx-length/2:.1f}" y="{cy-bar_h/2:.1f}" width="{length:.1f}" height="{bar_h:.1f}" rx="{bar_h/2:.1f}" fill="{color}"/>'
    for side in (-1, 1):
        # distances from centre outward: collar, big plate, small plate
        parts = [(length/2 - 150*s, 22*s, 92*s), (length/2 - 112*s, 66*s, 250*s), (length/2 - 50*s, 48*s, 176*s)]
        for d, w, h in parts:
            x = cx + side * d - w / 2
            out += f'<rect x="{x:.1f}" y="{cy-h/2:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{w/2:.1f}" fill="{color}"/>'
    return out

def svg(body, bg=RED):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"><rect width="1024" height="1024" fill="{bg}"/>{body}</svg>'

opts = {
    # Behind: full-width barbell, G sits on top with a red keyline so the overlap reads cleanly
    'r_behind': svg(barbell(512, 512, 860) + glyph(512, 512, 600, CHALK, stroke=RED, sw=34)),
    # Below: G raised, barbell resting underneath like a base
    'r_below': svg(glyph(512, 430, 520, CHALK) + barbell(512, 805, 760, 0.85)),
    # Above: barbell held overhead, G underneath
    'r_above': svg(barbell(512, 225, 760, 0.85) + glyph(512, 610, 520, CHALK)),
}
for k, v in opts.items():
    open(f'/home/claude/icons/{k}.svg', 'w').write(v)
    subprocess.run(['rsvg-convert', '-w', '1024', '-h', '1024', f'/home/claude/icons/{k}.svg', '-o', f'/home/claude/icons/{k}_1024.png'], check=True)
