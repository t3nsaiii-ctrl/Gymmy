"""Build assets/foods_au.json from FSANZ's AUSNUT 2023 and Australian Food Composition Database (AFCD Release 3).

Sources (Food Standards Australia New Zealand):
  AUSNUT 2023 - Food details, Food nutrient profiles, Food measures
    https://www.foodstandards.gov.au/science-data/food-nutrient-databases/ausnut/data-files
  AFCD Release 3 - Nutrient profiles
    https://www.foodstandards.gov.au/science-data/food-nutrient-databases/afcd/data-files

Usage:
  python3 tools/afcd/build_foods_au.py AUSNUT_details.xlsx AUSNUT_profiles.xlsx AUSNUT_measures.xlsx \
      AFCD_profiles.xlsx assets/foods_au.json

Each food: [id, name, kcal, protein, carbs, fat, ml, [[portion label, amount], ...]]
- AUSNUT foods come first (id "au:<survey id>"); AFCD foods are added when AUSNUT doesn't
  have the same food key or name (id "afcd:<food key>").
- Energy = "Energy with dietary fibre" (kJ, as on Australian labels) / 4.184; carbs = available
  carbohydrate with sugar alcohols.
- Drinks are per 100 mL (ml = 1) and their portions are in ml; everything else per 100 g.
"""
import json, re, sys
import openpyxl

det_f, prof_f, meas_f, afcd_f, out = sys.argv[1:6]

def sheet(path, name=None, header_row=2):
    wb = openpyxl.load_workbook(path, read_only=True)
    ws = wb[name] if name else wb.worksheets[1]
    rows = list(ws.iter_rows(values_only=True))
    hdr = [re.sub(r'\s+', ' ', str(h or '')).strip() for h in rows[header_row]]
    return hdr, [r for r in rows[header_row + 1:] if r and r[0]]

def col(hdr, prefix):
    return next(i for i, h in enumerate(hdr) if h.lower().startswith(prefix.lower()))

def num(v, d=0.0):
    try:
        return float(v)
    except (TypeError, ValueError):
        return d

DRINK_WORDS = ('milk, cow, fluid', 'beverage', 'smoothie', 'milkshake', 'iced coffee', 'coffee, ', 'tea, ',
               'juice', 'soft drink', 'cordial', 'water,', 'energy drink', 'sports drink', 'kombucha',
               'chai latte, made', 'hot chocolate', 'cocktail', 'mixed drink', 'wine', 'beer', 'cider', 'spirit')
DRY_WORDS = ('powder', 'dry', 'leaves', 'granules', 'concentrate', 'mix,', 'mix powder', 'beans', 'bag')

def drink(cls, name, sg):
    n = name.lower()
    if any(w in n for w in DRY_WORDS) and 'made' not in n and 'prepared' not in n and 'from' not in n:
        return False
    return str(cls).startswith(('11', '29')) or any(n.startswith(w) or w in n for w in DRINK_WORDS) and sg > 0

# ---- AUSNUT ----
dh, drows = sheet(det_f, 'Food details')
sg_of = {str(r[0]): num(r[col(dh, 'Specific gravity')], 0) for r in drows}

ph, prows = sheet(prof_f, 'Food nutrient profiles')
ix = dict(id=0, key=1, name=col(ph, 'Food name'), kj=col(ph, 'Energy with dietary fibre'), p=col(ph, 'Protein'),
          f=col(ph, 'Total fat'), c=col(ph, 'Available carbohydrate, with sugar alcohols'))

mh, mrows = sheet(meas_f, 'AUSNUT 2023')
mi = dict(id=0, q=col(mh, 'Quantity'), d=[col(mh, f'Descriptor {k}') for k in (1, 2, 3, 4)],
          g=col(mh, 'Gram amount'), v=col(mh, 'Volume'))
portions = {}
for r in mrows:
    d1 = str(r[mi['d'][0]] or '').strip()
    if not d1 or d1 == 'density':
        continue
    q = num(r[mi['q']], 1)
    extra = [str(r[i]).strip() for i in mi['d'][1:] if r[i] not in (None, '')]
    label = f"{q:g} {d1}" + (f", {', '.join(extra)}" if extra else '')
    portions.setdefault(str(r[mi['id']]), []).append((label, num(r[mi['g']]), num(r[mi['v']])))

foods, keys, names = [], set(), set()
for r in prows:
    sid, key, name = str(r[ix['id']]), str(r[ix['key']] or ''), str(r[ix['name']]).strip()
    sg = sg_of.get(sid, 0) or 1.0
    ml = 1 if drink(sid[:2], name, sg_of.get(sid, 0)) else 0
    k = sg if ml else 1.0  # per 100 mL = per 100 g x specific gravity
    pts = []
    for label, g, v in sorted(portions.get(sid, []), key=lambda x: x[1]):
        amount = (v if v > 0 else g / sg) if ml else g
        if amount > 0 and label not in [p[0] for p in pts]:
            pts.append([label, round(amount, 1)])
    foods.append([f'au:{sid}', name,
                  round(num(r[ix['kj']]) * k / 4.184, 1), round(num(r[ix['p']]) * k, 1),
                  round(num(r[ix['c']]) * k, 1), round(num(r[ix['f']]) * k, 1), ml, pts[:6]])
    keys.add(key)
    names.add(name.lower())

# ---- AFCD foods AUSNUT doesn't have ----
wb = openpyxl.load_workbook(afcd_f, read_only=True)
def afcd(name):
    rows = list(wb[name].iter_rows(values_only=True))
    hdr = [re.sub(r'\s+', ' ', (h or '')).strip() for h in rows[2]]
    return hdr, {r[0]: r for r in rows[3:] if r[0]}
sh, solids = afcd('All solids & liquids per 100 g')
lh, liquids = afcd('Liquids only per 100 mL')
def aix(h):
    return dict(cls=1, name=3, kj=col(h, 'Energy with dietary fibre'), p=col(h, 'Protein'), f=col(h, 'Fat, total'),
                c=col(h, 'Available carbohydrate, with sugar alcohols'))
si, li = aix(sh), aix(lh)
added = 0
for key, r in solids.items():
    name = str(r[3]).strip()
    if key in keys or name.lower() in names:
        continue
    use, i, ml = r, si, 0
    lr = liquids.get(key)
    if lr is not None and drink(lr[1], name, 1):
        use, i, ml = lr, li, 1
    foods.append([f'afcd:{key}', name, round(num(use[i['kj']]) / 4.184, 1), round(num(use[i['p']]), 1),
                  round(num(use[i['c']]), 1), round(num(use[i['f']]), 1), ml, []])
    added += 1

foods.sort(key=lambda x: x[1].lower())
json.dump({
    'source': 'AUSNUT 2023 and Australian Food Composition Database (Release 3), Food Standards Australia New Zealand',
    'foods': foods,
}, open(out, 'w'), ensure_ascii=False, separators=(',', ':'))
print(f'{len(foods)} foods ({len(foods) - added} AUSNUT + {added} AFCD-only), '
      f'{sum(f[6] for f in foods)} drinks, {sum(1 for f in foods if f[7])} with portions')
