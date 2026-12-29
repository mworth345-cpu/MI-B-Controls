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
	if (vid = e_value.POS_TARGET || vid = e_value.ROT_TARGET || vid = e_value.SCALE_TARGET || vid = e_value.BEND_TARGET || vid = e_value.BEND_IK_TARGET || vid = e_value.LOOK_AT_TARGET || vid = e_value.IK_CHAIN_TARGET || vid = e_value.IK_CHAIN_POLE_TARGET || driver_value_is_target(vid))
		return save_id_get(val)
	return tl_value_get_save_id(vid, val)
}

function bake_value_restore(vid, stored)
{
	if (vid = e_value.POS_TARGET || vid = e_value.ROT_TARGET || vid = e_value.SCALE_TARGET || vid = e_value.BEND_TARGET || vid = e_value.BEND_IK_TARGET || vid = e_value.LOOK_AT_TARGET || vid = e_value.IK_CHAIN_TARGET || vid = e_value.IK_CHAIN_POLE_TARGET || driver_value_is_target(vid))
		return save_id_find(stored)
	return tl_value_find_save_id(vid, null, stored)
}

function bake_transform_evaluate(frame, with_paths = false)
{
	// v52: sampling sweeps the marker across the timeline.
	// tl_update_values fires particle spawners and plays/stops
	// audio when the marker advances past keyframes, so a
	// motion-path resample (or a Bake) burst/cleared particles
	// and disturbed playing sounds. Pin marker_previous to the
	// sample frame and raise a flag tl_update_values checks,
	// so evaluation is side-effect free. Callers restore the
	// marker and set marker_previous to it afterwards.
	app.bake_transform_evaluating = true
	timeline_marker = frame
	app.timeline_marker_previous = frame
	with (obj_timeline)
		tl_update_values()
	with (obj_timeline)
		update_matrix = true
	with (app)
		tl_update_matrix()
	// v24: second pass with Follow path applied (stock animate
	// does the same); IK joints from pass 1 feed pass 2.
	if (with_paths)
	{
		with (obj_timeline)
			update_matrix = true
		with (app)
			tl_update_matrix(true)
	}
	app.bake_transform_evaluating = false
}

/// bake_constraint_dropdown(kind, active, show_button)
/// @desc v24 per-constraint Bake (Brooks): bakes ONLY that
/// constraint's result to keyframes and removes it. Other
/// constraints stay live (the confirm dialog warns they
/// re-apply on top). v25: presented as a dropdown in each
/// constraint panel, like the Copy Transform dropdowns.
function bake_constraint_dropdown(kind, active = true, show_button = true)
{
	// v25 (Brooks): the Bake feature is a dropdown inside each
	// constraint panel, same structure as the Copy Transform
	// dropdowns: a collapsible "Bake to keyframes" header with
	// the ? help, and inside it the shared Start/End/Step
	// draggers plus (except Copy channels, which the general
	// Bake section covers) the Bake & Remove button. Folded by
	// default; each constraint remembers its own open state
	// (collapse keys registered in app_startup_collapse).
	// Hidden entirely while the constraint is inactive.
	if (!active)
		return 0
	var key = "bake" + kind;
	if (!ds_map_exists(collapse_map, key))
		collapse_map[?key] = false
	tab_control_switch()
	draw_button_collapse(key, collapse_map[?key], null, true, "v22baketransform", "v22bakehelptip")
	tab_next()
	if (!collapse_map[?key])
		return 0
	tab_collapse_start()
	var bake_labels = ["frameeditorbaketransformstart", "frameeditorbaketransformend", "frameeditorbaketransformstep"];
	var bake_values = [bake_start, bake_end, bake_step];
	for (var bi = 0; bi < 3; bi++)
	{
		axis_edit = bi
		tab_control_dragger()
		draw_dragger(bake_labels[bi], dx, dy, dragger_width, bake_values[bi], 1, -1, no_limit, 0, 1, tab.constraints.tbx_bake_range[bi], action_bake_range)
		tab_next()
	}
	if (show_button)
	{
		tab_control(ui_px(32))
		if (draw_button_label("v22bakeremovebutton", dx, dy, dw, null, e_button.PRIMARY))
			bake_transform(true, kind)
		tab_next()
	}
	tab_collapse_end()
}

function bake_transform(remove_constraint, kind = "all")
{
	// v24 per-constraint kinds: fixed channels per kind (Bake
	// section checkboxes only apply to kind "all").
	var kind_chan = [true, true, true, true];
	var kind_name = "all constraints (Copy Transform, Drivers, Limit, Bend IK, Look-at, IK, IK Chain, Follow path)";
	if (kind = "copypos") { kind_chan = [true, false, false, false]; kind_name = "Copy position" }
	else if (kind = "copyrot") { kind_chan = [false, true, false, false]; kind_name = "Copy rotation" }
	else if (kind = "copyscale") { kind_chan = [false, false, true, false]; kind_name = "Copy scale" }
	else if (kind = "copybend") { kind_chan = [false, false, false, true]; kind_name = "Copy bend" }
	else if (kind = "bendik") { kind_chan = [false, false, false, true]; kind_name = "Bend inverse kinematics" }
	else if (kind = "drivers") { kind_name = "Drivers" }
	else if (kind = "limit") { kind_name = "Limit constraint" }
	else if (kind = "ik") { kind_chan = [true, true, false, true]; kind_name = "Inverse kinematics" }
	else if (kind = "path") { kind_chan = [true, true, false, false]; kind_name = "Follow path" }
	else if (kind = "lookat") { kind_chan = [false, true, false, false]; kind_name = "Look-at constraint" }
	else if (kind = "ikchain")
		return bake_ik_chain(remove_constraint)
	var use_paths = (kind = "path" || kind = "all");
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
	var support = [(kind != "all" || bake_use[0]) && kind_chan[0] && tl_edit.value_type[e_value_type.TRANSFORM_POS],
		(kind != "all" || bake_use[1]) && kind_chan[1] && tl_edit.value_type[e_value_type.TRANSFORM_ROT],
		(kind != "all" || bake_use[2]) && kind_chan[2] && tl_edit.value_type[e_value_type.TRANSFORM_SCA],
		(kind != "all" || bake_use[3]) && kind_chan[3] && tl_edit.value_type[e_value_type.TRANSFORM_BEND] && tl_edit.model_part != null && tl_edit.model_part.bend_part != null];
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
		msg += " " + kind_name + " will be removed from ALL keyframes of this timeline."
		if (kind = "all" && (!support[0] || !support[1] || !support[2] || !support[3]))
			msg += " Unchecked Pos/Rot/Sca/Bend channels will fall back to authored values."
		if (kind != "all")
			msg += " Other constraints stay live and will re-apply on top of the baked keyframes."
		if (start_frame > 0 || end_frame < round(timeline_length))
			msg += " Frames outside the bake range will lose the constraint effect."
	}
	if (!question(msg))
		return 0

	// Phase 1: evaluate every frame, store finals. No writes yet.
	var tl = tl_edit;
	var marker_save = timeline_marker;
	var finals = [];
	var snapshots = []; // v52: authored values at each baked frame
	var prev_rot = point3D(tl.value[e_value.ROT_X], tl.value[e_value.ROT_Y], tl.value[e_value.ROT_Z]);
	for (var i = 0; i < array_length(frames); i++)
	{
		bake_transform_evaluate(frames[i])
		// Parent WITHOUT Follow path: after PATH_OBJ removal the
		// baked Pos/Rot must be relative to this parent.
		var parent_nopath = array_copy_1d(tl.matrix_parent);
		if (use_paths)
			bake_transform_evaluate(frames[i], true)
		// POS: constrained world position into parent space
		var world_pos = point3D(tl.matrix[12], tl.matrix[13], tl.matrix[14]);
		var f_pos = point3D_mul_matrix(world_pos, matrix_inverse(array_copy_1d(use_paths ? parent_nopath : tl.matrix_parent)));
		// ROT: constrained world orientation into own rotation
		var world_orient = array_copy_1d(tl.matrix);
		matrix_remove_scale(world_orient)
		world_orient[12] = 0
		world_orient[13] = 0
		world_orient[14] = 0
		var parent_rot = array_copy_1d(use_paths ? parent_nopath : tl.matrix_parent);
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
		// v24 stock IK: authored-equivalent bend is driver bend
		// scaled by (1 - IK blend) plus the IK joint bend on X,
		// exactly as value_inherit is composed in tl_update_matrix.
		if (tl.value[e_value.IK_TARGET] != null && array_length(tl.part_joints_matrix) > 0)
		{
			var ikblend = clamp(tl.value[e_value.IK_BLEND], 0, 1);
			f_bend = point3D(f_bend[X] * (1 - ikblend) + tl.part_joint_bend_angle * ikblend, f_bend[Y] * (1 - ikblend), f_bend[Z] * (1 - ikblend))
		}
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
		// v52: snapshot every authored value at THIS frame.
		// Phase 2 creates keyframes via tl_keyframe_add, which
		// copies the live value[] (the restored marker's values)
		// into the new keyframe, so channels Bake does not write
		// (alpha, colour, texture, visibility, unchecked
		// transform channels) silently took the marker's values
		// and altered the animation between baked frames.
		snapshots[array_length(snapshots)] = array_copy_1d(tl.value)
	}
	// Restore marker and live evaluation
	bake_transform_evaluate(marker_save, use_paths)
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
		// v24: removal set per kind. -1 = clear to null (target),
		// -2 = clear to false/0 (limit enables, driver mask).
		var remove_null = [];
		if (kind = "all" || kind = "copypos") remove_null[array_length(remove_null)] = e_value.POS_TARGET
		if (kind = "all" || kind = "copyrot") remove_null[array_length(remove_null)] = e_value.ROT_TARGET
		if (kind = "all" || kind = "copyscale") remove_null[array_length(remove_null)] = e_value.SCALE_TARGET
		if (kind = "all" || kind = "copybend") remove_null[array_length(remove_null)] = e_value.BEND_TARGET
		if (kind = "all" || kind = "bendik") remove_null[array_length(remove_null)] = e_value.BEND_IK_TARGET
		if (kind = "all" || kind = "lookat") remove_null[array_length(remove_null)] = e_value.LOOK_AT_TARGET
	if (kind = "all") { remove_null[array_length(remove_null)] = e_value.IK_CHAIN_TARGET; remove_null[array_length(remove_null)] = e_value.IK_CHAIN_POLE_TARGET }
		if (kind = "all" || kind = "ik") { remove_null[array_length(remove_null)] = e_value.IK_TARGET; remove_null[array_length(remove_null)] = e_value.IK_TARGET_ANGLE }
		if (kind = "all" || kind = "path") remove_null[array_length(remove_null)] = e_value.PATH_OBJ
		if (kind = "all" || kind = "drivers")
			for (var dslot = 0; dslot < 5; dslot++)
				remove_null[array_length(remove_null)] = driver_base(dslot)
		for (var rni = 0; rni < array_length(remove_null); rni++)
		{
			vids[array_length(vids)] = remove_null[rni]
			vid_chan[array_length(vid_chan)] = [-1, 0]
		}
		if (kind = "all" || kind = "drivers")
		{
			vids[array_length(vids)] = e_value.DRIVER_MASK
			vid_chan[array_length(vid_chan)] = [-2, 0]
		}
		if (kind = "all" || kind = "limit")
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
			// v52: replace the marker-value copy tl_keyframe_add
			// made with this frame's snapshot (see phase 1), so
			// unwritten channels keep their animated values at
			// this frame. Baked/removed values overwrite below.
			// SOUND_OBJ is the one refcounted value tl_keyframe_add
			// increments, so rebalance it when it changes.
			if (kf.value[e_value.SOUND_OBJ] != snapshots[i][e_value.SOUND_OBJ])
			{
				if (kf.value[e_value.SOUND_OBJ] != null)
					kf.value[e_value.SOUND_OBJ].count--
				if (snapshots[i][e_value.SOUND_OBJ] != null)
					snapshots[i][e_value.SOUND_OBJ].count++
			}
			for (var v = 0; v < e_value.amount; v++)
				kf.value[v] = snapshots[i][v]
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
		for (var slot3 = 0; slot3 < array_length(vids); slot3++)
		{
			if (vid_chan[slot3][0] = -1)
				tl.value[vids[slot3]] = null
			else if (vid_chan[slot3][0] = -2)
				tl.value[vids[slot3]] = false
		}
	}
	history_data.bake_entries = entries
	history[0] = history_data
	render_samples = -1
	history_resource_update = true
	log("Action", "bake_transform")
	tl.update_matrix = true
	tl_update_length()
	bake_transform_evaluate(marker_save, use_paths)
	timeline_marker_previous = marker_save
	var done_msg = "Baked " + string(array_length(frames)) + " frame(s), created " + string(created) + " keyframe(s)";
	if (remove_constraint)
		done_msg += ", " + kind_name + " removed" + (kind = "all" ? " - stock compatible" : "")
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
	// v71: IK Chain bake entries span several timelines; each
	// entry carries its timeline save id at index 5. Older
	// entries have no index 5 and use the bake timeline.
	var entries = history_data.bake_entries;
	var vids = history_data.bake_vids;
	if (history_undo)
	{
		for (var i = array_length(entries) - 1; i >= 0; i--)
		{
			var etl = tl;
			if (array_length(entries[i]) > 5)
				etl = save_id_find(entries[i][5])
			if (etl = null || !instance_exists(etl))
				continue
			var kf = null;
			for (var k = 0; k < ds_list_size(etl.keyframe_list); k++)
				if (etl.keyframe_list[|k].position = entries[i][0])
				{
					kf = etl.keyframe_list[|k]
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
			var etl = tl;
			if (array_length(entries[i]) > 5)
				etl = save_id_find(entries[i][5])
			if (etl = null || !instance_exists(etl))
				continue
			var kf = null;
			for (var k = 0; k < ds_list_size(etl.keyframe_list); k++)
				if (etl.keyframe_list[|k].position = entries[i][0])
				{
					kf = etl.keyframe_list[|k]
					break
				}
			if (kf = null)
			{
				with (etl)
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

/// bake_ik_chain(remove_constraint)
/// @desc v71 IK Chain Bake & Remove (Brooks): bakes every
/// joint's final rotation and bend (authored + chain delta)
/// to normal ROT/BEND keyframes across all chain timelines,
/// then clears IK_CHAIN_TARGET/POLE on the end timeline, so
/// stock Mine-imator plays the result. Same two-phase,
/// one-history-entry structure as bake_transform; entries
/// carry their timeline save id at index 5. Other
/// constraints stay live and re-apply on top (warned).
function bake_ik_chain(remove_constraint)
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
	var tl = tl_edit;
	var joints = ik_chain_collect(tl, tl.value[e_value.IK_CHAIN_LENGTH]);
	if (array_length(joints) < 2)
	{
		toast_new(e_toast.WARNING, "Bake: IK Chain needs at least 2 joints (parent this object first)")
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
	var msg = "Bake IK Chain (" + string(array_length(joints)) + " joints) " + string(array_length(frames)) + " frame(s) (" + string(start_frame) + "-" + string(end_frame) + ", step " + string(step) + ") to rotation/bend keyframes?";
	if (remove_constraint)
	{
		msg += " IK Chain will be removed from ALL keyframes of this timeline. Other constraints stay live and will re-apply on top of the baked keyframes."
		if (start_frame > 0 || end_frame < round(timeline_length))
			msg += " Frames outside the bake range will lose the chain effect."
	}
	if (!question(msg))
		return 0
	
	// Phase 1: evaluate every frame, store joint finals.
	var marker_save = timeline_marker;
	var finals = []; // [frame][joint] = [rot, bend]
	var snapshots = []; // [frame][joint] = authored values
	var prev_rots = [];
	for (var j = 0; j < array_length(joints); j++)
		prev_rots[j] = point3D(joints[j].value[e_value.ROT_X], joints[j].value[e_value.ROT_Y], joints[j].value[e_value.ROT_Z])
	for (var i = 0; i < array_length(frames); i++)
	{
		bake_transform_evaluate(frames[i])
		finals[i] = []
		snapshots[i] = []
		for (var j = 0; j < array_length(joints); j++)
		{
			var jt = joints[j];
			var world_orient = array_copy_1d(jt.matrix);
			matrix_remove_scale(world_orient)
			world_orient[12] = 0
			world_orient[13] = 0
			world_orient[14] = 0
			var parent_rot = array_copy_1d(jt.matrix_parent);
			matrix_remove_scale(parent_rot)
			parent_rot[12] = 0
			parent_rot[13] = 0
			parent_rot[14] = 0
			var own_final = matrix_multiply(world_orient, matrix_inverse(parent_rot));
			var f_rot = view_control_rotate_euler_from_own(own_final, prev_rots[j]);
			prev_rots[j] = f_rot
			if (!jt.value_type[e_value_type.TRANSFORM_ROT])
				f_rot = point3D(jt.value[e_value.ROT_X], jt.value[e_value.ROT_Y], jt.value[e_value.ROT_Z])
			var f_bend = point3D(jt.driver_bend_x, jt.driver_bend_y, jt.driver_bend_z);
			if (is_array(jt.ik_chain_bend_delta))
				for (var a = X; a <= Z; a++)
					f_bend[a] += jt.ik_chain_bend_delta[a]
			if (!jt.value_type[e_value_type.TRANSFORM_BEND] || jt.model_part = null || jt.model_part.bend_part = null)
				f_bend = point3D(jt.value[e_value.BEND_ANGLE_X], jt.value[e_value.BEND_ANGLE_Y], jt.value[e_value.BEND_ANGLE_Z])
			finals[i][j] = [f_rot, f_bend]
			snapshots[i][j] = array_copy_1d(jt.value)
		}
	}
	bake_transform_evaluate(marker_save)
	timeline_marker_previous = marker_save
	
	// Phase 2: history + writes, one entry for all joints.
	action_tl_play_break()
	history_pop()
	history_push()
	history_data = new_history(bake_transform_history)
	history_data.bake_tl_save_id = save_id_get(tl)
	var vids = [e_value.ROT_X, e_value.ROT_Y, e_value.ROT_Z, e_value.BEND_ANGLE_X, e_value.BEND_ANGLE_Y, e_value.BEND_ANGLE_Z];
	if (remove_constraint)
	{
		vids[array_length(vids)] = e_value.IK_CHAIN_TARGET
		vids[array_length(vids)] = e_value.IK_CHAIN_POLE_TARGET
	}
	history_data.bake_vids = vids
	var entries = [];
	var created = 0;
	for (var j = 0; j < array_length(joints); j++)
	{
		var jt = joints[j];
		for (var i = 0; i < array_length(frames); i++)
		{
			var kf = null;
			for (var k = 0; k < ds_list_size(jt.keyframe_list); k++)
				if (jt.keyframe_list[|k].position = frames[i])
				{
					kf = jt.keyframe_list[|k]
					break
				}
			var was_created = false;
			if (kf = null)
			{
				with (jt)
					kf = tl_keyframe_add(frames[i])
				was_created = true
				created++
				if (kf.value[e_value.SOUND_OBJ] != snapshots[i][j][e_value.SOUND_OBJ])
				{
					if (kf.value[e_value.SOUND_OBJ] != null)
						kf.value[e_value.SOUND_OBJ].count--
					if (snapshots[i][j][e_value.SOUND_OBJ] != null)
						snapshots[i][j][e_value.SOUND_OBJ].count++
				}
				for (var v = 0; v < e_value.amount; v++)
					kf.value[v] = snapshots[i][j][v]
			}
			var old_values = [];
			var new_values = [];
			for (var slot = 0; slot < array_length(vids); slot++)
			{
				var vid = vids[slot];
				old_values[slot] = bake_value_store(vid, kf.value[vid])
				if (slot < 3)
					kf.value[vid] = tl_value_clamp(vid, finals[i][j][0][slot])
				else if (slot < 6)
					kf.value[vid] = tl_value_clamp(vid, finals[i][j][1][slot - 3])
				else if (jt = tl)
					kf.value[vid] = null
				new_values[slot] = bake_value_store(vid, kf.value[vid])
			}
			var full_new = null;
			if (was_created)
			{
				full_new = []
				for (var v = 0; v < e_value.amount; v++)
					full_new[v] = bake_value_store(v, kf.value[v])
			}
			entries[array_length(entries)] = [frames[i], was_created, old_values, new_values, full_new, save_id_get(jt)]
		}
		if (remove_constraint && jt = tl)
		{
			for (var k = 0; k < ds_list_size(jt.keyframe_list); k++)
			{
				var kf2 = jt.keyframe_list[|k];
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
					if (slot >= 6)
						kf2.value[vid2] = null
					new2[slot] = bake_value_store(vid2, kf2.value[vid2])
				}
				entries[array_length(entries)] = [kf2.position, false, old2, new2, null, save_id_get(jt)]
			}
			tl.value[e_value.IK_CHAIN_TARGET] = null
			tl.value[e_value.IK_CHAIN_POLE_TARGET] = null
		}
	}
	history_data.bake_entries = entries
	history[0] = history_data
	render_samples = -1
	history_resource_update = true
	log("Action", "bake_ik_chain")
	with (obj_timeline)
		update_matrix = true
	tl_update_length()
	bake_transform_evaluate(marker_save)
	timeline_marker_previous = marker_save
	toast_new(e_toast.POSITIVE, "Baked IK Chain " + string(array_length(frames)) + " frame(s) across " + string(array_length(joints)) + " joints, created " + string(created) + " keyframe(s)" + (remove_constraint ? ", IK Chain removed" : ""))
	return 1
}
