/// tl_update_values_ease(valueid)
/// @arg valueid

function tl_update_values_ease(vid)
{
	var oldval, curval, nextval, val;
	oldval = value[vid]
	
	if (keyframe_animate)
	{
		curval = keyframe_current_values[vid]
		nextval = keyframe_next_values[vid]
		
		// Per-channel graph curve (Option B): only this channel
		// solves its own absolute handles; every other channel
		// keeps the shared stock transition below. Checked
		// before the flat early-return so a flat channel with
		// raised handles can still overshoot.
		var graphchannel = graph_curve_channel(vid);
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
