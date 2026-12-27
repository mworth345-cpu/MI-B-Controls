function app_start_place(tl, spawn)
{
	window_busy = "place"
	place_tl = tl
	place_tl_render = false
	place_spawn = spawn
	place_gg = false // v11: spawn placement; GG sets this after starting

	view_main.update_depth = true
	view_main.surface_depth_value = 0.995
	view_second.update_depth = true
	view_second.surface_depth_value = 0.995

	with (place_tl)
		tl_mark_placed(true)
}

function app_stop_place()
{
	// v11: confirming a G,G placement commits it as one undoable
	// POS history entry instead of the spawn behaviour below.
	if (place_gg)
	{
		app_place_gg_confirm()
		return 0
	}

	with (place_tl)
		tl_mark_placed(false)

	place_tl = null
	window_busy = ""
	mouse_clear(mb_left)
}

/// app_place_gg_from_modal()
/// @desc v11 G,G: pressing the Move key again during a modal move
/// session switches to placing the edited object with the mouse, like
/// a newly created object (depth-surface position under the cursor).
/// The modal gesture is unwound first, so the object starts from its
/// pre-G position, click confirms as one history entry, and
/// Esc/right-click restores the pre-G position exactly. Only the
/// edited timeline is placed; other selected timelines stay put.
function app_place_gg_from_modal()
{
	if (!view_control_modal || view_control_modal_mode != "move" || tl_edit = null)
		return 0

	var tl = tl_edit;

	// Unwind the modal move (history entries + ROT snapshot), exactly
	// like cancelling it, so GG starts from the pre-G values.
	view_control_modal_cancelled = true
	view_control_modal_cancel()
	view_control_modal_restore_rot()
	view_control_modal_reset()
	app_mouse_clear()
	view_control_pivot_items = []
	window_busy = ""
	view_control_edit = null
	view_control_value = 0
	view_control_move_distance = 0

	if (!instance_exists(tl))
		return 0

	// v18: undo/restore above rewrote keyframe+live values, but
	// world_pos/matrix_parent are caches refreshed in the animate
	// step. Snapshotting them immediately captured the mid-G
	// positions (stale by one frame, worse with several objects),
	// so the GG pivot/items started from random-looking offsets.
	// Refresh values + matrices first: GG now always starts from
	// the exact pre-G transform, Individual/Median/Active alike.
	with (obj_timeline)
		tl_update_values()
	tl_update_matrix()

	// Snapshot pre-G position for preview conversion and cancel
	place_gg_pos = point3D(tl.value[e_value.POS_X], tl.value[e_value.POS_Y], tl.value[e_value.POS_Z])
	place_gg_world = point3D_copy(tl.world_pos)
	place_gg_parent_mat = array_copy_1d(tl.matrix_parent)
	matrix_remove_scale(place_gg_parent_mat)
	place_gg_inherit_scale = vec3(tl.value_inherit[e_value.SCA_X], tl.value_inherit[e_value.SCA_Y], tl.value_inherit[e_value.SCA_Z])

	// v12 group GG: all root-most selected timelines move as a group,
	// keeping relative offsets. Pivot point by pivot mode: Median =
	// average of root origins (group centre follows mouse), Active =
	// root-most selected ancestor of tl_edit, Individual = active root
	// (group still rigid; individual origins has no group centre, so
	// the active object is the handle). Target under mouse = pivot.
	place_gg_items = []
	var _median = vec3(0);
	var _count = 0;
	for (var n = 0; n < ds_list_size(project_timeline_list); n++)
	{
		var _gtl = project_timeline_list[|n];
		if (!_gtl.selected || _gtl.hide || _gtl.parent_is_selected)
			continue
		var _pmat = array_copy_1d(_gtl.matrix_parent);
		matrix_remove_scale(_pmat)
		place_gg_items[array_length(place_gg_items)] = [_gtl,
			point3D(_gtl.value[e_value.POS_X], _gtl.value[e_value.POS_Y], _gtl.value[e_value.POS_Z]),
			point3D_copy(_gtl.world_pos), _pmat,
			vec3(_gtl.value_inherit[e_value.SCA_X], _gtl.value_inherit[e_value.SCA_Y], _gtl.value_inherit[e_value.SCA_Z])]
		_median = point3D_add(_median, _gtl.world_pos)
		_count++
	}
	if (_count = 0)
	{
		place_gg_items = [[tl, place_gg_pos, place_gg_world, place_gg_parent_mat, place_gg_inherit_scale]]
		_count = 1
		_median = point3D_copy(place_gg_world)
	}
	if (setting_transform_pivot = 1)
		place_gg_pivot_world = vec3_mul(_median, 1 / _count)
	else
	{
		place_gg_pivot_world = point3D_copy(place_gg_world)
		for (var i = 0; i < array_length(place_gg_items); i++)
		{
			var _anc = tl;
			while (_anc != null && _anc != app && _anc != place_gg_items[i][0])
				_anc = _anc.parent
			if (_anc = place_gg_items[i][0])
			{
				place_gg_pivot_world = point3D_copy(place_gg_items[i][2])
				break
			}
		}
	}

	app_start_place(tl, false)
	place_gg = true
	for (var i = 0; i < array_length(place_gg_items); i++)
		with (place_gg_items[i][0])
			tl_mark_placed(true)
}

/// app_place_gg_cleanup()
/// @desc Shared GG teardown (confirm and cancel).
function app_place_gg_cleanup()
{
	if (place_tl != null && instance_exists(place_tl))
	{
		with (place_tl)
			tl_mark_placed(false)
	}
	for (var i = 0; i < array_length(place_gg_items); i++)
		if (instance_exists(place_gg_items[i][0]))
			with (place_gg_items[i][0])
				tl_mark_placed(false)
	place_gg_items = []

	place_tl = null
	place_gg = false
	place_view_pos = null
	window_busy = ""
	mouse_clear(mb_left)
	view_control_swallow_click = true // confirm/cancel click must not leak into the viewport
}

/// app_place_gg_confirm()
/// @desc Click confirm: write the preview position through the normal
/// keyframe/history machinery as a single POS entry for the placed
/// timeline only (selection is isolated during the write so other
/// selected timelines do not jump by the same delta).
function app_place_gg_confirm()
{
	// v12 group: each root-most item written isolated, first creates the
	// history entry, rest combine into it (one undo for the group).
	var finals = [];
	for (var i = 0; i < array_length(place_gg_items); i++)
	{
		var _item = place_gg_items[i];
		if (!instance_exists(_item[0]))
			continue
		var _delta = point3D(_item[0].value[e_value.POS_X] - _item[1][X],
			_item[0].value[e_value.POS_Y] - _item[1][Y],
			_item[0].value[e_value.POS_Z] - _item[1][Z]);
		if (_delta[X] != 0 || _delta[Y] != 0 || _delta[Z] != 0)
			finals[array_length(finals)] = [_item[0], _item[1], _delta]
		_item[0].value[e_value.POS_X] = _item[1][X]
		_item[0].value[e_value.POS_Y] = _item[1][Y]
		_item[0].value[e_value.POS_Z] = _item[1][Z]
		_item[0].update_matrix = true
	}

	var amount = tl_edit_amount;
	var prev_edit = tl_edit;
	var first = true;
	for (var f = 0; f < array_length(finals); f++)
	{
		var tl = finals[f][0];
		var delta = finals[f][2];
		var others = [];
		for (var n = 0; n < ds_list_size(project_timeline_list); n++)
		{
			var otl = project_timeline_list[|n];
			if (otl.selected && otl != tl)
			{
				others[array_length(others)] = otl
				otl.selected = false
			}
		}
		var otherkfs = [];
		for (var n = 0; n < ds_list_size(project_timeline_list); n++)
		{
			var ktl = project_timeline_list[|n];
			if (ktl = tl)
				continue
			for (var k = 0; k < ds_list_size(ktl.keyframe_list); k++)
			{
				var kf = ktl.keyframe_list[|k];
				if (kf.selected)
				{
					otherkfs[array_length(otherkfs)] = kf
					kf.selected = false
				}
			}
		}
		// v18: also deselect THIS timeline's keyframes. A stray
		// selected keyframe (any frame) made tl_value_set_start edit
		// that keyframe instead of creating/editing the marker one,
		// so some objects in a group jumped back on scrub while
		// others stayed - GG looked random with multiple selected.
		var ownkfs = [];
		for (var k = 0; k < ds_list_size(tl.keyframe_list); k++)
		{
			var okf = tl.keyframe_list[|k];
			if (okf.selected)
			{
				ownkfs[array_length(ownkfs)] = okf
				okf.selected = false
			}
		}
		var was_kf_select = tl.keyframe_select;
		tl.keyframe_select = null
		var was_selected = tl.selected;
		tl.selected = true
		tl_edit = tl
		tl_edit_amount = 1

		axis_edit = X
		tl_value_set_start(action_tl_frame_pos_xyz, !first)
		first = false
		tl_value_set(e_value.POS_X, delta[X], true)
		tl_value_set(e_value.POS_Y, delta[Y], true)
		tl_value_set(e_value.POS_Z, delta[Z], true)
		tl_value_set_done()

		for (var n = 0; n < array_length(others); n++)
			others[n].selected = true
		for (var n = 0; n < array_length(otherkfs); n++)
			otherkfs[n].selected = true
		for (var n = 0; n < array_length(ownkfs); n++)
			ownkfs[n].selected = true
		tl.keyframe_select = was_kf_select
		tl.selected = was_selected
	}
	tl_edit = prev_edit
	tl_edit_amount = amount
	for (var n = 0; n < ds_list_size(project_timeline_list); n++)
	{
		var rtl = project_timeline_list[|n];
		if (rtl.parent = app)
		{
			with (rtl)
				tl_update_parent_is_selected()
		}
	}

	app_place_gg_cleanup()
}

/// app_place_gg_cancel()
/// @desc Esc/right-click (or click outside the viewport): restore the
/// pre-G position. No history entry was created during preview, and
/// value_default/keyframes were never touched.
function app_place_gg_cancel()
{
	var tl = place_tl;

	for (var i = 0; i < array_length(place_gg_items); i++)
	{
		var _item = place_gg_items[i];
		if (!instance_exists(_item[0]))
			continue
		_item[0].value[e_value.POS_X] = _item[1][X]
		_item[0].value[e_value.POS_Y] = _item[1][Y]
		_item[0].value[e_value.POS_Z] = _item[1][Z]
		_item[0].update_matrix = true
	}
	tl_update_matrix() // v18: all items, not only place_tl

	app_place_gg_cleanup()
	app_mouse_clear()
}

function app_update_place()
{
	if (window_busy != "place")
		return 0

	// v11 G,G: Esc or right-click cancels and restores; a placed
	// timeline that vanished (delete via panel) ends placement cleanly.
	if (place_gg)
	{
		if (place_tl = null || !instance_exists(place_tl))
		{
			place_tl = null
			place_gg = false
			window_busy = ""
			place_view_mouse = null
			return 0
		}

		if (keyboard_check_pressed(vk_escape) || mouse_right_pressed)
		{
			app_place_gg_cancel()
			place_view_mouse = null
			return 0
		}
	}

	mouse_cursor = cr_drag

	// Camera moved > 1 unit, update depth caches
	if (vec3_length(vec3_sub(cam_work_from, place_cam_work_from)) > 1 ||
		place_cam_work_angle_look_xy != cam_work_angle_look_xy ||
		place_cam_work_angle_look_z != cam_work_angle_look_z)
	{
		view_main.update_depth = true
		view_second.update_depth = true
		place_cam_work_from = cam_work_from
		place_cam_work_angle_look_xy = cam_work_angle_look_xy
		place_cam_work_angle_look_z = cam_work_angle_look_z
	}

	// Update object with position from last step
	if (place_view_pos != null)
	{
		var snappos = setting_snap;
		if (keyboard_check(vk_shift))
			snappos = !snappos

		if (snappos)
		{
			place_view_pos[X] = snap(place_view_pos[X], setting_snap_size_position)
			place_view_pos[Y] = snap(place_view_pos[Y], setting_snap_size_position)
			place_view_pos[Z] = snap(place_view_pos[Z], setting_snap_size_position)
		}

		// v11 G,G preview: place_view_pos is the world-space surface
		// point under the cursor. Convert the world delta from the
		// pre-G origin into parent-space POS (same conversion as the
		// median-pivot offset writer). Live value only: no
		// value_default, no history[0], no keyframes until confirm.
		if (place_gg)
		{
			// v12: group delta from pivot point, clamped to 256 units so
			// a far-plane depth sample can never fling objects to wild
			// positions (footage X -599/Y -693). Ground-plane fallback
			// for sky pixels is in view_draw.
			var delta_world = point3D_sub(place_view_pos, place_gg_pivot_world);
			var _dlen = vec3_length(delta_world);
			if (_dlen > 256)
				delta_world = vec3_mul(delta_world, 256 / _dlen)
			for (var i = 0; i < array_length(place_gg_items); i++)
			{
				var _item = place_gg_items[i];
				if (!instance_exists(_item[0]))
					continue
				var delta_parent = vec3_mul_matrix(delta_world, matrix_inverse(_item[3]));
				_item[0].value[e_value.POS_X] = _item[1][X] + delta_parent[X] / max(0.0001, _item[4][X])
				_item[0].value[e_value.POS_Y] = _item[1][Y] + delta_parent[Y] / max(0.0001, _item[4][Y])
				_item[0].value[e_value.POS_Z] = _item[1][Z] + delta_parent[Z] / max(0.0001, _item[4][Z])
				_item[0].update_matrix = true
			}
			tl_update_matrix()

			place_view_pos = null
			place_view_mouse = null
			return 0
		}

		// Update timeline
		with (place_tl)
		{
			value[e_value.POS_X] = app.place_view_pos[X]
			value[e_value.POS_Y] = app.place_view_pos[Y]
			value[e_value.POS_Z] = app.place_view_pos[Z]
			if (app.place_spawn)
			{
				value_default[e_value.POS_X] = value[e_value.POS_X]
				value_default[e_value.POS_Y] = value[e_value.POS_Y]
				value_default[e_value.POS_Z] = value[e_value.POS_Z]
			}

			update_matrix = true
		}
		tl_update_matrix()

		// Update history
		with (history[0])
		{
			value_default[e_value.POS_X] = app.place_view_pos[X]
			value_default[e_value.POS_Y] = app.place_view_pos[Y]
			value_default[e_value.POS_Z] = app.place_view_pos[Z]
		}

		place_view_pos = null
	}

	// Stop placing (no view clicked)
	if (mouse_left_released && (place_view_mouse = null || (place_gg && place_view_mouse = "timeline")))
	{
		if (place_gg)
		{
			app_place_gg_cancel()
			place_view_mouse = null
			return 0
		}

		with (history[0])
		{
			value_default[e_value.POS_X] = 0
			value_default[e_value.POS_Y] = 0
			value_default[e_value.POS_Z] = 0
		}

		with (place_tl)
		{
			value_default[e_value.POS_X] = 0
			value_default[e_value.POS_Y] = 0
			value_default[e_value.POS_Z] = 0
			value[e_value.POS_X] = 0
			value[e_value.POS_Y] = 0
			value[e_value.POS_Z] = 0
			update_matrix = true
		}

		tl_update_matrix()

		app_stop_place()
	}

	place_view_mouse = null
}

function tl_mark_placed(active)
{
	placed = active

	for (var t = 0; t < ds_list_size(tree_list); t++)
	{
		with (tree_list[|t])
		{
			parent_is_placed = active
			tl_mark_placed(active)
		}
	}
}

function action_setting_place_new(argument0)
{
	setting_place_new = argument0
}
