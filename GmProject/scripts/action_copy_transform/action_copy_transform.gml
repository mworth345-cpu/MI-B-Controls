/// action_copy_transform()
/// @desc v17 Copy Transform (Brooks design). Ctrl+Shift+C copies the
/// active timeline's transform, Ctrl+Shift+V pastes it onto every
/// selected timeline as ONE undo entry. UI lives at the bottom of the
/// Transform panel (tab_frame_editor_transform).
///
/// Copy snapshots KEYFRAME values at the current frame: the stored
/// values of the keyframe sitting on the marker when there is one,
/// otherwise the values evaluated (interpolated) at the marker. It
/// never reads a live viewport/modal preview: copy and paste both
/// refuse while a modal G/R/S gesture is active, which is the MICB
/// live-value bug this avoids. The buffer also stores the source
/// parent matrix, so World paste can compensate a different parent,
/// channel by channel (Mine-imator scale is parent-axis scale, applied
/// before own rotation, so a single local matrix decomposition would
/// shear whenever source scale is non-uniform and the parents rotate
/// differently; POS and ROT below stay exact regardless):
///   POS: desired world position through inverse(parent(target))
///   ROT: own orientation from world orientation (v16 composition
///        own * parent_rotation, parent_rotation = matrix_parent with
///        scale removed) through inverse(parent_rotation(target)),
///        Euler via the v16 decomposition
///   SCA: copied scale times source inherited scale over target
///        inherited scale, per axis
/// When POS+ROT+SCA all paste and the reconstructed world matrix
/// still differs from the source (the inherent non-uniform-scale
/// shear above), a warning toast says the scale is approximate.
/// Local paste writes the raw copied values. The POS/ROT/SCA/BEND
/// checkboxes are paste-time channel filters (copy captures all four,
/// so channels can be changed after copying). BEND is part-local, so
/// it always pastes as local values, in both modes.
///
/// Mirror X/Y/Z (off by default) applies on paste. Local: mirrored
/// POS axes negate; ROT and BEND component i negates when exactly one
/// of the other two axes is mirrored (reflection conjugation
/// F * R * F: mirror X keeps ROT_X, flips ROT_Y/ROT_Z). World: the
/// desired world matrix is conjugated the same way (translation axis
/// negates, linear part F * L * F) before parent compensation.
/// SCA is never negated (scale clamp forbids negative scale anyway).
///
/// Paste writes the keyframe on the marker for each selected target,
/// creating it when missing (toast says how many were created), even
/// if other keyframes are selected. History registration mirrors
/// tl_value_set_start, so undo removes created keyframes and restores
/// old values, redo re-adds and writes the pasted values, all as one
/// entry. Parent matrices for all targets are snapshotted before any
/// write; if a parent and its child are both targets in World mode,
/// the child is compensated against the pre-paste parent and then
/// moves with the parent. Non-uniform parent scale in differing
/// orientations shears the compensated local matrix, which POS/ROT/
/// SCA cannot represent exactly: see the channel math above.

/// copy_transform_mirror_signs()
/// @desc Returns [pos_sign, rot_sign] arrays from the mirror toggles.
function copy_transform_mirror_signs()
{
	var s = [copy_transform_mirror[X] ? -1 : 1, copy_transform_mirror[Y] ? -1 : 1, copy_transform_mirror[Z] ? -1 : 1];
	var rs = [s[Y] * s[Z], s[X] * s[Z], s[X] * s[Y]];
	return [s, rs]
}

/// copy_transform_copy()
/// @desc Snapshots tl_edit's transform at the current frame into the
/// buffer. Buffer: [pos, rot, sca, bend, parent_mat, world_mat, label,
/// parent_rot, inherit_sca]
function copy_transform_copy()
{
	if (tl_edit = null)
	{
		toast_new(e_toast.WARNING, "Copy Transform: no timeline selected")
		return 0
	}
	if (view_control_modal)
	{
		toast_new(e_toast.WARNING, "Copy Transform: finish the modal transform first")
		return 0
	}
	var frame = round(timeline_marker);
	var src = null;
	for (var k = 0; k < ds_list_size(tl_edit.keyframe_list); k++)
	{
		if (tl_edit.keyframe_list[|k].position = frame)
		{
			src = tl_edit.keyframe_list[|k].value
			break
		}
	}
	if (src = null)
		src = tl_edit.value
	var pos = point3D(src[e_value.POS_X], src[e_value.POS_Y], src[e_value.POS_Z]);
	var rot = point3D(src[e_value.ROT_X], src[e_value.ROT_Y], src[e_value.ROT_Z]);
	var sca = point3D(src[e_value.SCA_X], src[e_value.SCA_Y], src[e_value.SCA_Z]);
	var bend = point3D(src[e_value.BEND_ANGLE_X], src[e_value.BEND_ANGLE_Y], src[e_value.BEND_ANGLE_Z]);
	var parent_mat = array_copy_1d(tl_edit.matrix_parent);
	var world_mat = matrix_multiply(matrix_build(pos[X], pos[Y], pos[Z], rot[X], rot[Y], rot[Z], sca[X], sca[Y], sca[Z]), parent_mat);
	var parent_rot = array_copy_1d(parent_mat);
	matrix_remove_scale(parent_rot)
	parent_rot[12] = 0
	parent_rot[13] = 0
	parent_rot[14] = 0
	var inherit_sca = point3D(tl_edit.value_inherit[e_value.SCA_X], tl_edit.value_inherit[e_value.SCA_Y], tl_edit.value_inherit[e_value.SCA_Z]);
	var src_name = tl_edit.name;
	if (src_name = "")
		src_name = tl_edit.display_name
	if (src_name = "")
		src_name = tl_edit.type_name
	copy_transform_label = "copied from " + src_name + " @ frame " + string(frame)
	copy_transform_buffer = [pos, rot, sca, bend, parent_mat, world_mat, copy_transform_label, parent_rot, inherit_sca]
	toast_new(e_toast.INFO, copy_transform_label)
	return 1
}

/// copy_transform_paste()
/// @desc Pastes the buffer onto every selected timeline at the marker
/// frame, one history entry. See the file header for the math.
function copy_transform_paste()
{
	if (copy_transform_buffer = null)
	{
		toast_new(e_toast.WARNING, "Copy Transform: nothing copied yet (Ctrl+Shift+C)")
		return 0
	}
	if (view_control_modal)
	{
		toast_new(e_toast.WARNING, "Copy Transform: finish the modal transform first")
		return 0
	}
	if (!copy_transform_use[0] && !copy_transform_use[1] && !copy_transform_use[2] && !copy_transform_use[3])
	{
		toast_new(e_toast.WARNING, "Copy Transform: all channels are unchecked")
		return 0
	}
	var frame = round(timeline_marker);
	var signs = copy_transform_mirror_signs();
	var s = signs[0];
	var rs = signs[1];
	var buf_pos = copy_transform_buffer[0];
	var buf_rot = copy_transform_buffer[1];
	var buf_sca = copy_transform_buffer[2];
	var buf_bend = copy_transform_buffer[3];
	var buf_world = copy_transform_buffer[5];
	// Local-mode finals, also the Euler reference for World decompose
	var local_pos = point3D(buf_pos[X] * s[X], buf_pos[Y] * s[Y], buf_pos[Z] * s[Z]);
	var local_rot = point3D(buf_rot[X] * rs[X], buf_rot[Y] * rs[Y], buf_rot[Z] * rs[Z]);
	var local_bend = point3D(buf_bend[X] * rs[X], buf_bend[Y] * rs[Y], buf_bend[Z] * rs[Z]);
	// Desired world position and orientation, mirrored by conjugation
	// when asked. World orientation uses the v16 composition
	// own * parent_rotation (scale removed from matrix_parent).
	var desired_world = array_copy_1d(buf_world);
	var own_src = matrix_build(0, 0, 0, buf_rot[X], buf_rot[Y], buf_rot[Z], 1, 1, 1);
	var world_orient = matrix_multiply(own_src, copy_transform_buffer[7]);
	if (s[X] < 0 || s[Y] < 0 || s[Z] < 0)
	{
		for (var r = 0; r < 3; r++)
			for (var c = 0; c < 3; c++)
			{
				desired_world[c * 4 + r] = buf_world[c * 4 + r] * s[r] * s[c]
				world_orient[c * 4 + r] = world_orient[c * 4 + r] * s[r] * s[c]
			}
		desired_world[12] = buf_world[12] * s[X]
		desired_world[13] = buf_world[13] * s[Y]
		desired_world[14] = buf_world[14] * s[Z]
	}
	var desired_pos = point3D(desired_world[12], desired_world[13], desired_world[14]);
	// Finals per target, computed before any write so parent matrices
	// are the pre-paste ones. Item: [tl, pos, rot, sca, bend, support]
	var finals = [];
	var shear_warn = false;
	for (var n = 0; n < ds_list_size(project_timeline_list); n++)
	{
		var tl = project_timeline_list[|n];
		if (!tl.selected)
			continue
		var support = [copy_transform_use[0] && tl.value_type[e_value_type.TRANSFORM_POS],
			copy_transform_use[1] && tl.value_type[e_value_type.TRANSFORM_ROT],
			copy_transform_use[2] && tl.value_type[e_value_type.TRANSFORM_SCA],
			copy_transform_use[3] && tl.value_type[e_value_type.TRANSFORM_BEND] && tl.model_part != null && tl.model_part.bend_part != null];
		if (!support[0] && !support[1] && !support[2] && !support[3])
			continue
		var f_pos = local_pos;
		var f_rot = local_rot;
		var f_sca = buf_sca;
		if (copy_transform_world)
		{
			f_pos = point3D_mul_matrix(desired_pos, matrix_inverse(array_copy_1d(tl.matrix_parent)))
			var parent_rot = array_copy_1d(tl.matrix_parent);
			matrix_remove_scale(parent_rot)
			parent_rot[12] = 0
			parent_rot[13] = 0
			parent_rot[14] = 0
			var own_final = matrix_multiply(world_orient, matrix_inverse(parent_rot));
			f_rot = view_control_rotate_euler_from_own(own_final, local_rot)
			f_sca = point3D(
				buf_sca[X] * copy_transform_buffer[8][X] / max(0.0001, tl.value_inherit[e_value.SCA_X]),
				buf_sca[Y] * copy_transform_buffer[8][Y] / max(0.0001, tl.value_inherit[e_value.SCA_Y]),
				buf_sca[Z] * copy_transform_buffer[8][Z] / max(0.0001, tl.value_inherit[e_value.SCA_Z]))
			if (copy_transform_use[0] && copy_transform_use[1] && copy_transform_use[2])
			{
				var rebuilt = matrix_multiply(matrix_build(f_pos[X], f_pos[Y], f_pos[Z], f_rot[X], f_rot[Y], f_rot[Z], f_sca[X], f_sca[Y], f_sca[Z]), array_copy_1d(tl.matrix_parent));
				for (var i = 0; i < 15; i++)
					if (abs(rebuilt[i] - desired_world[i]) > 0.001)
						shear_warn = true
			}
		}
		finals[array_length(finals)] = [tl, f_pos, f_rot, f_sca, local_bend, support]
	}
	if (array_length(finals) = 0)
	{
		toast_new(e_toast.WARNING, "Copy Transform: no selected timeline supports the checked channels")
		return 0
	}
	// History: one entry, mirroring tl_value_set_start but always the
	// marker keyframe per target (created when missing).
	action_tl_play_break()
	timeline_marker = frame
	history_pop()
	history_push()
	history_data = new_history(tl_value_set)
	history_data.par_script = copy_transform_paste
	history_data.par_set_amount = 0
	history_data.kf_add_amount = 0
	history_data.kf_set_amount = 0
	var created = 0;
	var target_kfs = [];
	for (var t = 0; t < array_length(finals); t++)
	{
		var ttl = finals[t][0];
		var kf = null;
		for (var k = 0; k < ds_list_size(ttl.keyframe_list); k++)
		{
			if (ttl.keyframe_list[|k].position = frame)
			{
				kf = ttl.keyframe_list[|k]
				break
			}
		}
		if (kf = null)
		{
			with (ttl)
				kf = tl_keyframe_add(frame)
			created++
			history_data.kf_add_tl_save_id[history_data.kf_add_amount] = save_id_get(ttl)
			history_data.kf_add_index[history_data.kf_add_amount] = ds_list_find_index(ttl.keyframe_list, kf)
			history_data.kf_add_pos[history_data.kf_add_amount] = frame
			history_data.kf_add_amount++
		}
		history_data.kf_set_tl_save_id[history_data.kf_set_amount] = save_id_get(ttl)
		history_data.kf_set_index[history_data.kf_set_amount] = ds_list_find_index(ttl.keyframe_list, kf)
		history_data.kf_set_amount++
		target_kfs[array_length(target_kfs)] = kf
	}
	history[0] = history_data
	history_data.par_set_n = 0
	render_samples = -1
	history_resource_update = true
	log("Action", "copy_transform_paste")
	// Value ids for the checked channels, one history slot each
	var vids = [];
	var vid_chan = [];
	var chan_base = [e_value.POS_X, e_value.ROT_X, e_value.SCA_X, e_value.BEND_ANGLE_X];
	for (var ch = 0; ch < 4; ch++)
	{
		if (!copy_transform_use[ch])
			continue
		for (var a = 0; a < 3; a++)
		{
			vids[array_length(vids)] = chan_base[ch] + a
			vid_chan[array_length(vid_chan)] = [ch, a]
		}
	}
	for (var slot = 0; slot < array_length(vids); slot++)
	{
		var vid = vids[slot];
		var ch = vid_chan[slot][0];
		var a = vid_chan[slot][1];
		for (var t = 0; t < array_length(finals); t++)
		{
			var kf = target_kfs[t];
			history_data.kf_set_old_value[t, slot] = tl_value_get_save_id(vid, kf.value[vid])
			if (finals[t][5][ch])
			{
				var new_val = tl_value_clamp(vid, finals[t][1 + ch][a]);
				kf.value[vid] = new_val
				finals[t][0].value[vid] = new_val
				finals[t][0].update_matrix = true
			}
			history_data.kf_set_new_value[t, slot] = tl_value_get_save_id(vid, kf.value[vid])
		}
		history_data.value[slot] = vid
		history_data.par_set_n++
		history_data.par_set_amount = max(history_data.par_set_amount, history_data.par_set_n)
	}
	tl_value_set_done()
	var msg = "Pasted transform to " + string(array_length(finals)) + " timeline(s) @ frame " + string(frame);
	if (created > 0)
		msg += ", created " + string(created) + " keyframe(s)"
	toast_new(e_toast.POSITIVE, msg)
	if (shear_warn)
		toast_new(e_toast.WARNING, "Copy Transform: parent scale shears the result, paste is approximate")
	return 1
}
