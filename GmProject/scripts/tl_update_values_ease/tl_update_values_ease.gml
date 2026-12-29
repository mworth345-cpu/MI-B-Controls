/// tl_update_values_ease(valueid)
/// @arg valueid

function tl_update_values_ease(vid)
{
	var oldval, curval, nextval, val;
	oldval = value[vid]
	
	// Per-channel keyed flags (Channels button + graph mode):
	// if either segment end is unkeyed for this transform
	// channel, the channel interpolates between its own
	// nearest keyed keyframes instead, so a keyframe inserted
	// for another channel does not pin this curve. Legacy
	// keyframes are keyed everywhere and never take this path.
	// Seamless repeat keeps the stock path (wrap segments).
	var graphchannel = graph_curve_channel(vid);
	if (graphchannel >= 0 && !app.timeline_seamless_repeat &&
		((keyframe_current != null && !graph_curve_is_keyed(keyframe_current, graphchannel)) ||
		 (keyframe_next != null && keyframe_next != keyframe_current && !graph_curve_is_keyed(keyframe_next, graphchannel))))
	{
		var prevkf = null, nextkf = null;
		for (var k = 0; k < ds_list_size(keyframe_list); k++)
		{
			var kf = keyframe_list[|k];
			if (!graph_curve_is_keyed(kf, graphchannel) || !is_real(kf.value[vid]))
				continue
			if (kf.position <= app.timeline_marker)
				prevkf = kf
			else if (nextkf = null)
				nextkf = kf
		}
		if (prevkf != null && nextkf != null)
		{
			var t = (app.timeline_marker - prevkf.position) / max(1, nextkf.position - prevkf.position);
			if (graph_curve_is_custom(prevkf, graphchannel))
				val = graph_curve_eval_segment(prevkf, nextkf, vid, t)
			else
			{
				var trans = prevkf.value[e_value.TRANSITION];
				var prog;
				if (trans = "bezier" && is_real(prevkf.value[e_value.EASE_IN_X]) && is_real(prevkf.value[e_value.EASE_IN_Y]) && is_real(prevkf.value[e_value.EASE_OUT_X]) && is_real(prevkf.value[e_value.EASE_OUT_Y]))
					prog = ease_bezier_curve([0, 0], [prevkf.value[e_value.EASE_IN_X], prevkf.value[e_value.EASE_IN_Y]], [prevkf.value[e_value.EASE_OUT_X], prevkf.value[e_value.EASE_OUT_Y]], [1, 1], t)
				else
					prog = ease(is_string(trans) ? trans : "linear", t)
				val = tl_value_interpolate(vid, prog, prevkf.value[vid], nextkf.value[vid])
			}
		}
		else if (prevkf != null)
			val = prevkf.value[vid]
		else if (nextkf != null)
			val = nextkf.value[vid]
		else
			val = value_default[vid]
		if (oldval != val)
		{
			update_matrix = true
			value[vid] = val
		}
		return 0
	}
	
	if (keyframe_animate)
	{
		curval = keyframe_current_values[vid]
		nextval = keyframe_next_values[vid]
		
		// Per-channel graph curve (Option B): only this channel
		// solves its own absolute handles; every other channel
		// keeps the shared stock transition below. Checked
		// before the flat early-return so a flat channel with
		// raised handles can still overshoot.
		graphchannel = graph_curve_channel(vid);
		if (graphchannel >= 0 && graph_curve_is_custom(keyframe_current, graphchannel))
			val = graph_curve_eval_segment(keyframe_current, keyframe_next, vid, keyframe_progress)
		else
		{
			if ((oldval = curval) && (oldval = nextval))
				return 0
			
			val = tl_value_interpolate(vid, keyframe_progress_ease, curval, nextval)
		}
	}
	else if (keyframe_next)
		val = keyframe_next_values[vid]
	else
		val = value_default[vid]
	
	if (oldval != val)
	{
		update_matrix = true
		value[vid] = val
	}
}
