/// tl_value_set_done()

function tl_value_set_done()
{
	// Graph mode affected-channel keying, finishing pass.
	// Runs once per history entry (first drag frame / field
	// edit), after tl_value_set has keyed the channels that
	// actually changed:
	// - a keyframe this edit created may have split custom
	//   curves on untouched channels; restore those splits
	//   and unkey them, so moving X inside Y's segment adds
	//   no Y point and Y's curve is unchanged.
	// - an existing shared keyframe is keyed for every
	//   channel (legacy/stock), so moving X at Y's frame
	//   showed every other animated channel's point there.
	//   Prune the redundant ones (value exactly on the
	//   channel's own curve); affected channels and real
	//   peaks stay. Pruned flags are appended to this
	//   history entry, so undo rekeys them and redo unkeys.
	if (app.timeline_graph_show && history_data.script = tl_value_set && !history_data.graph_pruned)
	{
		history_data.graph_pruned = true
		for (var k = 0; k < history_data.kf_set_amount; k++)
		{
			var tl = save_id_find(history_data.kf_set_tl_save_id[k]);
			if (tl = null || history_data.kf_set_index[k] >= ds_list_size(tl.keyframe_list))
				continue
			var kf = tl.keyframe_list[|history_data.kf_set_index[k]];
			// Channels this edit actually changed
			var affected = array_create(12, false);
			for (var v = 0; v < history_data.par_set_amount; v++)
			{
				var chan = graph_curve_channel(history_data.value[v]);
				if (chan >= 0 && is_real(history_data.kf_set_old_value[k, v]) && is_real(history_data.kf_set_new_value[k, v]) &&
					abs(history_data.kf_set_new_value[k, v] - history_data.kf_set_old_value[k, v]) > snap_min)
					affected[chan] = true
			}
			var anyaffected = false;
			for (var ca = 0; ca < 12; ca++)
				if (affected[ca])
					anyaffected = true
			if (!anyaffected)
				continue // transition/non-transform edit: never prune or unkey as a side effect
			if (kf.created)
			{
				graph_curve_split_restore_channels(kf, affected)
				for (var c = 0; c < 12; c++)
				{
					if (!affected[c] && ds_list_size(tl.keyframe_list) > 1)
						kf.value[graph_curve_keyed_vid(c)] = 0
				}
			}
			else
			{
				var pruned = graph_curve_prune_redundant(tl, kf, affected);
				for (var pidx = 0; pidx < array_length(pruned); pidx += 2)
				{
					var slot = history_data.par_set_amount;
					history_data.value[slot] = pruned[pidx]
					for (var k2 = 0; k2 < history_data.kf_set_amount; k2++)
					{
						var otherkf = save_id_find(history_data.kf_set_tl_save_id[k2]).keyframe_list[|history_data.kf_set_index[k2]];
						history_data.kf_set_old_value[k2, slot] = (k2 = k) ? pruned[pidx + 1] : otherkf.value[pruned[pidx]]
						history_data.kf_set_new_value[k2, slot] = otherkf.value[pruned[pidx]]
					}
					history_data.par_set_amount++
				}
			}
		}
	}
	
	with (app)
		tl_update_matrix()
}
