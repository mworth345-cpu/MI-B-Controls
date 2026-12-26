/// action_mcp_set_keyframe()
/// @desc MCP bridge set_keyframe as a history action (undoable like UI edits).
/// Reads staged app vars: mcp_kf_tl, mcp_kf_frame, mcp_kf_vid[], mcp_kf_val[],
/// mcp_kf_amount. Undo/redo re-invoke with no arguments and
/// history_undo/history_redo set, so all state lives on the history object.
/// Merges into the keyframe at the frame if one exists - tl_keyframe_add()
/// alone would bump to the next free frame instead.

function action_mcp_set_keyframe()
{
	if (history_undo)
	{
		with (history_data)
		{
			var tl = save_id_find(mcp_tl_save_id);

			if (tl != null)
			{
				if (mcp_created)
				{
					// Remove the created keyframe (index is stable: undo is
					// LIFO; guard on position anyway). Destroying removes it
					// from keyframe_list via keyframe_event_destroy.
					if (mcp_kf_index < ds_list_size(tl.keyframe_list) &&
						tl.keyframe_list[|mcp_kf_index].position = mcp_frame)
						with (tl.keyframe_list[|mcp_kf_index])
							instance_destroy()
				}
				else if (mcp_kf_index < ds_list_size(tl.keyframe_list))
				{
					with (tl.keyframe_list[|mcp_kf_index])
						for (var v = 0; v < other.mcp_amount; v++)
							value[other.mcp_vid[v]] = other.mcp_old[v]
				}

				with (tl)
					tl_update_values()
			}
		}
	}
	else if (history_redo)
	{
		with (history_data)
		{
			var tl = save_id_find(mcp_tl_save_id);

			if (tl != null)
			{
				var kf;

				if (mcp_created)
				{
					// Recreated keyframe copies the timeline's current values
					// for unspecified fields (same caveat as tl_value_set redo)
					with (tl)
						kf = tl_keyframe_add(other.mcp_frame)

					mcp_kf_index = ds_list_find_index(tl.keyframe_list, kf)
				}
				else
					kf = tl.keyframe_list[|mcp_kf_index]

				for (var v = 0; v < mcp_amount; v++)
					kf.value[mcp_vid[v]] = mcp_new[v]

				with (tl)
					tl_update_values()
			}
		}
	}
	else
	{
		var tl = mcp_kf_tl;
		var kf = null;
		var kfindex = -1;

		for (var k = 0; k < ds_list_size(tl.keyframe_list); k++)
		{
			if (tl.keyframe_list[|k].position = mcp_kf_frame)
			{
				kf = tl.keyframe_list[|k]
				kfindex = k
				break
			}
		}

		var hobj = history_set(action_mcp_set_keyframe);

		with (hobj)
		{
			mcp_tl_save_id = save_id_get(tl)
			mcp_frame = other.mcp_kf_frame
			mcp_created = (kf = null)
			mcp_amount = other.mcp_kf_amount
			mcp_vid = []
			mcp_old = []
			mcp_new = []
		}

		if (kf = null)
		{
			with (tl)
				kf = tl_keyframe_add(other.mcp_kf_frame)

			kfindex = ds_list_find_index(tl.keyframe_list, kf)
		}

		hobj.mcp_kf_index = kfindex

		for (var v = 0; v < mcp_kf_amount; v++)
		{
			hobj.mcp_vid[v] = mcp_kf_vid[v]
			hobj.mcp_old[v] = kf.value[mcp_kf_vid[v]]
			kf.value[mcp_kf_vid[v]] = (is_real(mcp_kf_val[v]) || is_bool(mcp_kf_val[v])) ? tl_value_clamp(mcp_kf_vid[v], mcp_kf_val[v]) : mcp_kf_val[v]
			hobj.mcp_new[v] = kf.value[mcp_kf_vid[v]]
			mcp_kf_val[v] = kf.value[mcp_kf_vid[v]] // clamped echo for the response
		}

		mcp_result_created = hobj.mcp_created

		with (tl)
			tl_update_values()
	}

	// Refresh (all branches; mirrors tl_value_set + action_tl_keyframes_create).
	// tl_update_matrix only processes timelines flagged update_matrix, so flag
	// them all - one matrix pass is the safe superset.
	with (obj_timeline)
		update_matrix = true

	tl_update_length()
	tl_update_matrix()
	app_update_tl_edit()
}
