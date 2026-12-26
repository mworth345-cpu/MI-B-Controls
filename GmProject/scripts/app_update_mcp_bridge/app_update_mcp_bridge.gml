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
			mcp_bridge_handle_command(files[i])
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
				json_save_var(value_name_list[|mcp_kf_vid[v]], mcp_kf_val[v])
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

		if (!mcp_value_allowed(vid))
		{
			mcp_result_message = "Value is not numeric/bool and cannot be set via MCP: " + key
			ds_map_destroy(values)
			return false
		}

		var val = values[?key];

		if (!is_real(val) && !is_bool(val))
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
	else
	{
		mcp_result_message = "Unknown object_type: " + typename + " (expected camera, spotlight, pointlight, folder or character)"
		return false
	}

	var modelname = value_get_string(map[?"model"], "human");

	if (tltype = e_tl_type.CHARACTER && is_undefined(mc_assets.model_name_map[?modelname]))
	{
		mcp_result_message = "Unknown character model: " + modelname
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
