/// menu_add_timeline(timeline, root, level, menu)
/// @arg timeline
/// @arg root
/// @arg level
/// @arg menu
/// @desc Adds a new timeline to the dropdown menu.

function menu_add_timeline(tl, root, level, menu)
{
	if (tl = tl_edit && !menu.menu_include_tl_edit)
		return 0
	
	// v55 (Brooks): constraint cycles are allowed for every
	// constraint type. A controller may Copy Position the Body
	// while the Body Bend IK targets that controller (the
	// MICB/HCl/Vexel rig), and Copy Rotation/Scale/Bend,
	// Drivers and Look-at may form cycles too. Evaluation in
	// tl_update_matrix uses MICB-style two passes (v60):
	// authored + Bend IK first, constraints second, with the
	// shared evaluating stack as a safety net. A cycle
	// back-edge reads the pass 1 matrix instead of recursing,
	// so a cycle cannot crash, spin or amplify. Self is still hidden by
	// menu_include_tl_edit above except where a picker
	// explicitly includes it (Drivers).
	
	if (tl = null)
		list_item_add(text_get("timelinenone"), tl)
	else
	{
		var caption = "";
		
		if (menu_expose && tl.parent != app)
		{
			caption = root.display_name
			
			if (tl.part_of != null)
			{
				if (tl.part_of.parent != app)
				{
					if (tl.part_of.parent = root)
						caption += "/" + tl.part_of.display_name
					else
						caption += "/.../" + tl.part_of.display_name
				}
				else	
					caption = tl.part_of.display_name
			}
			else if (root != tl.parent)
				caption += "/.../" + tl.parent.display_name
		}
		
		list_item_add(string_remove_newline(tl.display_name), tl, caption)
		
		if (ds_list_size(tl.tree_list) && !menu_expose)
			list_item_add_action(list_item_last, string(tl) + "extend", menu_item_set_extend, tl.tree_extend, tl, null, "left", tl.tree_extend ? "tooltiptlcollapse" : "tooltiptlexpand", spr_chevron_ani)
	}
	
	if (!menu_expose)
		list_item_last.indent = max(0, level * 32)
	
	if (tl != null && !tl.tree_extend && !menu_expose)
		return 0
	
	if (tl = null)
		tl = app
	
	for (var t = 0; t < ds_list_size(tl.tree_list); t++)
		menu_add_timeline(tl.tree_list[|t], (tl = app) ? tl.tree_list[|t] : root, level + 1, menu)
}

/// copy_constraint_target_creates_cycle(owner, candidate)
/// @desc v23, kept v55 as a dependency query (no longer used
/// to block picking): true when candidate's transform depends
/// on owner, so owner copying candidate would form a cycle. Dependency closure
/// of candidate: itself, parent chain, part_of owner, and every
/// constraint target it follows (copy pos/rot/scale/bend, IK,
/// attractor). This covers self, descendants/child parts (their
/// parent chain reaches owner) and indirect cycles (A copies B,
/// so B must not copy A or A's children). Iterative with a visited
/// set, so pre-existing cycles in old projects cannot loop here.
function copy_constraint_target_creates_cycle(owner, candidate)
{
	if (owner = null || candidate = null)
		return false
	
	var queue = [];
	var visited = [];
	array_add(queue, candidate)
	
	for (var head = 0; head < array_length(queue); head++)
	{
		var node = queue[head];
		if (node = null || node = app || !instance_exists(node))
			continue
		if (node = owner)
			return true
		if (array_contains(visited, node))
			continue
		array_add(visited, node)
		
		if (node.parent != null && node.parent != app)
			array_add(queue, node.parent)
		if (node.part_of != null)
			array_add(queue, node.part_of)
		
		var deps = [];
		deps[0] = node.value[e_value.POS_TARGET]
		deps[1] = node.value[e_value.ROT_TARGET]
		deps[2] = node.value[e_value.SCALE_TARGET]
		deps[3] = node.value[e_value.BEND_TARGET]
		deps[4] = node.value[e_value.IK_TARGET]
		deps[5] = node.value[e_value.IK_TARGET_ANGLE]
		deps[6] = node.value[e_value.ATTRACTOR]
		deps[7] = node.value[e_value.BEND_IK_TARGET]
		deps[8] = node.value[e_value.DRIVER1_TARGET]
		deps[9] = node.value[e_value.DRIVER2_TARGET]
		deps[10] = node.value[e_value.DRIVER3_TARGET]
		deps[11] = node.value[e_value.DRIVER4_TARGET]
		deps[12] = node.value[e_value.DRIVER5_TARGET]
		deps[13] = node.value[e_value.LOOK_AT_TARGET]
		for (var d = 0; d < 14; d++)
			if (deps[d] != null && deps[d] != node)
				array_add(queue, deps[d])
	}
	
	return false
}
