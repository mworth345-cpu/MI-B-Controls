/// view_control_rotate(view)
/// @arg view

function view_control_rotate(view)
{
	if (tl_edit = null) // v10: empty selection guard (-4)
		return 0
	
	var len, xrot, yrot, zrot;
	var pivotpos = view_control_pivot_world_current(); // v14
	len = point3D_distance(cam_from, pivotpos) * view_3d_control_size * 0.6
	
	// Create matrices
	with (tl_edit)
	{
		// Start from the parent matrix (body part transforms included), restore the position and remove all scaling
		zrot = array_copy_1d(matrix_parent)
		matrix_remove_scale(zrot)
	}
	zrot[MAT_X] = pivotpos[X]; zrot[MAT_Y] = pivotpos[Y]; zrot[MAT_Z] = pivotpos[Z] // v15: local, not other.*
	
	xrot = matrix_multiply(matrix_build(0, 0, 0, 0, -90, tl_edit.value[e_value.ROT_Z], 1, 1, 1), zrot)
	yrot = matrix_multiply(matrix_build(0, 0, 0, tl_edit.value[e_value.ROT_X] + 90, 0, tl_edit.value[e_value.ROT_Z], 1, 1, 1), zrot)
	
	// v27: rings always follow orientation space (Brooks), even
	// with Blender modal controls disabled.
	xrot = view_control_orientation_ring_matrix(X)
	yrot = view_control_orientation_ring_matrix(Y)
	zrot = view_control_orientation_ring_matrix(Z)
	
	// Draw each axis (v11: primitives suppressed when hidden, updates still run)
	var gizmo_show = view_control_gizmo_draw_begin("rotate");
	view_control_rotate_axis(view, e_view_control.ROT_X, e_value.ROT_X, c_control_red, xrot, len)
	view_control_rotate_axis(view, e_view_control.ROT_Y, e_value.ROT_Y, (setting_z_is_up ? c_control_green : c_control_blue), yrot, len)
	view_control_rotate_axis(view, e_view_control.ROT_Z, e_value.ROT_Z, (setting_z_is_up ? c_control_blue : c_control_green), zrot, len)
	
	// v22 trackball gizmo: outer camera-facing ring (Blender R,R made
	// grabbable), drawn when setting_trackball_gizmo is on. Full
	// circle, own hit test/press; drag reuses the free-rotation
	// snapshot + writer, so it is the same rigid trackball as R,R.
	if (setting_blender_modal_controls && setting_trackball_gizmo && gizmo_show) // v57: trackball only with Blender controls
	{
		var tb_len = len * 1.18;
		var tb_fwd = vec3_normalize(point3D_sub(cam_to, cam_from));
		var tb_up = vec3_normalize(cam_up);
		var tb_right = vec3_normalize(vec3_cross(tb_up, tb_fwd)); // screen right (v11)
		var tb_prev = null;
		for (var tb_i = 0; tb_i <= 64; tb_i++)
		{
			var tb_ang = tb_i / 64 * 360;
			var tb_p3 = point3D_add(pivotpos, point3D_add(vec3_mul(tb_right, dcos(tb_ang) * tb_len), vec3_mul(tb_up, dsin(tb_ang) * tb_len)));
			var tb_p2 = view_shape_project(tb_p3);
			if (point3D_project_error)
			{
				tb_prev = null
				continue
			}
			if (tb_prev != null)
			{
				draw_set_color((view_control_edit = e_view_control.ROT_TRACKBALL || view.control_mouseon_last = e_view_control.ROT_TRACKBALL) ? c_white : c_control_white)
				draw_set_alpha(0.85)
				view_shape_line_draw(tb_prev, tb_p2)
				draw_set_alpha(1)
				if (place_tl = null && content_mouseon && window_busy = "" &&
					point_line_distance(tb_prev[X], tb_prev[Y], tb_p2[X], tb_p2[Y], mouse_x - content_x, mouse_y - content_y) < view_3d_control_width / 2)
					view.control_mouseon = e_view_control.ROT_TRACKBALL
			}
			tb_prev = tb_p2
		}
		if (window_busy = "" && view.control_mouseon_last = e_view_control.ROT_TRACKBALL && mouse_left_pressed && !view_control_modal)
		{
			window_busy = "rendercontrol"
			view_control_edit = e_view_control.ROT_TRACKBALL
			view_control_edit_view = view
			view_control_pivot_snapshot_take()
			view_control_rotate_prev_total = 0
			view_control_rotate_committed = false
			view_control_rotate_snapshot_take(vec3_normalize(point3D_sub(cam_from, cam_to)), -1, true)
			view_control_trackball_dragging = true
		}
	}

	view_control_gizmo_draw_end(view, gizmo_show, e_view_control.ROT_X, e_view_control.ROT_Z)
	if (!gizmo_show && view.control_mouseon = e_view_control.ROT_TRACKBALL)
		view.control_mouseon = null
	
	// Modal controls (Blender-style): true modal rotation
	// v8: rotate mode only. This previously ran for modal G/S too (this
	// function is called every frame while the rotate/transform tool is
	// on, and G does not turn it off), which is how Grab changed ROT.
	if (view_control_modal && view_control_modal_mode = "rotate" && window_busy = "rendercontrol" && view_control_edit_view = view)
		view_control_modal_rotate_update(view)
	// v22: trackball ring drag = free rotation (same advance as R,R)
	else if (window_busy = "rendercontrol" && view_control_edit_view = view && view_control_edit = e_view_control.ROT_TRACKBALL)
	{
		mouse_cursor = cr_handpoint
		if (!mouse_still && (mouse_dx != 0 || mouse_dy != 0))
		{
			var tb_fwd2 = vec3_normalize(point3D_sub(cam_to, cam_from));
			var tb_up2 = vec3_normalize(cam_up);
			var tb_right2 = vec3_normalize(vec3_cross(tb_fwd2, tb_up2));
			var tb_axis = vec3_normalize(point3D_add(vec3_mul(tb_up2, -mouse_dx), vec3_mul(tb_right2, mouse_dy)));
			var tb_delta = point_distance(0, 0, mouse_dx, mouse_dy) * 0.5 * dragger_multiplier * (setting_invert_free_rotation ? -1 : 1);
			if (mouse_x != view_control_rotate_free_last_x || mouse_y != view_control_rotate_free_last_y)
			{
				view_control_rotate_free_last_x = mouse_x
				view_control_rotate_free_last_y = mouse_y
				view_control_rotate_free_advance(tb_axis, tb_delta)
				axis_edit = Z
				tl_value_set_start(action_tl_frame_rot, view_control_rotate_committed)
				view_control_rotate_committed = true
				view_control_rotate_apply_total()
				tl_value_set_done()
			}
		}
		if (!mouse_left)
		{
			view_control_trackball_dragging = false
			view_control_pivot_items = []
			window_busy = ""
			view_control_edit = null
			view_control_matrix = null
			view_control_length = null
			view_control_move_distance = 0
			view_control_value = 0
			view_control_rotate_prev_total = 0
			view_control_rotate_committed = false
			view_control_rotate_snapshot_clear()
		}
	}
	// Is dragging
	else if (window_busy = "rendercontrol" && view_control_edit_view = view && view_control_edit >= e_view_control.ROT_X && view_control_edit <= e_view_control.ROT_Z)
	{
		mouse_cursor = cr_handpoint
		
		if (!mouse_still)
		{
			var ang, prevang, rot, snapval, axesang;
			axis_edit = view_control_edit - e_view_control.ROT_X
			
			// Find rotate amount (total since drag start, snapped)
			ang = point_direction(mouse_x - content_x, mouse_y - content_y, view_control_pos[X], view_control_pos[Y])
			prevang = point_direction(mouse_previous_x - content_x, mouse_previous_y - content_y, view_control_pos[X], view_control_pos[Y])
			rot = clamp(angle_difference_fix(ang, prevang), -45, 45) * negate(view_control_flip) // v12: bounded, no noise accumulation
			if (point_distance(mouse_x - content_x, mouse_y - content_y, view_control_pos[X], view_control_pos[Y]) < 24)
				rot = 0 // v12: dead zone near ring centre
			// v9: mouse wrap teleports the cursor; that frame's angle
			// delta is spurious, re-baseline instead of accumulating it
			if (mouse_wrap_x != view_control_rotate_wrap_x || mouse_wrap_y != view_control_rotate_wrap_y)
				rot = 0
			view_control_rotate_wrap_x = mouse_wrap_x
			view_control_rotate_wrap_y = mouse_wrap_y
			view_control_move_distance += rot * dragger_multiplier
			
			snapval = (dragger_snap ? setting_snap_size_rotation : snap_min)
			axesang = view_control_move_distance
			if (dragger_snap && setting_snap_absolute)
				axesang = snap(view_control_value + axesang, snapval) - view_control_value
			else
				axesang = snap(axesang, snapval)
			
			// v9: axesang is the drag total; the one writer sets final
			// POS+ROT from the press snapshot + total (never adds this
			// frame's increment to last frame's values), so repeat
			// calls with the same total cannot accumulate rotation.
			if (axesang != view_control_rotate_prev_total)
			{
				// Fresh history entry on the first frame of this drag
				// (combine after), so keyframes/history are built from
				// the current selection and one undo = one drag. Modal R
				// already forces fresh via view_control_modal_set_start.
				tl_value_set_start(action_tl_frame_rot, view_control_rotate_committed)
				view_control_rotate_committed = true
				view_control_rotate_total = axesang
				view_control_rotate_apply_total()
				tl_value_set_done()
				view_control_rotate_prev_total = axesang
			}
		}
		
		// Release (Modal controls (Blender-style))
		if (view_control_modal ? view_control_modal_release() : !mouse_left)
		{
			if (view_control_modal)
			{
				if (view_control_modal_cancelled)
					view_control_modal_cancel()
				view_control_modal_reset()
				app_mouse_clear()
			}
			view_control_pivot_items = []
			window_busy = ""
			view_control_edit = null
			view_control_matrix = null
			view_control_length = null
			view_control_move_distance = 0
			view_control_value = 0
			view_control_rotate_prev_total = 0
			view_control_rotate_committed = false
			view_control_rotate_snapshot_clear() // v9
		}
	}
}
