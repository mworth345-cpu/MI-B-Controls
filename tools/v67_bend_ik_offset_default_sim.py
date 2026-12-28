import pathlib,re,sys
root=pathlib.Path(__file__).resolve().parent.parent
s=(root/'GmProject/scripts/tl_value_default/tl_value_default.gml').read_text()
# parse case groups -> return
defaults={}
for m in re.finditer(r'((?:\s*case e_value\.(\w+):)+)\s*return ([^\n]+)',s):
    for name in re.findall(r'case e_value\.(\w+):',m.group(1)): defaults[name]=m.group(3).strip()
fails=[]
for n in ['COPY_SCALE_OFFSET_X','COPY_BEND_OFFSET_Y','LOOK_AT_OFFSET_Z','BEND_IK_OFFSET_X','BEND_IK_OFFSET_Y','BEND_IK_OFFSET_Z']:
    if defaults.get(n)!='0': fails.append(f"{n} default {defaults.get(n)} != 0")
for n,v in [('LIMIT_POS_MIN_X','-1000'),('LIMIT_POS_MAX_X','1000'),('LIMIT_SCALE_MIN_Z','-1000')]:
    if defaults.get(n)!=v: fails.append(f"{n} default {defaults.get(n)} != {v}")
print('FAIL',fails) if fails else print('ALL PASS bend ik offset defaults 0, limits unchanged')
sys.exit(1 if fails else 0)
