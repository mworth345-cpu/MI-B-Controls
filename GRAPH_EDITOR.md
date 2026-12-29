# Graph editor build (fresh stock Mine-imator 2.0.2)

Separate tree so the graph editor can stabilise here before being
ported into MI B-Controls. Based on David's original Mine-imator
source (app reports 2.0.2), no MI B-Controls features included.

## What was added

- **Graph toggle in the timeline header** (right side, before the
  pop-out button). On: the graph replaces the keyframe body, the
  header (play controls etc.) stays.
- **Channel tree** on the left lists only the selected object
  (`tl_edit`), like HCl. Selecting another object replaces the
  tree and curves with that object's. Under its plain name
  header are **Position / Rotation / Scale / Bend** dropdowns,
  each expanding to **X / Y / Z** channels.
- **Hide (eye) toggle on the right side of category and
  channel rows**. The selected object's row has no dropdown
  chevron and no eye (always expanded and visible). Hiding a
  category hides its channels.
- **Independent channel graphs**: Normalize is on by default, so
  each channel fits its own value range to the plot height.
  Turning Normalize off shares one value scale across channels.
- Curves sample the stock transitions. Dragging a point edits that
  keyframe's normal value. Bezier handles appear on the selected
  keyframe's outgoing segment and on segments already set to
  bezier; dragging a handle writes the stock
  `TRANSITION="bezier"` + `EASE_IN/OUT_X/Y` values (ghost handles
  seed linear 1/3, 2/3). No custom curve data is saved, so edits
  open in stock Mine-imator/Vexel as-is. One undo entry per drag.
- Navigation mirrors the timeline: Ctrl+wheel zoom at cursor,
  Shift+wheel horizontal, plain wheel value pan (channel-list
  scroll over the panel), middle-drag pan, click ruler to move
  the marker. Icon toolbar (help / normalize / auto / fit / pop) at the right end of the frame bar; Pop hides the channel panel so the plot takes the full width.

## Performance

The earlier in-fork graph editor was scrapped as laggy, so this
one only ranges/draws expanded + visible channels, only samples
segments intersecting the visible frame window, caps samples by
segment pixel width (max 20), draws handles only where needed,
and culls channel-tree rows outside the panel.

## Files changed vs stock

- New: `GmProject/scripts/tab_timeline_graph/`
- New: `GmProject/scripts/action_graph_kf_edit/` (undo for drags)
- `GmProject/scripts/tab_timeline/tab_timeline.gml` (header toggle
  + graph body branch)
- `GmProject/scripts/app_startup_interface_timeline/...` (state)
- `GmProject/datafiles/Data/Languages/english.milanguage` (labels
  under `timeline/`, keys `timelinegraph*`)
- `GmProject/Mine-imator.yyp` (script registration)
- `tools/graph_editor_sim.py` (logic + wiring sims, ALL PASS)

HCl video pass: only animated channels listed (Position X/Y, no flat Z), click X/Y/Z row selects that channel (Ctrl multi), selected row/curve highlighted, other curves dim, handles only on selected channel, pin + eye icons right of channel (pin keeps the curve plotted while its object/category is collapsed or hidden), Auto (Auto Clamped) toolbar button smooths selected channel keys.

HCl look pass: 282px near-black channel panel with list icon + Channels header, black plot, value grid with labels, frame ruler ticks, toolbar order help / normalize (curve icon) / auto (handle-curve icon) / frame-all (expand icon) / panel (external icon), teal selected channel row and playhead with top handle, cyan bottom range bar, curves run flat past first/last key. Icons are the closest stock Mine-imator spr_icons (HELP_CIRCLE, EASE_IN_OUT, EASE_CUSTOM, MAXIMIZE, EXTERNAL, PIN_SMALL, VISIBLE_SMALL/HIDDEN_SMALL, LIST_BULLETED_SMALL, chevrons): the HCl folder on hand has no loose icon files, its icons are embedded in the closed HCl exe, so none were copied. Not compiled yet, per Brooks's gate. His editor check is the finish line once compiled.

Option B pass (Brooks confirmed): real Blender-style absolute
handles per channel. 60 GRAPH_* values appended at the end of
e_value (12 transform channels x MODE + right/left handle frame
and value offsets); MODE 0 inherits the stock shared transition
(old projects unchanged, only changed values saved), MODE 1 on a
keyframe makes the outgoing segment custom for that one channel
only. graph_curve_eval_segment is shared by graph drawing and
tl_update_values_ease, so dragging Position X cannot change Y/Z,
Rotation, Scale or Bend; flat channels can overshoot. Seeding
from linear/stock-bezier is exact, other easing presets seed
linear thirds (approximation). Auto writes Auto-Clamped absolute
handles for the selected channel only, with one undo entry;
handle drags undo across both segment ends. UI is back to the
default Mine-imator timeline look (theme colours, default list
width and row height) with the graph icons/layout added, no HCl
replica styling. Caveats: stock/Vexel ignore GRAPH_* values and
fall back to the shared transition (Bake Graph Curves is a later
stage); handle types (aligned/vector/free), box select and
multi-key dragging are later stages. Sims ALL PASS, not compiled
per Brooks's gate; his editor check is the finish line.

Split pass (Brooks asked): inserting a keyframe inside a custom
segment subdivides the cubic exactly (de Casteljau), so the
curve shape is preserved: neighbour handles shrink, the new
keyframe gets the curve value at its frame plus its own
left/right handles and MODE 1, per custom channel only;
inherit channels untouched. Wired into user insert paths only
(keyframe create, create-at-marker, edit-at-marker auto-create
and their redo), not paste/load/move. Removing the inserted
keyframe (undo or delete) restores the neighbours' original
handles while they are still adjacent and unedited since.
Sims ALL PASS including shape preservation, flat overshoot,
near-end and double splits. Not compiled; Brooks's editor
check is the finish line.

Default-timeline UI pass (Brooks screenshot: labelled toolbar
overlapping the ruler): graph mode no longer draws its own
timeline. tab_timeline keeps the default header, frame bar,
search/filter, marker, markers and horizontal scrollbar, and
passes its list/bar/keyframe-area rects to tab_timeline_graph,
which only swaps list rows for the channel tree and the
keyframe area for curves, with value numbers down the left of
the plot drawn over the curves. The previous graph-build icons
return (help, normalize, auto, fit, pop) at the right end of
the default frame bar; the ruler labels/ticks and bar marker
drag reserve that space so nothing overlaps. Pop expands the
default layout full width (ruler and plot stay aligned) and
hides search/channels. Default list/keyframe interactions are
gated off in graph mode; bar marker/region drag, list resize
and horizontal scrollbar stay. Sims ALL PASS, not compiled;
Brooks's editor check is the finish line.

Selected-object-only pass (Brooks, HCl behaviour): the graph
now builds rows and channels from `tl_edit` only, not every
visible timeline. Selecting an object shows only that object;
other objects do not appear even if their channels were pinned
or selected earlier. Pins now only keep a selected-object
curve plotted while its category is collapsed or hidden, and
channel selection from a previously selected object no longer
dims the current object's curves or hides its handles. With no
selected object the graph shows the select-a-timeline label and
no curves. Sims ALL PASS, not compiled; Brooks's editor check
is the finish line.

Clip pass (Brooks screenshot: curve painting past the timeline
over the viewport/panels): grid, curves, handles, points and
value labels are now drawn inside native clip_begin/clip_end
(same as stock draw_bezier_graph) cut to the plot rect, and
channel rows are clipped to the list area, so overshoot or
value pan can no longer paint outside the timeline. The old
segment x-clamp that bent slopes at the plot edges is gone
(the clip cuts exactly), and point/handle grabbing now also
requires the mouse inside the plot, so a clipped-off handle
is not clickable above the timeline. Sims ALL PASS, not
compiled; Brooks's editor check is the finish line.

Marker-edit pass (Brooks): with the Graph toggle on, moving or
editing an object no longer changes a selected keyframe away
from the marker (stock behaviour). tl_value_set_start only
marks selected keyframes at the marker as edit targets in graph
mode; selected timelines then edit the marker keyframe, or
create one there (curve split applies) if none exists. Selected
keyframes elsewhere are untouched, and their selection is kept.
Repeated field edits only merge into the previous undo entry
when they target the exact same keyframes, so moving the marker
cannot retarget an old entry. Graph off: stock behaviour
unchanged. Sims ALL PASS, not compiled; Brooks's editor check
is the finish line.

Easier point selection pass (Brooks: hard to select a
point/key): points draw 7px (9px selected, was 5px) and
handles 7px, with a 12px grab radius around each (was a
12x12 box). When channels overlap the nearest point/handle
wins instead of the first drawn, and a point beats its own
handle when both are under the mouse. Hovering a point or
handle draws an accent outline and a hand cursor. The grab
offset is preserved while dragging, so clicking a point to
select it does not snap its value to the mouse. Sims ALL
PASS including nearest-overlap, point-vs-handle, radius and
no-snap checks. Not compiled; Brooks's editor check is the
finish line.

Eye cascade + performance pass (Brooks screenshot: Position eye
closed but X/Y eyes still open; then "also graph performance"):
a category eye now closes/opens its X/Y/Z channel eyes with it,
and opening a channel eye opens its category eye, so no open eye
sits under a closed one. Performance, no behaviour change:
animated detection + value ranges for all 12 channels come from
one pass over the selected object's keyframes (was a full scan
per channel for animated plus another per visible channel for
ranges, every frame); the curve loop binary-searches the visible
keyframe window and only visits those keys plus one neighbour
each side (was every key, every channel, every frame); linear
and flat inherit segments draw as one line instead of 2-20
sampled steps; the shared stock ease of a segment is sampled
once and reused by all inherit channels (guarded to segments
starting at the immediate predecessor key); custom segments
fetch handles once per segment instead of per sample, and the
cubic solver uses Newton steps inside a bisection bracket
(typically under 8 iterations, was a fixed 24; this also speeds
playback of custom channels). Sims ALL PASS including
single-pass equivalence on random data, window indices
(inside/before/after/gap/edges), Newton vs 60-step bisection on
300 random handle sets, and eye cascade both ways. Not compiled;
Brooks's editor check is the finish line (category eye closes
X/Y/Z eyes; scrub a long animation zoomed in and compare FPS).

Object icon pass (Brooks screenshot): the selected object's
plain name header at the top left of graph mode now draws the
stock bulleted-list icon in the accent colour immediately left
of the object name. It is decorative only: still no dropdown
and no eye on that row, and clicking the icon/name keeps the
object selected. Sims ALL PASS, not compiled; Brooks's editor
check is the finish line.

Left-spill pass (Brooks screenshot: red/green fan across the
channel list): frame 0 was scrolled under the list, so early
curve samples sat left of the plot. The old draw clamped only
x (max(sx, plotx) to the sample x), so every wholly-left sample
drew a line back across the list. All plot lines (grid, curves,
handles, flat extensions) now go through graph_draw_line_clipped,
a Liang-Barsky geometric clip to the plot rect: wholly-outside
samples draw nothing, crossing samples start exactly on the edge
at the interpolated height. This is in addition to the native
clip shader, so the spill cannot return even if the shader clip
is inactive. Point/handle boxes only draw with their centre
inside the plot. Sims ALL PASS including screenshot-geometry
left samples, edge crossing, right/top/bottom and corner clips.
Not compiled; Brooks's editor check is the finish line.

Right scrollbar pass (Brooks: "add a scroll bar to the
right"): graph mode now has a stock-style vertical value
scrollbar in a reserved 12px strip at the right of the plot
(tab_timeline always reserves the strip in graph mode, Pop
included, so the layout does not jump when the stock list
scrollbar appears/disappears; the stock vertical scrollbar
itself stays graph-off only). Virtual content is three plot
heights: thumb centred = no pan, thumb top = panned one full
value range up (higher values), thumb bottom = one full range
down (lower values), so dragging the thumb down reveals lower
values like a normal scrollbar. Page-clicking the track jumps
too. pan_v is clamped to one range each way (wheel and
middle-drag pan were unbounded before) and stays the source
of truth: wheel over the plot or the strip and middle-drag
pan move the thumb, thumb drag/page moves pan_v, Fit recentres
it. Dedicated timeline_graph_ver_scroll object, so the stock
timeline list scroll position is untouched. Sims ALL PASS
including thumb centre/top/bottom mapping, drag-down-lowers,
round-trip and clamp checks. Not compiled; Brooks's editor
check is the finish line.

Wheel-pan stretch pass (Brooks: scrolling stretched the graph
up/down): the shared value axis shifted vmin first, then the
vmax line recomputed (vmax - new vmin), so the shown range
shrank as pan grew and plain wheel/middle-drag/scrollbar pan
stretched or compressed curves vertically. The shared range is
now captured once (panrange) before shifting both ends, like
the per-channel Normalize ranges already did, so pan only
moves the graph and never changes its height. Sims ALL PASS
including span preserved at pan -1..1 and wheel-notch
round-trip. Not compiled; Brooks's editor check is the finish
line.

Shift+wheel Y-scale pass (Brooks: "shift + scroll wheel scale
the graph on the y axis"): Shift+wheel over the graph now
scales the Y axis around the value under the cursor instead
of scrolling horizontally. Wheel up multiplies the shown
value range by 0.8 (graph taller), wheel down by 1.25
(shorter), exact inverses, clamped 0.05..20; pan adjusts so
the cursor value stays under the mouse. Pan is now a
fraction of the scaled range, so the right scrollbar always
pans one shown range each way at any scale, and plain wheel
still only pans. Fit resets pan and Y scale. Works on the
shared axis and per-channel Normalize ranges. Sims ALL PASS
including cursor-value fixed at five heights both directions,
inverse notches restore, and scale clamps.

Normalize axis pass (Brooks: hitting Normalize showed no
numbers on the left): the Normalize branch drew quarter grid
lines but never added value labels. It now labels the left
axis with the normalized scale, 0 at the bottom to 1 at the
top in quarter steps (0, .25, .5, .75, 1 at default pan/scale);
pan and Shift+wheel Y-scale shift/stretch the labels with the
grid, so each number is the normalized value at its line.
Sims ALL PASS, not compiled; Brooks is collecting more bugs,
his editor check is the finish line.

Transform dropdown pass (Brooks: dropdown for each transform
is buggy): the category chevron is a stock icon button firing
on mouse release, while the category label handler fires on
press, and the label click box covered the chevron, so one
chevron click toggled the dropdown twice and it never
opened/closed. The category label box now starts right of the
chevron (object/channel rows keep the wider box). Also,
collapsing a category now hides its curves unless that
channel itself is pinned; before, any pin anywhere let every
collapsed category's curves back in. Sims ALL PASS (223
checks) including chevron/label single-toggle and collapsed
inclusion. Not compiled/pushed; Brooks is collecting more
bugs, his editor check is the finish line.

Object icon correction (Brooks sent the wrong icon before):
the selected object's name header now draws the stock
hierarchy icon (icons.HIERARCHY_SMALL, verified against his
screenshot frame) instead of the bulleted-list icon, and the
name starts 8px further right (labelx indentx + 24 on the
object row) so icon and name have a visible space between
them instead of looking connected. Click box widened to
match. Sims ALL PASS, not compiled/pushed; Brooks is
collecting more bugs, his editor check is the finish line.
The object name itself is now drawn in the accent colour
too, matching its hierarchy icon.

Channels button + affected-channel keying (Brooks's video:
channel rows Position/Rotation/Scale X/Y/Z with a list-icon
button; icons same): a Channels icon button
(icons.LIST_BULLETED_SMALL, the video's list icon) sits in the
timeline header next to Graph. On, the graph channel panel
shows every Position/Rotation/Scale/Bend X/Y/Z channel, flat
ones included; off, animated-only as before. With Channels
AND graph mode both on, moving/changing an object keys only
the affected channels: 12 GRAPH_<channel>_KEYED values are
appended after the 60 curve values (default 1 = keyed, so
legacy keyframes key everywhere and only unkeyed 0 saves).
A keyframe created by an edit starts unkeyed on all transform
channels (except channels an insert split a custom curve on,
and except the very first keyframe, which keys the base pose);
tl_value_set keys each channel actually changed, recording
flag flips in history so undo unkeys. Evaluation
(tl_update_values_ease), graph stats/curves/points and Auto
only use keyframes keyed for that channel, interpolating
between its own keyed neighbours (custom handles or the
segment's stock transition), so no keyframe is inserted into
other channels' curves. Caveats: seamless repeat keeps the
stock segment path; insert-keyframe action still keys
everything (stock); stock/Vexel ignore GRAPH_*_KEYED and
would pin every channel at such keyframes (bake later).
Sims ALL PASS (252 checks). Not compiled/pushed; Brooks is
collecting bugs, his editor check is the finish line.

Per-channel interpolation pass (Brooks: transition stopped
working after graph-editing a channel; Blender interpolation
is per channel; right-click transition = selected channel +
selected key only, same in Show Channels mode): MODE is now
the channel interpolation mode for the segment leaving a
keyframe. 0 inherit stock shared TRANSITION, 1 custom
absolute bezier handles, 2 named transition stored per
channel in 12 new GRAPH_<channel>_TRANSITION values appended
after the keyed flags (84 graph values total, default empty
= inherit, only chosen names save). Picking a transition
with graph channel(s) selected writes MODE 2 + name for
those channels only on the selected keyframe(s), targeting
the selected key segment instead of the graph marker key;
other channels and the stock transition are untouched.
Right-click in the graph plot opens the transition menu only
when a channel and a keyframe are selected. Same rule when
Show Channels mode is on without graph mode. Picking a
transition with no channel selected (or both modes off)
writes the stock transition and clears every channel to
MODE 0, so the shared transition works again after graph
handle edits. Evaluation and graph drawing use the channel
transition for MODE 2 (bezier uses the stock ease sliders),
MODE 0 keeps the shared progress/cache exactly, handles hide
on named presets, split preserves MODE 2 on both halves,
Keyframe settings and the transition menu show the selected
channel's effective transition, and stock ease sliders hide
for MODE 1 custom handles. Sims ALL PASS. Not compiled/
pushed; Brooks is collecting bugs, his editor check is the
finish line. Stock/Vexel ignore GRAPH_*_TRANSITION and fall
back to the shared transition until Bake exists.

Point drag X/Y + Show Channels removed (Brooks): dragging a
key point in graph mode now moves it in both X and Y at once.
X is the whole keyframe's frame (Mine-imator keys are shared
by every channel), snapped to a whole frame and clamped
between the neighbouring keyframes so it cannot land on or
cross another key; list order and the key's index hold, so
one undo entry (valueid -1 = position in the graph snapshot)
restores frame and value together. Y edits the grabbed
channel's value as before, grab offset preserved. The Show
Channels mode is removed: no Channels button in the timeline
header, no show-all channel rows (animated-only again, a
selected flat channel still lists), and its language strings
are gone. Affected-channel keying and selected-channel
transitions now belong to graph mode alone: moving/changing
an object with Graph on keys only the affected channels.
Sims ALL PASS, not compiled; Brooks's editor check is the
finish line.

Bezier button in OTHER (Brooks: named transitions locked him
out of the bezier handles; screenshot showed OTHER with only
linear/instant in Simple mode): the stock Bezier transition
button was Advanced-mode-only, so it never appeared in OTHER
for him. It now shows whenever graph mode is on, Simple mode
included. Picking Bezier with channel(s) selected no longer
writes a named MODE 2 transition; it writes MODE 1 custom
absolute handles for the selected channel(s) on the selected
keyframe(s), seeded from the segment's current shape (exact
for linear/stock bezier, linear-thirds for other presets,
stored handles kept when already custom), transition name
cleared, other channels and the stock transition untouched,
one undo entry (snapshot deduplicated when segments share a
keyframe; segment end is the next keyframe keyed for that
channel). So after picking e.g. Ease Out Cubic (handles
hidden), Bezier in OTHER gives the handles straight back.
Picking Bezier with no channel selected keeps stock behaviour
(shared bezier transition, modes cleared to inherit). Sims
ALL PASS, not compiled; Brooks's editor check is the finish
line.

Affected-channel keying fix (Brooks: moving an object still
keyed all the other channels): the viewport move/scale gizmos
write all three axes every drag frame, including a zero delta
for the axes not being dragged, and tl_value_set keyed every
channel it was handed. A channel now keys only when its value
actually changes (beyond snap_min residue), so dragging the X
arrow keys Position X only, a plane drag keys its two axes,
and a zero drag keys nothing. The keyed-flag history entry is
now recorded on every call, flip or not, so combined-drag
history slots stay in the same order every frame (previously
a first-frame-only flag entry shifted the following axes'
slots); the original old flag is preserved on combine frames,
so undo still unkeys a channel keyed mid-drag. Note the build
Brooks tested still required Channels + Graph together; graph
mode alone carries affected keying since Show Channels was
removed, and that change plus this fix are uncompiled. Sims
ALL PASS including gizmo X/plane/zero drags and stable drag
history slots. Not compiled; Brooks's editor check is the
finish line.

Delete key in graph mode (Brooks: deleting a key also
deleted the rest of the key on the same frame, and pressing
Delete deselected the object): stock delete destroyed the
whole shared keyframe, and tl_keyframes_remove deselected
the timeline that owned it. Now, with channel(s) selected,
Delete (and the context-menu delete) unkeys only those
channels on the selected keyframe(s) of the edited object
(GRAPH_<channel>_KEYED = 0, one undo entry via
action_graph_kf_edit); the keyframe, the other channel keys
on the same frame and the object selection all stay, and
the channel interpolates between its neighbouring keyed
keyframes. Curve data is kept, so re-keying that channel at
the frame brings its handles back; pressing Delete again on
an already-unkeyed channel does nothing instead of falling
through to a whole-keyframe delete. With no channel
selected (or graph off) Delete keeps the stock
whole-keyframe delete, except graph mode now keeps the
object selected afterwards (only the keyframe selection is
cleared in tl_keyframes_remove, which also covers cut in
graph mode; cut still removes the whole keyframe). Sims ALL
PASS (314 checks). Not compiled; Brooks's editor check is
the finish line.

Affected-key + same-frame X drag fix (Brooks: still keying
other channels; dragging a key in X also moved the other
channels' keys on the same frame; example: only Y animated,
move X at frame 10, only X should get a key). Root causes:
Mine-imator keyframes are shared, legacy keyframes are keyed
for every channel, an insert inside a custom segment split
and keyed untouched channels, and point-drag X moved the
whole shared keyframe. Fixes: (1) a fresh edit keyframe
starts unkeyed on every channel, and tl_value_set_done
restores the insert split + unkeys channels the edit did
not affect, so moving X inside Y's custom segment adds no
Y point and Y's curve is unchanged (redo re-applies this);
(2) an edit landing on an existing shared keyframe prunes
redundant channel keys there (value exactly on that
channel's own curve between its neighbouring keyed keys);
affected channels, MODE 1/2 channels, the first keyframe
and real peaks stay, pruned flags ride the same history
entry so undo rekeys them. Note a redundant authored key
(value exactly on the curve) is pruned too; the curve does
not change. (3) A channel keys only when the edit's delta
actually moves it (absolute property/paste writes still
key), and plane gizmos no longer snap untouched axes.
(4) Point-drag X detaches the grabbed channel onto a
carrier keyframe keyed only for that channel when other
channels are keyed on the same frame, so only it moves in
X (bounds are the channel's own neighbouring keys); release
merges back into the original or an existing keyframe at
the target frame, otherwise the carrier stays as that
channel's own key. Undo is a whole keyframe-list snapshot
(ds_lists) because count/order can change. Sims ALL PASS
including Brooks's Y-only/X-at-10 example, detach/merge/
merge-back, prune keeps peak, split-restore and redo
source checks. Not compiled/pushed; Brooks's editor check
is the finish line (Y animated, move X at frame 10: only
an X point appears there; drag that X point sideways: Y's
key stays on its frame; undo puts everything back).

Graph preferences (Brooks: customisability dropdown in
Program settings, settings must actually work): Settings >
Program > "Graph preferences" collapse dropdown with
(1) Live curve toggle (default on) with question-mark help:
while dragging a key/handle the viewport object moves in
real time (tl_update_values + tl_update_matrix every drag
frame; previously only values updated, so the pose waited
for a marker move). Off: curve still tracks the mouse but
the pose only updates on release, faster on big rigs;
release always applies the pose, and Auto/undo/redo now
update matrices too. (2) Curve resolution 4-64 (default
20): most samples drawn between two keys, steps scale
with segment width (ceil(width * res / 200), capped at
res; default matches the old width/10 cap 20). (3) Curve
thickness 1-6px (default 2): curve segments and flat
extensions draw wide via graph_draw_line_clipped's new
width arg (native draw_line_width_color, same geometric
clip + clip shader + alpha); grid and handle lines stay
1px. All three persist in settings (program map), load
and actions clamp to the limits (unlimited-values cannot
exceed them), and the graph clamps again when reading.
Sims ALL PASS (369 checks). Not compiled/pushed; Brooks's
editor check is the finish line (drag a handle with Live
curve on: object follows; off: object jumps on release;
resolution 4 vs 64 smoothness; thickness 1 vs 6).

Compiled 2026-12-29 (Brooks: compile): affected-key/X-detach
+ Graph preferences. Three Actions failures first, all
CppGen typing: nested prune pairs flattened, variable named
pi renamed (math constant clash), snapshot history written
through its handle (with() gave the function no self scope;
found by running CppGen/Linux locally and reading
Scripts4.cpp). Run 52586930550 succeeded (~5m57s), artifact
29,218,292 bytes, SHA256
3dcd2cd3b1bf844e879a775c614daeae69afceb17a77674dd6618510a14e472e,
saved to Desktop\Mine-imator MCP Builds\graph (size+hash
verified via Tailscale). Main still 8cc2ba5 v41.1, no graph
release. Not GUI-verified; Brooks's editor check is the
finish line.
