/// tab_frame_editor_keyframe()

function tab_frame_editor_keyframe()
{
	// Transition
	var trans, text;
	trans = tl_edit.value[e_value.TRANSITION]
	
	if (trans != "linear" && trans != "instant" && trans != "bezier")
	{
		if (string_contains(trans, "easeinout"))
		{
			trans = string_replace(trans, "easeinout", "")
			text = text_get("transitioneaseinout", text_get("transitionease" + trans))
		}
		
		if (string_contains(trans, "easein"))
		{
			trans = string_replace(trans, "easein", "")
			text = text_get("transitioneasein", text_get("transitionease" + trans))
		}
		
		if (string_contains(trans, "easeout"))
		{
			trans = string_replace(trans, "easeout", "")
			text = text_get("transitioneaseout", text_get("transitionease" + trans))
		}
	}
	else
		text = text_get("transition" + trans)
	
	tab_control_menu(ui_large_height)
	draw_button_menu("frameeditortransition", e_menu.TRANSITION_LIST, dx, dy, dw, ui_large_height, tl_edit.value[e_value.TRANSITION], text, menu_transitions, false, transition_texture_small_map[?tl_edit.value[e_value.TRANSITION]])
	tab_next()
	
	// Bezier curve (Advanced mode only)
	if (tl_edit.value[e_value.TRANSITION] = "bezier" && setting_advanced_mode)
	{
		tab_control(208)
		
		var yy = dy;
		
		context_menu_group_temp = e_context_group.EASE
		
		// Ease in
		textfield_group_add("frameeditoreaseinx", floor(tl_edit.value[e_value.EASE_IN_X] * 100), 100, action_tl_frame_ease_in_x, X, tab.keyframe.tbx_ease_in_x, null, 0.5, 0, 100)
		textfield_group_add("frameeditoreaseiny", floor(tl_edit.value[e_value.EASE_IN_Y] * 100), 0, action_tl_frame_ease_in_y, Z, tab.keyframe.tbx_ease_in_y, null, 0.5, -no_limit, no_limit)
		draw_textfield_group("frameeditoreasein", dx, yy, (dw/2) - 8, null, -no_limit, no_limit, 1, 3, false, true)
		yy += (40 + label_height)
		
		// Ease out
		textfield_group_add("frameeditoreaseoutx", floor(tl_edit.value[e_value.EASE_OUT_X] * 100), 0, action_tl_frame_ease_out_x, X, tab.keyframe.tbx_ease_out_x, null, 0.5, 0, 100)
		textfield_group_add("frameeditoreaseouty", floor(tl_edit.value[e_value.EASE_OUT_Y] * 100), 100, action_tl_frame_ease_out_y, Z, tab.keyframe.tbx_ease_out_y, null, 0.5, -no_limit, no_limit)
		draw_textfield_group("frameeditoreaseout", dx, yy, (dw/2) - 8, null, -no_limit, no_limit, 1, 3, false, true)
		yy += (40 + label_height)
		
		// Link ease in/out
		if (draw_button_icon("frameeditorlinkeaseinout", dx, yy, 24, 24, tab.keyframe.ease_link, icons.LINK, null, false, "tooltiplinkeaseinout"))
			tab.keyframe.ease_link = !tab.keyframe.ease_link
		
		// Copy/paste/reset ease
		if (context_menu_name = "")
			context_menu_group = context_menu_group_temp
		
		draw_button_icon("frameeditoreasecopy", dx + 28, yy, 24, 24, false, icons.COPY, action_group_copy, false, "contextmenugroupcopy")
		draw_button_icon("frameeditoreasepaste", dx + (28 * 2), yy, 24, 24, false, icons.PASTE, action_group_paste, context_group_copy_list[|context_menu_group] = null, "contextmenugrouppaste")
		draw_button_icon("frameeditoreasereset", dx + (28 * 3), yy, 24, 24, false, icons.RESET, action_group_reset, false, "contextmenugroupreset")
		
		// Draw curve editor
		draw_bezier_graph(dx + dw/2, dy, dw/2, tab_control_h, [tl_edit.value[e_value.EASE_IN_X], tl_edit.value[e_value.EASE_IN_Y], tl_edit.value[e_value.EASE_OUT_X], tl_edit.value[e_value.EASE_OUT_Y]], tab.keyframe.ease_link)
		
		context_menu_group_temp = null
		
		tab_next()
	}
	
	// Visible
	tab_control_switch()
	draw_switch("frameeditorvisible", dx, dy, tl_edit.value[e_value.VISIBLE], action_tl_frame_visible)
	tab_next()
	
	// Colour tag (v39 Brooks): 5 coloured tags for keyframes.
	// KEYFRAME_TAG stores accent index + 1 (0 = no tag); the five
	// tags are red/yellow/green/blue/purple from the theme accent
	// list (same colours as object colour tags). Applies to the
	// selected keyframes, like Visible/Transition above.
	draw_label(text_get("frameeditorcolortag"), dx, dy + 12, fa_left, fa_middle, c_text_secondary, a_text_secondary, font_label)
	dy += 26
	tab_control(20)
	var tag_accents = [0, 2, 3, 6, 7];
	var curtag = tl_edit.value[e_value.KEYFRAME_TAG];
	for (var ti = -1; ti < 5; ti++)
	{
		var px = dx + (24 * (ti + 1));
		var tagval = (ti < 0 ? 0 : tag_accents[ti] + 1);
		if (ti < 0)
		{
			draw_outline(px + 1, dy + 1, 18, 18, 1, c_border, a_border)
			draw_image(spr_icons, icons.CLOSE_SMALL, px + 10, dy + 10, 1, 1, c_text_secondary, a_text_secondary)
		}
		else
			draw_box(px, dy, 20, 20, false, setting_theme.accent_list[tag_accents[ti]], 1)
		if (curtag = tagval)
			draw_outline(px, dy, 20, 20, 2, c_white, 1)
		if (content_mouseon && app_mouse_box(px, dy, 20, 20))
		{
			mouse_cursor = cr_handpoint
			tip_set(text_get(ti < 0 ? "contextmenucolornone" : "contextmenucolor" + string(tag_accents[ti])), px, dy, 20, 20)
			if (mouse_left_pressed)
				action_tl_frame_keyframe_tag(tagval)
		}
	}
	tab_next()
}
