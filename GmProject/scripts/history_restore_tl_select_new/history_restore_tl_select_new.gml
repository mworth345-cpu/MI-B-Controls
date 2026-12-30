/// history_restore_tl_select_new()
/// @desc Restores the previously selected timelines and keyframes.

function history_restore_tl_select_new()
{
	tl_deselect_all()
	
	for (var t = 0; t < tl_sel_new_amount; t++)
	{
		// v84: a saved timeline/keyframe may no longer exist
		// (graph detach carrier merged away, Bake rebuilt the
		// list); with(null) / selecting id 0 is the fatal
		// "Invalid id 0" Brooks hit undoing a keyframe select.
		var restoretl = save_id_find(tl_sel_new_save_id[t]);
		if (!instance_exists(restoretl))
			continue
		with (restoretl)
		{
			tl_select()
			for (var k = 0; k < other.tl_sel_new_kf_amount[t]; k++)
			{
				var restorekfi = other.tl_sel_new_kf_index[t, k];
				if (restorekfi >= 0 && restorekfi < ds_list_size(keyframe_list))
					tl_keyframe_select(keyframe_list[|restorekfi])
			}
		}
	}
}
