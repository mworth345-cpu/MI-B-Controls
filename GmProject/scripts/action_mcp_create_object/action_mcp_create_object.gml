/// action_mcp_create_object()
/// @desc MCP bridge create_object (camera/spotlight/pointlight/folder) as a
/// history action. Reads staged app vars: mcp_create_type, mcp_create_name,
/// mcp_create_parent (timeline or null for root). Built on the same primitives
/// as the workbench (new_tl) but without bench template state, place mode or
/// selection changes. Redo restores the original save_id so MCP clients can
/// keep holding it (upstream bench redo mints a fresh one).

function action_mcp_create_object()
{
	if (history_undo)
	{
		with (history_data)
		{
			with (save_id_find(spawn_save_id))
			{
				tl_remove_clean()
				instance_destroy()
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
				mcp_parent_save_id = save_id_get(other.mcp_create_parent)
			}
		}

		var tltype = history_redo ? history_data.mcp_type : mcp_create_type;
		var tl = new_tl(tltype);

		if (history_redo)
		{
			tl.save_id = history_data.spawn_save_id // keep id stable for clients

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

			hobj.spawn_save_id = save_id_get(tl)
			mcp_result_tl = tl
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
