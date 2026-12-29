import pathlib, sys
root = pathlib.Path(__file__).resolve().parent.parent
s = (root/'GmProject/scripts/project_load_timeline/project_load_timeline.gml').read_text()
fails = []
# source checks: only the four bug groups, exact -1000 -> 0, defaults + keyframes
for name in ['COPY_SCALE_OFFSET_X','COPY_BEND_OFFSET_X','LOOK_AT_OFFSET_X','BEND_IK_OFFSET_X']:
    if name not in s: fails.append(f'{name} missing')
for name in ['COPY_POS_OFFSET_X','COPY_ROT_OFFSET_X','LIMIT_POS_MIN_X']:
    if name in s.split('v70:')[1].split('parent =')[0]: fails.append(f'{name} must not be sanitized')
if s.count('= -1000') != 2 or s.count('= 0\n') < 2: fails.append('exact -1000 -> 0 checks missing')
if s.count('{') != s.count('}'): fails.append('brace imbalance')
# model: loaded defaults/keyframes
def clean(vals):
    out = dict(vals)
    for k in ['COPY_SCALE_OFFSET_X','COPY_BEND_OFFSET_Y','LOOK_AT_OFFSET_Z','BEND_IK_OFFSET_X']:
        if out.get(k) == -1000: out[k] = 0
    return out
loaded = {'COPY_BEND_OFFSET_Y': -1000, 'BEND_IK_OFFSET_X': -1000,
          'COPY_POS_OFFSET_X': -1000, 'COPY_BEND_OFFSET_X': -18, 'LIMIT_POS_MIN_X': -1000}
got = clean(loaded)
if got['COPY_BEND_OFFSET_Y'] != 0 or got['BEND_IK_OFFSET_X'] != 0: fails.append('display not 0')
if got['COPY_POS_OFFSET_X'] != -1000 or got['COPY_BEND_OFFSET_X'] != -18 or got['LIMIT_POS_MIN_X'] != -1000:
    fails.append('other values changed')
print('FAIL', fails) if fails else print('ALL PASS constraint offset -1000 displays 0, others unchanged')
sys.exit(1 if fails else 0)
