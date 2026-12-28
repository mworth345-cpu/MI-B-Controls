/// project_load_start(filename)
/// @arg filename
/// @desc Checks whether the format is correct

function project_load_start(fn)
{
	// Decode JSON
	var map = json_load(fn);
	if (!ds_map_valid(map))
	{
		log("Could not parse JSON file", fn)
		error("errorfilecorrupted")
		return null
	}
	
	// File format
	if (!is_real(map[?"format"]))
	{
		log("Missing parameter \"format\"")
		error("errorfilecorrupted")
		ds_map_destroy(map)
		return null
	}
	
	load_format = map[?"format"];
	
	// Format too new (e.g. HCl 35, Vexel 45 vs our 34): forced
	// compatibility -- open anyway instead of refusing. Unknown
	// value names are ignored by project_load_values and every
	// load_format check is a >= / < threshold, so a newer file
	// takes the newest known path; features this build does not
	// know may break, and saving writes format 34, dropping them.
	if (load_format > project_format)
	{
		log("Newer project format, forced compatibility enabled", load_format, "this build", project_format)
		toast_new(e_toast.WARNING, text_get("alertforcedcompatibility", string(load_format), string(project_format)))
	}
	
	// Check format too old
	else if (load_format < e_project.FORMAT_110_PRE_1)
	{
		log("Invalid format", load_format)
		error("errorfilecorrupted")
		ds_map_destroy(map)
		return null
	}
	
	log("load_format", load_format)
	
	return map
}
