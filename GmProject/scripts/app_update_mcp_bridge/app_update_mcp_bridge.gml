/// mcp_bridge_startup()
/// @desc MCP bridge: while setting_mcp_bridge is on (default off, Settings ->
/// Program), polls the "mcp_bridge" folder in the user directory (about once a
/// second) for command files written by MCP tools, performs them and writes
/// result files:
///   Command: command_<id>.json  {"id": "...", "type": "ping", ...}
///   Result:  result_<id>.json   {"id": "...", "ok": true, "message": "...", "data": {...}}
/// The command file is deleted once answered. The request/response JSON shapes
/// are transport-independent (a future socket transport must produce/consume
/// identical objects); all payload emission lives in mcp_bridge_write_result()
/// because the json_save_* writer is global and not re-entrant, so handlers
/// compute first, stash payload in the mcp_result_*/staging vars below, and
/// the writer emits the whole object once.
/// Commands: ping, get_scene_info, screenshot, import_model, open_project,
/// reload_project, save_project, set_keyframe, create_object.

function mcp_bridge_startup()
{
	mcp_bridge_next = 0

	// Result payload staging (set by handlers, read by the result writer)
	mcp_result_data = "" // "" = no data, otherwise a tag naming the data shape
	mcp_result_message = ""
	mcp_result_path = ""
	mcp_result_view = ""
	mcp_result_width = 0
	mcp_result_height = 0
	mcp_result_keyframes = true
	mcp_result_created = false
	mcp_result_tl = null
	mcp_result_timeline_id = ""

	// set_keyframe staging (read by action_mcp_set_keyframe)
	mcp_kf_tl = null
	mcp_kf_frame = 0
	mcp_kf_vid = []
	mcp_kf_val = []
	mcp_kf_amount = 0

	// create_object staging (read by action_mcp_create_object)
	mcp_create_type = e_tl_type.CAMERA
	mcp_create_name = ""
	mcp_create_parent = null
	mcp_create_model = "human"
	mcp_create_path = ""
}

/// app_update_mcp_bridge()
/// @desc Watcher, called from app_event_step. Bridge off = command files wait
/// untouched.

function app_update_mcp_bridge()
{
	if (!setting_mcp_bridge)
		return 0

	if (current_time < mcp_bridge_next)
		return 0

	mcp_bridge_next = current_time + 1000

	var dir = user_directory_get() + "mcp_bridge/";

	if (!directory_exists_lib(dir))
	{
		directory_create_lib(dir)
		return 0
	}

	var files = file_find(dir, ".json");

	for (var i = 0; i < array_length(files); i++)
	{
		// Only command files are processed, results and other files are left alone
		if (string_pos("command_", filename_name(files[i])) = 1)
		{
			idle_cap_wake_until = current_time + 1500 // v10: bridge activity wakes idle frame cap (screenshot surface stays fresh)
			mcp_bridge_handle_command(files[i])
		}
	}
}

/// mcp_bridge_id_valid(cmdid)
/// @arg cmdid
/// @desc IDs end up in the result filename, so only [A-Za-z0-9_-]+ is accepted.

function mcp_bridge_id_valid(cmdid)
{
	if (!is_string(cmdid) || cmdid = "")
		return false

	for (var i = 0; i < string_length(cmdid); i++)
	{
		var cord = ord(string_char_at(cmdid, i + 1))

		if (!((cord >= 48 && cord <= 57) || // 0-9
			  (cord >= 65 && cord <= 90) || // A-Z
			  (cord >= 97 && cord <= 122) || // a-z
			  cord = 95 || cord = 45)) // _ -
			return false
	}

	return true
}

/// mcp_bridge_handle_command(filename)
/// @arg filename
/// @desc Reads one bridge command file, performs it and writes the result file.
/// Defensive by design: a malformed command is answered with ok = false (when an
/// ID could be determined) and removed, it must never crash the app.

function mcp_bridge_handle_command(fn)
{
	var dir = user_directory_get() + "mcp_bridge/";
	var map = json_load(fn);
	var cmdid = "";
	var type = "";

	mcp_result_data = ""

	if (ds_map_valid(map))
	{
		cmdid = value_get_string(map[?"id"], "")
		type = value_get_string(map[?"type"], "")
	}

	// Fall back to the ID embedded in the file name (command_<id>.json)
	if (!mcp_bridge_id_valid(cmdid))
		cmdid = string_replace(string_replace(filename_name(fn), "command_", ""), ".json", "")
	if (!mcp_bridge_id_valid(cmdid))
		cmdid = "unknown"

	var ok = false;
	var message = "";

	// Each handler returns ok, sets mcp_result_message and, on success,
	// mcp_result_data + payload vars. A matching type implies map is valid.
	if (type = "ping")
		{ ok = mcp_cmd_ping(map); message = mcp_result_message }
	else if (type = "get_scene_info")
		{ ok = mcp_cmd_scene_info(map); message = mcp_result_message }
	else if (type = "screenshot")
		{ ok = mcp_cmd_screenshot(map); message = mcp_result_message }
	else if (type = "import_model")
		{ ok = mcp_cmd_import_model(map); message = mcp_result_message }
	else if (type = "open_project")
		{ ok = mcp_cmd_open_project(map); message = mcp_result_message }
	else if (type = "reload_project")
		{ ok = mcp_cmd_reload_project(map); message = mcp_result_message }
	else if (type = "save_project")
		{ ok = mcp_cmd_save_project(map); message = mcp_result_message }
	else if (type = "set_keyframe")
		{ ok = mcp_cmd_set_keyframe(map); message = mcp_result_message }
	else if (type = "create_object")
		{ ok = mcp_cmd_create_object(map); message = mcp_result_message }
	else if (type = "get_environment" || type = "get_render" || type = "get_project" || type = "get_preferences" || type = "get_export")
		{ ok = mcp_cmd_get_values(map, string_replace(type, "get_", "")); message = mcp_result_message }
	else if (type = "set_environment" || type = "set_render" || type = "set_project" || type = "set_preferences" || type = "set_export")
		{ ok = mcp_cmd_set_values(map, string_replace(type, "set_", "")); message = mcp_result_message }
	else if (type = "new_project")
		{ ok = mcp_cmd_new_project(map); message = mcp_result_message }
	else if (type = "delete_timeline")
		{ ok = mcp_cmd_timeline_op(map, "delete"); message = mcp_result_message }
	else if (type = "duplicate_timeline")
		{ ok = mcp_cmd_timeline_op(map, "duplicate"); message = mcp_result_message }
	else if (type = "select_timeline")
		{ ok = mcp_cmd_timeline_op(map, "select"); message = mcp_result_message }
	else if (type = "set_timeline_property")
		{ ok = mcp_cmd_timeline_op(map, "set_property"); message = mcp_result_message }
	else if (type = "get_timeline_properties")
		{ ok = mcp_cmd_properties(map); message = mcp_result_message }
	else if (type = "get_keyframes")
		{ ok = mcp_cmd_keyframe_op(map, "list"); message = mcp_result_message }
	else if (type = "delete_keyframe")
		{ ok = mcp_cmd_keyframe_op(map, "delete"); message = mcp_result_message }
	else if (type = "move_keyframe")
		{ ok = mcp_cmd_keyframe_op(map, "move"); message = mcp_result_message }
	else
		message = "Unknown command type: " + type

	// Nested maps/lists are destroyed by the handlers that read them;
	// destroying the top map does not destroy those.
	if (ds_map_valid(map))
		ds_map_destroy(map)

	mcp_bridge_write_result(dir + "result_" + cmdid + ".json", cmdid, ok, message)

	file_delete_lib(fn)

	log("MCP bridge", type, message)
}

/// mcp_bridge_write_result(filename, cmdid, ok, message)
/// @arg filename
/// @arg cmdid
/// @arg ok
/// @arg message
/// @desc The one place result JSON is emitted (see header note). data is only
/// present on success, shaped by the mcp_result_data tag.

function mcp_bridge_write_result(fn, cmdid, ok, message)
{
	json_save_start(fn)
	json_save_object_start()
	json_save_var("id", json_string_encode(cmdid))
	json_save_var_bool("ok", ok)
	json_save_var("message", json_string_encode(message))

	if (ok && mcp_result_data != "")
	{
		json_save_object_start("data")

		if (mcp_result_data = "ping")
		{
			json_save_var("version", json_string_encode(mineimator_version_full))
			json_save_var("project_file", json_string_encode(project_file))
			json_save_var("project_name", json_string_encode(project_name))
			json_save_var_bool("project_changed", project_changed)
			json_save_var("protocol", 1)
			json_save_var("transport", json_string_encode("file"))
		}
		else if (mcp_result_data = "scene")
		{
			json_save_var("project_file", json_string_encode(project_file))
			json_save_var("project_name", json_string_encode(project_name))
			json_save_var_bool("project_changed", project_changed)
			json_save_var("timeline_marker", timeline_marker)
			json_save_var("timeline_length", timeline_length)
			json_save_var("project_tempo", project_tempo)
			json_save_var("camera_save_id", json_string_encode(save_id_get(timeline_camera)))

			json_save_array_start("timelines")
			for (var i = 0; i < ds_list_size(project_timeline_list); i++)
			{
				var tl = project_timeline_list[|i];

				json_save_object_start()
				json_save_var("save_id", json_string_encode(tl.save_id))
				json_save_var("name", json_string_encode(tl.name))
				json_save_var("display_name", json_string_encode(tl.display_name))
				json_save_var("type", json_string_encode(tl_type_name_list[|tl.type]))
				json_save_var("type_id", tl.type)
				json_save_var("parent_save_id", json_string_encode(save_id_get(tl.parent)))
				json_save_var("part_of_save_id", json_string_encode(save_id_get(tl.part_of)))
				json_save_var_bool("hide", tl.hide)
				json_save_var_bool("lock", tl.lock)
				json_save_var_bool("selected", tl.selected)
				json_save_var("keyframe_count", ds_list_size(tl.keyframe_list))

				if (mcp_result_keyframes)
				{
					json_save_array_start("keyframe_positions")
					for (var k = 0; k < ds_list_size(tl.keyframe_list); k++)
						json_save_array_value(tl.keyframe_list[|k].position)
					json_save_array_done()
				}

				json_save_object_done()
			}
			json_save_array_done()
		}
		else if (mcp_result_data = "screenshot")
		{
			json_save_var("path", json_string_encode(mcp_result_path))
			json_save_var("view", json_string_encode(mcp_result_view))
			json_save_var("width", mcp_result_width)
			json_save_var("height", mcp_result_height)
		}
		else if (mcp_result_data = "project")
		{
			json_save_var("project_file", json_string_encode(project_file))
			json_save_var("project_name", json_string_encode(project_name))
		}
		else if (mcp_result_data = "keyframe")
		{
			json_save_var("timeline_id", json_string_encode(mcp_result_timeline_id))
			json_save_var("frame", mcp_kf_frame)
			json_save_var_bool("created", mcp_result_created)

			// Clamped values actually applied, staged by the handler/action
			json_save_object_start("values")
			for (var v = 0; v < mcp_kf_amount; v++)
			{
				var vval = mcp_kf_val[v];
				if (is_string(vval))
					json_save_var(value_name_list[|mcp_kf_vid[v]], json_string_encode(vval))
				else if (is_real(vval) || is_bool(vval))
					json_save_var(value_name_list[|mcp_kf_vid[v]], vval)
				else
					json_save_var(value_name_list[|mcp_kf_vid[v]], json_string_encode(save_id_get(vval)))
			}
			json_save_object_done()
		}
		else if (mcp_result_data = "create")
		{
			json_save_var("save_id", json_string_encode(mcp_result_tl.save_id))
			json_save_var("object_type", json_string_encode(tl_type_name_list[|mcp_result_tl.type]))
			json_save_var("name", json_string_encode(mcp_result_tl.name))
			json_save_var("display_name", json_string_encode(mcp_result_tl.display_name))

			// Body parts (character/model): flat list so clients can pose
			// immediately without a scene-info round trip.
			json_save_array_start("parts")
			for (var i = 0; i < ds_list_size(project_timeline_list); i++)
			{
				var ptl = project_timeline_list[|i];

				if (ptl.part_of = null)
					continue

				// Walk up to the root part owner
				var root = ptl.part_of;
				while (root.part_of != null)
					root = root.part_of

				if (root != mcp_result_tl)
					continue

				json_save_object_start()
				json_save_var("save_id", json_string_encode(ptl.save_id))
				json_save_var("name", json_string_encode(ptl.name))
				json_save_var("display_name", json_string_encode(ptl.display_name))
				json_save_var("parent_save_id", json_string_encode(save_id_get(ptl.parent)))
				json_save_object_done()
			}
			json_save_array_done()
		}
		else if (mcp_result_data = "environment")
			mcp_write_environment()
		else if (mcp_result_data = "render")
			mcp_write_render()
		else if (mcp_result_data = "project")
			mcp_write_project()
		else if (mcp_result_data = "preferences")
			mcp_write_preferences()
		else if (mcp_result_data = "export")
			mcp_write_export()
		else if (mcp_result_data = "properties")
			mcp_write_properties()
		else if (mcp_result_data = "keyframes")
			mcp_write_keyframes()

		json_save_object_done()
	}

	json_save_object_done()
	json_save_done()
}

/// mcp_cmd_ping(map)
/// @arg map

function mcp_cmd_ping(map)
{
	mcp_result_data = "ping"
	mcp_result_message = "pong"
	return true
}

/// mcp_cmd_scene_info(map)
/// @arg map
/// @desc Optional "keyframes": false omits keyframe positions (huge scenes).

function mcp_cmd_scene_info(map)
{
	mcp_result_keyframes = !(ds_map_valid(map) && map[?"keyframes"] = false)
	mcp_result_data = "scene"
	mcp_result_message = "Scene info"
	return true
}

/// mcp_cmd_screenshot(map)
/// @arg map
/// @desc {"path": "/abs/shot.png", "view": "main"|"second"} - saves the view's
/// last drawn surface (gizmos baked in when shown). Path return only, no
/// inline image data.

function mcp_cmd_screenshot(map)
{
	var path = value_get_string(map[?"path"], "");
	var viewname = value_get_string(map[?"view"], "main");
	var viewobj = (viewname = "second" ? view_second : view_main);

	if (path = "" || filename_ext(path) != ".png")
	{
		mcp_result_message = "Screenshot path must end in .png: " + path
		return false
	}

	if (viewname != "main" && viewname != "second")
	{
		mcp_result_message = "Unknown view: " + viewname
		return false
	}

	if (!viewobj.show || viewobj.surface = null || !surface_exists(viewobj.surface))
	{
		mcp_result_message = "View has no rendered surface yet: " + viewname
		return false
	}

	// v10: saves the internal-resolution surface as-is (smaller than the
	// panel when viewport resolution scale <100%); size is reported below.
	mcp_result_width = surface_get_width(viewobj.surface)
	mcp_result_height = surface_get_height(viewobj.surface)
	surface_save_lib(viewobj.surface, path)

	if (!file_exists_lib(path))
	{
		mcp_result_message = "Screenshot failed to write: " + path
		return false
	}

	mcp_result_data = "screenshot"
	mcp_result_path = path
	mcp_result_view = viewname
	mcp_result_message = "Screenshot saved: " + path
	return true
}

/// mcp_cmd_import_model(map)
/// @arg map

function mcp_cmd_import_model(map)
{
	var path = value_get_string(map[?"path"], "");

	if (path = "" || !file_exists_lib(path))
	{
		mcp_result_message = "Model file not found: " + path
		return false
	}

	if (filename_ext(path) != ".mimodel")
	{
		mcp_result_message = "Not a .mimodel file: " + path
		return false
	}

	// Duplicate filename would make new_res() pop a modal replace
	// question, hanging the client; refuse instead (rename the file or
	// replace it in the UI).
	var duplicate = false
	with (obj_resource)
	{
		if (id.type = e_res_type.MODEL && filename = filename_name(path))
		{
			duplicate = true
			break
		}
	}
	if (duplicate)
	{
		mcp_result_message = "A model resource with this filename is already in the project: " + filename_name(path)
		return false
	}

	// The same import path used when a .mimodel is opened as an asset;
	// registers its own history.
	action_res_model_load(path)
	mcp_result_message = "Imported model into the library: " + filename_name(path)
	return true
}

/// mcp_cmd_open_project(map)
/// @arg map
/// @desc {"path": "/abs/x.miproject", "force": false} - refuses to discard
/// unsaved changes unless force is true (no modal prompt, it would hang a
/// client).

function mcp_cmd_open_project(map)
{
	var path = value_get_string(map[?"path"], "");
	var force = (map[?"force"] = true);

	if (path = "" || !file_exists_lib(path))
	{
		mcp_result_message = "Project file not found: " + path
		return false
	}

	if (filename_ext(path) != ".miproject")
	{
		mcp_result_message = "Not a .miproject file: " + path
		return false
	}

	if (project_changed && !force)
	{
		mcp_result_message = "Project has unsaved changes, open refused (use force)"
		return false
	}

	if (!project_load(path))
	{
		mcp_result_message = "Project failed to load: " + path
		return false
	}

	window_state = "" // Enter the editor, as draw_recent does after load;
	                  // otherwise views never draw and save resets the project
	mcp_result_data = "project"
	mcp_result_message = "Opened project: " + filename_name(path)
	return true
}

/// mcp_cmd_reload_project(map)
/// @arg map
/// @desc Legacy stricter semantics: only the currently open project may be
/// reloaded, and only with no unsaved changes.

function mcp_cmd_reload_project(map)
{
	var path = value_get_string(map[?"path"], "");

	if (path = "" || !file_exists_lib(path))
	{
		mcp_result_message = "Project file not found: " + path
		return false
	}

	if (project_file = "" || string_lower(string_replace_all(path, "\\", "/")) != string_lower(string_replace_all(project_file, "\\", "/")))
	{
		mcp_result_message = "Only the currently open project can be reloaded"
		return false
	}

	if (project_changed)
	{
		mcp_result_message = "Project has unsaved changes, reload refused"
		return false
	}

	if (!project_load(path))
	{
		mcp_result_message = "Project failed to load: " + path
		return false
	}

	window_state = ""
	mcp_result_data = "project"
	mcp_result_message = "Reloaded project: " + filename_name(path)
	return true
}

/// mcp_cmd_save_project(map)
/// @arg map
/// @desc Saves the open project in place. Save-as is deliberately not faked:
/// project_save(fn) does not update project_file/folder/name, so an optional
/// "path" is only accepted when it names the open project.

function mcp_cmd_save_project(map)
{
	var path = value_get_string(map[?"path"], "");

	if (project_file = "")
	{
		mcp_result_message = "Project has never been saved, no project_file"
		return false
	}

	if (path != "" && string_lower(string_replace_all(path, "\\", "/")) != string_lower(string_replace_all(project_file, "\\", "/")))
	{
		mcp_result_message = "save_project only saves the open project; save-as is not supported"
		return false
	}

	var savedfile = project_file
	project_save()

	if (project_changed)
	{
		mcp_result_message = "Save did not clear project_changed: " + project_file
		return false
	}

	mcp_result_data = "project"
	mcp_result_message = "Saved project: " + filename_name(savedfile)
	return true
}

/// mcp_value_allowed(valueid)
/// @arg valueid
/// @desc set_keyframe only accepts numeric/bool e_value entries. The app's own
/// predicates classify colors/strings/textures/objects; ATTRACTOR (object ref),
/// ITEM_NAME (string) and the two fog object colors slip past them, and
/// BEND_ANGLE_LEGACY is the old bend slot (clients use BEND_ANGLE_X/Y/Z).

function mcp_value_allowed(vid)
{
	return !(tl_value_is_color(vid) || tl_value_is_string(vid) ||
			 tl_value_is_texture(vid) || tl_value_is_obj(vid) ||
			 vid = e_value.BEND_ANGLE_LEGACY || vid = e_value.ATTRACTOR ||
			 vid = e_value.ITEM_NAME ||
			 vid = e_value.BG_FOG_CUSTOM_OBJECT_COLOR ||
			 vid = e_value.BG_FOG_OBJECT_COLOR)
}

/// mcp_cmd_set_keyframe(map)
/// @arg map
/// @desc {"timeline_id": "<save_id>", "frame": 24,
/// "values": {"POS_X": 1.5, "VISIBLE": true}, "move_marker": false}
/// Merges into the keyframe at frame, or creates one there. Everything is
/// validated before any mutation, so a bad command changes nothing.

function mcp_cmd_set_keyframe(map)
{
	var tlid = value_get_string(map[?"timeline_id"], "");
	var tl = save_id_find(tlid);
	var values = map[?"values"];

	if (tl = null || tl.object_index != obj_timeline)
	{
		mcp_result_message = "Timeline not found: " + tlid
		if (ds_map_valid(values))
			ds_map_destroy(values)
		return false
	}

	var frame = map[?"frame"];

	if (!is_real(frame) || frame < 0 || frame != round(frame))
	{
		mcp_result_message = "frame must be a non-negative integer"
		if (ds_map_valid(values))
			ds_map_destroy(values)
		return false
	}

	if (!ds_map_valid(values) || ds_map_size(values) = 0)
	{
		mcp_result_message = "values must be a non-empty object"
		if (ds_map_valid(values))
			ds_map_destroy(values)
		return false
	}

	// Stage name/value pairs; any bad entry rejects the whole command.
	mcp_kf_amount = 0
	var key = ds_map_find_first(values);

	while (!is_undefined(key))
	{
		var vid = ds_list_find_index(value_name_list, key);

		// "BEND_ANGLE" is the legacy slot's list name, never settable
		if (key = "BEND_ANGLE" || vid < 0)
		{
			mcp_result_message = "Unknown value name: " + key
			ds_map_destroy(values)
			return false
		}

		if (vid = e_value.BEND_ANGLE_LEGACY)
		{
			mcp_result_message = "Legacy bend slot is not settable: " + key
			ds_map_destroy(values)
			return false
		}

		var val = values[?key];

		// Per-type conversion/validation: colors accept "#RRGGBB" or a
		// color number; strings must be strings; textures accept a file
		// path (loaded/reused as a resource) or "" for none; object refs
		// accept a timeline/resource save_id or "" for none.
		if (tl_value_is_color(vid))
		{
			if (is_string(val))
				val = hex_to_color(val)
			if (!is_real(val))
			{
				mcp_result_message = "Color value must be \"#RRGGBB\" or a number: " + key
				ds_map_destroy(values)
				return false
			}
		}
		else if (tl_value_is_string(vid) || vid = e_value.ITEM_NAME)
		{
			if (!is_string(val))
			{
				mcp_result_message = "Value must be a string: " + key
				ds_map_destroy(values)
				return false
			}
		}
		else if (tl_value_is_texture(vid))
		{
			if (!is_string(val))
			{
				mcp_result_message = "Texture value must be a file path or \"\": " + key
				ds_map_destroy(values)
				return false
			}
			if (val = "")
				val = null
			else if (!file_exists_lib(val))
			{
				mcp_result_message = "Texture file not found: " + val
				ds_map_destroy(values)
				return false
			}
			else
			{
				val = mcp_load_resource(val, e_res_type.TEXTURE)
				if (val = null)
				{
					mcp_result_message = "Texture filename already in project with different content; rename file: " + key
					ds_map_destroy(values)
					return false
				}
			}
		}
		else if (tl_value_is_obj(vid) || vid = e_value.ATTRACTOR)
		{
			if (!is_string(val))
			{
				mcp_result_message = "Object value must be a save_id or \"\": " + key
				ds_map_destroy(values)
				return false
			}
			if (val = "")
				val = null
			else
			{
				var objref = save_id_find(val);
				if (objref = null)
				{
					mcp_result_message = "Object save_id not found: " + val
					ds_map_destroy(values)
					return false
				}
				val = objref
			}
		}
		else if (!is_real(val) && !is_bool(val))
		{
			mcp_result_message = "Value must be a number or bool: " + key
			ds_map_destroy(values)
			return false
		}

		mcp_kf_vid[mcp_kf_amount] = vid
		mcp_kf_val[mcp_kf_amount] = val
		mcp_kf_amount++

		key = ds_map_find_next(values, key)
	}

	mcp_kf_tl = tl
	mcp_kf_frame = frame
	mcp_result_timeline_id = tlid

	// History + mutation + refresh; also rewrites mcp_kf_val with clamped
	// values and sets mcp_result_created.
	action_mcp_set_keyframe()

	if (map[?"move_marker"] = true)
		timeline_marker = frame

	ds_map_destroy(values)

	mcp_result_data = "keyframe"
	mcp_result_message = "Keyframe set at frame " + string(frame)
	return true
}

/// mcp_cmd_create_object(map)
/// @arg map
/// @desc {"object_type": "camera"|"spotlight"|"pointlight"|"folder"|
/// "character", "name": "optional", "parent_id": "optional save_id",
/// "model": "character model name, default human (Steve)"} - parent_id may
/// be omitted, "" or "root" for the timeline root. No place mode, no
/// selection change (unlike the workbench route). Character results include
/// a flat "parts" array (body-part save_ids) for posing via set_keyframe.

function mcp_cmd_create_object(map)
{
	var typename = value_get_string(map[?"object_type"], "");
	var tltype;

	if (typename = "camera")
		tltype = e_tl_type.CAMERA
	else if (typename = "spotlight")
		tltype = e_tl_type.SPOT_LIGHT
	else if (typename = "pointlight")
		tltype = e_tl_type.POINT_LIGHT
	else if (typename = "folder")
		tltype = e_tl_type.FOLDER
	else if (typename = "character")
		tltype = e_tl_type.CHARACTER
	else if (typename = "special_block")
		tltype = e_tl_type.SPECIAL_BLOCK
	else if (typename = "bodypart")
		tltype = e_tl_type.BODYPART
	else if (typename = "block")
		tltype = e_tl_type.BLOCK
	else if (typename = "item")
		tltype = e_tl_type.ITEM
	else if (typename = "cube")
		tltype = e_tl_type.CUBE
	else if (typename = "cone")
		tltype = e_tl_type.CONE
	else if (typename = "cylinder")
		tltype = e_tl_type.CYLINDER
	else if (typename = "sphere")
		tltype = e_tl_type.SPHERE
	else if (typename = "surface")
		tltype = e_tl_type.SURFACE
	else if (typename = "text")
		tltype = e_tl_type.TEXT
	else if (typename = "particle_spawner")
		tltype = e_tl_type.PARTICLE_SPAWNER
	else if (typename = "scenery")
		tltype = e_tl_type.SCENERY
	else if (typename = "model")
		tltype = e_tl_type.MODEL
	else if (typename = "background")
		tltype = e_tl_type.BACKGROUND
	else if (typename = "audio")
		tltype = e_tl_type.AUDIO
	else if (typename = "path")
		tltype = e_tl_type.PATH
	else
	{
		mcp_result_message = "Unknown object_type: " + typename
		return false
	}

	// "model" doubles as variant name: character/special_block/bodypart
	// model name, block name, or item name. "path" is a file for
	// scenery (.schematic) / model (.mimodel).
	var modelname = value_get_string(map[?"model"], "");
	if (modelname = "")
		modelname = (tltype = e_tl_type.BLOCK ? "grass_block" : "human")
	mcp_create_path = value_get_string(map[?"path"], "");

	if ((tltype = e_tl_type.CHARACTER || tltype = e_tl_type.SPECIAL_BLOCK || tltype = e_tl_type.BODYPART) && is_undefined(mc_assets.model_name_map[?modelname]))
	{
		mcp_result_message = "Unknown model: " + modelname
		return false
	}

	if (tltype = e_tl_type.BLOCK && is_undefined(mc_assets.block_name_map[?modelname]))
	{
		mcp_result_message = "Unknown block: " + modelname + " (pass block name in \"model\", default grass_block)"
		return false
	}

	if ((tltype = e_tl_type.SCENERY || tltype = e_tl_type.MODEL) && (mcp_create_path = "" || !file_exists_lib(mcp_create_path)))
	{
		mcp_result_message = typename + " needs an existing file in \"path\": " + mcp_create_path
		return false
	}

	var parentid = value_get_string(map[?"parent_id"], "");
	var parent = null;

	if (parentid != "" && parentid != "root")
	{
		parent = save_id_find(parentid)

		if (parent = null || parent.object_index != obj_timeline)
		{
			mcp_result_message = "Parent timeline not found: " + parentid
			return false
		}
	}

	mcp_create_type = tltype
	mcp_create_name = value_get_string(map[?"name"], "")
	mcp_create_parent = parent
	mcp_create_model = modelname

	// History + spawn + refresh; sets mcp_result_tl.
	action_mcp_create_object()

	mcp_result_data = "create"
	mcp_result_message = "Created " + typename + ": " + mcp_result_tl.display_name
	return true
}
function mcp_set_environment_value(name, val)
{
	switch (name)
	{
		case "ambient_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_ambient_color(val); return true
		case "biome":
			if (!is_string(val)) return false
			action_background_biome(string(val)); return true
		case "fog_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_fog_color(val); return true
		case "fog_color_custom":
			action_background_fog_color_custom(val); return true
		case "fog_custom_object_color":
			action_background_fog_custom_object_color(val); return true
		case "fog_distance":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_fog_distance(val, false); return true
		case "fog_height":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_fog_height(val, false); return true
		case "fog_object_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_fog_object_color(val); return true
		case "fog_show":
			action_background_fog_show(val); return true
		case "fog_size":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_fog_size(val, false); return true
		case "fog_sky":
			action_background_fog_sky(val); return true
		case "foliage_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_foliage_color(val); return true
		case "grass_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_grass_color(val); return true
		case "ground_show":
			action_background_ground_show(val); return true
		case "ground_slot":
			if (!is_string(val)) return false
			action_background_ground_slot(string(val)); return true
		case "image_box_mapped":
			action_background_image_box_mapped(val); return true
		case "image_rotation":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_image_rotation(val, false); return true
		case "image_show":
			action_background_image_show(val); return true
		case "image_stretch":
			action_background_image_stretch(val); return true
		case "image_type":
			if (!is_string(val)) return false
			action_background_image_type(string(val)); return true
		case "leaves_acacia_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_leaves_acacia_color(val); return true
		case "leaves_birch_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_leaves_birch_color(val); return true
		case "leaves_dark_oak_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_leaves_dark_oak_color(val); return true
		case "leaves_jungle_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_leaves_jungle_color(val); return true
		case "leaves_mangrove_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_leaves_mangrove_color(val); return true
		case "leaves_oak_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_leaves_oak_color(val); return true
		case "leaves_spruce_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_leaves_spruce_color(val); return true
		case "night_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_night_color(val); return true
		case "sky_clouds_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_sky_clouds_color(val); return true
		case "sky_clouds_height":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_sky_clouds_height(val, false); return true
		case "sky_clouds_mode":
			if (!is_string(val)) return false
			action_background_sky_clouds_mode(string(val)); return true
		case "sky_clouds_offset":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_sky_clouds_offset(val, false); return true
		case "sky_clouds_show":
			action_background_sky_clouds_show(val); return true
		case "sky_clouds_size":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_sky_clouds_size(val, false); return true
		case "sky_clouds_speed":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_sky_clouds_speed(val * 100, false); return true
		case "sky_clouds_thickness":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_sky_clouds_thickness(val, false); return true
		case "sky_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_sky_color(val); return true
		case "sky_moon_angle":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_sky_moon_angle(val, false); return true
		case "sky_moon_phase":
			action_background_sky_moon_phase(val); return true
		case "sky_moon_scale":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_sky_moon_scale(val * 100, false); return true
		case "sky_rotation":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_sky_rotation(val, false); return true
		case "sky_sun_angle":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_sky_sun_angle(val, false); return true
		case "sky_sun_scale":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_sky_sun_scale(val * 100, false); return true
		case "sky_time":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_sky_time(val, false); return true
		case "sunlight_angle":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_sunlight_angle(val, false); return true
		case "sunlight_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_sunlight_color(val); return true
		case "sunlight_strength":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_sunlight_strength(val * 100, false); return true
		case "texture_animation_speed":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_texture_animation_speed(val, false); return true
		case "twilight":
			action_background_twilight(val); return true
		case "water_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_background_water_color(val); return true
		case "wind":
			action_background_wind(val); return true
		case "wind_direction":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_wind_direction(val, false); return true
		case "wind_directional_speed":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_wind_directional_speed(val * 100, false); return true
		case "wind_directional_strength":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_wind_directional_strength(val, false); return true
		case "wind_speed":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_wind_speed(val * 100, false); return true
		case "wind_strength":
			if (!is_real(val) && !is_bool(val)) return false
			action_background_wind_strength(val, false); return true
	}
	return false
}

function mcp_write_environment()
{
	json_save_var("has_background_timeline", mcp_has_background_timeline() ? 1 : 0)
	json_save_var("ambient_color", background_ambient_color)
	json_save_var("biome", json_string_encode(background_biome))
	json_save_var("fog_color", background_fog_color)
	json_save_var_bool("fog_color_custom", background_fog_color_custom)
	json_save_var_bool("fog_custom_object_color", background_fog_custom_object_color)
	json_save_var("fog_distance", background_fog_distance)
	json_save_var("fog_height", background_fog_height)
	json_save_var("fog_object_color", background_fog_object_color)
	json_save_var_bool("fog_show", background_fog_show)
	json_save_var("fog_size", background_fog_size)
	json_save_var_bool("fog_sky", background_fog_sky)
	json_save_var("foliage_color", background_foliage_color)
	json_save_var("grass_color", background_grass_color)
	json_save_var_bool("ground_show", background_ground_show)
	json_save_var("ground_slot", json_string_encode(background_ground_slot))
	json_save_var_bool("image_box_mapped", background_image_box_mapped)
	json_save_var("image_rotation", background_image_rotation)
	json_save_var_bool("image_show", background_image_show)
	json_save_var_bool("image_stretch", background_image_stretch)
	json_save_var("image_type", json_string_encode(background_image_type))
	json_save_var("leaves_acacia_color", background_leaves_acacia_color)
	json_save_var("leaves_birch_color", background_leaves_birch_color)
	json_save_var("leaves_dark_oak_color", background_leaves_dark_oak_color)
	json_save_var("leaves_jungle_color", background_leaves_jungle_color)
	json_save_var("leaves_mangrove_color", background_leaves_mangrove_color)
	json_save_var("leaves_oak_color", background_leaves_oak_color)
	json_save_var("leaves_spruce_color", background_leaves_spruce_color)
	json_save_var("night_color", background_night_color)
	json_save_var("sky_clouds_color", background_sky_clouds_color)
	json_save_var("sky_clouds_height", background_sky_clouds_height)
	json_save_var("sky_clouds_mode", json_string_encode(background_sky_clouds_mode))
	json_save_var("sky_clouds_offset", background_sky_clouds_offset)
	json_save_var_bool("sky_clouds_show", background_sky_clouds_show)
	json_save_var("sky_clouds_size", background_sky_clouds_size)
	json_save_var("sky_clouds_speed", background_sky_clouds_speed)
	json_save_var("sky_clouds_thickness", background_sky_clouds_thickness)
	json_save_var("sky_color", background_sky_color)
	json_save_var("sky_moon_angle", background_sky_moon_angle)
	json_save_var("sky_moon_phase", background_sky_moon_phase)
	json_save_var("sky_moon_scale", background_sky_moon_scale)
	json_save_var("sky_rotation", background_sky_rotation)
	json_save_var("sky_sun_angle", background_sky_sun_angle)
	json_save_var("sky_sun_scale", background_sky_sun_scale)
	json_save_var("sky_time", background_sky_time)
	json_save_var("sunlight_angle", background_sunlight_angle)
	json_save_var("sunlight_color", background_sunlight_color)
	json_save_var("sunlight_strength", background_sunlight_strength)
	json_save_var("texture_animation_speed", background_texture_animation_speed)
	json_save_var_bool("twilight", background_twilight)
	json_save_var("water_color", background_water_color)
	json_save_var_bool("wind", background_wind)
	json_save_var("wind_direction", background_wind_direction)
	json_save_var("wind_directional_speed", background_wind_directional_speed)
	json_save_var("wind_directional_strength", background_wind_directional_strength)
	json_save_var("wind_speed", background_wind_speed)
	json_save_var("wind_strength", background_wind_strength)
}

function mcp_set_render_value(name, val)
{
	switch (name)
	{
		case "aa":
			action_project_render_aa(val); return true
		case "aa_power":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_aa_power(val * 100, false); return true
		case "alpha_mode":
			action_project_render_alpha_mode(val); return true
		case "bend_style":
			if (!is_string(val)) return false
			action_project_bend_style(string(val)); return true
		case "block_emissive":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_block_emissive(val * 100, false); return true
		case "block_subsurface":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_block_subsurface(val, false); return true
		case "distance":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_distance(val, false); return true
		case "exposure":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_exposure(val, false); return true
		case "gamma":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_gamma(val, false); return true
		case "glint_speed":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_glint_speed(val * 100, false); return true
		case "glint_strength":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_glint_strength(val * 100, false); return true
		case "glow":
			action_project_render_glow(val); return true
		case "glow_falloff":
			action_project_render_glow_falloff(val); return true
		case "glow_falloff_intensity":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_glow_falloff_intensity(val * 100, false); return true
		case "glow_falloff_radius":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_glow_falloff_radius(val * 100, false); return true
		case "glow_intensity":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_glow_intensity(val * 100, false); return true
		case "glow_radius":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_glow_radius(val * 100, false); return true
		case "indirect":
			action_project_render_indirect(val); return true
		case "indirect_blur_radius":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_indirect_blur_radius(val * 100, false); return true
		case "indirect_precision":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_indirect_precision(val * 100, false); return true
		case "indirect_strength":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_indirect_strength(val * 100, false); return true
		case "liquid_animation":
			action_project_render_liquid_animation(val); return true
		case "material_maps":
			action_project_render_material_maps(val); return true
		case "opaque_leaves":
			action_project_render_opaque_leaves(val); return true
		case "pass":
			action_project_render_pass(val); return true
		case "reflections":
			action_project_render_reflections(val); return true
		case "reflections_fade_amount":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_reflections_fade_amount(val * 100, false); return true
		case "reflections_precision":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_reflections_precision(val * 100, false); return true
		case "reflections_thickness":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_reflections_thickness(val, false); return true
		case "samples":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_samples(val, false); return true
		case "shadows":
			action_project_render_shadows(val); return true
		case "shadows_point_buffer_size":
			action_project_render_shadows_point_buffer_size(val); return true
		case "shadows_spot_buffer_size":
			action_project_render_shadows_spot_buffer_size(val); return true
		case "shadows_sun_buffer_size":
			action_project_render_shadows_sun_buffer_size(val); return true
		case "shadows_transparent":
			action_project_render_shadows_transparent(val); return true
		case "ssao":
			action_project_render_ssao(val); return true
		case "ssao_color":
			if (is_string(val)) val = hex_to_color(val)
			if (!is_real(val)) return false
			action_project_render_ssao_color(val); return true
		case "ssao_power":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_ssao_power(val * 100, false); return true
		case "ssao_radius":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_ssao_radius(val, false); return true
		case "subsurface_highlight":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_subsurface_highlight(val * 100, false); return true
		case "subsurface_highlight_strength":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_subsurface_highlight_strength(val * 100, false); return true
		case "subsurface_samples":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_subsurface_samples(val, false); return true
		case "texture_filtering":
			action_project_render_texture_filtering(val); return true
		case "texture_filtering_level":
			if (!is_real(val) && !is_bool(val)) return false
			action_project_render_texture_filtering_level(val, false); return true
		case "tonemapper":
			action_project_render_tonemapper(val); return true
		case "transparent_block_texture_filtering":
			action_project_render_transparent_block_texture_filtering(val); return true
		case "water_reflections":
			action_project_render_water_reflections(val); return true
	}
	return false
}

function mcp_write_render()
{
	json_save_var("preset", json_string_encode(project_render_settings))
	json_save_var_bool("aa", project_render_aa)
	json_save_var("aa_power", project_render_aa_power)
	json_save_var("alpha_mode", project_render_alpha_mode)
	json_save_var("bend_style", json_string_encode(project_bend_style))
	json_save_var("block_emissive", project_render_block_emissive)
	json_save_var("block_subsurface", project_render_block_subsurface)
	json_save_var("distance", project_render_distance)
	json_save_var("exposure", project_render_exposure)
	json_save_var("gamma", project_render_gamma)
	json_save_var("glint_speed", project_render_glint_speed)
	json_save_var("glint_strength", project_render_glint_strength)
	json_save_var_bool("glow", project_render_glow)
	json_save_var_bool("glow_falloff", project_render_glow_falloff)
	json_save_var("glow_falloff_intensity", project_render_glow_falloff_intensity)
	json_save_var("glow_falloff_radius", project_render_glow_falloff_radius)
	json_save_var("glow_intensity", project_render_glow_intensity)
	json_save_var("glow_radius", project_render_glow_radius)
	json_save_var_bool("indirect", project_render_indirect)
	json_save_var("indirect_blur_radius", project_render_indirect_blur_radius)
	json_save_var("indirect_precision", project_render_indirect_precision)
	json_save_var("indirect_strength", project_render_indirect_strength)
	json_save_var_bool("liquid_animation", project_render_liquid_animation)
	json_save_var_bool("material_maps", project_render_material_maps)
	json_save_var_bool("opaque_leaves", project_render_opaque_leaves)
	json_save_var("pass", project_render_pass)
	json_save_var_bool("reflections", project_render_reflections)
	json_save_var("reflections_fade_amount", project_render_reflections_fade_amount)
	json_save_var("reflections_precision", project_render_reflections_precision)
	json_save_var("reflections_thickness", project_render_reflections_thickness)
	json_save_var("samples", project_render_samples)
	json_save_var_bool("shadows", project_render_shadows)
	json_save_var("shadows_point_buffer_size", project_render_shadows_point_buffer_size)
	json_save_var("shadows_spot_buffer_size", project_render_shadows_spot_buffer_size)
	json_save_var("shadows_sun_buffer_size", project_render_shadows_sun_buffer_size)
	json_save_var_bool("shadows_transparent", project_render_shadows_transparent)
	json_save_var_bool("ssao", project_render_ssao)
	json_save_var("ssao_color", project_render_ssao_color)
	json_save_var("ssao_power", project_render_ssao_power)
	json_save_var("ssao_radius", project_render_ssao_radius)
	json_save_var("subsurface_highlight", project_render_subsurface_highlight)
	json_save_var("subsurface_highlight_strength", project_render_subsurface_highlight_strength)
	json_save_var("subsurface_samples", project_render_subsurface_samples)
	json_save_var_bool("texture_filtering", project_render_texture_filtering)
	json_save_var("texture_filtering_level", project_render_texture_filtering_level)
	json_save_var("tonemapper", project_render_tonemapper)
	json_save_var_bool("transparent_block_texture_filtering", project_render_transparent_block_texture_filtering)
	json_save_var_bool("water_reflections", project_render_water_reflections)
}
function mcp_set_preference_value(name, val)
{
	if (name = "mcp_bridge")
		return false // bridge never toggles itself
	switch (name)
	{
		case "backup":
			action_setting_backup(val); return true
		case "backup_amount":
			if (!is_real(val)) return false
			action_setting_backup_amount(val, false); return true
		case "backup_time":
			if (!is_real(val)) return false
			action_setting_backup_time(val, false); return true
		case "camera_lock_mouse":
			action_setting_camera_lock_mouse(val); return true
		case "fade_gizmos":
			action_setting_fade_gizmos(val); return true
		case "fast_modifier":
			if (!is_real(val)) return false
			action_setting_fast_modifier(val, false); return true
		case "gizmos_face_camera":
			action_setting_gizmos_face_camera(val); return true
		case "interface_compact":
			action_setting_interface_compact(val); return true
		case "interface_scale":
			action_setting_interface_scale(val); return true
		case "interface_scale_auto":
			action_setting_interface_scale_auto(val); return true
		case "look_sensitivity":
			if (!is_real(val)) return false
			action_setting_look_sensitivity(val, false); return true
		case "move_speed":
			if (!is_real(val)) return false
			action_setting_move_speed(val, false); return true
		case "project_folder":
			if (!is_string(val)) return false
			action_setting_project_folder(string(val)); return true
		case "reduced_motion":
			action_setting_reduced_motion(val); return true
		case "scenery_remove_edges":
			action_setting_scenery_remove_edges(val); return true
		case "separate_tool_modes":
			action_setting_separate_tool_modes(val); return true
		case "slow_modifier":
			if (!is_real(val)) return false
			action_setting_slow_modifier(val, false); return true
		case "snap_absolute":
			action_setting_snap_absolute(val); return true
		case "snap_size_position":
			if (!is_real(val)) return false
			action_setting_snap_size_position(val, false); return true
		case "snap_size_rotation":
			if (!is_real(val)) return false
			action_setting_snap_size_rotation(val, false); return true
		case "snap_size_scale":
			if (!is_real(val)) return false
			action_setting_snap_size_scale(val, false); return true
		case "spawn_cameras":
			action_setting_spawn_cameras(val); return true
		case "theme":
			if (val = "light") action_setting_theme(theme_light)
			else if (val = "dark") action_setting_theme(theme_dark)
			else if (val = "darker") action_setting_theme(theme_darker)
			else return false
			return true
		case "timeline_autoscroll":
			action_setting_timeline_autoscroll(val); return true
		case "timeline_compact":
			if ((val = true) != (setting_timeline_compact = true)) action_setting_timeline_compact(); return true
		case "timeline_display_frames":
			if (val = true) action_setting_timeline_display_frames(); return true
		case "timeline_display_time":
			if (val = true) action_setting_timeline_display_time(); return true
		case "timeline_frame_snap":
			action_setting_timeline_frame_snap(val); return true
		case "timeline_hide_ghosts":
			action_setting_timeline_hide_ghosts(val); return true
		case "timeline_select_jump":
			action_setting_timeline_select_jump(val); return true
		case "timeline_show_markers":
			if ((val = true) != (setting_timeline_show_markers = true)) action_setting_timeline_show_markers(); return true
		case "unlimited_values":
			setting_unlimited_values = (val = true); return true
		case "watermark_custom":
			action_setting_watermark_custom(val = true); return true
		case "watermark_halign":
			action_setting_watermark_halign(val); return true
		case "watermark_opacity":
			if (!is_real(val)) return false
			action_setting_watermark_opacity(val * 100, false); return true
		case "watermark_padding":
			if (!is_real(val)) return false
			action_setting_watermark_padding(val * 100, false); return true
		case "watermark_scale":
			if (!is_real(val)) return false
			action_setting_watermark_scale(val * 100, false); return true
		case "watermark_valign":
			action_setting_watermark_valign(val); return true
		case "z_is_up":
			action_setting_z_is_up(val); return true
	}
	return false
}

function mcp_write_preferences()
{
	json_save_var_bool("mcp_bridge", setting_mcp_bridge)
	json_save_var_bool("backup", setting_backup = true)
	json_save_var("backup_amount", setting_backup_amount)
	json_save_var("backup_time", setting_backup_time)
	json_save_var_bool("camera_lock_mouse", setting_camera_lock_mouse = true)
	json_save_var_bool("fade_gizmos", setting_fade_gizmos = true)
	json_save_var("fast_modifier", setting_fast_modifier)
	json_save_var_bool("gizmos_face_camera", setting_gizmos_face_camera = true)
	json_save_var_bool("interface_compact", setting_interface_compact = true)
	json_save_var("interface_scale", setting_interface_scale)
	json_save_var_bool("interface_scale_auto", setting_interface_scale_auto = true)
	json_save_var("look_sensitivity", setting_look_sensitivity)
	json_save_var("move_speed", setting_move_speed)
	json_save_var("project_folder", json_string_encode(setting_project_folder))
	json_save_var_bool("reduced_motion", setting_reduced_motion = true)
	json_save_var_bool("scenery_remove_edges", setting_scenery_remove_edges = true)
	json_save_var_bool("separate_tool_modes", setting_separate_tool_modes = true)
	json_save_var("slow_modifier", setting_slow_modifier)
	json_save_var_bool("snap_absolute", setting_snap_absolute = true)
	json_save_var("snap_size_position", setting_snap_size_position)
	json_save_var("snap_size_rotation", setting_snap_size_rotation)
	json_save_var("snap_size_scale", setting_snap_size_scale)
	json_save_var_bool("spawn_cameras", setting_spawn_cameras = true)
	json_save_var("theme", json_string_encode(setting_theme.name))
	json_save_var_bool("timeline_autoscroll", setting_timeline_autoscroll = true)
	json_save_var_bool("timeline_compact", setting_timeline_compact = true)
	json_save_var_bool("timeline_display_frames", timeline_show_frames = true)
	json_save_var_bool("timeline_display_time", timeline_show_frames = false)
	json_save_var_bool("timeline_frame_snap", setting_timeline_frame_snap = true)
	json_save_var_bool("timeline_hide_ghosts", setting_timeline_hide_ghosts = true)
	json_save_var_bool("timeline_select_jump", setting_timeline_select_jump = true)
	json_save_var_bool("timeline_show_markers", setting_timeline_show_markers = true)
	json_save_var_bool("unlimited_values", setting_unlimited_values = true)
	json_save_var_bool("watermark_custom", setting_watermark_custom = true)
	json_save_var("watermark_halign", setting_watermark_halign)
	json_save_var("watermark_opacity", setting_watermark_opacity)
	json_save_var("watermark_padding", setting_watermark_padding)
	json_save_var("watermark_scale", setting_watermark_scale)
	json_save_var("watermark_valign", setting_watermark_valign)
	json_save_var_bool("z_is_up", setting_z_is_up = true)
}

/// mcp_has_background_timeline()
function mcp_has_background_timeline()
{
	with (obj_timeline)
		if (type = e_tl_type.BACKGROUND && !hide)
			return true
	return false
}

/// mcp_cmd_get_values(map, kind) - generic get for environment/render/
/// project/preferences/export; writer emits via mcp_result_data tag.
function mcp_cmd_get_values(map, kind)
{
	mcp_result_data = kind
	mcp_result_message = kind
	return true
}

/// mcp_cmd_set_values(map, kind)
/// @desc {"values": {name: value, ...}} validated/applied per name;
/// unknown names collected and reported, known ones still applied.
function mcp_cmd_set_values(map, kind)
{
	var values = map[?"values"];

	if (!ds_map_valid(values) || ds_map_size(values) = 0)
	{
		mcp_result_message = "values must be a non-empty object"
		if (ds_map_valid(values))
			ds_map_destroy(values)
		return false
	}

	var applied = 0;
	var failed = "";
	var key = ds_map_find_first(values);

	while (!is_undefined(key))
	{
		var val = values[?key];
		var ok = false;

		if (kind = "environment")
			ok = mcp_set_environment_value(key, val)
		else if (kind = "render")
		{
			if (key = "preset")
			{
				if (is_string(val))
				{
					project_render_settings = val
					if (val != "")
						action_project_render_settings(val)
					ok = true
				}
			}
			else
			{
				ok = mcp_set_render_value(key, val)
				if (ok)
					project_render_settings = "" // custom, so edits persist
			}
		}
		else if (kind = "project")
			ok = mcp_set_project_value(key, val)
		else if (kind = "preferences")
			ok = mcp_set_preference_value(key, val)
		else if (kind = "export")
			ok = mcp_set_export_value(key, val)

		if (ok)
			applied++
		else
			failed += (failed = "" ? "" : ", ") + key

		key = ds_map_find_next(values, key)
	}

	ds_map_destroy(values)

	if (kind = "preferences" || kind = "export")
		settings_save()

	mcp_result_data = kind
	mcp_result_message = "Applied " + string(applied) + " " + kind + " value(s)" + (failed = "" ? "" : "; unknown/invalid: " + failed)
	return applied > 0
}

/// mcp_set_project_value(name, val)
function mcp_set_project_value(name, val)
{
	switch (name)
	{
		case "name":
			if (!is_string(val)) return false
			project_name = val; project_changed = true; return true
		case "author":
			if (!is_string(val)) return false
			project_author = val; project_changed = true; return true
		case "description":
			if (!is_string(val)) return false
			project_description = val; project_changed = true; return true
		case "tempo":
		case "fps":
			if (!is_real(val) || val <= 0) return false
			action_project_tempo(val, false); return true
		case "video_width":
			if (!is_real(val) || val <= 0) return false
			action_project_video_width(val, false); return true
		case "video_height":
			if (!is_real(val) || val <= 0) return false
			action_project_video_height(val, false); return true
		case "video_keep_aspect_ratio":
			project_video_keep_aspect_ratio = (val = true); project_changed = true; return true
		case "grid_rows":
			if (!is_real(val)) return false
			action_project_grid_rows(val, false); return true
		case "grid_columns":
			if (!is_real(val)) return false
			action_project_grid_columns(val, false); return true
		case "marker":
			if (!is_real(val) || val < 0) return false
			timeline_marker = val; return true
		case "repeat":
			timeline_repeat = (val = true); return true
		case "region_start":
			if (!is_real(val)) return false
			timeline_region_start = val; return true
		case "region_end":
			if (!is_real(val)) return false
			timeline_region_end = val; return true
	}
	return false
}

/// mcp_write_project()
function mcp_write_project()
{
	json_save_var("name", json_string_encode(project_name))
	json_save_var("author", json_string_encode(project_author))
	json_save_var("description", json_string_encode(project_description))
	json_save_var("tempo", project_tempo)
	json_save_var("fps", project_tempo)
	json_save_var("video_width", project_video_width)
	json_save_var("video_height", project_video_height)
	json_save_var_bool("video_keep_aspect_ratio", project_video_keep_aspect_ratio)
	json_save_var("grid_rows", project_grid_rows)
	json_save_var("grid_columns", project_grid_columns)
	json_save_var("marker", timeline_marker)
	json_save_var("length", timeline_length)
	json_save_var_bool("repeat", timeline_repeat)
	json_save_var("region_start", timeline_region_start)
	json_save_var("region_end", timeline_region_end)
	json_save_var("project_file", json_string_encode(project_file))
	json_save_var_bool("project_changed", project_changed)
}

/// mcp_set_export_value(name, val) - popup_exportmovie/image fields
function mcp_set_export_value(name, val)
{
	switch (name)
	{
		case "movie_format":
			if (!is_string(val)) return false
			popup_exportmovie.format = val; return true
		case "movie_frame_rate":
			if (!is_real(val)) return false
			popup_exportmovie.frame_rate = val; return true
		case "movie_framespersecond":
			if (!is_real(val)) return false
			popup_exportmovie.framespersecond = val; return true
		case "movie_bit_rate":
			if (!is_real(val)) return false
			popup_exportmovie.bit_rate = val; return true
		case "movie_include_audio":
			popup_exportmovie.include_audio = (val = true); return true
		case "movie_include_hidden":
			popup_exportmovie.include_hidden = (val = true); return true
		case "movie_remove_background":
			popup_exportmovie.remove_background = (val = true); return true
		case "movie_high_quality":
			popup_exportmovie.high_quality = (val = true); return true
		case "movie_watermark":
			popup_exportmovie.watermark = (val = true); return true
		case "image_include_hidden":
			popup_exportimage.include_hidden = (val = true); return true
		case "image_remove_background":
			popup_exportimage.remove_background = (val = true); return true
		case "image_high_quality":
			popup_exportimage.high_quality = (val = true); return true
		case "image_watermark":
			popup_exportimage.watermark = (val = true); return true
	}
	return false
}

/// mcp_write_export()
function mcp_write_export()
{
	json_save_var("movie_format", json_string_encode(popup_exportmovie.format))
	json_save_var("movie_frame_rate", popup_exportmovie.frame_rate)
	json_save_var("movie_framespersecond", popup_exportmovie.framespersecond)
	json_save_var("movie_bit_rate", popup_exportmovie.bit_rate)
	json_save_var_bool("movie_include_audio", popup_exportmovie.include_audio)
	json_save_var_bool("movie_include_hidden", popup_exportmovie.include_hidden)
	json_save_var_bool("movie_remove_background", popup_exportmovie.remove_background)
	json_save_var_bool("movie_high_quality", popup_exportmovie.high_quality)
	json_save_var_bool("movie_watermark", popup_exportmovie.watermark)
	json_save_var_bool("image_include_hidden", popup_exportimage.include_hidden)
	json_save_var_bool("image_remove_background", popup_exportimage.remove_background)
	json_save_var_bool("image_high_quality", popup_exportimage.high_quality)
	json_save_var_bool("image_watermark", popup_exportimage.watermark)
}

/// mcp_cmd_new_project(map) - {"force": false}
function mcp_cmd_new_project(map)
{
	if (project_changed && !(map[?"force"] = true))
	{
		mcp_result_message = "Project has unsaved changes, new refused (use force)"
		return false
	}

	project_reset()
	window_state = ""
	mcp_result_data = "project"
	mcp_result_message = "New project"
	return true
}

/// mcp_cmd_timeline_op(map, op) - delete/duplicate/select/rename/hide/lock/
/// parent/skin via {"timeline_id", ...}
function mcp_cmd_timeline_op(map, op)
{
	var tlid = value_get_string(map[?"timeline_id"], "");
	var tl = save_id_find(tlid);

	if (tl = null || tl.object_index != obj_timeline)
	{
		mcp_result_message = "Timeline not found: " + tlid
		return false
	}

	if (op = "delete")
	{
		// Select only it, then upstream delete action (undoable)
		action_tl_select_single(tl, null)
		action_tl_remove()
		mcp_result_message = "Deleted timeline: " + tlid
		return true
	}
	else if (op = "duplicate")
	{
		action_tl_select_single(tl, null)
		action_tl_duplicate()
		mcp_result_message = "Duplicated timeline: " + tlid
		return true
	}
	else if (op = "select")
	{
		action_tl_select_single(tl, null)
		mcp_result_message = "Selected: " + tl.display_name
		return true
	}
	else if (op = "set_property")
	{
		var applied = 0;
		var failed = "";
		var values = map[?"values"];

		if (!ds_map_valid(values))
		{
			mcp_result_message = "values must be an object"
			return false
		}

		var key = ds_map_find_first(values);
		while (!is_undefined(key))
		{
			var val = values[?key];
			var ok = true;

			if (key = "name" && is_string(val))
			{
				tl.name = val
				with (tl) tl_update_display_name()
			}
			else if (key = "hide")
				tl.hide = (val = true)
			else if (key = "lock")
				tl.lock = (val = true)
			else if (key = "parent_id" && is_string(val))
			{
				if (val = "" || val = "root")
					with (tl) tl_set_parent_root()
				else
				{
					var par = save_id_find(val);
					if (par != null && par.object_index = obj_timeline && par != tl)
						with (tl) tl_set_parent(par)
					else
						ok = false
				}
			}
			else if ((key = "skin" || key = "texture") && is_string(val) && tl.temp != null)
			{
				// Template texture (character skin): load/reuse resource
				if (!file_exists_lib(val))
					ok = false
				else
				{
					var res = mcp_load_resource(val, e_res_type.TEXTURE);
					if (res = null)
						ok = false
					else
					{
						tl.temp.model_tex = res
						res.count++
						with (tl.temp) temp_update(true)
					}
				}
			}
			else
				ok = false

			if (ok) applied++
			else failed += (failed = "" ? "" : ", ") + key

			key = ds_map_find_next(values, key)
		}

		ds_map_destroy(values)
		tl_update_list()
		tl_update_matrix()
		project_changed = true
		mcp_result_message = "Applied " + string(applied) + " propertie(s)" + (failed = "" ? "" : "; unknown/invalid: " + failed)
		return applied > 0
	}

	mcp_result_message = "Unknown timeline op: " + op
	return false
}

/// mcp_load_resource(path, type) - reuse by filename or load; null on
/// duplicate-filename modal risk (same guard as import_model).
function mcp_load_resource(path, type)
{
	with (obj_resource)
		if (id.type = type && filename = filename_name(path))
			return id

	var res = new_res(path, type);

	if (res.replaced)
		return null

	with (res)
	{
		loaded = true
		res_load()
	}

	return res
}

/// mcp_cmd_keyframe_op(map, op) - delete/move/list
function mcp_cmd_keyframe_op(map, op)
{
	var tlid = value_get_string(map[?"timeline_id"], "");
	var tl = save_id_find(tlid);

	if (tl = null || tl.object_index != obj_timeline)
	{
		mcp_result_message = "Timeline not found: " + tlid
		return false
	}

	mcp_result_tl = tl

	if (op = "list")
	{
		mcp_result_data = "keyframes"
		mcp_result_message = "Keyframes: " + tl.display_name
		return true
	}

	var frame = map[?"frame"];
	if (!is_real(frame))
	{
		mcp_result_message = "frame must be a number"
		return false
	}

	var kf = null;
	for (var k = 0; k < ds_list_size(tl.keyframe_list); k++)
		if (tl.keyframe_list[|k].position = frame)
			kf = tl.keyframe_list[|k]

	if (kf = null)
	{
		mcp_result_message = "No keyframe at frame " + string(frame)
		return false
	}

	if (op = "delete")
	{
		with (kf) instance_destroy()
		with (tl) tl_update_values()
		tl_update_length()
		tl_update_matrix()
		project_changed = true
		mcp_result_message = "Deleted keyframe at frame " + string(frame)
		return true
	}
	else if (op = "move")
	{
		var toframe = map[?"to_frame"];
		if (!is_real(toframe) || toframe < 0)
		{
			mcp_result_message = "to_frame must be a non-negative number"
			return false
		}
		kf.position = toframe
		with (tl) tl_update_values()
		tl_update_length()
		tl_update_matrix()
		project_changed = true
		mcp_result_message = "Moved keyframe to frame " + string(toframe)
		return true
	}

	mcp_result_message = "Unknown keyframe op: " + op
	return false
}

/// mcp_cmd_properties(map) - introspection for one timeline
function mcp_cmd_properties(map)
{
	var tlid = value_get_string(map[?"timeline_id"], "");
	var tl = save_id_find(tlid);

	if (tl = null || tl.object_index != obj_timeline)
	{
		mcp_result_message = "Timeline not found: " + tlid
		return false
	}

	mcp_result_tl = tl
	mcp_result_data = "properties"
	mcp_result_message = "Properties: " + tl.display_name
	return true
}

/// mcp_value_type_name(vid)
function mcp_value_type_name(vid)
{
	if (tl_value_is_color(vid)) return "color"
	if (tl_value_is_string(vid)) return "string"
	if (tl_value_is_texture(vid)) return "texture"
	if (tl_value_is_obj(vid)) return "object"
	if (tl_value_is_bool(vid)) return "bool"
	return "number"
}

/// mcp_write_properties() - all e_value entries with current values
function mcp_write_properties()
{
	var tl = mcp_result_tl;

	json_save_var("save_id", json_string_encode(tl.save_id))
	json_save_var("name", json_string_encode(tl.name))
	json_save_var("display_name", json_string_encode(tl.display_name))
	json_save_var("type", json_string_encode(tl_type_name_list[|tl.type]))
	json_save_var_bool("hide", tl.hide)
	json_save_var_bool("lock", tl.lock)
	json_save_var("parent_save_id", json_string_encode(save_id_get(tl.parent)))
	json_save_var("part_of_save_id", json_string_encode(save_id_get(tl.part_of)))

	json_save_array_start("properties")
	for (var vid = 0; vid < ds_list_size(value_name_list); vid++)
	{
		json_save_object_start()
		json_save_var("name", json_string_encode(value_name_list[|vid]))
		json_save_var("type", json_string_encode(mcp_value_type_name(vid)))

		var val = tl.value[vid];
		if (tl_value_is_string(vid))
			json_save_var("value", json_string_encode(is_string(val) ? val : ""))
		else if (tl_value_is_texture(vid) || tl_value_is_obj(vid))
			json_save_var("value", json_string_encode(save_id_get(val)))
		else if (tl_value_is_bool(vid))
			json_save_var_bool("value", val = true)
		else
			json_save_var("value", is_real(val) ? val : 0)

		json_save_object_done()
	}
	json_save_array_done()
}

/// mcp_write_keyframes()
function mcp_write_keyframes()
{
	var tl = mcp_result_tl;

	json_save_var("save_id", json_string_encode(tl.save_id))
	json_save_array_start("keyframes")
	for (var k = 0; k < ds_list_size(tl.keyframe_list); k++)
	{
		var kf = tl.keyframe_list[|k];
		json_save_object_start()
		json_save_var("position", kf.position)
		json_save_object_start("values")
		for (var vid = 0; vid < ds_list_size(value_name_list); vid++)
		{
			var val = kf.value[vid];
			if (tl_value_is_string(vid))
				json_save_var(value_name_list[|vid], json_string_encode(is_string(val) ? val : ""))
			else if (tl_value_is_texture(vid) || tl_value_is_obj(vid))
				json_save_var(value_name_list[|vid], json_string_encode(save_id_get(val)))
			else if (tl_value_is_bool(vid))
				json_save_var_bool(value_name_list[|vid], val = true)
			else
				json_save_var(value_name_list[|vid], is_real(val) ? val : 0)
		}
		json_save_object_done()
		json_save_object_done()
	}
	json_save_array_done()
}
