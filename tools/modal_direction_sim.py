#!/usr/bin/env python3
"""v21 modal direction sim (Brooks: mouse left sometimes moves object
right). Root cause: stock gizmo drag vec points along the DRAWN arrow,
which flips to face camera (view_control_move_flip_axis); stock code
negates by flip to convert arrow-space movement to +axis value.
Modal move recomputes vec along true +axis but kept negate(flip) ->
inverted whenever flip. Modal scale axis never recomputed vec (stale
flipped arrow vec). Scale plane applied flip negation to a true
world delta. Fix: modal paths use true-axis vec and no flip negation;
stock gizmo drag unchanged."""
import math
# screen projection of +X axis for camera azimuths: sx = cos(az)
for az_deg in range(0,360,15):
    sx=math.cos(math.radians(az_deg))
    if abs(sx)<0.1: continue
    flip = sx<0  # arrow flipped to face camera when +axis points away/left
    # mouse moves screen-left (-1) ; object screen movement should be -1 sign
    mouse=-1.0
    # OLD modal move: vec along +axis (sx), distance *= negate(flip)
    vecdot = (1 if sx>0 else -1)*mouse  # normalized dot approx sign
    dist_old = vecdot * (-1 if flip else 1)
    screen_old = dist_old * (1 if sx>0 else -1)
    # NEW: no flip negation
    dist_new = vecdot
    screen_new = dist_new * (1 if sx>0 else -1)
    assert screen_new==mouse, az_deg
    if flip:
        assert screen_old==-mouse  # old inverted exactly when flipped
print("axis move: old inverted iff flip, new follows mouse all azimuths PASS")
# scale axis: old stale vec = flipped arrow dir; new vec = +axis
for az_deg in range(0,360,15):
    sx=math.cos(math.radians(az_deg))
    if abs(sx)<0.1: continue
    flip=sx<0
    mouse=1.0 # drag right: scale up when axis points right, down when left (follow mouse along axis)
    vec_old = -sx if flip else sx
    dist_old = (1 if vec_old>0 else -1)*mouse
    dist_new = (1 if sx>0 else -1)*mouse
    # following mouse means moving mouse along +axis screen dir increases scale
    assert dist_new == (1 if sx>0 else -1)
    if flip: assert dist_old==-dist_new
print("axis scale: old inverted iff flip, new follows +axis screen dir PASS")
# rotate: delta sign must make point on object follow mouse angular travel
# around centre regardless axis facing. Writer Q=Rodrigues(axis,-total).
# Screen angular travel dtheta (CCW positive in math coords, y up);
# mouse angle in screen coords (y down) increases clockwise.
# Existing: ang=direction(mouse->centre), delta=angle_diff*negate(flip)
# where flip = axis pointing away from camera.
# direction(mouse->centre) = mouse_angle+180, differences equal mouse travel.
for facing in (1,-1): # axis toward camera +1
    flip = facing<0
    mouse_travel=10.0 # clockwise on screen
    delta=mouse_travel*(-1 if flip else 1)
    # rotation applied: Rodrigues(axis,-delta). Screen appearance:
    # axis toward camera: positive Rodrigues = CCW; -delta = clockwise when delta>0. follows.
    # axis away: positive Rodrigues appears clockwise; delta<0 -> -delta>0 clockwise. follows.
    applied_screen_clockwise = delta*facing  # >0 means clockwise appearance
    assert applied_screen_clockwise>0
print("rotate: existing flip handling follows mouse both facings PASS (unchanged)")
print("ALL PASS")
