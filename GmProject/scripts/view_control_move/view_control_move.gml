/// view_control_move(view)
/// @arg view

function view_control_move(view)
{
	view_control_modal_plane_apply(view) // v19: draw-phase plane lock
	var len, arrowstart, arrowend, mat;
	
	// Arrow length
	var pivotpos = view_control_pivot_world_current(); // v14: gizmo centred on 3D cursor
	len = point3D_distance(cam_from, pivotpos) * view_3d_control_size * view_control_ratio
	
	arrowstart = ((setting_tool_scale || setting_tool_transform) ? len - len/4 : len/7)
	arrowend = len
	
	// v57: arrows/planes follow the transform orientation
	// (Global/Local/View), same as the rotation rings, whether
	// Blender modal controls are on or off.
	mat = view_control_orientation_move_matrix()
	
	// Draw axis arrows (v11: primitives suppressed when hidden, updates still run)
	var gizmo_show = view_control_gizmo_draw_begin("move");
	view_control_move_axis(view, e_view_control.POS_X, e_value.POS_X, c_control_red, control_pos(arrowstart, arrowend, X, mat, true), control_pos(arrowstart, arrowend, X, mat, false))
	view_control_move_axis(view, e_view_control.POS_Y, e_value.POS_Y, (setting_z_is_up ? c_control_green : c_control_blue), control_pos(arrowstart, arrowend, Y, mat, true), control_pos(arrowstart, arrowend, Y, mat, false))
	view_control_move_axis(view, e_view_control.POS_Z, e_value.POS_Z, (setting_z_is_up ? c_control_blue : c_control_green), control_pos(arrowstart, arrowend, Z, mat, true), control_pos(arrowstart, arrowend, Z, mat, false))
	
	// Draw each plane
	var ps, pe;
	ps = (len / 7)
	pe = ps + (len / 7.5)
	
	view_control_move_pan(view, len / 10)
	view_control_move_plane(view, e_view_control.POS_XY, point3D(1, 1, 0), (setting_z_is_up ? c_control_blue : c_control_green), mat, vec3(0, 0, 1), point3D(ps, ps, 0), point3D(pe, ps, 0), point3D(pe, pe, 0), point3D(ps, pe, 0)) // XY
	view_control_move_plane(view, e_view_control.POS_XZ, point3D(1, 0, 1), (setting_z_is_up ? c_control_green : c_control_blue), mat, vec3(0, 1, 0), point3D(ps, 0, ps), point3D(pe, 0, ps), point3D(pe, 0, pe), point3D(ps, 0, pe)) // XZ
	view_control_move_plane(view, e_view_control.POS_YZ, point3D(0, 1, 1), c_control_red, mat, vec3(1, 0, 0), point3D(0, ps, ps), point3D(0, pe, ps), point3D(0, pe, pe), point3D(0, ps, pe)) // YZ
	
	view_control_gizmo_draw_end(view, gizmo_show, e_view_control.POS_X, e_view_control.POS_PAN)
	
	// Dragging plane
	if (window_busy = "rendercontrol" && view_control_edit_view = view && view_control_edit >= e_view_control.POS_XY && view_control_edit <= e_view_control.POS_PAN)
	{
		mouse_cursor = cr_handpoint
		
		// Move
		if (!mouse_still)
		{
			var move, pos, snapval;
			move = point3D_plane_intersect(view_control_plane_origin, view_control_plane_normal, cam_from, view_control_ray_dir)
			move = point3D_sub(move, view_control_plane_origin)
			// v19: modal plane lock converts the world delta into parent
			// space as a whole; the stock internal-axis mask below would
			// leak the excluded axis / drop included motion under
			// Global/Local/View orientation. Parent orientation: the
			// excluded component is already ~0, identical result.
			var modal_plane = (view_control_modal && view_control_modal_plane_axis >= 0);
			move = vec3_mul_matrix(move, matrix_inverse(mat)) // v57: orientation-space coords
			pos = point3D(0, 0, 0)
			snapval = (dragger_snap ? setting_snap_size_position : snap_min)

			// Mask the excluded orientation axis and local-snap in
			// orientation space, then convert to parent space (POS
			// values live there) through the orientation axes.
			for (var i = X; i <= Z; i++)
			{
				if (!modal_plane && i = Z && view_control_edit = e_view_control.POS_XY)
					move[i] = 0
				else if (!modal_plane && i = Y && view_control_edit = e_view_control.POS_XZ)
					move[i] = 0
				else if (!modal_plane && i = X && view_control_edit = e_view_control.POS_YZ)
					move[i] = 0
				else if (!setting_snap_absolute && dragger_snap)
					move[i] = snap(move[i], snapval) // Snap distance (Local snap)
			}
			var move_parent = point3D(0, 0, 0);
			for (var i = X; i <= Z; i++)
			{
				var od_axis = view_control_orientation_axis(i)[0]; // parent-space dir
				for (var j = X; j <= Z; j++)
					move_parent[j] += od_axis[j] * move[i]
			}
			move = move_parent

			for (var i = X; i <= Z; i++)
			{
				move[i] /= max(0.0001, tl_edit.value_inherit[e_value.SCA_X + i]) // v14: per-component, axis_edit may be stale
				
				// Add object value
				pos[i] = view_control_value[i] + move[i]
				
				// Clamp value
				pos[i] = tl_value_clamp(e_value.POS_X + i, pos[i])
				
				// Snap final value? (Absolute snap). Only an
				// axis that actually moves: snapping an
				// untouched axis would change/key it in
				// graph mode (affected-channel keying).
				if ((setting_snap_absolute || !dragger_snap) && move[i] != 0)
					pos[i] = snap(pos[i], snapval)
				
				// Get difference
				pos[i] -= tl_edit.value[e_value.POS_X + i]
			}
			
			// Update
			view_control_modal_set_start(action_tl_frame_pos_xyz)
			tl_value_set(e_value.POS_X, pos[X], true)
			tl_value_set(e_value.POS_Y, pos[Y], true)
			tl_value_set(e_value.POS_Z, pos[Z], true)
			tl_value_set_done()
			view_control_modal_restore_rot() // v7: move touches POS only
		}
		
		// Release (Modal controls (Blender-style))
		if (view_control_modal ? view_control_modal_release() : !mouse_left)
		{
			if (view_control_modal)
			{
				if (view_control_modal_cancelled)
					view_control_modal_cancel()
				view_control_modal_restore_rot() // v8: final, confirm and cancel
				view_control_modal_reset()
				app_mouse_clear()
			}
			view_control_pivot_items = []
			window_busy = ""
			view_control_edit = null
			view_control_plane = false
		}
	}
	else if (window_busy = "rendercontrol" && view_control_edit_view = view && view_control_edit >= e_view_control.POS_X && view_control_edit <= e_view_control.POS_Z) // Dragging axis arrow
	{
		mouse_cursor = cr_handpoint
		
		// Move
		var veclen = vec2_length(view_control_vec)
		if (veclen > 0 && !mouse_still)
		{
			var vecmouse, vecdot, move, snapval, newval;
			move = vec3(0)
			axis_edit = view_control_edit - e_view_control.POS_X
			
			// Orientation axis (screen vec + parent-space dir).
			// v57: always, not only modal, so the default position
			// gizmo drags along the drawn orientation axis too.
			var orient_dir = null;
			{
				var od = view_control_orientation_axis(axis_edit);
				orient_dir = od[0]
				var c2d = point3D_project(pivotpos, view_proj_matrix, content_width, content_height);
				var e2d = point3D_project(point3D_add(pivotpos, vec3_mul(od[1], len)), view_proj_matrix, content_width, content_height);
				if (!point3D_project_error)
					view_control_vec = point2D_sub(e2d, c2d)
				veclen = vec2_length(view_control_vec)
			}
			
			// Find move factor
			vecmouse = vec2(mouse_dx, mouse_dy)
			vecdot = vec2_dot(vec2_normalize(view_control_vec), vec2_normalize(vecmouse))
			view_control_move_distance += (vec2_length(vecmouse) / veclen) * len * vecdot * dragger_multiplier // v57: vec is true +axis (modal and default gizmo), no flip negation
			if (view_control_modal && view_control_modal_numeric_value() != null)
				view_control_move_distance = view_control_modal_numeric_value()
			
			snapval = (dragger_snap ? setting_snap_size_position : snap_min)
			
			if (!setting_snap_absolute && dragger_snap)
				move[axis_edit] = snap(view_control_move_distance, snapval)
			else
				move[axis_edit] = view_control_move_distance
			
			// Modal controls (Blender-style): spread oriented distance over POS components
			if (orient_dir != null)
			{
				var odist = move[axis_edit];
				for (var i = X; i <= Z; i++)
					move[i] = orient_dir[i] * odist
			}
			
			for (var i = X; i <= Z; i++)
			{
				move[i] /= max(0.0001, tl_edit.value_inherit[e_value.SCA_X + i]) // v14: per-component, axis_edit may be stale
				
				newval[i] = view_control_value[i] + move[i]
				
				newval[i] = tl_value_clamp(e_value.POS_X + i, newval[i])
				
				if ((setting_snap_absolute && move[i] != 0) || !dragger_snap)
					newval[i] = snap(newval[i], snapval)
				
				newval[i] -= tl_edit.value[e_value.POS_X + i]
			}
			
			// Update
			view_control_modal_set_start(action_tl_frame_pos_xyz)
			tl_value_set(e_value.POS_X, newval[X], true)
			tl_value_set(e_value.POS_Y, newval[Y], true)
			tl_value_set(e_value.POS_Z, newval[Z], true)
			tl_value_set_done()
			view_control_modal_restore_rot() // v7: move touches POS only
		}
		
		// Release (Modal controls (Blender-style))
		if (view_control_modal ? view_control_modal_release() : !mouse_left)
		{
			if (view_control_modal)
			{
				if (view_control_modal_cancelled)
					view_control_modal_cancel()
				view_control_modal_restore_rot() // v8: final, confirm and cancel
				view_control_modal_reset()
				app_mouse_clear()
			}
			view_control_pivot_items = []
			window_busy = ""
			view_control_edit = null
			view_control_value = 0
			view_control_flip = false
			view_control_move_distance = 0
		}
	}
}

// Returns true if position is closer to camera than selected object
function control_test_point(pos, tlpos, bias)
{
	var camdir = point3D_add(cam_from, vec3_mul(vec3_normalize(point3D_sub(cam_from, tlpos)), project_render_distance));
	var worlddis = clamp(vec3_dot(vec3_sub(tlpos, cam_from), vec3_sub(camdir, cam_from)) / vec3_length(vec3_sub(camdir, cam_from)), -no_limit, no_limit);
	var pointdis = clamp(vec3_dot(vec3_sub(pos,   cam_from), vec3_sub(camdir, cam_from)) / vec3_length(vec3_sub(camdir, cam_from)), -no_limit, no_limit);
	
	return (pointdis + bias < worlddis)
}

function control_pos(s, e, axis, mat, retstart)
{
	var startpos = vec3(0); startpos[axis] = s;
	var endpos = vec3(0); endpos[axis] = e;
	
	if (view_control_edit = null)
	{
		var endpos3d = vec3(0);
		endpos3d[axis] = point3D_distance(cam_from, point3D(mat[MAT_X], mat[MAT_Y], mat[MAT_Z])) * view_3d_control_size * view_control_ratio
		endpos3d = point3D_mul_matrix(endpos3d, mat)
		
		if (control_test_point(endpos3d, point3D(mat[MAT_X], mat[MAT_Y], mat[MAT_Z]), 0) && setting_gizmos_face_camera)
		{
			startpos = vec3_mul(startpos, -1)
			endpos = vec3_mul(endpos, -1)
		
			view_control_move_flip_axis[axis] = true
		}
		else
			view_control_move_flip_axis[axis] = false
	}
	else
	{
		if (view_control_move_flip_axis[axis])
		{
			startpos = vec3_mul(startpos, -1)
			endpos = vec3_mul(endpos, -1)
		}
	}
	
	if (retstart)
		return point3D_mul_matrix(startpos, mat)
	else
		return point3D_mul_matrix(endpos, mat)
}