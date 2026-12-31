/// app_idle_frame_cap()
/// @desc v10 optimization (default OFF): returns true when this window's draw
/// may be skipped this tick. Called from app_event_draw AFTER app_event_step,
/// so step-side work (bridge 1s polling, keybinds, playback state, backup)
/// always runs at full rate and input seen in step wakes the same frame's
/// draw - no keypress/click can be swallowed by a skipped draw.
///
/// Idle = setting on AND no activity for 2s AND last draw for this window
/// >=100ms ago (~10fps cap, never a full stop: ambient animation, caret
/// blink and toasts still progress, just slower). Activity = mouse move/
/// buttons/wheel, any key, window_busy (drags, modal rendercontrol, menus,
/// scrollbars, place), modal/box-select session, playback, popup/context/
/// settings menu, toasts, non-normal window_state (startup/export/load),
/// progressive RENDER samples still accumulating, work-camera smoothing,
/// bridge command within the last 1.5s, or this window resizing.
/// Conflicts checked: UI metrics scale (untouched, physical surface),
/// modal drag (window_busy/modal flags + mouse), playback, resize
/// (per-window size tracking; C++ still runs UpdateSize), bridge polling
/// (step untouched) and screenshot (bridge wake grace keeps surface fresh).

function app_idle_frame_cap()
{
	idle_cap_skip_present = false
	
	if (!setting_idle_frame_cap)
		return false
	
	var win = window_get_current();
	if (win < 0 || win > 4)
		return false // unknown window: never skip
	
	var active = false;
	
	// Input (mouse_still only updates for the mouse window; buttons/wheel/keys are global)
	if (mouse_still = 0 || mouse_left || mouse_right || mouse_middle || mouse_wheel != 0)
		active = true
	if (keyboard_check(vk_anykey))
		active = true
	
	// Interaction / animation / modal / playback
	if (window_busy != "" || window_state != "" || timeline_playing)
		active = true
	if (video_player_drawn > 0 && video_player_get_playing()) // v43
		active = true
	if (image_preview_drawn > 0 && image_preview_is_animated())
		active = true
	if (view_control_modal || view_control_box_select || view_control_modal_pending != "")
		active = true
	if (popup != null || menu_popup != null || context_menu_name != "" || settings_menu_name != "")
		active = true
	if (toast_amount > 0)
		active = true
	if (abs(cam_work_zoom_goal - cam_work_zoom) > 0.01 || cam_work_jump)
		active = true
	
	// Progressive render must keep accumulating samples
	if (view_render_real_time && !render_samples_done && (view_main.quality = e_view_mode.RENDER || (view_second.show && view_second.quality = e_view_mode.RENDER)))
		active = true
	
	// Bridge activity grace (set in app_update_mcp_bridge on any command)
	if (current_time < idle_cap_wake_until)
		active = true
	
	// Resize of this window
	if (window_width != idle_cap_last_width[win] || window_height != idle_cap_last_height[win])
	{
		idle_cap_last_width[win] = window_width
		idle_cap_last_height[win] = window_height
		active = true
	}
	
	if (active)
	{
		idle_cap_last_activity = current_time
		idle_cap_last_draw[win] = current_time
		return false
	}
	
	// 2s grace lets hover/micro animations finish at full rate first
	if (current_time - idle_cap_last_activity < 2000)
	{
		idle_cap_last_draw[win] = current_time
		return false
	}
	
	// Idle: redraw at ~10fps per window
	if (current_time - idle_cap_last_draw[win] >= 100)
	{
		idle_cap_last_draw[win] = current_time
		return false
	}
	
	idle_cap_skip_present = true
	return true
}
