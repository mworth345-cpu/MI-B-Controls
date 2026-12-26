/// view_update_surface(view, camera)
/// @arg view
/// @arg camera

function view_update_surface(view, cam)
{
	render_view_current = view
	
	// Render
	render_lights = (view.quality != e_view_mode.FLAT)
	render_particles = view.particles
	render_effects = view.effects
	render_quality = view.quality
	render_watermark = (settings.show && settings.program.show && setting_watermark_custom && collapse_map[?"watermark"])
	
	// v10 viewport resolution scale (default 100% = off, identical call):
	// render internally at 75%/50%, view_draw upscales the surface to the
	// panel via draw_surface_size. Everything downstream keys off
	// render_width/render_height (projection aspect, effect surfaces,
	// selection surface, TAA/sample reset on size change), so it scales
	// consistently. content_* stays in panel pixels: mouse, picking
	// (view_click renders its own full-size surface), place-depth
	// (view_draw, full-size) and modal/box-select coords are untouched.
	// Invalid value or tiny panel falls back to 100% for this frame.
	var vscale = 1;
	if (setting_viewport_resolution_scale = 0.75 || setting_viewport_resolution_scale = 0.5)
		vscale = setting_viewport_resolution_scale
	var renderw = round(content_width * vscale);
	var renderh = round(content_height * vscale);
	if (renderw < 16 || renderh < 16)
	{
		vscale = 1
		renderw = content_width
		renderh = content_height
	}
	render_start(view.surface, cam, renderw, renderh)
	
	if (view.quality = e_view_mode.RENDER)
		render_high()
	else
		render_low()
	
	if (view.gizmos)
	{
		// Selection
		if (tl_edit_amount > 0)
			view.surface_select = render_select(e_render_mode.SELECT, view.surface_select)
		
		// Shapes and controls
		if (surface_exists(render_target))
		{
			surface_set_target(render_target)
			{
				// v10: gizmo/shape/control drawing is 2D in content (panel)
				// coordinates (view_shape_project, mouse - content_x). At
				// <100% the surface is smaller, so map content coords onto
				// it with an explicit ortho; hit-testing stays in panel
				// pixels and needs no change. At 100% this is skipped and
				// the inherited projection is used exactly as before.
				if (vscale < 1)
					render_set_projection_ortho(0, 0, content_width, content_height, 0)
				
				// Shapes
				with (obj_timeline)
				{
					with (app)
					{
						var tl = other.id;
						if (tl.hide || !tl.value_inherit[e_value.VISIBLE])
							continue
						
						draw_set_color((tl.selected || tl.parent_is_selected) ? c_white : c_controls)
						
						if (tl.type = e_tl_type.SPOT_LIGHT)
							view_shape_spotlight(tl)
						else if (tl.type = e_tl_type.POINT_LIGHT)
							view_shape_pointlight(tl)
						else if (tl.type = e_tl_type.CAMERA && tl != cam)
							view_shape_camera(tl)
						else if (tl.type = e_temp_type.PARTICLE_SPAWNER)
							view_shape_particles(tl)
						else if (tl.type = e_tl_type.PATH)
							view_shape_path(view, tl)
						
						if (dev_mode_show_bones && tl.selected && tl.type = e_tl_type.BODYPART && array_length(tl.part_joints_pos) > 0)
						{
							// Draw bones
							for (var i = 0; i < 2; i++)
								view_shape_bone(tl.part_joints_pos[i], point3D_distance(tl.part_joints_pos[i], tl.part_joints_pos[i + 1]), tl.part_joints_bone_matrix[i])
						}
					}
				}
				
				// Modal controls (Blender-style): start session requested via keyboard
				if (view_control_modal_pending != "" && view = view_control_modal_pending_view)
				{
					view_control_modal_begin(view_control_modal_pending, view)
					view_control_modal_pending = ""
					view_control_modal_pending_view = null
				}
				
				view_control_box_select_update(view) // Modal controls (Blender-style)
				
				// Controls
				if (tl_edit != null && tl_edit != cam && view.gizmos)
				{
					var vis = tl_edit.render_visible;
					
					// Update 2D position
					tl_edit.world_pos_2d = view_shape_project(tl_edit.world_pos)
					tl_edit.world_pos_2d_error = (point3D_project_error || tl_edit.world_pos_2d[X] < 0 || tl_edit.world_pos_2d[Y] < 0 || tl_edit.world_pos_2d[X] >= content_width || tl_edit.world_pos_2d[Y] >= content_height)
					
					if (vis)
					{
						view_control_ratio = 1//max(1, (100 / content_height) * 1.25)
						
						if (tl_edit.value_type[e_value_type.TRANSFORM_SCA] && (setting_tool_scale || setting_tool_transform))
							view_control_scale(view)
						
						if (tl_edit.value_type[e_value_type.CAMERA] && tl_edit.value[e_value.CAM_ROTATE])
							view_control_camera(view)
						
						if (tl_edit.value_type[e_value_type.TRANSFORM_POS] && (setting_tool_move || setting_tool_transform))
							view_control_move(view)
						
						if (tl_edit.value_type[e_value_type.TRANSFORM_ROT] && (setting_tool_rotate || setting_tool_transform))
							view_control_rotate(view)
						
						if (tl_edit.value_type[e_value_type.TRANSFORM_BEND] && setting_tool_bend)
							view_control_bend(view)
						
						view.control_mouseon_last = view.control_mouseon
						view.control_mouseon = null
						
						if (window_busy = "rendercontrol" && view_control_edit_view = view)
							app_mouse_wrap(content_x, content_y, content_width, content_height)
						
					if (tl_edit.value_type[e_value_type.TRANSFORM_POS])
					{
						// Modal controls (Blender-style): origin marker at pivot
						if (setting_transform_pivot != 0 && tl_edit_amount >= 2)
						{
							var pivotpos = vec3(0);
							if (setting_transform_pivot = 2)
								pivotpos = tl_edit.world_pos
							else
							{
								var pcnt = 0;
								for (var n = 0; n < ds_list_size(project_timeline_list); n++)
								{
									var ptl = project_timeline_list[|n];
									if (ptl.selected && !ptl.hide && !ptl.parent_is_selected) // v8: match pivot snapshot (root-most only)
									{
										pivotpos = point3D_add(pivotpos, ptl.world_pos)
										pcnt++
									}
								}
								if (pcnt > 0)
									pivotpos = vec3_mul(pivotpos, 1 / pcnt)
							}
							var pcoord = point3D_project(pivotpos, view_proj_matrix, content_width, content_height);
							if (!point3D_project_error)
									draw_circle_ext(pcoord[X] + 1, pcoord[Y] + 1, 6, false, 64, c_white, 1)
						}
						else if (!tl_edit.world_pos_2d_error)
								draw_circle_ext(tl_edit.world_pos_2d[X] + 1, tl_edit.world_pos_2d[Y] + 1, 6, false, 64, c_white, 1)
					}
					}
				}
				
				// Alpha fix
				gpu_set_blendmode_ext(bm_src_color, bm_one)
				draw_box(0, 0, content_width, content_height, false, c_black, 1) // v10: content = render at 100%; covers full surface under the gizmo ortho at <100%
				gpu_set_blendmode(bm_normal)
			}
			surface_reset_target()
		}
	}

	// v10: restore render-size ortho so the place-selection surface below
	// (render_width-sized, drawn 1:1) is not shrunk by the gizmo ortho.
	if (vscale < 1)
		render_set_projection_ortho(0, 0, render_width, render_height, 0)
	
	// Placed objects
	if (place_tl != null)
		view.surface_select = render_select(e_render_mode.PLACE, view.surface_select)
	
	view.surface = render_done()
	render_lights = true
	render_particles = true
}
