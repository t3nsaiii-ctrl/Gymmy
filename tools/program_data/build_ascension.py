import json
# ('x', name, sets, reps, note)  standalone  |  ('s', label, [(name, reps, note), ...], sets, note)  superset
P = {}
P[1] = {
 'Upper A': [('x','Barbell Bench Press','3','10',''),('x','Dumbbell Seated Shoulder Press','3','10',''),
   ('x','Cable Seated Single Arm Row','3','10',''),('x','Lat Machine Wide Grip Pulldown','3','10',''),
   ('s','Superset A',[('Cable Rope Tricep Extension','10',''),('Cable Rope Hammer Curl','10','')],'3',''),
   ('s','Superset B',[('Incline Push Up','10',''),('Dumbbell Lateral Raise','10','')],'3',''),
   ('x','Hollow Body Hold','3','60 seconds','')],
 'Lower A': [('x','Barbell Back Squat','3','10',''),('x','Kettlebell Sumo Deadlift','3','10',''),
   ('x','Machine Leg Press','3','10',''),('x','Machine Seated Leg Extension','3','10',''),
   ('x','Dumbbell Forward Lunge','3','10',''),('x','Machine Seated Calf Raise','3','10',''),
   ('s','Superset A',[('Elbow Plank','60 seconds',''),('Plank Shoulder Tap','10 each side','')],'3','Core work')],
 'Upper B': [('x','Dumbbell Incline Bench Press','3','10',''),('x','Dumbbell Incline Bench Row','3','10',''),
   ('x','Cable Standing Chest Fly','3','10',''),('x','Lat Machine Reverse Grip','3','10',''),('x','Face Pull','3','10',''),
   ('s','Superset A',[('Dumbbell Incline Alternating Curl','10',''),('Dumbbell Seated Tricep Press','10','')],'3',''),
   ('s','Superset B',[('Medicine Ball Squat & Press','10',''),('Cross Body Mountain Climber','20 crossovers','')],'3','')],
 'Lower B': [('x','Barbell Deadlift','3','10',''),('x','Barbell Hip Thrust','3','10',''),
   ('x','Double Kettlebell Front Squat','3','10',''),('x','Machine Lying Leg Curl','3','10',''),('x','Dumbbell Step Up','3','10',''),
   ('s','Superset A',[('Mini Band Monster Walks','10',''),('BOSU Dome Up Glute Bridge','10','')],'3','Coach note: will change the mini band monster walks.'),
   ('x','Palloff Press','3','10','')],
}
P[2] = {
 'Lower': [('x','Barbell Back Squat','3','10',''),('x','Kettlebell Sumo Deadlift','3','10',''),('x','Dumbbell Reverse Lunge','3','10',''),
   ('s','Superset A',[('Machine Seated Leg Extension','10',''),('Machine Lying Leg Curl','10','')],'3',''),
   ('s','Superset B',[('Cable Rope Tricep Extension','10',''),('Cable Rope Hammer Curl','10','')],'3',''),
   ('x','Calf Raise Farmer Walk','3','10',''),('x','BOSU Dome Glute Bridge','3','10',''),('x','Elbow Plank','3','60 seconds','')],
 'Push': [('x','Barbell Bench Press','3','10',''),('x','Dumbbell Seated Shoulder Press','3','10',''),('x','Machine Assisted Dip','3','10',''),
   ('x','Machine Seated Chest Fly','3','10',''),('x','Dumbbell Seated Tricep Press','3','10',''),
   ('s','Superset A',[('Incline Push Up','10',''),('Dumbbell Lateral Raise','10','')],'3',''),
   ('x','Hollow Body Hold','3','60 seconds','')],
 'Pull': [('x','Barbell Pendlay Row','3','10',''),('x','Lat Machine Wide Grip Pulldown','3','10',''),('x','Kettlebell Single Arm Row','3','10',''),
   ('x','Straight Arm Pulldown','3','10',''),('x','Dumbbell Alternating Hammer Curl','3','10',''),('x','Face Pull','3','10',''),
   ('x','Curl Up Crunch','3','10','')],
 'Full Body': [('x','Barbell Hip Thrust','3','10',''),('x','Kettlebell Goblet Squat','3','10',''),('x','Dumbbell Incline Bench Press','3','10',''),
   ('x','Cable Seated Arm Row','3','10',''),('x','Glute-Ham Raise','3','10',''),
   ('s','Superset A',[('Medicine Ball Squat & Press','10',''),('Plank Shoulder Tap','10','')],'3','')],
}
# Phases 3 and 4: the plan has no sets/reps yet ("To do"); default to 3 sets, reps left to you.
P[3] = {
 'Lower': [('x','Barbell Back Squat','3','',''),('x','Dumbbell Deadlift','3','',''),('x','Machine Leg Press','3','',''),
   ('s','Superset A',[('Dumbbell Rear Foot Elevated Split Squat','',''),('Dumbbell Rear Foot Elevated Split Squat (switch sides)','','')],'3',''),
   ('x','Machine Seated Leg Extension','3','',''),('x','Leg Press Machine Calf Raise','3','',''),
   ('s','Superset B',[('Medicine Ball Slam','',''),('Elbow Plank','','')],'3',''),
   ('x','Elbow Plank','3','','')],
 'Upper': [('x','Barbell Bench Press','3','',''),('x','Barbell Seated Shoulder Press','3','',''),('x','Machine Assisted Dip','3','',''),
   ('x','Machine Seated Chest Fly','3','',''),('x','Incline Push Up','3','',''),
   ('s','Superset A',[('Dumbbell Lateral Raise','',''),('Dumbbell Incline Alternating Curl','',''),('Dumbbell Seated Tricep Press','','')],'3',''),
   ('x','Palloff Press','3','','')],
 'Back': [('x','Barbell Bent Over Row','3','',''),('x','Wide Grip Pull Up','3','',''),('x','Dumbbell Incline Bench Row','3','',''),
   ('s','Superset A',[('Lat Machine Closed Grip Row','12-15',''),('Lat Machine Closed Grip Row (drop set)','6-8','Drop set: reduce the load by about 30%.')],'3',''),
   ('s','Superset B',[('Barbell Bicep Curl','',''),('Cable Rope Hammer Curl','','')],'3',''),
   ('s','Superset C',[('BOSU Dome Up Elbow Side Plank','',''),('Suspension Low Row','','')],'3',''),
   ('x','Face Pull','3','','')],
 'All round': [('x','Barbell Hip Thrust','3','',''),('x','Dumbbell Incline Bench Press','3','',''),('x','Kettlebell Goblet Squat','3','',''),
   ('x','Cable Seated Single Arm Row','3','',''),('x','Face Pull','3','',''),('x','Mountain Climber','3','','')],
}
P[4] = {
 'Lower': [('x','Barbell Back Squat','3','',''),('x','Dumbbell Deadlift','3','',''),('x','Angled Machine Leg Press','3','',''),
   ('x','Dumbbell Step Up','3','',''),('x','Machine Seated Leg Extension','3','',''),('x','Calf Raise Farmer Walk','3','',''),
   ('s','Superset A',[('Medicine Ball Squat & Press','',''),('Elbow Plank','','')],'3','')],
 'Upper': [('x','Barbell Bench Press','3','',''),('x','Dumbbell Seated Shoulder Press','3','',''),('x','Machine Assisted Dip','3','',''),
   ('x','Cable Standing High Fly','3','',''),('x','Dumbbell Lateral Raise','3','',''),('x','Dumbbell Single Arm Overhead Tricep Extension','3','',''),
   ('s','Superset A',[('Palloff Press','',''),('Incline Push Up','','')],'3','')],
 'Back': [('x','Barbell Bent Over Row','3','',''),('x','Wide Grip Pull Up','3','',''),('x','Dumbbell Single Arm Bent Over Row','3','',''),
   ('x','Lat Machine Reverse Grip','3','',''),
   ('s','Superset A',[('Dumbbell Upright Row','',''),('Dumbbell Alternating Hammer Curl','','')],'3',''),
   ('x','BOSU Dome Up Elbow Side Plank','3','',''),('x','Smith Machine Inverted Rows','3','','')],
 'All round': [('x','Barbell Deadlift','3','',''),('x','Dumbbell Incline Bench Press','3','',''),('x','Dumbbell Front Squat','3','',''),
   ('x','Cable Seated Close Grip Row','3','',''),('x','Dumbbell Rear Foot Elevated Split Squat','3','',''),
   ('s','Superset A',[('Lying Straight Leg Raise','',''),('Mountain Climber','','')],'3',''),
   ('x','Face Pull','3','','')],
}
CORE = ('plank', 'hollow body', 'palloff', 'crunch', 'leg raise', 'mountain climber')
def is_core(n): return any(k in n.lower() for k in CORE)
def ex(name, sets, reps, note, rest):
    return {'name': name, 'notes': note, 'wuSets': '', 'wuReps': '', 'sets': sets, 'reps': reps, 'rpe': '', 'tempo': '', 'rest': rest}
def day_groups(items):
    groups = []
    for it in items:
        if it[0] == 'x':
            _, n, s, r, note = it
            gname = 'Core' if is_core(n) else 'Exercises'
            if groups and groups[-1]['name'] == gname and gname == 'Exercises':
                groups[-1]['exercises'].append(ex(n, s, r, note, '90s'))
            else:
                groups.append({'name': gname, 'note': '', 'exercises': [ex(n, s, r, note, '90s')]})
        else:
            _, label, members, s, note = it
            k = len(members)
            exs = [ex(n, s, r, nt, '90s, then repeat the superset' if i == k - 1 else 'None, go straight to the next exercise')
                   for i, (n, r, nt) in enumerate(members)]
            groups.append({'name': label, 'note': note, 'exercises': exs})
    return groups
weeks = []
for w in range(1, 17):
    phase = (w - 1) // 4 + 1
    days = []
    for d, (name, items) in enumerate(P[phase].items(), start=1):
        days.append({'week': w, 'day': d, 'name': name, 'groups': day_groups(items)})
    weeks.append(days)
json.dump({'title': 'Ascension', 'weeks': weeks}, open('/home/claude/gym_tracker/assets/ascension.json', 'w'), separators=(',', ':'))
n = sum(len(g['exercises']) for g in day_groups(sum((list(P[p][k]) for p in P for k in P[p]), [])))
print('weeks', len(weeks), 'days/week', len(weeks[0]), 'exercises per cycle', n)
for p in P: print(p, list(P[p]))
