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
	if (view_control_modal || window_busy != "" || tl_edit = null || tl_edit_amount < 1)
		return 0

	// The edited timeline must support the requested transform
	if (mode = "move" && !tl_edit.value_type[e_value_type.TRANSFORM_POS])
		return 0

	if (mode = "rotate" && !tl_edit.value_type[e_value_type.TRANSFORM_ROT])
		return 0

	if (mode = "scale" && !tl_edit.value_type[e_value_type.TRANSFORM_SCA])
		return 0

	// v22 modal bend (B): like rotation, but BEND_ANGLE values
	if (mode = "bend" && (!tl_edit.value_type[e_value_type.TRANSFORM_BEND] || tl_edit.model_part = null))
		return 0

	// v22 item 10: a modal gesture must not auto-open (or close) the
	// Transform category. Cancel unwinds history (undo re-selects and
	// app_update_tl_edit_select forces transform.show = true) and a
	// confirm click can leak into a viewport select with the same
	// effect, so snapshot the category state here and restore it for
	// the whole gesture and until the confirm/cancel buttons are up
	// (view_control_modal_reset + update_keyboard).
	view_control_modal_transform_show = frame_editor.transform.show
	view_control_modal_tab_restore = true

	view_control_modal = true
	axis_edit = X // v14: never read undefined in plane move/history combine
	view_control_vec = point2D(0, 0)
	view_control_flip = false
	view_control_modal_mode = mode
	view_control_modal_axis = -1
	view_control_modal_plane_axis = -1
	view_control_modal_plane_pending = -1 // v19
	view_control_modal_numeric = ""
	view_control_modal_free = false
	view_control_modal_total = 0
	view_control_modal_committed = false
	view_control_modal_cancelled = false
	view_control_modal_history_amount = history_amount - history_pos
	view_control_modal_history_entries = 0 // v18
	view_control_modal_snapshot = []
	view_control_modal_kf_snapshot = []
	view_control_modal_rot_snapshot = []
	view_control_modal_rot_kf_snapshot = []
	for (var n = 0; n < ds_list_size(project_timeline_list); n++)
	{
		var _rtl = project_timeline_list[|n];
		if (_rtl.selected)
		{
			view_control_modal_rot_snapshot[array_length(view_control_modal_rot_snapshot)] = [_rtl, _rtl.value[e_value.ROT_X], _rtl.value[e_value.ROT_Y], _rtl.value[e_value.ROT_Z]]
			// v18 exact cancel snapshot: POS/ROT/SCA live + keyframes,
			// every selected timeline, all pivot modes.
			view_control_modal_snapshot[array_length(view_control_modal_snapshot)] = [_rtl,
				_rtl.value[e_value.POS_X], _rtl.value[e_value.POS_Y], _rtl.value[e_value.POS_Z],
				_rtl.value[e_value.ROT_X], _rtl.value[e_value.ROT_Y], _rtl.value[e_value.ROT_Z],
				_rtl.value[e_value.SCA_X], _rtl.value[e_value.SCA_Y], _rtl.value[e_value.SCA_Z],
				_rtl.value[e_value.BEND_ANGLE_X], _rtl.value[e_value.BEND_ANGLE_Y], _rtl.value[e_value.BEND_ANGLE_Z]] // v22: bend exact cancel
			// v8: tl.value is only the live/interpolated copy; the stored
			// rotation lives in keyframes (tl_update_values rebuilds
			// tl.value from them). Snapshot those too, or a ROT leak
			// into a keyframe survives the tl.value restore.
			for (var k = 0; k < ds_list_size(_rtl.keyframe_list); k++)
			{
				var _rkf = _rtl.keyframe_list[|k];
				view_control_modal_rot_kf_snapshot[array_length(view_control_modal_rot_kf_snapshot)] = [_rkf, _rkf.value[e_value.ROT_X], _rkf.value[e_value.ROT_Y], _rkf.value[e_value.ROT_Z]]
				view_control_modal_kf_snapshot[array_length(view_control_modal_kf_snapshot)] = [_rkf,
					_rkf.value[e_value.POS_X], _rkf.value[e_value.POS_Y], _rkf.value[e_value.POS_Z],
					_rkf.value[e_value.ROT_X], _rkf.value[e_value.ROT_Y], _rkf.value[e_value.ROT_Z],
					_rkf.value[e_value.SCA_X], _rkf.value[e_value.SCA_Y], _rkf.value[e_value.SCA_Z],
					_rkf.value[e_value.BEND_ANGLE_X], _rkf.value[e_value.BEND_ANGLE_Y], _rkf.value[e_value.BEND_ANGLE_Z]] // v22
			}
		}
	}

	window_busy = "rendercontrol"
	view_control_pivot_snapshot_take() // Modal controls (Blender-style): Median Point
	view_control_rotate_snapshot_clear() // v9: fresh begin-snapshot per gesture
	view_control_edit_view = view
	view_control_move_distance = 0

	if (mode = "move")
	{
		// Free move on the camera-facing plane through the object, like the POS_PAN gizmo
		var normal = vec3_normalize(point3D_sub(cam_from, view_control_pivot_point()));

		view_control_plane_start(view_control_pivot_point(), normal) // v14: plane through 3D cursor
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
		// v9: snapshot begin POS/ROT/world + view axis; every frame's
		// final values are computed from this snapshot and the total
		// angle, never by adding a delta to the previous frame.
		view_control_rotate_snapshot_take(vec3_normalize(point3D_sub(cam_from, cam_to)), -2, false)
	}
	else if (mode = "scale")
	{
		// Uniform scale, like the SCA_XYZ gizmo
		var coord = point3D_project(view_control_pivot_point(), view_proj_matrix, content_width, content_height); // v14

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
	else if (mode = "bend")
	{
		// v22: single B bends around the view axis (like single R),
		// X/Y/Z lock to the Global/Local/View orientation axis, B,B
		// (or R) is free/trackball bend. Pivot is permanently
		// Individual Origins: bend is per-part, so no median/active
		// orbit ever applies, whatever the pivot setting says.
		view_control_pivot_items = []
		view_control_modal_axis = -2
		view_control_value = 0
		view_control_edit = e_view_control.BEND_Z
		view_control_bend_snapshot_take(vec3_normalize(point3D_sub(cam_from, cam_to)), -2)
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

/// view_control_modal_user_axis(axis)
/// @arg axis
/// @desc v11: maps a pressed X/Y/Z key (the axis LABEL the user sees) to
/// the internal axis. Internal world axes never change (X east, Y depth,
/// Z up; ground is the XY plane); setting_z_is_up only relabels Y/Z in
/// the UI, exactly as the frame-editor fields do (Y field edits axis
/// z_is_up ? Y : Z, Z field edits z_is_up ? Z : Y) and as the gizmo
/// arrow colours do (green = labelled Y, blue = labelled Z). Modal keys
/// previously used the internal axis directly, so with Z-up off G Y
/// moved along the blue (labelled Z) arrow and G Z moved up along the
/// green (labelled Y) arrow. Mapping once here, at keyboard entry, keeps
/// G/R/S axis locks, Shift+axis plane locks, POS/ROT/SCA value ids,
/// orientation-axis lookup and pivot-scale component in agreement:
/// Z-up on = X/Y/Z internal (Z up, Blender), Z-up off = X/Z/Y internal
/// (Y up, Minecraft labels). X is X in both.
function view_control_modal_user_axis(axis)
{
	if (setting_z_is_up || axis = X)
		return axis
	return (axis = Y ? Z : Y)
}

/// view_control_modal_set_axis(axis)
/// @arg axis
/// @desc Locks the modal session to the given INTERNAL axis (see
/// view_control_modal_user_axis for the key-label mapping). The offset
/// applied so far is folded into the drag-start snapshot and
/// accumulation restarts on the new axis, so the object does not jump
/// when switching.

function view_control_modal_set_axis(axis)
{
	// Modal controls (Blender-style)
	// v10: selection can be lost mid-modal (panel click, delete, undo);
	// tl_edit is then null (= noone, -4) and tl_edit.value would fatal
	// in Asset::Find. The keyboard watchdog cancels the session.
	if (!view_control_modal || axis = view_control_modal_axis || tl_edit = null)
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
	else if (view_control_modal_mode = "bend") // v22
	{
		view_control_value = tl_edit.value[e_value.BEND_ANGLE_X + axis]
		view_control_move_distance = 0
		view_control_edit = e_view_control.BEND_X + axis
	}

	view_control_modal_axis = axis
	view_control_modal_plane_axis = -1
	view_control_modal_plane_pending = -1 // v19
	view_control_modal_free = false
	view_control_modal_total = 0
	if (view_control_modal_mode = "bend")
		view_control_pivot_items = [] // v22: bend pivot is permanently Individual
	else
		view_control_pivot_snapshot_take() // Modal controls (Blender-style): re-snapshot, totals restart
	if (view_control_modal_mode = "rotate")
	{
		// v9: new segment begins at the folded current values
		var _od = view_control_orientation_axis(axis);
		view_control_rotate_snapshot_take(_od[1], axis, false)
	}
	if (view_control_modal_mode = "bend") // v22: new segment at folded values
	{
		var _bod = view_control_orientation_axis(axis);
		view_control_bend_snapshot_take(_bod[1], axis)
	}
}

/// view_control_modal_update_keyboard()
/// @desc Per-step modal keyboard handling (axis locks), called from app_update_keyboard.

function view_control_modal_update_keyboard()
{
	// v22 item 10: keep the Transform category exactly as it was when
	// the modal gesture began, during the gesture and until the
	// confirm/cancel mouse buttons are released (a leaked confirm
	// click selects in the viewport and would force it open; cancel
	// undo does the same). Runs every step, modal or not, so the
	// restore lands before the panel next draws. A deliberate later
	// selection (buttons already up) opens it as stock.
	if (view_control_modal_tab_restore)
	{
		frame_editor.transform.show = view_control_modal_transform_show
		if (!view_control_modal && !mouse_check_button(mb_left) && !mouse_check_button(mb_right))
			view_control_modal_tab_restore = false
	}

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

	// v10 watchdog: selection lost mid-modal (click empty space in a
	// panel, delete, undo restoring no selection). Cancel cleanly
	// instead of dereferencing tl_edit = null (-4) on the next axis
	// key / R,R / rotate update.
	if (tl_edit = null || tl_edit_amount < 1)
	{
		view_control_modal_cancelled = true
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

	// v18: Esc/right-click cancel HERE, in the step phase, not only in
	// the gizmo drag update. That update is skipped when the overlay
	// (view.gizmos) is off, the tool is off, or the object is not
	// render-visible, so right-click cancel behaved randomly (camera
	// orbit instead, or cancel a frame late after another write).
	// Exact snapshot restore in view_control_modal_cancel makes the
	// result identical whatever the mouse did this frame.
	if (keyboard_check_pressed(vk_escape) || mouse_right_pressed)
	{
		view_control_modal_cancelled = true
		view_control_modal_cancel()
		view_control_modal_restore_rot()
		view_control_modal_reset()
		app_mouse_clear()
		view_control_pivot_items = []
		window_busy = ""
		view_control_edit = null
		view_control_matrix = null
		view_control_length = null
		view_control_move_distance = 0
		view_control_value = 0
		return 0
	}

	// R,R = free/trackball rotation (Blender)
	if (view_control_modal_mode = "rotate" && keyboard_check_pressed(ord("R")) && !view_control_modal_free)
	{
		view_control_modal_free = true
		view_control_modal_axis = -1
		view_control_modal_total = 0
		view_control_pivot_snapshot_take()
		view_control_rotate_snapshot_take(vec3_normalize(point3D_sub(cam_from, cam_to)), -1, true) // v9
	}

	// v22: B,B = free/trackball bend (Brooks's "RR free bend": the
	// bend key twice, like R,R; R during a bend gesture also enters
	// free bend). Shift+B stays box select and never reaches here
	// as a bend key; axis locks below still fold out of free bend.
	if (view_control_modal_mode = "bend" && !view_control_modal_free && !keyboard_check(vk_shift) && !keyboard_check(vk_control) && !keyboard_check(vk_alt) &&
		(keyboard_check_pressed(ord("B")) || keyboard_check_pressed(ord("R"))))
	{
		view_control_modal_free = true
		view_control_modal_axis = -1
		view_control_modal_total = 0
		view_control_pivot_items = [] // Individual, always
		view_control_bend_snapshot_take(vec3_normalize(point3D_sub(cam_from, cam_to)), -1)
	}

	// Shift+X/Y/Z = plane lock (exclude that axis), X/Y/Z = axis lock.
	// v11: keys are axis labels, mapped to internal axes (Z-up setting).
	if (keyboard_check_pressed(ord("X")))
		{ if (keyboard_check(vk_shift)) view_control_modal_set_plane(view_control_modal_user_axis(X)) else view_control_modal_set_axis(view_control_modal_user_axis(X)) }
	if (keyboard_check_pressed(ord("Y")))
		{ if (keyboard_check(vk_shift)) view_control_modal_set_plane(view_control_modal_user_axis(Y)) else view_control_modal_set_axis(view_control_modal_user_axis(Y)) }
	if (keyboard_check_pressed(ord("Z")))
		{ if (keyboard_check(vk_shift)) view_control_modal_set_plane(view_control_modal_user_axis(Z)) else view_control_modal_set_axis(view_control_modal_user_axis(Z)) }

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
	// v18 ROOT CAUSE of weird right-click cancel (Brooks, esp. multi):
	// entries was history_amount - (amount-pos at begin). With a redo
	// stack (history_pos > 0) cancel before any commit undid
	// history_pos UNRELATED earlier actions; and cancel only ran
	// inside the gizmo drag update, skipped with overlay/tool off. Entries are now
	// counted as they are created (view_control_modal_set_start), and
	// the exact begin snapshot is restored afterwards regardless, so
	// cancel is bit-exact for every selected object in every pivot
	// mode and tool (G/R/S), keyframes included. Undo still runs
	// first so keyframes created by the gesture are removed.
	var entries = view_control_modal_history_entries;

	while (entries > 0 && history_pos < history_amount)
	{
		action_toolbar_undo()
		entries--
	}
	view_control_modal_history_entries = 0

	for (var i = 0; i < array_length(view_control_modal_kf_snapshot); i++)
	{
		var _kitem = view_control_modal_kf_snapshot[i];
		if (!instance_exists(_kitem[0]))
			continue
		_kitem[0].value[e_value.POS_X] = _kitem[1]
		_kitem[0].value[e_value.POS_Y] = _kitem[2]
		_kitem[0].value[e_value.POS_Z] = _kitem[3]
		_kitem[0].value[e_value.ROT_X] = _kitem[4]
		_kitem[0].value[e_value.ROT_Y] = _kitem[5]
		_kitem[0].value[e_value.ROT_Z] = _kitem[6]
		_kitem[0].value[e_value.SCA_X] = _kitem[7]
		_kitem[0].value[e_value.SCA_Y] = _kitem[8]
		_kitem[0].value[e_value.SCA_Z] = _kitem[9]
		_kitem[0].value[e_value.BEND_ANGLE_X] = _kitem[10] // v22
		_kitem[0].value[e_value.BEND_ANGLE_Y] = _kitem[11]
		_kitem[0].value[e_value.BEND_ANGLE_Z] = _kitem[12]
	}
	for (var i = 0; i < array_length(view_control_modal_snapshot); i++)
	{
		var _item = view_control_modal_snapshot[i];
		if (!instance_exists(_item[0]))
			continue
		_item[0].value[e_value.POS_X] = _item[1]
		_item[0].value[e_value.POS_Y] = _item[2]
		_item[0].value[e_value.POS_Z] = _item[3]
		_item[0].value[e_value.ROT_X] = _item[4]
		_item[0].value[e_value.ROT_Y] = _item[5]
		_item[0].value[e_value.ROT_Z] = _item[6]
		_item[0].value[e_value.SCA_X] = _item[7]
		_item[0].value[e_value.SCA_Y] = _item[8]
		_item[0].value[e_value.SCA_Z] = _item[9]
		_item[0].value[e_value.BEND_ANGLE_X] = _item[10] // v22
		_item[0].value[e_value.BEND_ANGLE_Y] = _item[11]
		_item[0].value[e_value.BEND_ANGLE_Z] = _item[12]
		_item[0].update_matrix = true
	}
	tl_update_matrix()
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
	view_control_modal_plane_pending = -1 // v19
	view_control_modal_numeric = ""
	view_control_modal_free = false
	view_control_modal_total = 0
	view_control_swallow_click = true
	// v22 item 10: restore now, and keep restoring in the step phase
	// until the confirm/cancel buttons are released.
	frame_editor.transform.show = view_control_modal_transform_show
	view_control_modal_tab_restore = true
	view_control_bend_snapshot = []
	view_control_bend_kf_snapshot = []
	view_control_bend_kf_stale = true
	view_control_pivot_items = []
	view_control_modal_rot_snapshot = []
	view_control_modal_rot_kf_snapshot = []
	view_control_modal_snapshot = [] // v18
	view_control_modal_kf_snapshot = [] // v18
	view_control_modal_history_entries = 0 // v18
	view_control_rotate_snapshot_clear() // v9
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
	// v18: count history entries this gesture actually creates.
	// Effective depth = amount - pos; history_pop truncates redo
	// (depth unchanged on combine), a fresh entry raises it by 1.
	var _depth_before = history_amount - history_pos;
	if (view_control_modal && !view_control_modal_committed)
	{
		tl_value_set_start(script, false)
		view_control_modal_committed = true
	}
	else
		tl_value_set_start(script, true)
	if (view_control_modal && history_amount - history_pos > _depth_before)
		view_control_modal_history_entries += (history_amount - history_pos) - _depth_before
}

/// Modal controls (Blender-style): transform orientation + pivot + box select
/// Orientation (setting_transform_orientation): 0 Global, 1 Local, 3 View.
/// v22: Parent orientation removed (Brooks). The old saved value 2
/// falls back to Global on load and everywhere it is read; value 3
/// stays View so existing saved settings keep their meaning. The
/// parent-space axis path below survives only as the stock gizmo
/// behaviour when Blender modal controls are OFF.
/// Pivot (setting_transform_pivot): 0 Individual Origins (Mine-imator default
/// behaviour), 1 Median Point.

function view_control_orientation_name()
{
	// Modal controls (Blender-style); v22: 2 (old Parent) reads Global
	if (setting_transform_orientation = 1)
		return "Local"
	if (setting_transform_orientation = 3)
		return "View"
	return "Global"
}

/// view_control_orientation_cycle()
/// @desc v23: viewport header only (Alt+Space + Settings removed):
/// Global -> Local -> View -> Global. Never lands on Parent (2).
function view_control_orientation_cycle()
{
	if (setting_transform_orientation = 0)
		setting_transform_orientation = 1
	else if (setting_transform_orientation = 1)
		setting_transform_orientation = 3
	else
		setting_transform_orientation = 0
}

function view_control_pivot_name()
{
	// Modal controls (Blender-style)
	return (setting_transform_pivot = 1 ? "Median Point" : (setting_transform_pivot = 2 ? "Active Element" : "Individual Origins"))
}

/// view_control_orientation_axis(axis)
/// @arg axis
/// @desc Returns [dir_parent_space, dir_world_space] unit vectors for the given
/// INTERNAL axis (v11: modal keys are mapped from labels first, see
/// view_control_modal_user_axis; gizmo arrows/rings already pass internal
/// axes) under the current orientation, for tl_edit. POS values live in parent
/// space, so modal move applies dir_parent_space * distance.
/// v8: _tl variant takes the timeline explicitly, so Individual Origins
/// Local/Parent rotation can use each object's own axes instead of
/// tl_edit's axis for every selected object.
function view_control_orientation_axis(axis)
{
	// v10: empty selection guard (tl_edit = null = -4)
	if (tl_edit = null)
	{
		var unit0 = vec3(0);
		unit0[axis] = 1
		return [unit0, unit0]
	}
	return view_control_orientation_axis_tl(tl_edit, axis)
}

function view_control_orientation_axis_tl(tl, axis)
{
	// Modal controls (Blender-style)
	var unit = vec3(0);
	unit[axis] = 1

	if (tl = null) // v10: empty selection guard
		return [unit, unit]

	// Parent rotation (no scale), as used by the gizmo drawing code
	var pmat = array_copy_1d(tl.matrix_parent);
	matrix_remove_scale(pmat)

	// v27 (Brooks): orientation always applies, modal controls on or
	// off -- disabling Blender modal tools must not disable the
	// Global/Local/View header or fall back to stock parent space.
	// Stale Parent value (2) reads Global.
	var orient = setting_transform_orientation;
	if (orient = 2)
		orient = 0

	if (orient = 1) // Local: object's own rotated axes
	{
		var own = matrix_build(0, 0, 0, tl.value[e_value.ROT_X], tl.value[e_value.ROT_Y], tl.value[e_value.ROT_Z], 1, 1, 1);
		var dirp = vec3_normalize(vec3_mul_matrix(unit, own));
		return [dirp, vec3_normalize(vec3_mul_matrix(dirp, pmat))]
	}

	if (orient = 3) // View (internal axes): X right, Y forward, Z up (camera)
	{
		var fwd = vec3_normalize(point3D_sub(cam_to, cam_from));
		var up = vec3_normalize(cam_up);
		// v11: right = cross(up, fwd), NOT cross(fwd, up). This world is
		// left-handed (X east, Y south/depth, Z up), so cross(fwd, up)
		// points screen-LEFT (verified against the LookAt/projection
		// chain in tools/modal_axis_viewport_sim.py; Matrix::LookAt's
		// side vector is cross(up, look) for the same reason). Numeric
		// G X in View orientation previously moved left, and the View
		// X rotation ring sense was flipped.
		var right = vec3_normalize(vec3_cross(up, fwd));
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

	if (setting_transform_pivot = 2 && tl_edit != null)
	{
		// v12 Active Element: pivot must be the origin of the root-most
		// selected timeline that CONTAINS tl_edit, not tl_edit.world_pos
		// itself. Viewport clicks select body parts, so tl_edit is often
		// a part under a selected parent; the writer transforms the
		// parent (root-most item), and pivoting on the part origin made
		// the parent orbit the part while the part also inherited the
		// parent rotation - active element looked like individual+pivot
		// combined and the active object moved. Median never hit this
		// (average of root-most origins). Resolving to the containing
		// item guarantees the active item offset is exactly zero: its
		// position is unchanged, ROT +total once, others orbit it.
		median = point3D_copy(tl_edit.world_pos) // fallback if not contained
		for (var i = 0; i < array_length(items); i++)
		{
			var _anc = tl_edit;
			while (_anc != null && _anc != app && _anc != items[i][0])
				_anc = _anc.parent
			if (_anc = items[i][0])
			{
				median = point3D_copy(items[i][1])
				break
			}
		}
	}
	else
		median = vec3_mul(median, 1 / count)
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
	view_control_gizmo_always_update(view) // v11: Always-on gizmos whose tool is off

	// Modal controls (Blender-style): called from view_update_surface for the
	// box-select view, inside the render target so coordinates are content-local.
	if (!view_control_box_select || view != view_control_box_view)
		return 0

	// v10: a window/panel took over while box select was armed (eg.
	// Preferences opened with the rectangle still up). Cancel without
	// touching the selection: previously the confirm click anywhere,
	// including over Preferences/panels, deselected everything.
	if (window_busy != "")
	{
		view_control_box_select = false
		view_control_box_view = null
		return 0
	}

	var x1 = view_control_box_start[X] - content_x;
	var y1 = view_control_box_start[Y] - content_y;
	var x2 = mouse_x - content_x;
	var y2 = mouse_y - content_y;

	// Draw the rectangle with the timeline box-select look
	// (v90, Brooks: same look as the timeline box, functions
	// unchanged): accent overlay fill + accent outline via
	// draw_box_selection, the exact draw the stock timeline
	// selection rectangle uses. Content coords scaled to
	// render-surface pixels at the draw boundary; selection
	// logic below stays content px.
	// v23: hidden with overlays off; selection logic still runs.
	if (!view_control_overlay_hidden)
	{
		var boxx1 = min(x1, x2) * view_overlay_scale_x;
		var boxy1 = min(y1, y2) * view_overlay_scale_y;
		var boxw = abs(x2 - x1) * view_overlay_scale_x;
		var boxh = abs(y2 - y1) * view_overlay_scale_y;
		if (boxw > 0 && boxh > 0)
			draw_box_selection(boxx1, boxy1, boxw, boxh)
	}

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

	// v10: confirm click must land in the viewport; a click on a
	// panel/header cancels instead of deselecting everything.
	if (!content_mouseon)
	{
		view_control_box_select = false
		view_control_box_view = null
		return 0
	}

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

	{
		// v91 (Brooks): "Viewport box-selects parent" slider. If the
		// box covers at least the slider % of a root object's parts
		// (default 70%, the old fixed v6 rule), select the
		// parent/root only instead of every part. 100% = every part
		// inside, 1% = any part inside. Compared once on release.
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
				while (par != null && par.parent != app && par.parent != null) // v10: null-parent guard (-4)
					par = par.parent
				if (par != root || tl2.hide)
					continue
				total++
				for (var q = 0; q < array_length(inbox); q++)
					if (inbox[q] = tl2)
						inside++
			}
			if (total > 1 && inside / total >= setting_box_select_parent)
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
			while (par3 != null && par3.parent != app && par3.parent != null) // v10: null-parent guard (-4)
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
	// v19 ROOT CAUSE (Brooks: Shift+X/Y/Z flings object to a random
	// location): this runs in the keyboard STEP phase, but
	// view_control_plane_start reads content_x/y/width/height and the
	// proj/view matrices, which are draw-phase globals holding whatever
	// panel/view was drawn last. The plane offset/ray were garbage.
	// Record the request only; view_control_modal_plane_apply() runs
	// it in the draw phase (view_control_move/scale) where those
	// globals describe the modal view. The old edit keeps running
	// until then, so no frame ever uses a stale plane.
	if (!view_control_modal || view_control_modal_mode = "rotate" || view_control_modal_mode = "bend" || tl_edit = null) // v10 guard; v22 bend has no plane lock
		return 0
	if (view_control_modal_mode = "scale" && frame_editor.transform.scale_all)
		return 0
	view_control_modal_plane_pending = axis
}

/// view_control_modal_plane_apply(view)
/// @desc v19: draw-phase half of Shift+axis plane lock (see above).
function view_control_modal_plane_apply(view)
{
	if (!view_control_modal || view_control_modal_plane_pending < 0 || view_control_edit_view != view || tl_edit = null)
		return 0
	var axis = view_control_modal_plane_pending;
	view_control_modal_plane_pending = -1
	if (view_control_modal_mode = "move")
	{
		view_control_value = point3D(tl_edit.value[e_value.POS_X], tl_edit.value[e_value.POS_Y], tl_edit.value[e_value.POS_Z])
		view_control_move_distance = 0
		var od = view_control_orientation_axis(axis);
		view_control_plane_start(view_control_pivot_point(), od[1])
		view_control_edit = (axis = X ? e_view_control.POS_YZ : (axis = Y ? e_view_control.POS_XZ : e_view_control.POS_XY))
	}
	else if (view_control_modal_mode = "scale")
	{
		view_control_value = point3D(tl_edit.value[e_value.SCA_X], tl_edit.value[e_value.SCA_Y], tl_edit.value[e_value.SCA_Z])
		view_control_move_distance = 0
		var od2 = view_control_orientation_axis(axis);
		view_control_plane_start(view_control_pivot_point(), od2[1])
		view_control_edit = (axis = X ? e_view_control.SCA_YZ : (axis = Y ? e_view_control.SCA_XZ : e_view_control.SCA_XY))
	}
	else
		return 0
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
	if (tl_edit = null) // v10: empty selection guard (-4)
		return vec3(0)
	return tl_edit.world_pos
}

/// view_control_pivot_world_current()
/// @desc v14: live 3D-cursor/pivot world position for marker, axis
/// guides and gizmo centering. Always returns a vec3. Previously
/// view_update_surface declared pivotpos inside the visible/POS
/// control block and the guide block read it outside that block;
/// when the block was skipped (invisible edited timeline, camera,
/// no POS type, second view) pivotpos was Undefined and pressing G
/// fatalled in VarType::Value (Brooks v13, after duplicate).
function view_control_pivot_world_current()
{
	if (tl_edit = null)
		return vec3(0)
	if (place_gg && array_length(place_gg_items) > 0 && instance_exists(place_gg_items[0][0]))
		return point3D_add(place_gg_pivot_world, point3D_sub(place_gg_items[0][0].world_pos, place_gg_items[0][2]))
	if (!place_gg && setting_transform_pivot != 0 && tl_edit_amount >= 2)
	{
		if (setting_transform_pivot = 2)
		{
			var _anc = tl_edit;
			while (_anc != null && _anc != app && !(_anc.selected && !_anc.parent_is_selected))
				_anc = _anc.parent
			if (_anc != null && _anc != app)
				return point3D_copy(_anc.world_pos)
			return point3D_copy(tl_edit.world_pos)
		}
		var _sum = vec3(0);
		var _cnt = 0;
		for (var n = 0; n < ds_list_size(project_timeline_list); n++)
		{
			var _ptl = project_timeline_list[|n];
			if (_ptl.selected && !_ptl.hide && !_ptl.parent_is_selected)
			{
				_sum = point3D_add(_sum, _ptl.world_pos)
				_cnt++
			}
		}
		if (_cnt > 0)
			return vec3_mul(_sum, 1 / _cnt)
	}
	return point3D_copy(tl_edit.world_pos)
}

/// view_control_modal_rotate_update(view)
/// @desc True modal rotation: mouse angle around pivot screen center (axis
/// lock / default up axis, orientation-respecting), R,R free trackball,
/// numeric degrees. v9: only the total/intended rotation changes here;
/// final POS+ROT are set from the begin-snapshot by the one writer.
function view_control_modal_rotate_update(view)
{
	// Modal controls (Blender-style)
	// v8: rotate mode only. Without this gate the update also ran during
	// modal G/S whenever the rotate/transform tool was on, writing ROT
	// keyframes while moving/scaling (the Grab-changes-rotation bug).
	if (!view_control_modal || view_control_modal_mode != "rotate" || tl_edit = null) // v10: empty selection guard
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
		// v14: free advance is a delta consumer; a repeat update in the
		// same frame (second view / Always gizmo) re-read mouse_dx/dy
		// and applied orbit+spin twice in Median/Active. Once per
		// mouse position: repeat call has identical mouse_x/y.
		if (mouse_x = view_control_rotate_free_last_x && mouse_y = view_control_rotate_free_last_y)
			delta = 0
		view_control_rotate_free_last_x = mouse_x
		view_control_rotate_free_last_y = mouse_y
	}
	else if (!point3D_project_error && !mouse_still)
	{
		// v12 bounded total: footage showed ROT accumulating -281 -> 1045
		// in Active (centre = active origin, mouse starts near it, tiny
		// radius = huge per-frame angle noise summed into total; Median
		// centre is farther from the mouse so it looked fine). Total now
		// only ever grows by real angular travel: dead zone within 24px
		// of centre (re-baseline, no delta), per-frame delta clamped to
		// +-45 degrees, baseline is last frame's angle (not mouse_previous
		// recomputed against a possibly moved centre).
		var ang = point_direction(mouse_x - content_x, mouse_y - content_y, center[X], center[Y]);
		var radius = point_distance(mouse_x - content_x, mouse_y - content_y, center[X], center[Y]);
		var flip = (vec3_dot(world_axis, vec3_normalize(point3D_sub(cam_from, pivot))) < 0);
		if (radius < 24 || !view_control_modal_angle_valid)
			delta = 0
		else
			delta = clamp(angle_difference_fix(ang, view_control_modal_angle_prev), -45, 45) * negate(flip) * dragger_multiplier
		view_control_modal_angle_prev = ang
		view_control_modal_angle_valid = true
	}

	// v9: mouse wrap teleports the cursor to the opposite viewport edge
	// (app_mouse_wrap, after the controls run). The next frame's angle
	// delta would be a huge spurious jump, so re-baseline instead.
	if (mouse_wrap_x != view_control_rotate_wrap_x || mouse_wrap_y != view_control_rotate_wrap_y)
		delta = 0
	view_control_rotate_wrap_x = mouse_wrap_x
	view_control_rotate_wrap_y = mouse_wrap_y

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
		// v9: only the intended total changes here. The writer sets
		// final POS+ROT absolutely from the begin-snapshot, so calling
		// it again with the same total (extra draw, second view, scrub
		// rebuild) can never accumulate another copy of the rotation.
		view_control_rotate_total = view_control_modal_total
		if (view_control_modal_free)
			view_control_rotate_free_advance(world_axis, delta)
		axis_edit = Z // constant combine key: axis switches stay one history entry/undo
		view_control_modal_set_start(action_tl_frame_rot)
		view_control_rotate_apply_total()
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
/// on the pivot, so rotation/bend gizmo rings follow Global/Local/View
/// (v6; Parent removed v22).
function view_control_orientation_ring_matrix(axis)
{
	if (tl_edit = null) // v10: empty selection guard (-4)
		return MAT_IDENTITY
	var od = view_control_orientation_axis(axis);
	var zaxis = vec3_normalize(od[1]);
	var helper = (abs(zaxis[Z]) < 0.9 ? vec3(0, 0, 1) : vec3(0, 1, 0));
	var xaxis = vec3_normalize(vec3_cross(helper, zaxis));
	var yaxis = vec3_cross(zaxis, xaxis);
	var mat = [xaxis[X], xaxis[Y], xaxis[Z], 0,
		yaxis[X], yaxis[Y], yaxis[Z], 0,
		zaxis[X], zaxis[Y], zaxis[Z], 0,
		view_control_pivot_world_current()[X], view_control_pivot_world_current()[Y], view_control_pivot_world_current()[Z], 1]; // v14: rings centred on 3D cursor
	return mat
}

/// view_control_orientation_move_matrix()
/// @desc v57 (Brooks): move gizmo matrix whose local axes are the
/// Global/Local/View orientation axes (world), centred on the
/// pivot, so the position gizmo follows the transform orientation
/// like the rotation rings already did. Before this the arrows and
/// planes were drawn in parent space while modal drags moved along
/// orientation axes, and with Blender controls off the default
/// position gizmo ignored the orientation entirely.
function view_control_orientation_move_matrix()
{
	if (tl_edit = null)
		return MAT_IDENTITY
	var ax = view_control_orientation_axis(X)[1];
	var ay = view_control_orientation_axis(Y)[1];
	var az = view_control_orientation_axis(Z)[1];
	var pivot = view_control_pivot_world_current();
	return [ax[X], ax[Y], ax[Z], 0,
		ay[X], ay[Y], ay[Z], 0,
		az[X], az[Y], az[Z], 0,
		pivot[X], pivot[Y], pivot[Z], 1];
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

/// view_control_rotate_snapshot_clear()
/// @desc v9: drops the rotate begin-snapshot (gesture end / new gesture).
function view_control_rotate_snapshot_clear()
{
	view_control_rotate_snapshot = []
	view_control_rotate_kf_snapshot = []
	view_control_rotate_kf_stale = true
	view_control_rotate_total = 0
	view_control_rotate_factor = 1
	view_control_rotate_free = false
	view_control_rotate_matrix_mode = false // v16
	view_control_rotate_wrap_x = mouse_wrap_x
	view_control_rotate_wrap_y = mouse_wrap_y
	view_control_rotate_free_last_x = -99999 // v14: free advance once per mouse position/frame
	view_control_rotate_free_last_y = -99999
}

/// view_control_rotate_snapshot_take(world_axis, orient_axis, free)
/// @desc v9: THE begin-snapshot for one rotate segment (modal R begin,
/// axis switch, R,R, or gizmo ring press). Captures, per root-most
/// selected timeline (descendants excluded: they inherit the root
/// rotation and must never get an own delta), begin POS, begin ROT,
/// begin world origin, parent matrix, inherited scale, and the
/// rotation axis expressed in the object's begin Euler frame (comp).
/// The pivot point, orbit axis and chaotic factor are frozen here too,
/// so mid-gesture setting/orientation changes cannot leak in.
/// Item: [tl, begin_pos, begin_rot, begin_world, parent_mat,
///        inherit_sca, comp, free_acc, orbit, orbit_world]
function view_control_rotate_snapshot_take(world_axis, orient_axis, free)
{
	view_control_rotate_snapshot = []
	view_control_rotate_kf_snapshot = []
	view_control_rotate_kf_stale = true
	view_control_rotate_axis_world = vec3_normalize(world_axis)
	view_control_rotate_total = 0
	view_control_rotate_free = free
	view_control_rotate_matrix_mode = (orient_axis < 0) // v16: view/free only; axis-locked keeps v12 single-axis write
	view_control_rotate_wrap_x = mouse_wrap_x
	view_control_rotate_wrap_y = mouse_wrap_y
	view_control_modal_angle_valid = false // v12: re-baseline bounded total
	view_control_rotate_free_last_x = -99999
	view_control_rotate_free_last_y = -99999
	var has_pivot = (array_length(view_control_pivot_items) > 0);
	// v10: empty selection guard; snapshot stays empty and the writer
	// no-ops instead of dereferencing tl_edit = null (-4).
	if (tl_edit = null || tl_edit_amount < 1)
	{
		view_control_rotate_snapshot = []
		view_control_rotate_factor = 1
		return 0
	}
	view_control_rotate_pivot = (has_pivot ? point3D_copy(view_control_pivot_median) : point3D_copy(tl_edit.world_pos))
	// Chaotic pivot rotation (setting, default OFF): with a Median/Active
	// pivot the own ROT deliberately gets individual + pivot rotation
	// (2x total) while the origin orbits once. OFF = Blender (1x).
	view_control_rotate_factor = ((setting_chaotic_pivot_rotation && has_pivot) ? 2 : 1)

	for (var n = 0; n < ds_list_size(project_timeline_list); n++)
	{
		var _tl = project_timeline_list[|n];
		if (!_tl.selected || _tl.parent_is_selected)
			continue
		var axis_world = view_control_rotate_axis_world;
		if (orient_axis >= 0 && !has_pivot && setting_transform_orientation = 1) // v27: Local per-object axes regardless of modal toggle
		{
			// Individual Origins, Local (or stock gizmo): each root around its own axis
			var od = view_control_orientation_axis_tl(_tl, orient_axis);
			axis_world = od[1]
		}
		var pmat = array_copy_1d(_tl.matrix_parent);
		matrix_remove_scale(pmat)
		var own = matrix_build(0, 0, 0, _tl.value[e_value.ROT_X], _tl.value[e_value.ROT_Y], _tl.value[e_value.ROT_Z], 1, 1, 1);
		// v12 axis leak fix: axis-locked rotation writes ONLY the locked
		// axis value. Decomposing the world axis into a tilted object's
		// Euler frame spread the delta across ROT_X/Y/Z (Brooks: set Z,
		// X/Y drifted, Active/Global footage). Native ROT_Z drag edits
		// ROT_Z only; modal/gizmo axis lock now matches in every pivot
		// mode and orientation. View-axis/free rotation (orient_axis<0)
		// keeps the decomposition, as no single axis was locked.
		var comp;
		if (orient_axis >= 0)
		{
			comp = vec3(0)
			comp[orient_axis] = 1
		}
		else
			comp = vec3_normalize(vec3_mul_matrix(axis_world, matrix_inverse(matrix_multiply(own, pmat))));
		var orbit = false;
		for (var i = 0; i < array_length(view_control_pivot_items); i++)
			if (view_control_pivot_items[i][0] = _tl)
				orbit = true
		view_control_rotate_snapshot[array_length(view_control_rotate_snapshot)] = [
			_tl,
			point3D(_tl.value[e_value.POS_X], _tl.value[e_value.POS_Y], _tl.value[e_value.POS_Z]),
			point3D(_tl.value[e_value.ROT_X], _tl.value[e_value.ROT_Y], _tl.value[e_value.ROT_Z]),
			point3D_copy(_tl.world_pos),
			pmat,
			point3D(_tl.value_inherit[e_value.SCA_X], _tl.value_inherit[e_value.SCA_Y], _tl.value_inherit[e_value.SCA_Z]),
			comp,
			[1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1], // v16: intended free-rotation matrix Q (was Euler acc)
			orbit,
			point3D_copy(_tl.world_pos),
			vec3(0)] // v16: Euler reference only, for decomposition continuity
	}
}

/// view_control_rotate_free_advance(world_axis, delta)
/// @desc v9: R,R trackball has no single total axis, so the intended
/// rotation is accumulated as state (per-root intended rotation
/// MATRIX item[7] + intended orbit world position; v16). The writer still only
/// sets begin + intended, so repeat writer calls stay idempotent; the
/// mouse delta enters exactly once, here.
function view_control_rotate_free_advance(world_axis, delta)
{
	for (var r = 0; r < array_length(view_control_rotate_snapshot); r++)
	{
		var item = view_control_rotate_snapshot[r];
		var own = matrix_build(0, 0, 0, item[2][X], item[2][Y], item[2][Z], 1, 1, 1);
		var comp = vec3_normalize(vec3_mul_matrix(world_axis, matrix_inverse(matrix_multiply(own, item[4]))));
		// v16: accumulate the intended rotation as a MATRIX. Adding
		// Euler components (comp*delta) is not a rigid rotation about
		// world_axis: a 90 degree diagonal view rotation produced a
		// 99.3 degree orientation about the wrong axis, i.e. orbit
		// plus extra individual spin in Median/Active (all versions;
		// axis-aligned locks were exact, hence v12 looked fixed).
		// Chaotic factor applies to own spin only; orbit stays once.
		item[7] = matrix_multiply(item[7], view_control_rotate_axis_matrix(world_axis, -delta * view_control_rotate_factor))
		item[10] = point3D(item[10][X] + delta * comp[X], item[10][Y] + delta * comp[Y], item[10][Z] + delta * comp[Z])
		if (item[8])
		{
			var offset = point3D_sub(item[9], view_control_rotate_pivot);
			item[9] = point3D_add(view_control_rotate_pivot, vec3_rotate_axis_angle(offset, world_axis, -degtorad(delta))) // v10: orbit sense must match ROT sense (see apply_total)
		}
		view_control_rotate_snapshot[r] = item
	}
}


/// view_control_rotate_axis_matrix(axis, angle_deg)
/// @desc v16: Rodrigues rotation matrix (16-array, column-major as
/// matrix_build/matrix_multiply) rotating vectors by angle_deg about
/// axis, same sense as vec3_rotate_axis_angle(v, axis, degtorad(angle)).
function view_control_rotate_axis_matrix(axis, angle_deg)
{
	var a = vec3_normalize(axis);
	var c = dcos(angle_deg);
	var s = dsin(angle_deg);
	var t = 1 - c;
	// Rows of R; array index = col*4+row
	return [c + a[X]*a[X]*t,        a[Y]*a[X]*t + a[Z]*s,  a[Z]*a[X]*t - a[Y]*s, 0,
	        a[X]*a[Y]*t - a[Z]*s,  c + a[Y]*a[Y]*t,        a[Z]*a[Y]*t + a[X]*s, 0,
	        a[X]*a[Z]*t + a[Y]*s,  a[Y]*a[Z]*t - a[X]*s,  c + a[Z]*a[Z]*t,       0,
	        0, 0, 0, 1]
}

/// view_control_rotate_euler_from_own(own, reference)
/// @desc v16: decompose an own-orientation matrix (as matrix_build
/// rotation-only produces: transpose(Rz*Rx*Ry)) back to ROT_X/Y/Z
/// degrees. In 16-array indices (verified symbolically against
/// matrix_build): own[6]=-sin(x), own[2]=sin(y)cos(x),
/// own[10]=cos(y)cos(x), own[4]=sin(z)cos(x), own[5]=cos(z)cos(x).
/// Picks the equivalent representation (incl. 180-x/y+180/z+180 and
/// +-360 shifts) closest to reference, for keyframe continuity.
function view_control_rotate_euler_from_own(own, reference)
{
	var ex = radtodeg(arcsin(clamp(-own[6], -1, 1)));
	var ey, ez;
	if (abs(dcos(ex)) < 0.000001)
	{
		ey = 0
		ez = radtodeg(arctan2(-own[1], own[0]))
	}
	else
	{
		ey = radtodeg(arctan2(own[2], own[10]))
		ez = radtodeg(arctan2(own[4], own[5]))
	}
	var best = point3D(ex, ey, ez);
	var best_dist = 999999999;
	for (var cand = 0; cand < 2; cand++)
	{
		var cx = (cand = 0 ? ex : 180 - ex);
		var cy = (cand = 0 ? ey : ey + 180);
		var cz = (cand = 0 ? ez : ez + 180);
		cx += 360 * round((reference[X] - cx) / 360)
		cy += 360 * round((reference[Y] - cy) / 360)
		cz += 360 * round((reference[Z] - cz) / 360)
		var dist = power(cx - reference[X], 2) + power(cy - reference[Y], 2) + power(cz - reference[Z], 2);
		if (dist < best_dist)
		{
			best_dist = dist
			best = point3D(cx, cy, cz)
		}
	}
	return best
}

/// view_control_rotate_apply_total()
/// @desc v9: the ONE rotation writer, shared by modal R and gizmo
/// rings. Caller has done tl_value_set_start(action_tl_frame_rot)
/// (fresh history entry on the gesture's first write, combined after)
/// and calls tl_value_set_done() after. Every call recomputes final
/// values from the begin-snapshot and the current total/intended
/// rotation and SETS them (live tl.value and registered keyframes):
///   ROT = begin_rot + comp * total * factor   (factor 2 only chaotic)
///   POS = begin_pos + orbit(begin_world, pivot, axis, -total) offset
/// v10 ORBIT SIGN: matrix_build transposes its rotation
/// (RenderFunc.cpp), so ROT_Z +90 spins the object -90 degrees about
/// +Z (x -> -y), and likewise ROT_X/ROT_Y. The v9 orbit used
/// vec3_rotate_axis_angle(offset, axis, +total), the opposite sense,
/// so median/active origins orbited one way while the objects spun
/// the other (relative error 2x total). Orbit angle is negated so
/// origin orbit and own ROT are the same rotation, Blender-style.
/// Nothing is added to the previous frame's values, so the same total
/// always produces the same POS/ROT however often this runs, and a
/// 90 degree median rotation is exactly +90 own ROT (axis-aligned)
/// plus a 90 degree orbit, once. Descendant keyframes are registered
/// in history with new = old (they inherit the root transform).
/// Keyframe begins are captured on the first write of a segment
/// (after tl_value_set_start created/registered them, before any
/// write), so keyframe final = kf_begin + the same delta as live,
/// keeping live, keyframes, scrub (tl_update_values), undo (old
/// captured on that first frame) and redo (new = final) in agreement.
function view_control_rotate_apply_total()
{
	if (array_length(view_control_rotate_snapshot) = 0)
		return 0

	if (view_control_rotate_kf_stale)
	{
		view_control_rotate_kf_snapshot = []
		for (var k = 0; k < history_data.kf_set_amount; k++)
		{
			// v10: save_id_find can return null (timeline deleted/undone)
			// and the registered index can be stale; dereferencing
			// null.keyframe_list / null.value is the -4 Asset::Find
			// fatal. Keep a null placeholder so indices stay aligned.
			var _kftl = save_id_find(history_data.kf_set_tl_save_id[k]);
			var kf0 = null;
			if (_kftl != null && history_data.kf_set_index[k] >= 0 && history_data.kf_set_index[k] < ds_list_size(_kftl.keyframe_list))
				kf0 = _kftl.keyframe_list[|history_data.kf_set_index[k]]
			if (kf0 = null)
				view_control_rotate_kf_snapshot[array_length(view_control_rotate_kf_snapshot)] = [null, vec3(0), vec3(0)]
			else
				view_control_rotate_kf_snapshot[array_length(view_control_rotate_kf_snapshot)] = [kf0,
					point3D(kf0.value[e_value.POS_X], kf0.value[e_value.POS_Y], kf0.value[e_value.POS_Z]),
					point3D(kf0.value[e_value.ROT_X], kf0.value[e_value.ROT_Y], kf0.value[e_value.ROT_Z])]
		}
		view_control_rotate_kf_stale = false
	}

	// Final POS/ROT per root, from snapshot only
	var finals = [];
	for (var r = 0; r < array_length(view_control_rotate_snapshot); r++)
	{
		var item = view_control_rotate_snapshot[r];
		var rot_delta;
		var final_rot;
		if (view_control_rotate_matrix_mode)
		{
			// v16 rigid matrix writer (view-axis R and free R,R): final
			// world orientation = begin orientation, then Q (Rodrigues
			// -total about the view axis, matching ROT sense/orbit), so
			// own spin and origin orbit are the SAME rotation, exactly
			// once. Own Euler values are decomposed from that matrix
			// (own_final = own_begin * parent * Q * inverse(parent))
			// and written once, together with POS below. The old
			// begin_rot + comp*total Euler addition overshot diagonal
			// axes (90 -> 99.3 degrees) = the extra individual spin.
			var _q = (view_control_rotate_free ? item[7] : view_control_rotate_axis_matrix(view_control_rotate_axis_world, -view_control_rotate_total * view_control_rotate_factor));
			var _own_begin = matrix_build(0, 0, 0, item[2][X], item[2][Y], item[2][Z], 1, 1, 1);
			var _own_final = matrix_multiply(matrix_multiply(matrix_multiply(_own_begin, item[4]), _q), matrix_inverse(item[4]));
			var _ref = (view_control_rotate_free ? point3D_add(item[2], vec3_mul(item[10], view_control_rotate_factor)) : point3D_add(item[2], vec3_mul(item[6], view_control_rotate_total * view_control_rotate_factor)));
			final_rot = view_control_rotate_euler_from_own(_own_final, _ref)
			rot_delta = point3D_sub(final_rot, item[2])
		}
		else
		{
			rot_delta = vec3_mul(item[6], view_control_rotate_total * view_control_rotate_factor)
			final_rot = point3D_add(item[2], rot_delta)
		}
		var final_pos = point3D_copy(item[1]);
		if (item[8])
		{
			var new_world;
			if (view_control_rotate_free)
				new_world = item[9]
			else
			{
				var offset = point3D_sub(item[3], view_control_rotate_pivot);
				new_world = point3D_add(view_control_rotate_pivot, vec3_rotate_axis_angle(offset, view_control_rotate_axis_world, -degtorad(view_control_rotate_total))) // v10: negated, see below
			}
			var delta_parent = vec3_mul_matrix(point3D_sub(new_world, item[3]), matrix_inverse(item[4]));
			final_pos = point3D(
				item[1][X] + delta_parent[X] / max(0.0001, item[5][X]),
				item[1][Y] + delta_parent[Y] / max(0.0001, item[5][Y]),
				item[1][Z] + delta_parent[Z] / max(0.0001, item[5][Z]))
		}
		finals[array_length(finals)] = [item[0], final_pos, final_rot, point3D_sub(final_pos, item[1]), rot_delta]

		// Live values: set, never add
		item[0].value[e_value.POS_X] = tl_value_clamp(e_value.POS_X, final_pos[X])
		item[0].value[e_value.POS_Y] = tl_value_clamp(e_value.POS_Y, final_pos[Y])
		item[0].value[e_value.POS_Z] = tl_value_clamp(e_value.POS_Z, final_pos[Z])
		item[0].value[e_value.ROT_X] = tl_value_clamp(e_value.ROT_X, final_rot[X])
		item[0].value[e_value.ROT_Y] = tl_value_clamp(e_value.ROT_Y, final_rot[Y])
		item[0].value[e_value.ROT_Z] = tl_value_clamp(e_value.ROT_Z, final_rot[Z])
		item[0].update_matrix = true
	}

	// Keyframes + history: one slot per value id (POS+ROT always, so
	// slot count is stable across axis switches within a gesture).
	// Old values captured only on the gesture's first write frame,
	// mirroring tl_value_set; later frames only update new.
	var vids = [e_value.POS_X, e_value.POS_Y, e_value.POS_Z, e_value.ROT_X, e_value.ROT_Y, e_value.ROT_Z];
	for (var s = 0; s < array_length(vids); s++)
	{
		var vid = vids[s];
		var capture_old = (history_data.par_set_n = history_data.par_set_amount);
		for (var k = 0; k < history_data.kf_set_amount; k++)
		{
			// v10: null/stale keyframe guard (see capture above)
			var _kftl2 = save_id_find(history_data.kf_set_tl_save_id[k]);
			var kf = null;
			if (_kftl2 != null && history_data.kf_set_index[k] >= 0 && history_data.kf_set_index[k] < ds_list_size(_kftl2.keyframe_list))
				kf = _kftl2.keyframe_list[|history_data.kf_set_index[k]]
			if (kf = null)
				continue
			if (capture_old)
				history_data.kf_set_old_value[k, history_data.par_set_n] = tl_value_get_save_id(vid, kf.value[vid])
			// kf_begin from the segment snapshot (same registration order);
			// fall back to current value if registration changed
			var kf_begin = null;
			if (k < array_length(view_control_rotate_kf_snapshot) && view_control_rotate_kf_snapshot[k][0] = kf)
				kf_begin = (s < 3 ? view_control_rotate_kf_snapshot[k][1][s] : view_control_rotate_kf_snapshot[k][2][s - 3])
			if (kf_begin != null)
			{
				var d = 0;
				for (var r = 0; r < array_length(finals); r++)
					if (finals[r][0] = kf.timeline)
						d = (s < 3 ? finals[r][3][s] : finals[r][4][s - 3])
				kf.value[vid] = tl_value_clamp(vid, kf_begin + d)
			} // else: unknown begin, leave kf untouched rather than accumulate
			history_data.kf_set_new_value[k, history_data.par_set_n] = tl_value_get_save_id(vid, kf.value[vid])
		}
		history_data.value[history_data.par_set_n] = vid
		history_data.par_set_n++
		history_data.par_set_amount = max(history_data.par_set_amount, history_data.par_set_n)
	}
}

/// ------------------------------------------------------------------
/// v22 modal bend (B key; TOOL_BEND keybind, default B, Shift+B stays
/// box select) + trackball gizmo setting actions.
///
/// Bend is an Euler matrix in part-local space
/// (model_part_get_bend_matrix: matrix_build(bend) with per-axis
/// invert signs, disabled axes zeroed, direction-range clamp at
/// render). Modal bend mirrors modal rotation:
///   single B   bend around the view axis
///   X/Y/Z      lock to the Global/Local/View orientation axis
///   B,B (or R) free/trackball bend
///   numeric    total degrees (axis/view only), Shift precision,
///              click/Enter confirm, Esc/right-click exact cancel
/// Pivot is permanently Individual Origins: every selected bendable
/// timeline bends around its own part origin; median/active never
/// orbit anything. The writer is snapshot-based like rotation
/// (begin bend + intended total/Q, set never add, idempotent), so
/// repeat calls cannot accumulate. Axis-locked Local writes only the
/// locked bend component (v12 rule, no Euler leak); Global/View/free
/// compose rigidly: B_final = B_begin * F * Q * inverse(F), where F
/// is the timeline's begin world frame (rotation only) and Q is
/// Rodrigues(axis, -total) in ROT sense (v16). Disabled bend axes
/// keep their begin stored value; invert signs are applied on the
/// way into the matrix and removed on the way out, exactly as
/// model_part_get_bend_matrix does. Direction-range clamping stays
/// at render, as with the stock bend ring drag.
/// Item: [tl, begin_bend, frame_mat, bend_axis[3], bend_invert[3]]

function view_control_bend_snapshot_take(world_axis, segment_axis)
{
	view_control_bend_snapshot = []
	view_control_bend_kf_snapshot = []
	view_control_bend_kf_stale = true
	view_control_bend_axis_world = vec3_normalize(world_axis)
	view_control_bend_segment_axis = segment_axis
	view_control_bend_orient = setting_transform_orientation // frozen per segment
	view_control_bend_free_q = [1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1]
	view_control_bend_free_last_x = -99999
	view_control_bend_free_last_y = -99999
	view_control_modal_angle_valid = false // re-baseline bounded total
	if (tl_edit = null || tl_edit_amount < 1)
		return 0
	for (var n = 0; n < ds_list_size(project_timeline_list); n++)
	{
		var _tl = project_timeline_list[|n];
		if (!_tl.selected || !_tl.value_type[e_value_type.TRANSFORM_BEND] || _tl.model_part = null)
			continue
		var _frame = array_copy_1d(_tl.matrix);
		matrix_remove_scale(_frame)
		_frame[MAT_X] = 0; _frame[MAT_Y] = 0; _frame[MAT_Z] = 0
		var _part = _tl.model_part;
		view_control_bend_snapshot[array_length(view_control_bend_snapshot)] = [
			_tl,
			point3D(_tl.value[e_value.BEND_ANGLE_X], _tl.value[e_value.BEND_ANGLE_Y], _tl.value[e_value.BEND_ANGLE_Z]),
			_frame,
			[_part.bend_axis[X], _part.bend_axis[Y], _part.bend_axis[Z]],
			[_part.bend_invert[X], _part.bend_invert[Y], _part.bend_invert[Z]]]
	}
}

/// view_control_bend_apply_total()
/// @desc The ONE bend writer. Caller has done
/// view_control_modal_set_start(action_tl_frame_bend_angle) and calls
/// tl_value_set_done() after. Live values are set from the segment
/// snapshot; keyframes get kf_begin + the same per-timeline delta;
/// history old values are captured on the first write only, mirroring
/// view_control_rotate_apply_total.
function view_control_bend_apply_total()
{
	if (array_length(view_control_bend_snapshot) = 0)
		return 0

	if (view_control_bend_kf_stale)
	{
		view_control_bend_kf_snapshot = []
		for (var k = 0; k < history_data.kf_set_amount; k++)
		{
			var _kftl = save_id_find(history_data.kf_set_tl_save_id[k]);
			var kf0 = null;
			if (_kftl != null && history_data.kf_set_index[k] >= 0 && history_data.kf_set_index[k] < ds_list_size(_kftl.keyframe_list))
				kf0 = _kftl.keyframe_list[|history_data.kf_set_index[k]]
			if (kf0 = null)
				view_control_bend_kf_snapshot[array_length(view_control_bend_kf_snapshot)] = [null, vec3(0)]
			else
				view_control_bend_kf_snapshot[array_length(view_control_bend_kf_snapshot)] = [kf0,
					point3D(kf0.value[e_value.BEND_ANGLE_X], kf0.value[e_value.BEND_ANGLE_Y], kf0.value[e_value.BEND_ANGLE_Z])]
		}
		view_control_bend_kf_stale = false
	}

	var finals = [];
	for (var r = 0; r < array_length(view_control_bend_snapshot); r++)
	{
		var item = view_control_bend_snapshot[r];
		var begin_bend = item[1];
		var final_bend;
		if (view_control_bend_segment_axis >= 0 && view_control_bend_orient = 1 && !view_control_modal_free)
		{
			// Local axis lock: only the locked component moves (v12
			// rule). Sign: rendered bend = value * (invert ? -1 : 1)
			// and the matrix path below gives rendered += total, so
			// value += total * (invert ? -1 : 1). A disabled axis
			// does not bend at all.
			final_bend = point3D_copy(begin_bend)
			var ax = view_control_bend_segment_axis;
			if (item[3][ax])
				final_bend[ax] = begin_bend[ax] + view_control_modal_total * (item[4][ax] ? -1 : 1)
		}
		else
		{
			var _q = (view_control_modal_free ? view_control_bend_free_q :
				view_control_rotate_axis_matrix(view_control_bend_axis_world, -view_control_modal_total));
			var _rendered_begin = point3D(
				(item[3][X] ? begin_bend[X] * (item[4][X] ? -1 : 1) : 0),
				(item[3][Y] ? begin_bend[Y] * (item[4][Y] ? -1 : 1) : 0),
				(item[3][Z] ? begin_bend[Z] * (item[4][Z] ? -1 : 1) : 0));
			var _b_begin = matrix_build(0, 0, 0, _rendered_begin[X], _rendered_begin[Y], _rendered_begin[Z], 1, 1, 1);
			var _b_final = matrix_multiply(matrix_multiply(matrix_multiply(_b_begin, item[2]), _q), matrix_inverse(item[2]));
			var _euler = view_control_rotate_euler_from_own(_b_final, _rendered_begin);
			final_bend = point3D_copy(begin_bend) // disabled axes keep begin value
			for (var i = X; i <= Z; i++)
				if (item[3][i])
					final_bend[i] = _euler[i] * (item[4][i] ? -1 : 1)
		}
		finals[array_length(finals)] = [item[0], point3D_sub(final_bend, begin_bend)]
		item[0].value[e_value.BEND_ANGLE_X] = tl_value_clamp(e_value.BEND_ANGLE_X, final_bend[X])
		item[0].value[e_value.BEND_ANGLE_Y] = tl_value_clamp(e_value.BEND_ANGLE_Y, final_bend[Y])
		item[0].value[e_value.BEND_ANGLE_Z] = tl_value_clamp(e_value.BEND_ANGLE_Z, final_bend[Z])
		item[0].update_matrix = true
	}

	var vids = [e_value.BEND_ANGLE_X, e_value.BEND_ANGLE_Y, e_value.BEND_ANGLE_Z];
	for (var s = 0; s < array_length(vids); s++)
	{
		var vid = vids[s];
		var capture_old = (history_data.par_set_n = history_data.par_set_amount);
		for (var k = 0; k < history_data.kf_set_amount; k++)
		{
			var _kftl2 = save_id_find(history_data.kf_set_tl_save_id[k]);
			var kf = null;
			if (_kftl2 != null && history_data.kf_set_index[k] >= 0 && history_data.kf_set_index[k] < ds_list_size(_kftl2.keyframe_list))
				kf = _kftl2.keyframe_list[|history_data.kf_set_index[k]]
			if (kf = null)
				continue
			if (capture_old)
				history_data.kf_set_old_value[k, history_data.par_set_n] = tl_value_get_save_id(vid, kf.value[vid])
			if (k < array_length(view_control_bend_kf_snapshot) && view_control_bend_kf_snapshot[k][0] = kf)
			{
				var d = 0;
				for (var r2 = 0; r2 < array_length(finals); r2++)
					if (finals[r2][0] = kf.timeline)
						d = finals[r2][1][s]
				kf.value[vid] = tl_value_clamp(vid, view_control_bend_kf_snapshot[k][1][s] + d)
			}
			history_data.kf_set_new_value[k, history_data.par_set_n] = tl_value_get_save_id(vid, kf.value[vid])
		}
		history_data.value[history_data.par_set_n] = vid
		history_data.par_set_n++
		history_data.par_set_amount = max(history_data.par_set_amount, history_data.par_set_n)
	}
}

/// view_control_modal_bend_update(view)
/// @desc Per-frame modal bend, called from view_control_bend (the
/// bend tool is switched on by the B key, so this runs even with the
/// bend gizmo hidden or overlays off, like modal rotate). Mouse
/// angle/total handling mirrors view_control_modal_rotate_update,
/// centred on tl_edit's own origin (Individual pivot).
function view_control_modal_bend_update(view)
{
	if (!view_control_modal || view_control_modal_mode != "bend" || tl_edit = null)
		return 0
	mouse_cursor = cr_handpoint
	var center = point3D_project(tl_edit.world_pos, view_proj_matrix, content_width, content_height);
	var axis = view_control_modal_axis;
	var world_axis;
	if (axis >= 0)
	{
		var od = view_control_orientation_axis(axis);
		world_axis = od[1]
	}
	else
		world_axis = vec3_normalize(point3D_sub(cam_from, cam_to))
	var delta = 0;

	if (view_control_modal_free)
	{
		var fwd = vec3_normalize(point3D_sub(cam_to, cam_from));
		var up = vec3_normalize(cam_up);
		var right = vec3_normalize(vec3_cross(fwd, up));
		world_axis = vec3_normalize(point3D_add(vec3_mul(up, -mouse_dx), vec3_mul(right, mouse_dy)));
		delta = point_distance(0, 0, mouse_dx, mouse_dy) * 0.5 * dragger_multiplier * (setting_invert_free_rotation ? -1 : 1)
		if (mouse_dx = 0 && mouse_dy = 0)
			delta = 0
		// Delta consumer: advance once per mouse position (v14 rule)
		if (mouse_x = view_control_bend_free_last_x && mouse_y = view_control_bend_free_last_y)
			delta = 0
		view_control_bend_free_last_x = mouse_x
		view_control_bend_free_last_y = mouse_y
	}
	else if (!point3D_project_error && !mouse_still)
	{
		var ang = point_direction(mouse_x - content_x, mouse_y - content_y, center[X], center[Y]);
		var radius = point_distance(mouse_x - content_x, mouse_y - content_y, center[X], center[Y]);
		var flip = (vec3_dot(world_axis, vec3_normalize(point3D_sub(cam_from, tl_edit.world_pos))) < 0);
		if (radius < 24 || !view_control_modal_angle_valid)
			delta = 0
		else
			delta = clamp(angle_difference_fix(ang, view_control_modal_angle_prev), -45, 45) * negate(flip) * dragger_multiplier
		view_control_modal_angle_prev = ang
		view_control_modal_angle_valid = true
	}

	if (mouse_wrap_x != view_control_rotate_wrap_x || mouse_wrap_y != view_control_rotate_wrap_y)
		delta = 0
	view_control_rotate_wrap_x = mouse_wrap_x
	view_control_rotate_wrap_y = mouse_wrap_y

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
		if (view_control_modal_free)
			view_control_bend_free_q = matrix_multiply(view_control_bend_free_q, view_control_rotate_axis_matrix(world_axis, -delta))
		axis_edit = Z // constant combine key, one history entry per gesture
		view_control_modal_set_start(action_tl_frame_bend_angle)
		view_control_bend_apply_total()
		tl_value_set_done()
	}

	if (view_control_modal_release())
	{
		if (view_control_modal_cancelled)
			view_control_modal_cancel() // exact snapshot restore, bend included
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

/// view_control_bend_guides_draw()
/// @desc v22: axis guides during modal bend, drawn from
/// view_control_bend (view_update_surface guides cover G/R/S/GG).
/// Same screen-space style: orientation axes through the edited
/// part's own origin (Individual pivot), bend ring colours, locked
/// axis brighter + thicker, camera-facing axis as a stub + dot.
/// Respects the master guide toggle, opacity and length settings,
/// plus its own per-transform toggle (setting_axis_guides_bend).
function view_control_bend_guides_draw()
{
	if (!view_control_modal || view_control_modal_mode != "bend" || tl_edit = null)
		return 0
	if (view_control_overlay_hidden) // v23: no guidelines with overlays off
		return 0
	if (!setting_blender_modal_controls || !setting_axis_guides || !setting_axis_guides_bend) // v57
		return 0
	var cen = point3D_project(tl_edit.world_pos, view_proj_matrix, content_width, content_height);
	if (point3D_project_error)
		return 0
	var colors = [c_control_cyan,
		(setting_z_is_up ? c_control_yellow : c_control_magenta),
		(setting_z_is_up ? c_control_magenta : c_control_yellow)];
	for (var ax = 0; ax < 3; ax++)
	{
		var od = view_control_orientation_axis(ax);
		var probe = point3D_project(point3D_add(tl_edit.world_pos, od[1]), view_proj_matrix, content_width, content_height);
		var sdx = 0;
		var sdy = 0;
		if (!point3D_project_error)
		{
			sdx = probe[X] - cen[X]
			sdy = probe[Y] - cen[Y]
		}
		var slen = sqrt(sdx * sdx + sdy * sdy);
		var half = setting_axis_guides_length;
		if (slen < 0.5)
		{
			var sang = 45 + ax * 60;
			sdx = dcos(sang)
			sdy = -dsin(sang)
			half = 48
		}
		else
		{
			sdx /= slen
			sdy /= slen
			half = max(48, slen * setting_axis_guides_length)
		}
		var locked = (view_control_modal_axis = ax);
		var alpha = (locked ? min(1, setting_axis_guides_opacity + 0.4) : setting_axis_guides_opacity);
		var cx = cen[X] + 1;
		var cy = cen[Y] + 1;
		draw_line_ext((cx - sdx * half) * view_overlay_scale_x, (cy - sdy * half) * view_overlay_scale_y,
			(cx + sdx * half) * view_overlay_scale_x, (cy + sdy * half) * view_overlay_scale_y, colors[ax], alpha)
		if (locked)
			draw_line_ext((cx - sdx * half) * view_overlay_scale_x, (cy - sdy * half + 1) * view_overlay_scale_y,
				(cx + sdx * half) * view_overlay_scale_x, (cy + sdy * half + 1) * view_overlay_scale_y, colors[ax], alpha)
		draw_circle_ext(cx * view_overlay_scale_x, cy * view_overlay_scale_y, 3 * view_overlay_scale_x, false, 32, colors[ax], alpha)
	}
}

/// v22 setting actions (defined here so no new script registration
/// is needed; tab_settings_controls references them like the other
/// action_setting_* toggles).
function action_setting_trackball_gizmo(value)
{
	setting_trackball_gizmo = value
}

function action_setting_axis_guides_bend(value)
{
	setting_axis_guides_bend = value
}
