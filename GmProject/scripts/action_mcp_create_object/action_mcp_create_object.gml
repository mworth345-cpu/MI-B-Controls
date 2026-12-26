/// action_mcp_create_object()
/// @desc MCP bridge create_object (camera/spotlight/pointlight/folder/
/// character) as a history action. Reads staged app vars: mcp_create_type,
/// mcp_create_name, mcp_create_parent (timeline or null for root),
/// mcp_create_model (character model name, e.g. "human" = Steve).
/// Camera/light/folder use new_tl like the workbench. Character mirrors the
/// workbench template route (fresh obj_template with bench-startup defaults,
/// temp_animate, library registration) but without touching bench_settings,
/// place mode or selection. Undo destroys the template, whose destroy event
/// cleans up its timelines and library entry (same as bench undo). Redo
/// restores the original timeline/template save_ids so MCP clients can keep
/// holding them (body-part save_ids are re-minted; re-query get_scene_info).

function action_mcp_create_object()
{
	if (history_undo)
	{
		with (history_data)
		{
			if (!type_is_timeline(mcp_type))
			{
				// Template destroy event removes its timelines + library entry
				with (save_id_find(spawn_temp_save_id))
					instance_destroy()
			}
			else
			{
				with (save_id_find(spawn_save_id))
				{
					tl_remove_clean()
					instance_destroy()
				}
			}
		}
	}
	else
	{
		var hobj = null;

		if (!history_redo)
		{
			hobj = history_set(action_mcp_create_object)

			with (hobj)
			{
				mcp_type = other.mcp_create_type
				mcp_name = other.mcp_create_name
				mcp_model = other.mcp_create_model
				mcp_path = other.mcp_create_path
				mcp_parent_save_id = save_id_get(other.mcp_create_parent)
			}
		}

		var tltype = history_redo ? history_data.mcp_type : mcp_create_type;
		var tl;

		if (!type_is_timeline(tltype))
		{
			var modelname = history_redo ? history_data.mcp_model : mcp_create_model;
			var createpath = history_redo ? history_data.mcp_path : mcp_create_path;
			var temp = new_obj(obj_template);

			with (temp)
			{
				temp_event_create()
				type = tltype
				model_name = modelname
				if (!is_undefined(mc_assets.model_name_map[?model_name]))
					model_state = array_copy_1d(mc_assets.model_name_map[?model_name].default_state)
				model_part_name = default_model_part
				block_name = modelname
				if (!is_undefined(mc_assets.block_name_map[?block_name]))
					block_state = array_copy_1d(mc_assets.block_name_map[?block_name].default_state)
				model_tex = mc_res
				model_tex_material = mc_res
				model_tex_normal = mc_res
				item_tex = mc_res
				item_tex_material = mc_res
				item_tex_normal = mc_res
				block_tex = mc_res
				block_tex_material = mc_res
				block_tex_normal = mc_res
				text_font = mc_res
				model_tex.count++
				model_tex_material.count++
				model_tex_normal.count++
				item_tex.count++
				item_tex_material.count++
				item_tex_normal.count++
				block_tex.count++
				block_tex_material.count++
				block_tex_normal.count++
				text_font.count++
				if (type = e_temp_type.PARTICLE_SPAWNER)
					temp_particles_init()
				if (type = e_temp_type.SCENERY)
				{
					scenery = mcp_load_resource(createpath, e_res_type.SCENERY)
					if (scenery != null)
						scenery.count++
				}
				if (type = e_temp_type.MODEL)
				{
					model = mcp_load_resource(createpath, e_res_type.MODEL)
					if (model != null)
						model.count++
				}
				temp_update(true)

				tl = temp_animate()
				sortlist_add(app.lib_list, id)
			}

			if (history_redo)
			{
				temp.save_id = history_data.spawn_temp_save_id
				tl.save_id = history_data.spawn_save_id
			}
			else
			{
				hobj.spawn_temp_save_id = save_id_get(temp)
				hobj.spawn_save_id = save_id_get(tl)
				mcp_result_tl = tl
			}
		}
		else
		{
			tl = new_tl(tltype);

			if (history_redo)
				tl.save_id = history_data.spawn_save_id // keep id stable for clients
			else
			{
				hobj.spawn_save_id = save_id_get(tl)
				mcp_result_tl = tl
			}
		}

		if (history_redo)
		{
			if (history_data.mcp_name != "")
				tl.name = history_data.mcp_name

			var par = save_id_find(history_data.mcp_parent_save_id);

			if (par != null && par != app)
				with (tl)
					tl_set_parent(par)
		}
		else
		{
			if (mcp_create_name != "")
				tl.name = mcp_create_name

			if (mcp_create_parent != null)
				with (tl)
					tl_set_parent(other.mcp_create_parent)
		}

		with (tl)
			tl_update_display_name()

		if (tltype = e_tl_type.CAMERA)
			view_second.show = true
	}

	tl_update_list() // rebuild project_timeline_list so the new timeline is visible
	tl_update_matrix()
	lib_preview.update = true
}
