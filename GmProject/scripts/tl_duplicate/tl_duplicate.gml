/// tl_duplicate()
/// @desc Duplicates the given timeline and children. Returns the new one.

function tl_duplicate(is_child = false)
{
	copy = new_obj(obj_timeline)
	tl_copy(copy)
	
	with (copy)
	{
		root_copy = null
		copy = null
		glint_tex = other.glint_tex
		glint_tex.count++
		
		tl_update_scenery_part()
		
		// Set correct template
		if (temp != null)
		{
			if (temp.object_index = obj_template) // Template is in the library, 
			{
				if (part_of = null) // Add count for non-parts
					temp.count++
			}
			else if (temp = other.id) // Template is itself, update
				temp = id
			else if (temp.part_of != null) // Template is also a part, update to its copy
				temp = temp.copy
		}
		
		// Copy default values. v49: timeline-reference defaults
		// (constraint/driver/path/IK targets) are live instances,
		// not save ids, so tl_value_find_save_id returned null
		// for them and the duplicate silently lost the target
		// (its scale/position then changed on duplicate). Keep
		// the instance; the remap pass below points it at the
		// copy when the target is inside the duplicated tree.
		for (var v = 0; v < e_value.amount; v++)
		{
			var _def = other.value_default[v];
			if (tl_duplicate_ref_value(v) && is_real(_def) && instance_exists(_def) && _def.object_index = obj_timeline)
				value_default[v] = _def
			else
				value_default[v] = tl_value_find_save_id(v, null, _def)
		}
		
		// Copy keyframes
		for (var k = 0; k < ds_list_size(other.keyframe_list); k++)
		{
			var oldkf, newkf;
			oldkf = other.keyframe_list[|k]
			newkf = new_obj(obj_keyframe)
			newkf.position = oldkf.position
			newkf.timeline = id
			newkf.selected = false
			newkf.sound_play_index = null
			for (var v = 0; v < e_value.amount; v++)
				newkf.value[v] = oldkf.value[v]
			ds_list_add(keyframe_list, newkf)
		}
		
		// Copy tree structure
		for (var t = 0; t < ds_list_size(other.tree_list); t++)
		{
			with (other.tree_list[|t])
				ds_list_add(other.tree_list, tl_duplicate(true))
			tree_list[|t].parent = id
		}
		
		// Copy body part references
		if (other.part_list != null)
		{
			part_list = ds_list_create()
			for (var p = 0; p < ds_list_size(other.part_list); p++)
			{
				var pcopy = other.part_list[|p].copy;
				ds_list_add(part_list, pcopy)
				pcopy.part_of = id
			}
		}
		
		if (other.pattern_type != "" && other.pattern_base_color != null)
		{
			pattern_type = other.pattern_type
			pattern_base_color = other.pattern_base_color
			pattern_pattern_list = array_copy_1d(other.pattern_pattern_list)
			pattern_color_list = array_copy_1d(other.pattern_color_list)
			array_add(pattern_update, id)
		}
		
		// v49: point references inside the duplicated tree at
		// the copies, not the originals (see remap below). Only
		// the root call does this, once every copy exists.
		if (!is_child)
			tl_duplicate_remap_refs(id)
		
		// Update
		tl_update()
		tl_update_values()
		
		return id
	}
}

/// tl_duplicate_ref_value(vid)
/// @desc v49: values that hold a timeline reference (constraint,
/// driver, path and IK targets). Only these are remapped on
/// duplicate; numeric values must never be treated as instances.
function tl_duplicate_ref_value(vid)
{
	return (vid = e_value.PATH_OBJ || vid = e_value.ATTRACTOR ||
		vid = e_value.IK_TARGET || vid = e_value.IK_TARGET_ANGLE ||
		vid = e_value.POS_TARGET || vid = e_value.ROT_TARGET ||
		vid = e_value.SCALE_TARGET || vid = e_value.BEND_TARGET ||
		vid = e_value.BEND_IK_TARGET || vid = e_value.LOOK_AT_TARGET ||
		vid = e_value.IK_CHAIN_TARGET || vid = e_value.IK_CHAIN_POLE_TARGET ||
		driver_value_is_target(vid))
}

/// tl_duplicate_remap_one(val)
/// @desc v49: if val is a timeline that was just duplicated
/// (its copy pointer is set by tl_duplicate and cleared for
/// every timeline at the start of action_tl_duplicate), return
/// the copy; otherwise return val unchanged. References to
/// timelines outside the duplicated tree keep pointing at the
/// original, exactly as before.
function tl_duplicate_remap_one(val)
{
	if (is_real(val) && instance_exists(val) && val.object_index = obj_timeline && val.copy != null && val.copy != val)
		return val.copy
	return val
}

/// tl_duplicate_remap_refs(tl)
/// @desc v49 (Brooks: duplicating something scales it): keyframe
/// values were copied raw, so a Copy Scale / driver / IK target
/// inside the duplicated tree still pointed at the ORIGINAL.
/// A part copy-scaling from its (scaled) root then got the
/// root scale twice, once from its new parent and once from
/// the original target, and a self-driver read the original's
/// evaluated scale and applied its offset again. Remap every
/// reference in the copy tree (defaults, live values and
/// keyframes) to the matching copy. Idempotent: a copy's own
/// copy pointer is null, so a second pass changes nothing.
function tl_duplicate_remap_refs(tl)
{
	with (tl)
	{
		for (var v = 0; v < e_value.amount; v++)
		{
			if (!tl_duplicate_ref_value(v))
				continue
			value_default[v] = tl_duplicate_remap_one(value_default[v])
			value[v] = tl_duplicate_remap_one(value[v])
			for (var k = 0; k < ds_list_size(keyframe_list); k++)
				keyframe_list[|k].value[v] = tl_duplicate_remap_one(keyframe_list[|k].value[v])
		}
		update_matrix = true
		
		for (var t = 0; t < ds_list_size(tree_list); t++)
			tl_duplicate_remap_refs(tree_list[|t])
		
		if (part_list != null)
			for (var p = 0; p < ds_list_size(part_list); p++)
				tl_duplicate_remap_refs(part_list[|p])
	}
}
