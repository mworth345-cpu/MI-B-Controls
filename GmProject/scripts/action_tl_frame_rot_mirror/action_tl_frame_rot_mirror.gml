/// action_tl_frame_rot_mirror()
/// @desc v22/v69: mirror rotation across the YZ plane
/// (left-right mirror): ROT_X is kept, ROT_Y and ROT_Z are
/// negated, and bend angles mirror the same way
/// (BEND_ANGLE_Y/Z negated). Applies to the edited timeline
/// AND its whole subtree (children and body parts), so
/// mirroring a character/root actually mirrors the pose
/// instead of only the root values, which are often 0 and
/// made the button look dead (Brooks 2026-12-29: UI worked,
/// mirror did not function). Registered as its own script
/// and passed to draw_button_icon as the click script, like
/// the copy/paste/reset cluster. One undo entry; selection
/// and keyframe selection are restored afterwards.

function action_tl_frame_rot_mirror()
{
	if (tl_edit = null)
		return 0
	
	var saved = mirror_subtree_select()
	
	tl_value_set_start(action_tl_frame_rot_mirror, false)
	tl_value_set(e_value.ROT_Y, -1, false, true)
	tl_value_set(e_value.ROT_Z, -1, false, true)
	tl_value_set(e_value.BEND_ANGLE_Y, -1, false, true)
	tl_value_set(e_value.BEND_ANGLE_Z, -1, false, true)
	tl_value_set_done()
	
	mirror_subtree_restore(saved)
}

/// mirror_in_subtree(tl)
/// @desc True when tl is tl_edit or below it, following both
/// the parent chain and part_of ownership.

function mirror_in_subtree(tl)
{
	var cur = tl
	var guard = 0
	while (cur != null && guard < 128)
	{
		if (cur = tl_edit)
			return true
		var nxt = cur.parent
		if (nxt = null)
			nxt = cur.part_of
		cur = nxt
		guard++
	}
	return false
}

/// mirror_subtree_select()
/// @desc Temporarily select tl_edit's subtree (and clear
/// keyframe selection so tl_value_set_start edits/creates
/// the marker keyframe on each), returning saved state.

function mirror_subtree_select()
{
	var tlsaved = []
	var kfsaved = []
	
	with (obj_timeline)
	{
		tlsaved[array_length(tlsaved)] = [id, selected, keyframe_select]
		if (mirror_in_subtree(id))
		{
			selected = true
			keyframe_select = null
		}
	}
	
	with (obj_keyframe)
	{
		if (selected)
		{
			kfsaved[array_length(kfsaved)] = id
			selected = false
		}
	}
	
	return [tlsaved, kfsaved]
}

/// mirror_subtree_restore(saved)

function mirror_subtree_restore(saved)
{
	var tlsaved = saved[0]
	var kfsaved = saved[1]
	
	for (var i = 0; i < array_length(tlsaved); i++)
	{
		var entry = tlsaved[i]
		if (instance_exists(entry[0]))
		{
			entry[0].selected = entry[1]
			entry[0].keyframe_select = entry[2]
		}
	}
	
	for (var i = 0; i < array_length(kfsaved); i++)
		if (instance_exists(kfsaved[i]))
			kfsaved[i].selected = true
}
