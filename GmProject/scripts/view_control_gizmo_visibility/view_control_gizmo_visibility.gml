/// view_control_gizmo_visibility()
/// @desc v11 gizmo appearance: per-kind Tool / Always / Hidden settings
/// (setting_gizmo_move/rotate/scale: 0/1/2, default 0 = previous
/// behaviour) plus setting_hide_gizmos_modal (default off).
///
/// Drawing is suppressed through view_control_gizmo_draw_hidden, checked
/// by the central primitive draws (view_shape_line_draw /
/// view_shape_triangle_draw). The gizmo functions still run their
/// sub-calls, so modal state updates that live in them (plane ray,
/// axis screen vector, scale amount, ring position/flip) keep working
/// while the gizmo is invisible; only the primitives and the hover
/// hit-test are suppressed. The drag/update branches are untouched, so
/// modal G/R/S works with its gizmo hidden or Always-on.
///
/// Always-on kinds whose tool is off are drawn by
/// view_control_gizmo_always_update, called from
/// view_control_box_select_update (the one per-frame hook inside the
/// view gizmos block, before the regular controls). It only calls a
/// gizmo function when view_update_surface would not (tool and
/// transform tool both off), so nothing is drawn or updated twice.
/// The viewport overlays toggle (view.gizmos) is the master switch
/// (v23, Brooks): view_update_surface sets view_control_overlay_hidden
/// from it for the view being drawn, so with overlays off NO gizmos
/// draw (Always-on and trackball included) and no axis guides/marker,
/// while the modal G/R/S/B/GG update paths in these functions still
/// run -- Blender controls work, viewport stays clean.
/// Hide-during-modal overrides Always-on.

/// view_control_gizmo_show(kind)
/// @arg kind  "move" / "rotate" / "scale" / "bend" / "camera"
/// @desc Whether this gizmo's primitives should draw right now.
/// Bend/camera have no appearance setting; only hide-during-modal
/// applies to them.
function view_control_gizmo_show(kind)
{
	if (view_control_overlay_hidden) // v23: overlays off hides every gizmo
		return false

	// v57 (Brooks): Tool/Always/Hidden only work while Blender
	// modal controls are enabled. With them off the default gizmos
	// follow the transform tool modes (move/rotate/scale/bend/
	// transform), so nothing is forced Always or Hidden.
	if (!setting_blender_modal_controls)
		return true

	if (setting_hide_gizmos_modal && view_control_modal)
		return false

	if (kind = "move")
		return (setting_gizmo_move != 2)
	if (kind = "rotate")
		return (setting_gizmo_rotate != 2)
	if (kind = "scale")
		return (setting_gizmo_scale != 2)
	if (kind = "bend")
		return (setting_gizmo_bend != 2) // v14

	return true
}

/// view_control_gizmo_draw_begin(kind, view, firstcontrol, lastcontrol)
/// @desc Call before a gizmo function's draw sub-calls; pair with
/// view_control_gizmo_draw_end. Returns the show flag.
function view_control_gizmo_draw_begin(kind)
{
	var show = view_control_gizmo_show(kind);
	view_control_gizmo_draw_hidden = !show
	return show
}

/// view_control_gizmo_draw_end(view, show, firstcontrol, lastcontrol)
/// @desc Call after the draw sub-calls: restores primitive drawing and,
/// when hidden, drops any hover hit the invisible gizmo registered so
/// it cannot be grabbed or show a hover cursor.
function view_control_gizmo_draw_end(view, show, firstcontrol, lastcontrol)
{
	view_control_gizmo_draw_hidden = false

	if (!show && view.control_mouseon != null &&
		view.control_mouseon >= firstcontrol && view.control_mouseon <= lastcontrol)
		view.control_mouseon = null
}

/// view_control_gizmo_always_update(view)
/// @desc Draw/update Always-on move/rotate/scale gizmos whose tool is
/// off (separate tool modes, Select tool, another tool active).
/// Mirrors the view_update_surface control conditions (edited
/// timeline, not the view camera, render-visible, value type) and
/// skips kinds the surface is about to call itself.
function view_control_gizmo_always_update(view)
{
	if (!setting_blender_modal_controls) // v57: no Always gizmos with modal controls off
		return 0

	if (setting_gizmo_move != 1 && setting_gizmo_rotate != 1 && setting_gizmo_scale != 1 && setting_gizmo_bend != 1)
		return 0

	if (tl_edit = null || !tl_edit.render_visible)
		return 0

	// Not on the timeline this view is looking through
	var camobj = view.camera;
	if (camobj = -5)
		camobj = timeline_camera
	if (tl_edit = camobj)
		return 0

	if (setting_gizmo_scale = 1 && tl_edit.value_type[e_value_type.TRANSFORM_SCA] &&
		!setting_tool_scale && !setting_tool_transform)
		view_control_scale(view)

	if (setting_gizmo_move = 1 && tl_edit.value_type[e_value_type.TRANSFORM_POS] &&
		!setting_tool_move && !setting_tool_transform)
		view_control_move(view)

	if (setting_gizmo_rotate = 1 && tl_edit.value_type[e_value_type.TRANSFORM_ROT] &&
		!setting_tool_rotate && !setting_tool_transform)
		view_control_rotate(view)

	if (setting_gizmo_bend = 1 && tl_edit.value_type[e_value_type.TRANSFORM_BEND] && !setting_tool_bend)
		view_control_bend(view) // v14: Always bend gizmo
}
