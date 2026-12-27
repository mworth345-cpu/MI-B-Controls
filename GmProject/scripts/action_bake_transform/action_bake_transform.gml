/// action_bake_transform()
/// @desc v20 Bake Transform to Keyframes (Brooks design). Evaluates
/// the active timeline WITH its Copy Transform constraint at every
/// frame in the chosen range and writes the result as normal
/// POS/ROT/SCA/BEND keyframes, so the animation survives in stock
/// Mine-imator / Vexel / HCl, which ignore the constraint values.
/// "Bake & Remove Constraint" also clears POS_TARGET/ROT_TARGET/
/// SCALE_TARGET on every keyframe of the timeline (one undo entry
/// for the whole bake), making the project fully stock-compatible.
///
/// Two phases, deliberately: (1) evaluate every frame first and
/// store the finals, because creating keyframes mid-loop would
/// change interpolation for the frames after them; (2) create/write
/// keyframes. Channel conversion mirrors the constraint semantics:
///   POS: constrained world position through inverse(matrix_parent)
///   ROT: constrained world orientation (scale removed) through
///        inverse(parent rotation), Euler via the v16 decomposition
///        with the previous baked frame as reference (no flips)
///   SCA: local scale after the Copy Scale adjustment
///   BEND: evaluated own bend values
/// Unchecked channels are not written; with Bake & Remove they fall
/// back to their authored values once the constraint is gone, which
/// the confirm dialog warns about. Partial-range Bake & Remove also
/// changes frames outside the range (constraint removed everywhere),
/// warned about too.
///
/// History is a custom entry (bake_transform_history) keyed by
/// keyframe POSITION, not list index: the stock tl_value_set
/// history records indices, which shift when many keyframes are
/// created in one action and would restore values into the wrong
/// keyframes on undo.

/// bake_value_store(vid, val) / bake_value_restore(vid, stored)
/// @desc Like tl_value_get/find_save_id, plus the v19 constraint
/// target values, which those helpers do not convert (history would
/// hold a raw instance id that breaks if the target is deleted).
function bake_value_store(vid, val)
{
	if (vid = e_value.POS_TARGET || vid = e_value.ROT_TARGET || vid = e_value.SCALE_TARGET || vid = e_value.BEND_TARGET || vid = e_value.BEND_IK_TARGET || driver_value_is_target(vid))
		return save_id_get(val)
	return tl_value_get_save_id(vid, val)
}

function bake_value_restore(vid, stored)
{
	if (vid = e_value.POS_TARGET || vid = e_value.ROT_TARGET || vid = e_value.SCALE_TARGET || vid = e_value.BEND_TARGET || vid = e_value.BEND_IK_TARGET || driver_value_is_target(vid))
		return save_id_find(stored)
	return tl_value_find_save_id(vid, null, stored)
}

function bake_transform_evaluate(frame)
{
	timeline_marker = frame
	with (obj_timeline)
		tl_update_values()
	with (obj_timeline)
		update_matrix = true
	with (app)
		tl_update_matrix()
}

function bake_transform(remove_constraint)
{
	if (tl_edit = null)
	{
		toast_new(e_toast.WARNING, "Bake: no timeline selected")
		return 0
	}
	if (view_control_modal)
	{
		toast_new(e_toast.WARNING, "Bake: finish the modal transform first")
		return 0
	}
	var support = [bake_use[0] && tl_edit.value_type[e_value_type.TRANSFORM_POS],
		bake_use[1] && tl_edit.value_type[e_value_type.TRANSFORM_ROT],
		bake_use[2] && tl_edit.value_type[e_value_type.TRANSFORM_SCA],
		bake_use[3] && tl_edit.value_type[e_value_type.TRANSFORM_BEND] && tl_edit.model_part != null && tl_edit.model_part.bend_part != null];
	if (!support[0] && !support[1] && !support[2] && !support[3])
	{
		toast_new(e_toast.WARNING, "Bake: all channels are unchecked or unsupported")
		return 0
	}
	var start_frame = max(0, round(bake_start));
	var end_frame = round(bake_end);
	if (end_frame < 0)
		end_frame = round(timeline_length)
	var step = max(1, round(bake_step));
	if (end_frame < start_frame)
	{
		toast_new(e_toast.WARNING, "Bake: end frame is before start frame")
		return 0
	}
	var frames = [];
	for (var f = start_frame; f <= end_frame; f += step)
		frames[array_length(frames)] = f
	if (array_length(frames) > 5000)
	{
		toast_new(e_toast.WARNING, "Bake: range too large (" + string(array_length(frames)) + " frames, max 5000), increase step")
		return 0
	}
	// Warn before overwriting existing keyframes in range
	var existing = 0;
	for (var i = 0; i < array_length(frames); i++)
		for (var k = 0; k < ds_list_size(tl_edit.keyframe_list); k++)
			if (tl_edit.keyframe_list[|k].position = frames[i])
				existing++
	var msg = "Bake " + string(array_length(frames)) + " frame(s) (" + string(start_frame) + "-" + string(end_frame) + ", step " + string(step) + ") to keyframes?";
	if (existing > 0)
		msg += " " + string(existing) + " existing keyframe(s) in range will be overwritten."
	if (remove_constraint)
	{
		msg += " The Copy Transform constraint, Drivers and Limit constraint will be removed from ALL keyframes of this timeline."
		if (!support[0] || !support[1] || !support[2] || !support[3])
			msg += " Unchecked Pos/Rot/Sca/Bend channels will fall back to authored values."
		if (start_frame > 0 || end_frame < round(timeline_length))
			msg += " Frames outside the bake range will lose the constraint effect."
	}
	if (!question(msg))
		return 0

	// Phase 1: evaluate every frame, store finals. No writes yet.
	var tl = tl_edit;
	var marker_save = timeline_marker;
	var finals = [];
	var prev_rot = point3D(tl.value[e_value.ROT_X], tl.value[e_value.ROT_Y], tl.value[e_value.ROT_Z]);
	for (var i = 0; i < array_length(frames); i++)
	{
		bake_transform_evaluate(frames[i])
		// POS: constrained world position into parent space
		var world_pos = point3D(tl.matrix[12], tl.matrix[13], tl.matrix[14]);
		var f_pos = point3D_mul_matrix(world_pos, matrix_inverse(array_copy_1d(tl.matrix_parent)));
		// ROT: constrained world orientation into own rotation
		var world_orient = array_copy_1d(tl.matrix);
		matrix_remove_scale(world_orient)
		world_orient[12] = 0
		world_orient[13] = 0
		world_orient[14] = 0
		var parent_rot = array_copy_1d(tl.matrix_parent);
		matrix_remove_scale(parent_rot)
		parent_rot[12] = 0
		parent_rot[13] = 0
		parent_rot[14] = 0
		var own_final = matrix_multiply(world_orient, matrix_inverse(parent_rot));
		var f_rot = view_control_rotate_euler_from_own(own_final, prev_rot);
		prev_rot = f_rot
		// SCA: local scale after Copy Scale adjustment (as in
		// tl_update_matrix, before the matrix is built)
		// v23: evaluated local scale (Copy Scale + Drivers)
		var f_sca = point3D(tl.driver_eval_sca_x, tl.driver_eval_sca_y, tl.driver_eval_sca_z);
		// v23: driver bend is the base; copy-bend/Bend-IK delta on top
		var f_bend = point3D(tl.driver_bend_x, tl.driver_bend_y, tl.driver_bend_z);
		// v23: delta from bend before BOTH Copy Bend and Bend IK
		// (bend_pre_copy_*) so either constraint bakes exactly;
		// disabled copy axes / influence 0 contribute 0 delta.
		var bend_target = tl.value[e_value.BEND_TARGET];
		var bend_ik_target = tl.value[e_value.BEND_IK_TARGET];
		// v23: Limit Bend also changes final bend (clamped last)
		var limit_bend = (tl.value[e_value.LIMIT_BEND_ENABLE_X] || tl.value[e_value.LIMIT_BEND_ENABLE_Y] || tl.value[e_value.LIMIT_BEND_ENABLE_Z]);
		if ((bend_target != null && bend_target != tl && instance_exists(bend_target)) || (bend_ik_target != null && bend_ik_target != tl && instance_exists(bend_ik_target)) || limit_bend)
			for (var a = X; a <= Z; a++)
				f_bend[a] += angle_difference_fix(tl.value_inherit[e_value.BEND_ANGLE_X + a], (a = X ? tl.bend_pre_copy_x : (a = Y ? tl.bend_pre_copy_y : tl.bend_pre_copy_z)))
		finals[array_length(finals)] = [f_pos, f_rot, f_sca, f_bend]
	}
	// Restore marker and live evaluation
	bake_transform_evaluate(marker_save)
	timeline_marker_previous = marker_save

	// Phase 2: history + writes, one entry.
	action_tl_play_break()
	history_pop()
	history_push()
	history_data = new_history(bake_transform_history)
	history_data.bake_tl_save_id = save_id_get(tl)
	var vids = [];
	var vid_chan = [];
	var chan_base = [e_value.POS_X, e_value.ROT_X, e_value.SCA_X, e_value.BEND_ANGLE_X];
	for (var ch = 0; ch < 4; ch++)
	{
		if (!support[ch])
			continue
		for (var a = 0; a < 3; a++)
		{
			vids[array_length(vids)] = chan_base[ch] + a
			vid_chan[array_length(vid_chan)] = [ch, a]
		}
	}
	if (remove_constraint)
	{
		vids[array_length(vids)] = e_value.POS_TARGET
		vid_chan[array_length(vid_chan)] = [-1, 0]
		vids[array_length(vids)] = e_value.ROT_TARGET
		vid_chan[array_length(vid_chan)] = [-1, 0]
		vids[array_length(vids)] = e_value.SCALE_TARGET
		vid_chan[array_length(vid_chan)] = [-1, 0]
		vids[array_length(vids)] = e_value.BEND_TARGET
		vid_chan[array_length(vid_chan)] = [-1, 0]
		vids[array_length(vids)] = e_value.BEND_IK_TARGET
		vid_chan[array_length(vid_chan)] = [-1, 0]
		for (var dslot = 0; dslot < 5; dslot++)
		{
			vids[array_length(vids)] = driver_base(dslot)
			vid_chan[array_length(vid_chan)] = [-1, 0]
		}
		vids[array_length(vids)] = e_value.DRIVER_MASK
		vid_chan[array_length(vid_chan)] = [-2, 0]
		// v23 Limit: disable every axis (min/max kept, inert)
		for (var lgroup = 0; lgroup < 4; lgroup++)
			for (var laxis = 0; laxis < 3; laxis++)
			{
				vids[array_length(vids)] = e_value.LIMIT_POS_ENABLE_X + lgroup * 9 + laxis
				vid_chan[array_length(vid_chan)] = [-2, 0]
			}
	}
	history_data.bake_vids = vids
	// Entries: [position, created, old_values, new_values, full_new]
	// Baked frames first, then (remove only) every other keyframe so
	// constraint targets clear everywhere.
	var entries = [];
	var created = 0;
	for (var i = 0; i < array_length(frames); i++)
	{
		var kf = null;
		for (var k = 0; k < ds_list_size(tl.keyframe_list); k++)
			if (tl.keyframe_list[|k].position = frames[i])
			{
				kf = tl.keyframe_list[|k]
				break
			}
		var was_created = false;
		if (kf = null)
		{
			with (tl)
				kf = tl_keyframe_add(frames[i])
			was_created = true
			created++
		}
		var old_values = [];
		var new_values = [];
		for (var slot = 0; slot < array_length(vids); slot++)
		{
			var vid = vids[slot];
			old_values[slot] = bake_value_store(vid, kf.value[vid])
			if (vid_chan[slot][0] = -1)
				kf.value[vid] = null
			else if (vid_chan[slot][0] = -2)
				kf.value[vid] = false
			else
				kf.value[vid] = tl_value_clamp(vid, finals[i][vid_chan[slot][0]][vid_chan[slot][1]])
			new_values[slot] = bake_value_store(vid, kf.value[vid])
		}
		var full_new = null;
		if (was_created)
		{
			full_new = []
			for (var v = 0; v < e_value.amount; v++)
				full_new[v] = bake_value_store(v, kf.value[v])
		}
		entries[array_length(entries)] = [frames[i], was_created, old_values, new_values, full_new]
	}
	if (remove_constraint)
	{
		for (var k = 0; k < ds_list_size(tl.keyframe_list); k++)
		{
			var kf2 = tl.keyframe_list[|k];
			var in_range = false;
			for (var i = 0; i < array_length(frames); i++)
				if (frames[i] = kf2.position)
					in_range = true
			if (in_range)
				continue
			var old2 = [];
			var new2 = [];
			for (var slot = 0; slot < array_length(vids); slot++)
			{
				var vid2 = vids[slot];
				old2[slot] = bake_value_store(vid2, kf2.value[vid2])
				if (vid_chan[slot][0] = -1)
					kf2.value[vid2] = null
				else if (vid_chan[slot][0] = -2)
					kf2.value[vid2] = false
				new2[slot] = bake_value_store(vid2, kf2.value[vid2])
			}
			entries[array_length(entries)] = [kf2.position, false, old2, new2, null]
		}
		tl.value[e_value.POS_TARGET] = null
		tl.value[e_value.ROT_TARGET] = null
		tl.value[e_value.SCALE_TARGET] = null
		tl.value[e_value.BEND_TARGET] = null
		tl.value[e_value.BEND_IK_TARGET] = null
		for (var dslot2 = 0; dslot2 < 5; dslot2++)
			tl.value[driver_base(dslot2)] = null
		tl.value[e_value.DRIVER_MASK] = 0
		for (var lgroup2 = 0; lgroup2 < 4; lgroup2++)
			for (var laxis2 = 0; laxis2 < 3; laxis2++)
				tl.value[e_value.LIMIT_POS_ENABLE_X + lgroup2 * 9 + laxis2] = false
	}
	history_data.bake_entries = entries
	history[0] = history_data
	render_samples = -1
	history_resource_update = true
	log("Action", "bake_transform")
	tl.update_matrix = true
	tl_update_length()
	bake_transform_evaluate(marker_save)
	timeline_marker_previous = marker_save
	var done_msg = "Baked " + string(array_length(frames)) + " frame(s), created " + string(created) + " keyframe(s)";
	if (remove_constraint)
		done_msg += ", constraint removed - stock compatible"
	toast_new(e_toast.POSITIVE, done_msg)
	return 1
}

/// bake_transform_history()
/// @desc Undo/redo for bake_transform, keyed by keyframe position.
function bake_transform_history()
{
	var tl = save_id_find(history_data.bake_tl_save_id);
	if (tl = null || !instance_exists(tl))
		return 0
	var entries = history_data.bake_entries;
	var vids = history_data.bake_vids;
	if (history_undo)
	{
		for (var i = array_length(entries) - 1; i >= 0; i--)
		{
			var kf = null;
			for (var k = 0; k < ds_list_size(tl.keyframe_list); k++)
				if (tl.keyframe_list[|k].position = entries[i][0])
				{
					kf = tl.keyframe_list[|k]
					break
				}
			if (kf = null)
				continue
			if (entries[i][1])
				with (kf)
					instance_destroy()
			else
				for (var slot = 0; slot < array_length(vids); slot++)
					kf.value[vids[slot]] = bake_value_restore(vids[slot], entries[i][2][slot])
		}
	}
	else if (history_redo)
	{
		for (var i = 0; i < array_length(entries); i++)
		{
			var kf = null;
			for (var k = 0; k < ds_list_size(tl.keyframe_list); k++)
				if (tl.keyframe_list[|k].position = entries[i][0])
				{
					kf = tl.keyframe_list[|k]
					break
				}
			if (kf = null)
			{
				with (tl)
					kf = tl_keyframe_add(entries[i][0])
				if (entries[i][4] != null)
					for (var v = 0; v < e_value.amount; v++)
						kf.value[v] = bake_value_restore(v, entries[i][4][v])
			}
			for (var slot = 0; slot < array_length(vids); slot++)
				kf.value[vids[slot]] = bake_value_restore(vids[slot], entries[i][3][slot])
		}
	}
	with (obj_timeline)
		tl_update_values()
	with (app)
	{
		tl_update_length()
		tl_update_matrix()
		app_update_tl_edit()
	}
}
