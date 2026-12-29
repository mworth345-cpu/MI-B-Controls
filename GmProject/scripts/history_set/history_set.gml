/// history_set(script)
/// @arg script
/// @desc Registering history for a generic action.

function history_set(script)
{
	var hobj;
	
	history_pop()
	scene_edit_invalidate() // v74/v75
	history_push()
	
	log("Action", script_get_name(script))
	
	hobj = new_history(script)
	
	history[0] = hobj
	
	return hobj
}
