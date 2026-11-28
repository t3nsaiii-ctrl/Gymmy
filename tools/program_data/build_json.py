import json, re
raw = json.load(open('/home/claude/raw_tables.json'))
names = {'LOWER A': 'Lower A', 'UPPER A': 'Upper A', 'LOWER B': 'Lower B', 'UPPER B': 'Upper B'}
def clean(s): return re.sub(r'\s+', ' ', s).strip()
weeks = {}
for o in raw:
    m = re.match(r'WEEK\s*(\d+)\s*DAY\s*(\d+)\s*(.*)', o['title'])
    w, d, rest = int(m.group(1)), int(m.group(2)), m.group(3).strip()
    name = names.get(rest, 'Met Con')
    groups, cur = [], None
    for r in o['rows'][2:]:
        r = [clean(c) for c in r]
        if all(c == '' for c in r[2:]) and r[0]:
            cur = {'name': r[0].replace('Prehab/ Core', 'Prehab / Core'), 'note': r[1], 'exercises': []}
            groups.append(cur)
            continue
        if not r[0]: continue
        if cur is None:
            cur = {'name': '', 'note': '', 'exercises': []}; groups.append(cur)
        cur['exercises'].append(dict(zip(['name', 'notes', 'wuSets', 'wuReps', 'sets', 'reps', 'rpe', 'tempo', 'rest'], r)))
    weeks.setdefault(w, []).append({'week': w, 'day': d, 'name': name, 'groups': groups})
out = {'title': 'Get Lean', 'weeks': [sorted(weeks[w], key=lambda x: x['day']) for w in sorted(weeks)]}
assert len(out['weeks']) == 12 and all(len(x) == 5 for x in out['weeks'])
json.dump(out, open('/home/claude/gym_tracker/assets/get_lean.json', 'w'), separators=(',', ':'))
n = sum(len(g['exercises']) for wk in out['weeks'] for d in wk for g in d['groups'])
print('exercises', n)
import collections
print(collections.Counter(e['rest'] for wk in out['weeks'] for d in wk for g in d['groups'] for e in g['exercises']).most_common(40))
print(collections.Counter(e['sets'] for wk in out['weeks'] for d in wk for g in d['groups'] for e in g['exercises']))
