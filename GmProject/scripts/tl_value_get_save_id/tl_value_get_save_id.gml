/// tl_value_get_save_id(valueid, value)
/// @arg valueid
/// @arg value

function tl_value_get_save_id(vid, val)
{
	if (tl_value_is_texture(vid) && val = 0)
		return "none"
	
	// v22: constraint targets too (were saved as raw instance ids,
	// which neither reload nor MICB could resolve; save_id strings
	// match PATH_OBJ/IK_TARGET and the MICB project format)
	if (vid = e_value.PATH_OBJ || vid = e_value.ATTRACTOR || vid = e_value.IK_TARGET || vid = e_value.IK_TARGET_ANGLE || vid = e_value.POS_TARGET || vid = e_value.ROT_TARGET || vid = e_value.SCALE_TARGET || vid = e_value.BEND_TARGET || vid = e_value.BEND_IK_TARGET || vid = e_value.LOOK_AT_TARGET || vid = e_value.IK_CHAIN_TARGET || vid = e_value.IK_CHAIN_POLE_TARGET || driver_value_is_target(vid) || tl_value_is_texture(vid) || vid = e_value.SOUND_OBJ || vid = e_value.TEXT_FONT)
		return save_id_get(val)
	
	return val
}
