"""Build assets/afcd.json from the FSANZ Australian Food Composition Database (Release 3).

Source: Food Standards Australia New Zealand, "AFCD Release 3 - Nutrient profiles" (Excel),
https://www.foodstandards.gov.au/science-data/food-nutrient-databases/afcd/data-files
Usage: python3 tools/afcd/build_afcd.py <Nutrient_profiles.xlsx> assets/afcd.json

Per food: [key, name, kcal, protein g, carbs g, fat g, ml]
- Energy uses "Energy with dietary fibre, equated (kJ)" (as on Australian labels) / 4.184.
- Carbs use "Available carbohydrate, with sugar alcohols (g)".
- Drinks (beverages, fluid milks and plant milks, alcohol) use the per 100 mL sheet and ml = 1;
  everything else is per 100 g.
"""
import json, re, sys
import openpyxl

src, out = sys.argv[1], sys.argv[2]
wb = openpyxl.load_workbook(src, read_only=True)

def table(name):
    rows = list(wb[name].iter_rows(values_only=True))
    hdr = [re.sub(r'\s+', ' ', (h or '')).strip() for h in rows[2]]
    col = lambda prefix: next(i for i, h in enumerate(hdr) if h.startswith(prefix))
    idx = dict(
        key=0, cls=1, name=3,
        kj=col('Energy with dietary fibre'),
        p=col('Protein'),
        f=col('Fat, total'),
        c=col('Available carbohydrate, with sugar alcohols'),
    )
    return {r[0]: r for r in rows[3:] if r[0]}, idx

solids, si = table('All solids & liquids per 100 g')
liquids, li = table('Liquids only per 100 mL')

DRINK_NAMES = ('milk, cow, fluid', 'milk, goat', 'beverage', 'oat beverage', 'soy beverage', 'almond beverage',
               'rice beverage', 'coconut beverage', 'smoothie', 'milkshake', 'iced coffee')

def is_drink(r):
    cls = str(r[li['cls']])
    n = (r[li['name']] or '').lower()
    return cls.startswith('11') or cls.startswith('29') or any(n.startswith(d) or d in n for d in DRINK_NAMES)

def num(v):
    try:
        return float(v)
    except (TypeError, ValueError):
        return 0.0

foods = []
for key, r in solids.items():
    use, ix, ml = r, si, 0
    lr = liquids.get(key)
    if lr is not None and is_drink(lr):
        use, ix, ml = lr, li, 1
    kj = num(use[ix['kj']])
    foods.append([
        key,
        (use[ix['name']] or '').strip(),
        round(kj / 4.184, 1),
        round(num(use[ix['p']]), 1),
        round(num(use[ix['c']]), 1),
        round(num(use[ix['f']]), 1),
        ml,
    ])
foods.sort(key=lambda x: x[1].lower())
json.dump({
    'source': 'Australian Food Composition Database - Release 3, Food Standards Australia New Zealand (FSANZ)',
    'foods': foods,
}, open(out, 'w'), ensure_ascii=False, separators=(',', ':'))
print(len(foods), 'foods,', sum(f[6] for f in foods), 'drinks in ml')
