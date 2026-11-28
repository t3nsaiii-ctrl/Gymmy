import pdfplumber, re, json, sys
pdf = pdfplumber.open(sys.argv[1])
out = []
for i, p in enumerate(pdf.pages):
    txt = p.extract_text() or ''
    m = re.search(r'WEEK\s*(\d+)\s*DAY\s*(\d+)\s*([A-Z ]+)', txt)
    if not m: continue
    title = m.group(0).split('\n')[0].strip()
    crop = p.crop((36, 100, 560, 790))
    tables = crop.extract_tables({'vertical_strategy': 'lines', 'horizontal_strategy': 'lines', 'snap_tolerance': 3, 'intersection_tolerance': 5})
    rows = []
    for t in tables:
        for r in t:
            rows.append([(c or '').replace('\n', ' ').strip() for c in r])
    out.append({'page': i + 1, 'title': title, 'rows': rows})
json.dump(out, open('/home/claude/raw_tables.json', 'w'), indent=1)
print(len(out))
for o in out[:2]:
    print(o['page'], o['title'])
    for r in o['rows']: print(r)
