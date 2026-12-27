/// view_control_bend(view)
/// @arg view

function view_control_bend(view)
{
	// v10: empty selection / no model part guard (-4 Asset::Find)
	if (tl_edit = null || tl_edit.model_part = null)
		return 0
	
	var len, part, color;
	var gizmo_show = view_control_gizmo_draw_begin("bend"); // v11: hide-during-modal only
	var pivotpos = view_control_pivot_world_current(); // v15
	// v22: modal bend pivot is permanently Individual Origins, so its
	// rings centre on the edited part itself, not the median/active point
	if (view_control_modal && view_control_modal_mode = "bend")
		pivotpos = point3D_copy(tl_edit.world_pos)
	len = point3D_distance(cam_from, pivotpos) * view_3d_control_size * 0.4
	part = tl_edit.model_part
	
	for (var i = X; i <= Z; i++)
	{
		if (!part.bend_axis[i])
			continue
		
		var mat;
		if (i = X)
		{
			color = c_control_cyan
			mat = matrix_multiply(matrix_build(0, 0, 0, 0, 90, tl_edit.value[e_value.BEND_ANGLE_Z] * part.bend_axis[Z], 1, 1, 1), tl_edit.matrix)
		}
		else if (i = Y)
		{
			color = (setting_z_is_up ? c_control_yellow : c_control_magenta)
			mat = matrix_multiply(matrix_build(0, 0, 0, tl_edit.value[e_value.BEND_ANGLE_X] * part.bend_axis[X] + 90, 0, tl_edit.value[e_value.BEND_ANGLE_Z] * part.bend_axis[Z], 1, 1, 1), tl_edit.matrix)
		}
		else
		{
			color = (setting_z_is_up ? c_control_magenta : c_control_yellow)
			mat = matrix_multiply(matrix_build(0, 0, 0, 0, 0, 0, 1, 1, 1), tl_edit.matrix)
		}
		
		matrix_remove_scale(mat)
		mat[MAT_X] = pivotpos[X]; mat[MAT_Y] = pivotpos[Y]; mat[MAT_Z] = pivotpos[Z] // v15: bend rings at 3D cursor
		// v22: bend rings follow Global/Local/View orientation like the
		// rotation rings (v6) when Blender modal controls are on; the
		// stock part-local rings above remain for modal-controls-off.
		if (setting_blender_modal_controls)
		{
			mat = view_control_orientation_ring_matrix(i)
			mat[MAT_X] = pivotpos[X]; mat[MAT_Y] = pivotpos[Y]; mat[MAT_Z] = pivotpos[Z]
		}
		view_control_rotate_axis(view, e_view_control.BEND_X + i, e_value.BEND_ANGLE_X + i, color, mat, len)
	}
	
	view_control_gizmo_draw_end(view, gizmo_show, e_view_control.BEND_X, e_view_control.BEND_Z)
	view_control_bend_guides_draw() // v22: guides during modal bend (own toggles)

	// v22: modal bend update (B / X/Y/Z / B,B free / numeric). Runs
	// instead of the ring drag; the B key switched the bend tool on,
	// so this is reached with the gizmo hidden or overlays off too.
	if (view_control_modal && view_control_modal_mode = "bend" && window_busy = "rendercontrol" && view_control_edit_view = view)
		view_control_modal_bend_update(view)
	// Is dragging
	else if (window_busy = "rendercontrol" && view_control_edit_view = view && view_control_edit >= e_view_control.BEND_X && view_control_edit <= e_view_control.BEND_Z)
	{
		mouse_cursor = cr_handpoint
		
		if (!mouse_still)
		{
			var ang, prevang, rot, snapval, mul, move;
			
			// Find rotate amount
			axis_edit = view_control_edit - e_view_control.BEND_X
			ang = point_direction(mouse_x - content_x, mouse_y - content_y, view_control_pos[X], view_control_pos[Y])
			prevang = point_direction(mouse_previous_x - content_x, mouse_previous_y - content_y, view_control_pos[X], view_control_pos[Y])
			rot = (angle_difference_fix(ang, prevang) * negate(view_control_flip) * negate(part.bend_invert[axis_edit]) * negate(axis_edit = X)) * dragger_multiplier 
			mul = min(1, (part.bend_direction_max[axis_edit] - part.bend_direction_min[axis_edit]) / 90)
			
			// Snap
			snapval = (dragger_snap ? setting_snap_size_rotation : snap_min)
			
			view_control_move_distance += rot * mul
			move = view_control_move_distance
			
			if (!setting_snap_absolute && dragger_snap)
				move = snap(move, snapval)
			
			move += view_control_value
			move = tl_value_clamp(e_value.BEND_ANGLE_X + axis_edit, move)
			
			if (setting_snap_absolute || !dragger_snap)
				move = snap(move, snapval)
			
			move -= tl_edit.value[e_value.BEND_ANGLE_X + axis_edit]
			
			// Update
			tl_value_set_start(action_tl_frame_bend_angle, true)
			tl_value_set(e_value.BEND_ANGLE_X + axis_edit, move, true)
			tl_value_set_done()
		}
		
		// Release
		if (!mouse_left)
		{
			window_busy = ""
			view_control_edit = null
			view_control_matrix = null
			view_control_length = null
			view_control_move_distance = 0
			view_control_value = 0
		}
	}
}
