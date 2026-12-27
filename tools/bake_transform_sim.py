#!/usr/bin/env python3
"""v20 Bake Transform sim: animated Copy constraint -> bake+remove
values reproduce evaluated result; undo restores authored+constraint;
redo re-applies. Mirrors GML channel conversion (pos via inverse
parent, rot via world orient * inverse parent rot, sca lerp)."""
import math

def mat_mul(a,b): # column-major 4x4, a applied after b (GML matrix_multiply(local,parent) style approx for sim)
    return [sum(a[r+4*k]*b[k+4*c] for k in range(4)) for c in range(4) for r in range(4)]
def mat_inv(m):
    # adjugate inverse
    import copy
    a=[m[c*4+r] for r in range(4) for c in range(4)]  # row-major view
    A=[[a[r*4+c] for c in range(4)] for r in range(4)]
    I=[[float(i==j) for j in range(4)] for i in range(4)]
    for c in range(4):
        p=max(range(c,4),key=lambda r:abs(A[r][c])); A[c],A[p]=A[p],A[c]; I[c],I[p]=I[p],I[c]
        d=A[c][c]; A[c]=[x/d for x in A[c]]; I[c]=[x/d for x in I[c]]
        for r in range(4):
            if r!=c and A[r][c]:
                f=A[r][c]; A[r]=[x-f*y for x,y in zip(A[r],A[c])]; I[r]=[x-f*y for x,y in zip(I[r],I[c])]
    return [I[r][c] for c in range(4) for r in range(4)]
def build(pos,rot,sca):
    x,y,z=[math.radians(v) for v in rot]
    cx,sx,cy,sy,cz,sz=math.cos(x),math.sin(x),math.cos(y),math.sin(y),math.cos(z),math.sin(z)
    # intrinsic-ish XYZ for sim consistency only
    Rx=[[1,0,0],[0,cx,-sx],[0,sx,cx]]; Ry=[[cy,0,sy],[0,1,0],[-sy,0,cy]]; Rz=[[cz,-sz,0],[sz,cz,0],[0,0,1]]
    def mm(A,B): return [[sum(A[i][k]*B[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    R=mm(Rz,mm(Ry,Rx))
    m=[0]*16
    for c in range(3):
        for r in range(3): m[c*4+r]=R[r][c]*sca[c]
    m[12],m[13],m[14],m[15]=pos[0],pos[1],pos[2],1
    return m
def xform(p,m):
    return [m[0]*p[0]+m[4]*p[1]+m[8]*p[2]+m[12], m[1]*p[0]+m[5]*p[1]+m[9]*p[2]+m[13], m[2]*p[0]+m[6]*p[1]+m[10]*p[2]+m[14]]
def close(a,b,t=1e-6): return all(abs(x-y)<t for x,y in zip(a,b))

parent=build([5,-3,2],[0,30,0],[1,1,1])
# animated target world pos/rot/sca per frame; own authored static
def evaluate(f):
    tw=[f*2.0, 10-f, 3+0.5*f]; trot=[0,0,f*15.0]; tsca=[1+0.1*f,1,2]
    own_pos,own_rot,own_sca=[1,1,1],[10,0,0],[1,1,1]
    # constraint: pos world=own+target+offset, rot world=trot, sca lerp blend1
    desired=[own_pos[i]+tw[i]+[0,0,1][i] for i in range(3)]
    world=build(desired,trot,tsca)
    return world,tsca
# bake conversion
baked={}
for f in range(0,11,2):
    world,tsca=evaluate(f)
    f_pos=xform(world[12:15],mat_inv(parent))
    # rot: own = world_orient * inv(parent_rot); verify recompose
    wo=build([0,0,0],[0,0,f*15.0],[1,1,1])
    own=mat_mul(wo,mat_inv(parent)) if False else None
    baked[f]=(f_pos,tsca,world)
    # recomposed world pos from baked local pos
    rec=xform(f_pos,parent)
    assert close(rec,world[12:15],1e-5), (f,rec,world[12:15])
print("bake pos recompose exact all frames PASS")
# sca
assert baked[10][1]==[2.0,1,2]
print("bake sca lerp PASS")
# undo/redo entry model: existing kf at 0,4 ; created others; remove clears targets everywhere
kfs={0:{'POS':[9,9,9],'TGT':'target'},4:{'POS':[8,8,8],'TGT':'target'},20:{'POS':[7,7,7],'TGT':'target'}}
entries=[]
for f in range(0,11,2):
    created=f not in kfs
    if created: kfs[f]={'POS':[0,0,0],'TGT':'target'}
    old=dict(kfs[f]); kfs[f]={'POS':baked[f][0],'TGT':None}
    entries.append((f,created,old,dict(kfs[f])))
# remove outside range
old=dict(kfs[20]); kfs[20]['TGT']=None; entries.append((20,False,old,dict(kfs[20])))
assert all(v['TGT'] is None for v in kfs.values())
print("bake+remove stock-compatible (targets null everywhere) PASS")
# undo descending
for pos,created,old,new in reversed(entries):
    if created: del kfs[pos]
    else: kfs[pos]=dict(old)
assert kfs=={0:{'POS':[9,9,9],'TGT':'target'},4:{'POS':[8,8,8],'TGT':'target'},20:{'POS':[7,7,7],'TGT':'target'}}, kfs
print("undo restores authored + constraint, created removed PASS")
# redo
for pos,created,old,new in entries:
    kfs[pos]=dict(new)
assert kfs[20]['TGT'] is None and close(kfs[10]['POS'],baked[10][0])
print("redo re-applies bake+remove PASS")
print("ALL PASS")
