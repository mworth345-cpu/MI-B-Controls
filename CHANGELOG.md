# Changelog: MI B-Controls

Blender-style controls for Mine-imator. Place, move and rotate objects
intuitively, so technical details fade and you focus on the creative part.

Directed and tested by @mine_nation (mworth345), built with AI assistance.
Based on the open-source Mine-imator 2.x (MIT, project format 34).

## v40.7 (2026-12-28)

### New in v40.7

- Copy Transform is back to the v39 system. The newer copy transform
  changes from v40.4 to v40.6 are scrapped, so rigs behave the way
  they did in v39. Copy Position Rotate on means the position orbits
  in target space with the orientation untouched. Rotate off means
  only the position is copied and the object still moves with the
  target.
- Constraint target pickers filter out the object itself and its
  children and child parts from the list, like MICB. Constraint
  cycles between separate objects are still allowed, so a Torso
  controller can Copy Position the Body while the Body uses Bend IK
  targeting the Torso.
- Children of a Copy Position object now register in the same frame
  instead of trailing behind, and marking constrained objects for
  update is faster.
- Everything else from v40.6, v40.5, v40.4, v40.3, v40.2, v40.1, v40,
  v39 and v38 below is included.

## v40.6 (2026-12-28)

### New in v40.6

- Copy Position Rotate on now also rotates the object with the target,
  on top of moving and orbiting with it. Your own rotation keys still
  apply on top, and toggling Rotate recaptures the offset so nothing
  jumps. Rotate off is unchanged: only the position is copied.
- The main part is isolated from that rotation. Bend IK reads the
  controller rotation you authored, not the rotated copy, so a torso
  controller can rotate with the body while the body still bends once
  from your authored rotation and never amplifies.
- Everything from v40.5, v40.4, v40.3, v40.2, v40.1, v40, v39 and
  v38 below is included.

## v40.5 (2026-12-28)

### New in v40.5

- Constraint target pickers work like MICB: an object cannot target
  itself or its own children, but constraint cycles between separate
  objects are still allowed.
- The Blender style modal controls toggle now sits directly above the
  Gizmos and guides dropdown in Settings, Controls.
- Copy Position Rotate now matches MICB exactly. Rotate on: the
  position is evaluated in target space, so the object moves and orbits
  with the target and its orientation is never overwritten. Rotate off:
  only the position is copied, so the object moves with the target but
  does not orbit or rotate. Toggling Rotate recaptures the offset so
  nothing jumps.
- Everything from v40.4, v40.3, v40.2, v40.1, v40, v39 and v38 below
  is included.

## v40.4 (2026-12-28)

### New in v40.4

- Modelbench CB vertex edited models now render with their vertex
  offsets, including under bend, like in MICB.
- Copy Position Rotate works like MICB again. Rotate on: the position
  is evaluated in target space, so the object moves and orbits with a
  turning target and its orientation is never overwritten. Rotate off:
  only the position is copied, so the object still moves with the
  target but does not orbit or rotate with it. Imported MICB, HCl and
  Vexel rigs work as authored, and toggling Rotate recaptures the
  offset so nothing jumps.
- Constraint evaluation now works like MICB: a first pass with authored
  values and Bend IK, then a second pass that applies the constraints.
  Cycles read the first pass result instead of looping, so rigs behave
  the same as in MICB, and children and dependents still settle in the
  same frame with no lag.
- The gizmo and axis guide settings moved into a dropdown in Settings,
  Controls. The dropdown is hidden when Blender modal controls are off,
  and those settings only apply while modal controls are on. With modal
  controls off, the default gizmos follow the transform tool modes, and
  the position and rotation gizmos follow the transform orientation.
- Position now has a mirror button with the same icon as Rotation. Both
  mirror icons fade away with the other icons when the mouse moves off.
- Everything from v40.3, v40.2, v40.1, v40, v39 and v38 below is included.

## v40.3 (2026-12-28)

Download `MI-B-Controls-Windows-v40.3.zip` from the GitHub release, unzip
it anywhere, and run `Mine-imator.exe`. No installer.

### New in v40.3

- Constraint cycles are now allowed for all constraints: Copy Position,
  Copy Rotation, Copy Scale, Copy Bend, Bend IK, Look-at and Drivers can
  point back at each other. For example, a Torso controller can Copy
  Position the Body while the Body uses Bend IK targeting the Torso, so
  the controller follows the bent torso like in MICB, HCl and Vexel.
  Evaluation uses a fixed order and settles in the same frame, so cycles
  do not crash, jitter or trail one frame behind. Extra settle passes
  only run when a cycle is actually hit, so scenes without cycles keep
  the same speed.
- Everything from v40.2, v40.1, v40, v39 and v38 below is included.

## v40.2 (2026-12-28)

Download `MI-B-Controls-Windows-v40.2.zip` from the GitHub release, unzip
it anywhere, and run `Mine-imator.exe`. No installer.

### New in v40.2

- Copy Position with Rotate off still moves: the object now moves and
  orbits with its target either way. Rotate only controls whether the
  object also turns with the target. With Rotate off it keeps its own
  authored orientation while still following the target. If a project
  was saved with Rotate off under the old behaviour, toggle Rotate off
  and on once (or re-pick the target) so the offset is recaptured at
  the current position.
- Everything from v40.1, v40, v39 and v38 below is included.

## v40.1 (2026-12-28)

Download `MI-B-Controls-Windows-v40.1.zip` from the GitHub release, unzip
it anywhere, and run `Mine-imator.exe`. No installer.

### New in v40.1

- Copy Position Rotate works again: with Rotate on, the object now turns
  with its target as well as orbiting it. Your own rotation keys and
  rotation drivers still apply on top, so rigs do not break the way they
  did in the old Rotate. If a project already has Rotate on, toggle it
  off and on once (or re-pick the target) so the offset is recaptured
  and nothing snaps.
- Everything from v40, v39 and v38 below is included.

## v40: final version (2026-12-28)

Download `MI-B-Controls-Windows-v40.zip` from the GitHub release, unzip it
anywhere, and run `Mine-imator.exe`. No installer. Your existing
Mine-imator install is untouched, this is a separate folder.

### New in v40

- Duplicating a rig no longer scales it: constraint and driver targets
  inside the duplicated tree now point at the copies, not the original.
- Children of a Copy Position object no longer trail one frame behind.
- Motion path frame number size can be changed in Settings, Controls.
- Fixes from a full code audit: imported constraint cycles (A copies B,
  B copies A) no longer crash, Bake no longer changes channels it does
  not write, the motion path updates after easing and constraint edits,
  and motion path sampling no longer disturbs particles or audio.
- Everything from v39 and v38 below is included.

## v39 (2026-12-28)

Download `MI-B-Controls-Windows-v39.zip` from the GitHub release, unzip it
anywhere, and run `Mine-imator.exe`. No installer. Your existing
Mine-imator install is untouched, this is a separate folder.

### New in v39

- **Forced compatibility**: projects and files saved by builds using a
  newer project format (for example HCl 35 or Vexel 45) now open here
  instead of being refused. A dialog says: "This file was made with a
  newer version of Mine-imator. Forced compatibility is enabled .( some
  things may break.)" Press **OK** to open it anyway, or **Cancel** to
  cancel the import and leave your current project untouched.
- Unknown values from newer builds are ignored on load. Newer features
  may break, and saving writes project format 34, so newer data can be
  lost on save. Keep the original file if it must go back to HCl or
  Vexel.
- Everything from v38 below is included: Blender-style G/R/S/B controls,
  Copy Transform constraints, Bake to keyframes, Drivers, Bend IK,
  Look-at, Limit, per-object motion paths, keyframe colour tags, UI
  scaling, gizmo and axis guide options, performance options, and the
  optional MCP bridge (off by default).

## v38: first public compiled release (2026-12-28)

Download `MI-B-Controls-Windows-v38.zip` from the GitHub release, unzip it
anywhere, and run `Mine-imator.exe`. No installer. Your existing
Mine-imator install is untouched, this is a separate folder.

### New since the last shared builds

- **Motion paths (per object)**: in Object properties → Appearance, not
  Settings. Toggle it on and a dropdown appears (hidden while off) with:
  - path colour picker
  - **Show frame numbers** on the path, like Blender, with filters:
    - *Frame numbers with tag*: All, or only numbers at keyframes with a
      chosen colour tag (numbers draw in the tag colour)
    - *Only show keyed frames*: numbers only on keyed frames
  - **Within range of marker**: show only the part of the path within a
    set number of frames of the timeline marker
  - **Custom motion path origin**: a 3D cursor ring in the path colour
    that becomes the path's origin instead of the object's origin. Drag it
    in the viewport or set Origin X/Y/Z in the panel; it can parent to the
    **bent half** of a limb, so a leg's path follows the lower leg.
  - The path includes constraints, IK and Follow Path results, is cached
    (max ~121 sampled points, so a 1-minute animation stays light), and
    clears properly when keyframes are deleted.
  - **Freeze motion path while dragging** (Settings → Controls, on by
    default): the path holds still while you drag and updates when you let
    go, so dragging stays at full FPS. Turn it off for a live-updating path.
- **Keyframe colour tags**: right-click a keyframe (or several selected
  keyframes) → *Keyframe colour tag...* → None / red / yellow / green /
  blue / purple. Tagged keyframes draw in that colour on the timeline,
  save/load and copy/paste with the keyframe, and work with the motion
  path frame-number filter above.
- **Mirror rotation button** is now always visible (it used to fade in
  only while hovering other icons).
- **Z-up is always on** for Blender transforms; its toggle is hidden
  (turning it off never applied to the Blender controls anyway).
- Copy constraint panels no longer have their own Bake dropdowns, the
  general **Bake to keyframes** covers them, and it hides itself when no
  copy target is selected.
- **Removed:** the experimental graph editor (too laggy) and the timeline
  interpolation icons (buggy). Transitions still work the normal way via
  the keyframe editor. They may return if they can be made fast/reliable.

### Full feature list

#### 1. Blender-style controls: the big one
- **G** move, **R** rotate, **S** scale, **B** bend. Press a key, move the
  mouse, click to confirm. Right-click or Esc cancels exactly, no
  leftover change.
- **GG** place mode slides the object along the ground/surface. **RR**
  free rotate and **BB** free bend (trackball style).
- **X / Y / Z** during a transform locks to that axis; **Shift+X / Y / Z**
  locks to a plane.
- Type a number during a transform for an exact value. **Alt+G / R / S**
  clears position / rotation / scale.
- **Shift+B** box-selects several objects at once (option: mostly-covered
  objects select their parent).
- Mouse direction always matches object direction, no inverted movement,
  from any camera angle.
- Controls keep working with overlays hidden, for a clean viewport.
  Separate move / rotate / scale / bend tools, Z-up by default.

#### 2. Orientation and pivot
- Header buttons at the top of the viewport: **Global** = world axes,
  **Local** = the object's own axes, **View** = camera axes.
- **Individual** = each object around itself. **Median** = around the
  group centre. **Active** = around the last selected object.
- Orientation and pivot keep working even when the Blender modal tools
  are turned off, the normal gizmos follow them too.
- Bend always uses Individual, like bending a limb at its joint.

#### 3. Copy Transform constraints
- One object follows another, live, every frame. **Copy Position,
  Rotation, Scale or Bend** from a target, each in its own dropdown.
- Pick axes with the X / Y / Z buttons, set Offset and Blend %. Picking a
  target keeps your object exactly where it is, the offset fills in for
  you, no jumping.
- **Rotate** works like MICB: on, the position orbits around the target
  as it turns and your object's orientation is left alone; off, only
  the position is copied, so the object moves with the target without
  orbiting or rotating. Copy Rotation is the one that turns the object.
  **Bent half** follows the bent half of a limb.
- An object can't copy itself or its own children, like MICB, but
  constraint cycles between separate objects are allowed and evaluate
  the MICB way. Everything is keyframable (targets can change
  mid-animation) and Ctrl+Z undoes.
- Uses the same value names as MICB, so Copy constraints and Bend IK made
  in MICB import and work here. Unchanged constraints are skipped when
  evaluating, so big rigs stay responsive.

#### 4. Bake to keyframes: export anywhere
- Baking writes a live constraint result as normal keyframes, over a
  frame range you choose. Range and Step decide how many keyframes you
  get.
- Bake covers Copy, Bend IK, Drivers, Limit, Look-at, IK and Follow
  Path. Inactive constraints hide their Bake section, so panels stay tidy.
- After baking and removing, the project is stock-compatible: it opens
  and plays the same in normal Mine-imator and other builds.
- One Ctrl+Z undoes the whole bake.

#### 5. Drivers
- One value drives another, like in Blender. Example: an object's Scale
  drives its Position, so it rises as it grows.
- Press **+** to add a driver, up to 5. Pick the Source, the Source
  value, and what it Sets. Remove clears a slot; numbering stays tidy.
- Ratio sets strength (negative mirrors). Offset shifts only the driven
  channel. **Map a range** remaps input values to an output range first.
- Drivers can drive themselves and can chain together, with cycle
  protection.

#### 6. Bend IK, Look-at and Path
- **Bend IK** turns a target's rotation into bend: useful for hands and
  feet. Influence and Offset controls, offset auto-captured so nothing
  jumps.
- **Look-at** faces a target automatically, with Blend and Offset.
- The built-in IK and Follow Path constraints are bakeable too.

#### 7. Limit constraint
- Set a minimum and maximum that nothing can pass, for Position,
  Rotation, Scale or Bend, per axis, each in its own dropdown.
- Limits apply last, on top of everything: even if a Copy Transform or a
  Driver tries to push past, the limit blocks it.

#### 8. Motion paths and keyframe tags
- See "New since the last shared builds" above.

#### 9. UI scale and interface
- UI scaling from 70% to 125%, so panels fit smaller screens, 80% fits
  a 1366×768 laptop screen comfortably.
- Advanced mode only, dark theme by default, no startup popups, no
  shortcut-bar clutter.
- Collapsible dropdown sections keep constraint panels tidy; a **?** help
  button explains Bake and Step where you need it.
- One-click mirror rotation button in the Rotation section.

#### 10. Gizmos and axis guides
- Red / green / blue axis guide lines through the pivot, semi-transparent;
  the locked axis shows brighter. All three axes stay visible from every
  angle.
- Guides are customisable: on/off, opacity (25 / 50 / 75 / 100%),
  length, and which transforms show them (G / R / S / GG).
- Gizmos are customisable per tool: move, rotate, scale and bend gizmos
  can show for the active tool, always, or hidden. Optional trackball
  rotation ring (off by default).
- With overlays off, gizmos and guides hide but the controls still work.

#### 11. Performance options
- Viewport resolution scale (100 / 90 / 85 / 80 / 75 / 50%) for smoother
  playback on weaker laptops.
- Optional idle frame cap (off by default) saves power when nothing is
  moving.
- Constraint evaluation skips anything unchanged; motion paths are
  cached and can freeze while dragging (see above).

#### 12. Extra toggles (Settings → Controls)
- **Chaotic pivot rotation** (off by default): restores the old
  double-rotation behaviour, for deliberate randomness.
- Invert free rotation, box-select parent option, trackball gizmo toggle,
  freeze-motion-path-while-dragging toggle.
- Unstable or confusing toggles are hidden rather than removed, so
  nothing breaks underneath.

#### 13. MCP bridge: AI control (optional)
- An optional bridge lets an AI assistant help inside the editor: create
  objects and characters, set keyframes, move the camera, take
  screenshots.
- **Off by default.** Settings → Program → MCP bridge. Turn it off when
  finished, while it is on, anything that can write to its folder can
  control the project. There is no password/token.

### Compatibility and honest caveats
- Project format 34 (stock Mine-imator 2.x). From v39, projects saved
  by builds using higher formats (for example HCl 35 or Vexel 45) open
  with forced compatibility after an OK/Cancel warning. Some things may
  break, and saving writes format 34.
- Constraint/tag/motion-path values use extra value names stock
  Mine-imator ignores on load, **Bake to keyframes** before sharing a
  project with stock/other builds if the motion must survive there.
- The custom motion-path origin drags in the view plane (it isn't a
  separate selectable timeline object); the object itself still moves
  with the normal and Blender controls.
- Windows build. Source is public in this repo; builds are compiled with
  GitHub Actions.

### Credits
Directed and tested by @mine_nation (mworth345). Built with AI
assistance. Based on Mine-imator by David Norgren / stuffbydavid (MIT).
