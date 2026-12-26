/// view_control_modal_*()
/// @desc Modal controls (Blender-style): press G/R/S with a selection to transform it
/// by moving the mouse with no button held. Left click or Enter confirms, Esc or
/// right click cancels and restores, X/Y/Z lock to an axis mid-gesture and Shift
/// gives precision (via the existing dragger_multiplier).
/// A modal session reuses the regular gizmo drag machinery: it synthesizes the
/// drag-start the gizmo parts perform on mouse press, lets the per-frame updates
/// in view_control_move/rotate/scale run as usual, and only replaces the
/// "end when the mouse button is released" test with confirm/cancel tests.

/// view_control_modal_request(mode)
/// @arg mode
/// @desc Called from app_update_keyboard when a tool key is pressed. Remembers the
/// request; the session itself is started by view_update_surface on the view the
/// mouse is over, since all gizmo interaction lives in the draw phase.

function view_control_modal_request(mode)
{
	// Modal controls (Blender-style)
	if (view_control_modal || window_busy != "")
		return 0
	
	if (view_second.show && view_second.mouseon)
	{
		view_control_modal_pending = mode
		view_control_modal_pending_view = view_second
	}
	else if (view_main.mouseon)
	{
		view_control_modal_pending = mode
		view_control_modal_pending_view = view_main
	}
}

/// view_control_modal_begin(mode, view)
/// @arg mode
/// @arg view
/// @desc Starts a modal session on the given view, mirroring the drag-start code
/// of the gizmo part functions (view_control_move_pan, view_control_rotate_axis,
/// view_control_scale_all) so the regular drag updates take over from here.

function view_control_modal_begin(mode, view)
{
	// Modal controls (Blender-style)
	if (view_control_modal || window_busy != "" || tl_edit = null)
		return 0
	
	// The edited timeline must support the requested transform
	if (mode = "move" && !tl_edit.value_type[e_value_type.TRANSFORM_POS])
		return 0
	
	if (mode = "rotate" && !tl_edit.value_type[e_value_type.TRANSFORM_ROT])
		return 0
	
	if (mode = "scale" && !tl_edit.value_type[e_value_type.TRANSFORM_SCA])
		return 0
	
	view_control_modal = true
	view_control_modal_mode = mode
	view_control_modal_axis = -1
	view_control_modal_plane_axis = -1
	view_control_modal_numeric = ""
	view_control_modal_free = false
	view_control_modal_total = 0
	view_control_modal_committed = false
	view_control_modal_cancelled = false
	view_control_modal_history_amount = history_amount - history_pos
	view_control_modal_rot_snapshot = []
	view_control_modal_rot_kf_snapshot = []
	for (var n = 0; n < ds_list_size(project_timeline_list); n++)
	{
		var _rtl = project_timeline_list[|n];
		if (_rtl.selected)
		{
			view_control_modal_rot_snapshot[array_length(view_control_modal_rot_snapshot)] = [_rtl, _rtl.value[e_value.ROT_X], _rtl.value[e_value.ROT_Y], _rtl.value[e_value.ROT_Z]]
			// v8: tl.value is only the live/interpolated copy; the stored
			// rotation lives in keyframes (tl_update_values rebuilds
			// tl.value from them). Snapshot those too, or a ROT leak
			// into a keyframe survives the tl.value restore.
			for (var k = 0; k < ds_list_size(_rtl.keyframe_list); k++)
			{
				var _rkf = _rtl.keyframe_list[|k];
				view_control_modal_rot_kf_snapshot[array_length(view_control_modal_rot_kf_snapshot)] = [_rkf, _rkf.value[e_value.ROT_X], _rkf.value[e_value.ROT_Y], _rkf.value[e_value.ROT_Z]]
			}
		}
	}
	
	window_busy = "rendercontrol"
	view_control_pivot_snapshot_take() // Modal controls (Blender-style): Median Point
	view_control_edit_view = view
	view_control_move_distance = 0
	
	if (mode = "move")
	{
		// Free move on the camera-facing plane through the object, like the POS_PAN gizmo
		var normal = vec3_normalize(point3D_sub(cam_from, tl_edit.world_pos));
		
		view_control_plane_start(tl_edit.world_pos, normal)
		view_control_value = point3D(tl_edit.value[e_value.POS_X], tl_edit.value[e_value.POS_Y], tl_edit.value[e_value.POS_Z])
		view_control_edit = e_view_control.POS_PAN
	}
	else if (mode = "rotate")
	{
		// Blender: single R rotates around the view axis (out of screen),
		// following mouse angle around pivot screen center. X/Y/Z lock to
		// orientation axes, R,R is free/trackball. Axis -2 = view axis.
		view_control_modal_axis = -2
		view_control_value = 0
		view_control_edit = e_view_control.ROT_Z
	}
	else if (mode = "scale")
	{
		// Uniform scale, like the SCA_XYZ gizmo
		var coord = point3D_project(tl_edit.world_pos, view_proj_matrix, content_width, content_height);
		
		if (point3D_project_error)
		{
			view_control_modal_reset()
			window_busy = ""
			return 0
		}
		
		view_control_value_scale = point3D(tl_edit.value[e_value.SCA_X], tl_edit.value[e_value.SCA_Y], tl_edit.value[e_value.SCA_Z])
		view_control_scale_amount = 1
		view_control_scale_coords[X] = coord[X]
		view_control_scale_coords[Y] = coord[Y]
		view_control_scale_start = point_distance(mouse_x - content_x, mouse_y - content_y, coord[X], coord[Y]) // v7: travel-based factor, 1 at press
		view_control_edit = e_view_control.SCA_XYZ
	}
}

/// view_control_modal_rotate_value_id(axis)
/// @arg axis
/// @desc Returns the value ID a rotate drag edits for the given axis, mirroring
/// the selection in view_control_rotate (look-at offsets and copied rotations included).

function view_control_modal_rotate_value_id(axis)
{
	// Base 2.0.2 has no look-at/copy-rotation values (Simply Upscaled feature)
	return e_value.ROT_X + axis
}

/// view_control_modal_set_axis(axis)
/// @arg axis
/// @desc Locks the modal session to the given axis. The offset applied so far is
/// folded into the drag-start snapshot and accumulation restarts on the new axis,
/// so the object does not jump when switching.

function view_control_modal_set_axis(axis)
{
	// Modal controls (Blender-style)
	if (!view_control_modal || axis = view_control_modal_axis)
		return 0
	
	if (view_control_modal_mode = "move")
	{
		view_control_value = point3D(tl_edit.value[e_value.POS_X], tl_edit.value[e_value.POS_Y], tl_edit.value[e_value.POS_Z])
		view_control_move_distance = 0
		view_control_flip = view_control_move_flip_axis[axis]
		view_control_edit = e_view_control.POS_X + axis
	}
	else if (view_control_modal_mode = "rotate")
	{
		view_control_value = tl_edit.value[view_control_modal_rotate_value_id(axis)]
		view_control_move_distance = 0
		view_control_edit = e_view_control.ROT_X + axis
	}
	else if (view_control_modal_mode = "scale")
	{
		// Single-axis scale gizmos are not drawn while the frame editor links all scale axes
		if (frame_editor.transform.scale_all)
			return 0
		
		view_control_value = tl_edit.value[e_value.SCA_X + axis]
		view_control_move_distance = 0
		view_control_edit = e_view_control.SCA_X + axis
	}
	
	view_control_modal_axis = axis
	view_control_modal_plane_axis = -1
	view_control_modal_free = false
	view_control_modal_total = 0
	view_control_pivot_snapshot_take() // Modal controls (Blender-style): re-snapshot, totals restart
}

/// view_control_modal_update_keyboard()
/// @desc Per-step modal keyboard handling (axis locks), called from app_update_keyboard.

function view_control_modal_update_keyboard()
{
	// Modal controls (Blender-style)
	if (!view_control_modal)
	{
		// A request whose view never started a session (eg. the selection was lost) expires
		if (view_control_modal_pending != "" && tl_edit = null)
		{
			view_control_modal_pending = ""
			view_control_modal_pending_view = null
		}
		
		return 0
	}
	
	// Watchdog: if the drag ended through another path (eg. the edited timeline
	// was removed), drop the session instead of leaving the modal state stuck
	if (window_busy != "rendercontrol")
	{
		view_control_modal_restore_rot() // v8: no-op unless mode is move
		view_control_modal_reset()
		return 0
	}
	
	// R,R = free/trackball rotation (Blender)
	if (view_control_modal_mode = "rotate" && keyboard_check_pressed(ord("R")) && !view_control_modal_free)
	{
		view_control_modal_free = true
		view_control_modal_axis = -1
		view_control_modal_total = 0
		view_control_pivot_snapshot_take()
	}
	
	// Shift+X/Y/Z = plane lock (exclude that axis), X/Y/Z = axis lock
	if (keyboard_check_pressed(ord("X")))
		{ if (keyboard_check(vk_shift)) view_control_modal_set_plane(X) else view_control_modal_set_axis(X) }
	if (keyboard_check_pressed(ord("Y")))
		{ if (keyboard_check(vk_shift)) view_control_modal_set_plane(Y) else view_control_modal_set_axis(Y) }
	if (keyboard_check_pressed(ord("Z")))
		{ if (keyboard_check(vk_shift)) view_control_modal_set_plane(Z) else view_control_modal_set_axis(Z) }
	
	// Numeric type-in: digits, dot, minus, backspace (G X 2 Enter, R Z 45, S 2)
	for (var d = 0; d <= 9; d++)
		if (keyboard_check_pressed(ord(string(d))) || keyboard_check_pressed(vk_numpad0 + d))
			view_control_modal_numeric += string(d)
	if (keyboard_check_pressed(ord(".")) && string_pos(".", view_control_modal_numeric) = 0)
		view_control_modal_numeric += "."
	if (keyboard_check_pressed(vk_subtract) || keyboard_check_pressed(189))
		view_control_modal_numeric = (string_char_at(view_control_modal_numeric, 1) = "-" ? string_delete(view_control_modal_numeric, 1, 1) : "-" + view_control_modal_numeric)
	if (keyboard_check_pressed(vk_backspace) && string_length(view_control_modal_numeric) > 0)
		view_control_modal_numeric = string_delete(view_control_modal_numeric, string_length(view_control_modal_numeric), 1)
}

/// view_control_modal_release()
/// @desc Returns true when the modal session should end this frame: left click or
/// Enter confirms, Esc or right click cancels (flagged in view_control_modal_cancelled).
/// Used instead of the regular "!mouse_left" test by the drag updates while modal.

function view_control_modal_release()
{
	// Modal controls (Blender-style)
	if (keyboard_check_pressed(vk_escape) || mouse_right_pressed)
	{
		view_control_modal_cancelled = true
		return true
	}
	
	return (mouse_left_pressed || keyboard_check_pressed(vk_enter))
}

/// view_control_modal_cancel()
/// @desc Unwinds exactly the history entries the modal session created, restoring
/// the values from before the gesture. The first commit of a session always creates
/// a fresh entry (see view_control_modal_set_start), so the count is exact.

function view_control_modal_cancel()
{
	// Modal controls (Blender-style)
	var entries = history_amount - view_control_modal_history_amount;
	
	while (entries > 0)
	{
		action_toolbar_undo()
		entries--
	}
}

/// view_control_modal_reset()
/// @desc Clears the modal session state (the drag globals are reset by the
/// regular release code in the view_control_* functions).

function view_control_modal_reset()
{
	// Modal controls (Blender-style)
	view_control_modal = false
	view_control_modal_mode = ""
	view_control_modal_axis = -1
	view_control_modal_committed = false
	view_control_modal_cancelled = false
	view_control_modal_plane_axis = -1
	view_control_modal_numeric = ""
	view_control_modal_free = false
	view_control_modal_total = 0
	view_control_swallow_click = true
	view_control_pivot_items = []
	view_control_modal_rot_snapshot = []
	view_control_modal_rot_kf_snapshot = []
}

/// view_control_modal_set_start(script)
/// @arg script
/// @desc Drop-in replacement for the tl_value_set_start(script, true) calls in the
/// gizmo drag updates. While modal, the first commit of a session is forced to
/// create a fresh history entry instead of merging into the previous action, so
/// Esc-cancel can unwind exactly this gesture. Non-modal drags are unaffected.

function view_control_modal_set_start(script)
{
	// Modal controls (Blender-style)
	if (view_control_modal && !view_control_modal_committed)
	{
		tl_value_set_start(script, false)
		view_control_modal_committed = true
	}
	else
		tl_value_set_start(script, true)
}

/// Modal controls (Blender-style): transform orientation + pivot + box select
/// Orientation (setting_transform_orientation): 0 Global, 1 Local, 2 Parent, 3 View.
/// Pivot (setting_transform_pivot): 0 Individual Origins (Mine-imator default
/// behaviour), 1 Median Point.

function view_control_orientation_name()
{
	// Modal controls (Blender-style)
	if (setting_transform_orientation = 1)
		return "Local"
	if (setting_transform_orientation = 2)
		return "Parent"
	if (setting_transform_orientation = 3)
		return "View"
	return "Global"
}

function view_control_pivot_name()
{
	// Modal controls (Blender-style)
	return (setting_transform_pivot = 1 ? "Median Point" : (setting_transform_pivot = 2 ? "Active Element" : "Individual Origins"))
}

/// view_control_orientation_axis(axis)
/// @arg axis
/// @desc Returns [dir_parent_space, dir_world_space] unit vectors for the given
/// axis under the current orientation, for tl_edit. POS values live in parent
/// space, so modal move applies dir_parent_space * distance.
/// v8: _tl variant takes the timeline explicitly, so Individual Origins
/// Local/Parent rotation can use each object's own axes instead of
/// tl_edit's axis for every selected object.
function view_control_orientation_axis(axis)
{
	return view_control_orientation_axis_tl(tl_edit, axis)
}

function view_control_orientation_axis_tl(tl, axis)
{
	// Modal controls (Blender-style)
	var unit = vec3(0);
	unit[axis] = 1
	
	// Parent rotation (no scale), as used by the gizmo drawing code
	var pmat = array_copy_1d(tl.matrix_parent);
	matrix_remove_scale(pmat)
	
	// v8: modal controls off = upstream parent-space gizmo, whatever the
	// orientation setting says (rings already gate on the setting).
	var orient = (setting_blender_modal_controls ? setting_transform_orientation : 2);
	if (orient = 2) // Parent: existing gizmo behaviour
		return [unit, vec3_normalize(vec3_mul_matrix(unit, pmat))]
	
	if (orient = 1) // Local: object's own rotated axes
	{
		var own = matrix_build(0, 0, 0, tl.value[e_value.ROT_X], tl.value[e_value.ROT_Y], tl.value[e_value.ROT_Z], 1, 1, 1);
		var dirp = vec3_normalize(vec3_mul_matrix(unit, own));
		return [dirp, vec3_normalize(vec3_mul_matrix(dirp, pmat))]
	}
	
	if (orient = 3) // View: X right, Y forward, Z up (camera)
	{
		var fwd = vec3_normalize(point3D_sub(cam_to, cam_from));
		var up = vec3_normalize(cam_up);
		var right = vec3_normalize(vec3_cross(fwd, up));
		var dirw = (axis = X ? right : (axis = Y ? fwd : up));
		return [vec3_normalize(vec3_mul_matrix(dirw, matrix_inverse(pmat))), dirw]
	}
	
	// Global: world axes
	return [vec3_normalize(vec3_mul_matrix(unit, matrix_inverse(pmat))), unit]
}

/// view_control_pivot_snapshot_take()
/// @desc Snapshots selected timelines' world positions and POS values plus the
/// median (average) world point, for Median Point rotate/scale.
function view_control_pivot_snapshot_take()
{
	// Modal controls (Blender-style)
	view_control_pivot_items = []
	
	if (setting_transform_pivot = 0 || tl_edit_amount < 2)
		return 0
	
	var items = [];
	var median = vec3(0);
	var count = 0;
	
	for (var n = 0; n < ds_list_size(project_timeline_list); n++)
	{
		var tl = project_timeline_list[|n];
		if (!tl.selected || tl.hide || tl.parent_is_selected)
			continue
		
		var pmat = array_copy_1d(tl.matrix_parent);
		matrix_remove_scale(pmat)
		items[array_length(items)] = [tl, point3D_copy(tl.world_pos), point3D(tl.value[e_value.POS_X], tl.value[e_value.POS_Y], tl.value[e_value.POS_Z]), pmat]
		median = point3D_add(median, tl.world_pos)
		count++
	}
	
	if (count < 2)
		return 0
	
	median = (setting_transform_pivot = 2 ? point3D_copy(tl_edit.world_pos) : vec3_mul(median, 1 / count))
	view_control_pivot_median = median
	view_control_pivot_items = items
}

/// view_control_pivot_apply_offset(item, new_world)
/// @desc Writes POS for one snapshot item so its origin lands at new_world.
/// Must be called between tl_value_set_start/done so POS is in the history entry.
function view_control_pivot_apply_offset(item, new_world)
{
	// Modal controls (Blender-style)
	var tl = item[0];
	var delta_world = point3D_sub(new_world, item[1]);
	var delta_parent = vec3_mul_matrix(delta_world, matrix_inverse(item[3]));
	
	tl.value[e_value.POS_X] = item[2][X] + delta_parent[X] / max(0.0001, tl.value_inherit[e_value.SCA_X])
	tl.value[e_value.POS_Y] = item[2][Y] + delta_parent[Y] / max(0.0001, tl.value_inherit[e_value.SCA_Y])
	tl.value[e_value.POS_Z] = item[2][Z] + delta_parent[Z] / max(0.0001, tl.value_inherit[e_value.SCA_Z])
	tl.update_matrix = true
}

function view_control_pivot_register_pos()
{
	// Modal controls (Blender-style): register POS_X/Y/Z in the open history
	// entry (adding 0) so undo/cancel also restores median-pivot positions.
	tl_value_set(e_value.POS_X, 0, true)
	tl_value_set(e_value.POS_Y, 0, true)
	tl_value_set(e_value.POS_Z, 0, true)
}

/// view_control_pivot_rotate(axis, total_degrees)
/// @desc Median Point: orbit selected origins around the median point.
function view_control_pivot_rotate(axis, total_degrees)
{
	// Modal controls (Blender-style)
	if (view_control_pivot_items = [])
		return 0
	
	var median = view_control_pivot_median;
	var items = view_control_pivot_items;
	var rot = vec3(0);
	rot[axis] = total_degrees
	var rmat = matrix_build(0, 0, 0, rot[X], rot[Y], rot[Z], 1, 1, 1);
	
	view_control_pivot_register_pos()
	
	for (var i = 0; i < array_length(items); i++)
	{
		var offset = point3D_sub(items[i][1], median);
		var new_world = point3D_add(median, vec3_mul_matrix(offset, rmat));
		view_control_pivot_apply_offset(items[i], new_world)
	}
}

/// view_control_pivot_scale(axis, factor)
/// @desc Median Point: scale selected origins' offsets from the median point.
/// axis -1 = uniform.
function view_control_pivot_scale(axis, factor)
{
	// Modal controls (Blender-style)
	if (view_control_pivot_items = [])
		return 0
	
	var median = view_control_pivot_median;
	var items = view_control_pivot_items;
	
	view_control_pivot_register_pos()
	
	for (var i = 0; i < array_length(items); i++)
	{
		var offset = point3D_sub(items[i][1], median);
		if (axis < 0)
			offset = vec3_mul(offset, factor)
		else
			offset[axis] *= factor
		view_control_pivot_apply_offset(items[i], point3D_add(median, offset))
	}
}

/// Box select (Blender B key): press B over a viewport, drag a rectangle,
/// release to select timelines whose origin projects inside it.
/// Shift held when pressing B adds to the current selection. Esc cancels.
function view_control_box_select_request()
{
	// Modal controls (Blender-style)
	if (view_control_box_select || view_control_modal || window_busy != "")
		return 0
	
	if (view_second.show && view_second.mouseon)
		view_control_box_view = view_second
	else if (view_main.mouseon)
		view_control_box_view = view_main
	else
		return 0
	
	view_control_box_select = true
	view_control_box_add = false // Ctrl held at confirm click adds instead of replacing
	view_control_box_start = [mouse_x, mouse_y]
}

function view_control_box_select_update(view)
{
	// Modal controls (Blender-style): called from view_update_surface for the
	// box-select view, inside the render target so coordinates are content-local.
	if (!view_control_box_select || view != view_control_box_view)
		return 0
	
	var x1 = view_control_box_start[X] - content_x;
	var y1 = view_control_box_start[Y] - content_y;
	var x2 = mouse_x - content_x;
	var y2 = mouse_y - content_y;
	
	// Draw rectangle outline
	draw_set_color(c_white)
	draw_rectangle(min(x1, x2), min(y1, y2), max(x1, x2), max(y1, y2), true)
	
	if (keyboard_check_pressed(vk_escape) || mouse_right_pressed)
	{
		view_control_box_select = false
		view_control_box_view = null
		view_control_swallow_click = true
		app_mouse_clear()
		return 0
	}
	
	if (!mouse_left_pressed)
		return 0
	
	// Finish: select timelines whose projected origin is inside the box
	var bx1 = min(x1, x2), by1 = min(y1, y2), bx2 = max(x1, x2), by2 = max(y1, y2);
	
	view_control_box_add = keyboard_check(vk_control)
	if (!view_control_box_add)
	{
		tl_deselect_all()
	}
	
	// Collect timelines whose origin is inside the box
	var inbox = [];
	for (var n = 0; n < ds_list_size(project_timeline_list); n++)
	{
		var tl = project_timeline_list[|n];
		if (tl.hide || !tl.value_inherit[e_value.VISIBLE])
			continue
		
		var coord = point3D_project(tl.world_pos, view_proj_matrix, content_width, content_height);
		if (point3D_project_error)
			continue
		
		if (coord[X] >= bx1 && coord[X] <= bx2 && coord[Y] >= by1 && coord[Y] <= by2)
			inbox[array_length(inbox)] = tl
	}
	
	if (setting_box_select_parent)
	{
		// If the box covers >=70% of a root object's parts, select the
		// parent/root only instead of every part (v6, Brooks request).
		var covered = [];
		for (var n = 0; n < ds_list_size(project_timeline_list); n++)
		{
			var root = project_timeline_list[|n];
			if (root.parent != app || root.hide)
				continue
			var total = 0, inside = 0;
			for (var m = 0; m < ds_list_size(project_timeline_list); m++)
			{
				var tl2 = project_timeline_list[|m];
				var par = tl2;
				while (par.parent != app)
					par = par.parent
				if (par != root || tl2.hide)
					continue
				total++
				for (var q = 0; q < array_length(inbox); q++)
					if (inbox[q] = tl2)
						inside++
			}
			if (total > 1 && inside / total >= 0.7)
			{
				covered[array_length(covered)] = root
				if (!root.selected)
					with (root)
						tl_select()
			}
		}
		// Select remaining in-box timelines not under a covered root
		for (var q = 0; q < array_length(inbox); q++)
		{
			var tl3 = inbox[q];
			if (tl3.selected)
				continue
			var par3 = tl3;
			while (par3.parent != app)
				par3 = par3.parent
			var skip = false;
			for (var c = 0; c < array_length(covered); c++)
				if (covered[c] = par3)
					skip = true
			if (!skip)
				with (tl3)
					tl_select()
		}
	}
	else
	{
		for (var q = 0; q < array_length(inbox); q++)
			if (!inbox[q].selected)
				with (inbox[q])
					tl_select()
	}
	
	view_control_box_select = false
	view_control_box_view = null
	view_control_swallow_click = true
	app_mouse_clear()
}

/// view_control_modal_set_plane(axis)
/// @desc Shift+axis plane lock: transform in the plane excluding axis.
function view_control_modal_set_plane(axis)
{
	// Modal controls (Blender-style)
	if (!view_control_modal || view_control_modal_mode = "rotate")
		return 0
	if (view_control_modal_mode = "move")
	{
		view_control_value = point3D(tl_edit.value[e_value.POS_X], tl_edit.value[e_value.POS_Y], tl_edit.value[e_value.POS_Z])
		view_control_move_distance = 0
		var od = view_control_orientation_axis(axis);
		view_control_plane_start(tl_edit.world_pos, od[1])
		view_control_edit = (axis = X ? e_view_control.POS_YZ : (axis = Y ? e_view_control.POS_XZ : e_view_control.POS_XY))
	}
	else if (view_control_modal_mode = "scale")
	{
		if (frame_editor.transform.scale_all)
			return 0
		view_control_value = point3D(tl_edit.value[e_value.SCA_X], tl_edit.value[e_value.SCA_Y], tl_edit.value[e_value.SCA_Z])
		view_control_move_distance = 0
		var od2 = view_control_orientation_axis(axis);
		view_control_plane_start(tl_edit.world_pos, od2[1])
		view_control_edit = (axis = X ? e_view_control.SCA_YZ : (axis = Y ? e_view_control.SCA_XZ : e_view_control.SCA_XY))
	}
	view_control_modal_axis = -1
	view_control_modal_plane_axis = axis
	view_control_modal_free = false
	view_control_modal_total = 0
	view_control_pivot_snapshot_take()
}

function view_control_modal_numeric_value()
{
	// Modal controls (Blender-style)
	if (view_control_modal_numeric = "" || view_control_modal_numeric = "-" || view_control_modal_numeric = "." || view_control_modal_numeric = "-.")
		return null
	return real(view_control_modal_numeric)
}

function view_control_pivot_point()
{
	// Modal controls (Blender-style): median/active snapshot point, else active object
	if (array_length(view_control_pivot_items) > 0)
		return view_control_pivot_median
	return tl_edit.world_pos
}

/// view_control_pivot_rotate_axis(world_axis, total_degrees)
/// @desc Orbit snapshot origins around pivot point around a world axis.
function view_control_pivot_rotate_axis(world_axis, total_degrees)
{
	if (array_length(view_control_pivot_items) = 0)
		return 0
	var median = view_control_pivot_median;
	var items = view_control_pivot_items;
	view_control_pivot_register_pos()
	for (var i = 0; i < array_length(items); i++)
	{
		var offset = point3D_sub(items[i][1], median);
		view_control_pivot_apply_offset(items[i], point3D_add(median, vec3_rotate_axis_angle(offset, world_axis, degtorad(total_degrees))))
	}
}

/// view_control_modal_rotate_update(view)
/// @desc True modal rotation: mouse angle around pivot screen center (axis
/// lock / default up axis, orientation-respecting), R,R free trackball,
/// numeric degrees. Euler decomposition is incremental (exact for
/// Local/Parent axis, approximate over large Global/View rotations).
function view_control_modal_rotate_update(view)
{
	// Modal controls (Blender-style)
	// v8: rotate mode only. Without this gate the update also ran during
	// modal G/S whenever the rotate/transform tool was on, writing ROT
	// keyframes while moving/scaling (the Grab-changes-rotation bug).
	if (!view_control_modal || view_control_modal_mode != "rotate")
		return 0
	mouse_cursor = cr_handpoint
	var pivot = view_control_pivot_point();
	var center = point3D_project(pivot, view_proj_matrix, content_width, content_height);
	var axis = view_control_modal_axis;
	var world_axis;
	if (axis >= 0)
	{
		var od = view_control_orientation_axis(axis);
		world_axis = od[1]
	}
	else // view axis: out of screen toward camera (Blender single R)
		world_axis = vec3_normalize(point3D_sub(cam_from, cam_to))
	var delta = 0;
	
	if (view_control_modal_free)
	{
		var fwd = vec3_normalize(point3D_sub(cam_to, cam_from));
		var up = vec3_normalize(cam_up);
		var right = vec3_normalize(vec3_cross(fwd, up));
		// Trackball: drag right rotates around camera up, drag down around camera right
		world_axis = vec3_normalize(point3D_add(vec3_mul(up, -mouse_dx), vec3_mul(right, mouse_dy)));
		delta = point_distance(0, 0, mouse_dx, mouse_dy) * 0.5 * dragger_multiplier * (setting_invert_free_rotation ? -1 : 1)
		if (mouse_dx = 0 && mouse_dy = 0)
			delta = 0
	}
	else if (!point3D_project_error && !mouse_still)
	{
		var ang = point_direction(mouse_x - content_x, mouse_y - content_y, center[X], center[Y]);
		var prevang = point_direction(mouse_previous_x - content_x, mouse_previous_y - content_y, center[X], center[Y]);
		var flip = (vec3_dot(world_axis, vec3_normalize(point3D_sub(cam_from, pivot))) < 0);
		delta = angle_difference_fix(ang, prevang) * negate(flip) * dragger_multiplier
	}
	
	var num = view_control_modal_numeric_value();
	if (num != null && !view_control_modal_free)
	{
		delta = num - view_control_modal_total
		view_control_modal_total = num
	}
	else
		view_control_modal_total += delta
	
	if (delta != 0)
	{
		view_control_modal_set_start(action_tl_frame_rot)
		// v8: one batch write (see view_control_rotate_apply). The v7
		// per-root tl_value_set loop looked correct on tl.value but
		// tl_value_set applies every call to EVERY registered keyframe,
		// so each keyframe got the sum of all roots' ROT deltas
		// (double with 2 objects, descendants included), and the pivot
		// orbit POS was never written to keyframes at all.
		view_control_rotate_apply(world_axis, delta, view_control_modal_total, axis)
		tl_value_set_done()
	}
	
	if (view_control_modal_release())
	{
		if (view_control_modal_cancelled)
			view_control_modal_cancel()
		view_control_modal_reset()
		app_mouse_clear()
		view_control_pivot_items = []
		window_busy = ""
		view_control_edit = null
		view_control_matrix = null
		view_control_length = null
		view_control_move_distance = 0
		view_control_value = 0
	}
}

/// view_control_orientation_ring_matrix(axis)
/// @desc Ring matrix whose local Z is the orientation axis (world), centered
/// on tl_edit, so rotation gizmo rings follow Global/Local/Parent/View (v6).
function view_control_orientation_ring_matrix(axis)
{
	var od = view_control_orientation_axis(axis);
	var zaxis = vec3_normalize(od[1]);
	var helper = (abs(zaxis[Z]) < 0.9 ? vec3(0, 0, 1) : vec3(0, 1, 0));
	var xaxis = vec3_normalize(vec3_cross(helper, zaxis));
	var yaxis = vec3_cross(zaxis, xaxis);
	var mat = [xaxis[X], xaxis[Y], xaxis[Z], 0,
		yaxis[X], yaxis[Y], yaxis[Z], 0,
		zaxis[X], zaxis[Y], zaxis[Z], 0,
		tl_edit.world_pos[X], tl_edit.world_pos[Y], tl_edit.world_pos[Z], 1];
	return mat
}

/// view_control_modal_restore_rot()
/// @desc G (move) must touch POS only. Restore ROT bit-for-bit from the
/// snapshot taken at modal begin, after every move update and once more
/// on confirm/cancel. v8: keyframes too, not just tl.value - the stored
/// rotation lives in keyframes and tl_update_values rebuilds tl.value
/// from them, so a tl.value-only restore (v7) cannot hold. Defence in
/// depth; the actual leak (modal rotate update running during G) is
/// gated in view_control_rotate / view_control_modal_rotate_update.
function view_control_modal_restore_rot()
{
	if (!view_control_modal || view_control_modal_mode != "move")
		return 0
	for (var i = 0; i < array_length(view_control_modal_rot_snapshot); i++)
	{
		var _item = view_control_modal_rot_snapshot[i];
		if (_item[0].value[e_value.ROT_X] != _item[1])
			_item[0].value[e_value.ROT_X] = _item[1]
		if (_item[0].value[e_value.ROT_Y] != _item[2])
			_item[0].value[e_value.ROT_Y] = _item[2]
		if (_item[0].value[e_value.ROT_Z] != _item[3])
			_item[0].value[e_value.ROT_Z] = _item[3]
	}
	for (var i = 0; i < array_length(view_control_modal_rot_kf_snapshot); i++)
	{
		var _kfitem = view_control_modal_rot_kf_snapshot[i];
		if (_kfitem[0].value[e_value.ROT_X] != _kfitem[1])
			_kfitem[0].value[e_value.ROT_X] = _kfitem[1]
		if (_kfitem[0].value[e_value.ROT_Y] != _kfitem[2])
			_kfitem[0].value[e_value.ROT_Y] = _kfitem[2]
		if (_kfitem[0].value[e_value.ROT_Z] != _kfitem[3])
			_kfitem[0].value[e_value.ROT_Z] = _kfitem[3]
	}
}

/// view_control_rotate_apply(world_axis, delta, orbit_total, orient_axis)
/// @desc v8: single batch rotation write shared by modal R and the gizmo
/// rings. Caller has already done tl_value_set_start(action_tl_frame_rot)
/// (fresh entry on the first frame of the gesture, combined after) and
/// calls tl_value_set_done() after. Exactly once total per object:
/// root-most selected timelines get their own ROT delta once (descendants
/// inherit it, no own delta), and with Median/Active pivot their origins
/// additionally orbit the pivot by orbit_total (snapshot-based). Both
/// tl.value and the registered keyframes are written, with exactly one
/// history slot per value id, so confirm, cancel, undo and redo all see
/// the same rotation. tl_value_set cannot do this: one call applies the
/// same delta to all selected timelines AND all registered keyframes, so
/// per-object deltas must be written per keyframe here.
/// orient_axis >= 0 with no pivot items (Individual Origins / single
/// object) and Local/Parent orientation: each root rotates around its
/// own orientation axis. Otherwise world_axis is the shared transform
/// axis (Global/View, view-axis/free modal, Median/Active).
function view_control_rotate_apply(world_axis, delta, orbit_total, orient_axis)
{
	var roots = [];
	var root_delta = [];
	for (var n = 0; n < ds_list_size(project_timeline_list); n++)
	{
		var _tl = project_timeline_list[|n];
		if (!_tl.selected || _tl.parent_is_selected)
			continue
		var axis_world = world_axis;
		if (orient_axis >= 0 && array_length(view_control_pivot_items) = 0 && (setting_transform_orientation = 1 || setting_transform_orientation = 2 || !setting_blender_modal_controls))
		{
			var od = view_control_orientation_axis_tl(_tl, orient_axis);
			axis_world = od[1]
		}
		// World axis expressed in this object's own Euler frame (v7)
		var pmat = array_copy_1d(_tl.matrix_parent);
		matrix_remove_scale(pmat)
		var own = matrix_build(0, 0, 0, _tl.value[e_value.ROT_X], _tl.value[e_value.ROT_Y], _tl.value[e_value.ROT_Z], 1, 1, 1);
		var comp = vec3_normalize(vec3_mul_matrix(axis_world, matrix_inverse(matrix_multiply(own, pmat))));
		roots[array_length(roots)] = _tl
		root_delta[array_length(root_delta)] = [delta * comp[X], delta * comp[Y], delta * comp[Z]]
	}
	
	// Own rotation, once per root (live values)
	for (var r = 0; r < array_length(roots); r++)
	{
		roots[r].value[e_value.ROT_X] = tl_value_clamp(e_value.ROT_X, roots[r].value[e_value.ROT_X] + root_delta[r][X])
		roots[r].value[e_value.ROT_Y] = tl_value_clamp(e_value.ROT_Y, roots[r].value[e_value.ROT_Y] + root_delta[r][Y])
		roots[r].value[e_value.ROT_Z] = tl_value_clamp(e_value.ROT_Z, roots[r].value[e_value.ROT_Z] + root_delta[r][Z])
		roots[r].update_matrix = true
	}
	
	// Orbit origins around median/active pivot (live values); remember
	// this frame's POS change per item so keyframes move by the same
	// amount (kf POS was previously never written, only registered +0).
	var items = view_control_pivot_items;
	var item_delta = [];
	if (array_length(items) > 0)
	{
		var median = view_control_pivot_median;
		for (var i = 0; i < array_length(items); i++)
		{
			var itl = items[i][0];
			var before = point3D(itl.value[e_value.POS_X], itl.value[e_value.POS_Y], itl.value[e_value.POS_Z]);
			var offset = point3D_sub(items[i][1], median);
			view_control_pivot_apply_offset(items[i], point3D_add(median, vec3_rotate_axis_angle(offset, world_axis, degtorad(orbit_total))))
			item_delta[array_length(item_delta)] = [itl.value[e_value.POS_X] - before[X], itl.value[e_value.POS_Y] - before[Y], itl.value[e_value.POS_Z] - before[Z]]
		}
	}
	
	// Keyframes + history: one slot per value id. Old values are captured
	// the first time a slot is reached (first frame of the gesture),
	// mirroring tl_value_set; later combined frames only update new.
	var vids = [e_value.ROT_X, e_value.ROT_Y, e_value.ROT_Z];
	if (array_length(items) > 0)
	{
		vids[array_length(vids)] = e_value.POS_X
		vids[array_length(vids)] = e_value.POS_Y
		vids[array_length(vids)] = e_value.POS_Z
	}
	for (var s = 0; s < array_length(vids); s++)
	{
		var vid = vids[s];
		var capture_old = (history_data.par_set_n = history_data.par_set_amount);
		for (var k = 0; k < history_data.kf_set_amount; k++)
		{
			var kf = save_id_find(history_data.kf_set_tl_save_id[k]).keyframe_list[|history_data.kf_set_index[k]];
			if (capture_old)
				history_data.kf_set_old_value[k, history_data.par_set_n] = tl_value_get_save_id(vid, kf.value[vid])
			var d = 0;
			if (s < 3)
			{
				for (var r = 0; r < array_length(roots); r++)
					if (roots[r] = kf.timeline)
						d = root_delta[r][s]
			}
			else
			{
				for (var i = 0; i < array_length(items); i++)
					if (items[i][0] = kf.timeline)
						d = item_delta[i][s - 3]
			}
			kf.value[vid] = tl_value_clamp(vid, kf.value[vid] + d)
			history_data.kf_set_new_value[k, history_data.par_set_n] = tl_value_get_save_id(vid, kf.value[vid])
		}
		history_data.value[history_data.par_set_n] = vid
		history_data.par_set_n++
		history_data.par_set_amount = max(history_data.par_set_amount, history_data.par_set_n)
	}
}
