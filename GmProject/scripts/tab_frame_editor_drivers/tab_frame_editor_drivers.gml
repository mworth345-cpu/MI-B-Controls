/// tab_frame_editor_drivers()
/// @desc v23 Drivers, v24 HCl-style "Driven by" panel (Brooks
/// screenshots): driver tabs 1-4 (kept 4 slots, * = source set),
/// Source / Source value / Sets dropdowns, Map a range + ?
/// (input range remapped onto output range, clamped, before
/// ratio+offset), Ratio, Offset, Remove driver button.
/// driven = map(source channel) * ratio + offset.
/// Offset auto-captured on target/source/dest/map pick so
/// nothing jumps. Bakeable via Bake transform to keyframes
/// (Bake & Remove clears driver targets; map values inert).

function tab_frame_editor_drivers()
{
	if (!tl_edit.value_type[e_value_type.TRANSFORM_POS] || tl_edit.type = e_tl_type.PATH_POINT)
		return 0
	tab_control_switch()
	draw_button_collapse("drivers", collapse_map[?"drivers"], null, true, "frameeditordrivers", "frameeditordriverstip")
	tab_next()
	if (!collapse_map[?"drivers"])
		return 0
	tab_collapse_start()
	if (tab.constraints.driver_tbx_init != true)
	{
		for (var i = 0; i < 4; i++)
		{
			tab.constraints.tbx_driver_ratio[i] = new_textbox_ndecimals()
			tab.constraints.tbx_driver_offset[i] = new_textbox_ndecimals()
			for (var j = 0; j < 4; j++)
				tab.constraints.tbx_driver_map[i * 4 + j] = new_textbox_ndecimals()
		}
		tab.constraints.driver_tab = 0
		tab.constraints.driver_tbx_init = true
	}

	// Driver tabs 1-4 (* marks a slot with a source set)
	var slot = clamp(round(tab.constraints.driver_tab), 0, 3);
	tab_control_togglebutton()
	for (var i = 0; i < 4; i++)
	{
		var _tabname = "frameeditordriverstab" + string(i + 1)
		if (tl_edit.value[e_value.DRIVER1_TARGET + i * 5] != null)
			_tabname += "active"
		togglebutton_add(_tabname, null, i, slot = i, tab_frame_editor_driver_tab)
	}
	draw_togglebutton("frameeditordriversdriver", dx, dy, true, true)
	tab_next()

	var base = e_value.DRIVER1_TARGET + slot * 5;
	var mbase = e_value.DRIVER1_MAP + slot * 5;
	var targetscript, sourcescript, destscript, ratioscript, offsetscript;
	if (slot = 0)
	{
		targetscript = action_tl_frame_driver1_target
		sourcescript = action_tl_frame_driver1_source
		destscript = action_tl_frame_driver1_dest
		ratioscript = action_tl_frame_driver1_ratio
		offsetscript = action_tl_frame_driver1_offset
	}
	else if (slot = 1)
	{
		targetscript = action_tl_frame_driver2_target
		sourcescript = action_tl_frame_driver2_source
		destscript = action_tl_frame_driver2_dest
		ratioscript = action_tl_frame_driver2_ratio
		offsetscript = action_tl_frame_driver2_offset
	}
	else if (slot = 2)
	{
		targetscript = action_tl_frame_driver3_target
		sourcescript = action_tl_frame_driver3_source
		destscript = action_tl_frame_driver3_dest
		ratioscript = action_tl_frame_driver3_ratio
		offsetscript = action_tl_frame_driver3_offset
	}
	else
	{
		targetscript = action_tl_frame_driver4_target
		sourcescript = action_tl_frame_driver4_source
		destscript = action_tl_frame_driver4_dest
		ratioscript = action_tl_frame_driver4_ratio
		offsetscript = action_tl_frame_driver4_offset
	}

	var text;
	if (tl_edit.value[base] != null && instance_exists(tl_edit.value[base]))
		text = tl_edit.value[base].display_name
	else
		text = text_get("listnone")
	tab_control_menu()
	draw_button_menu("frameeditordriverstarget", e_menu.TIMELINE, dx, dy, dw, 24, tl_edit.value[base], text, targetscript)
	tab_next()
	tab_control_menu()
	draw_button_menu("frameeditordriverssource", e_menu.LIST, dx, dy, dw, 24, tl_edit.value[base + 1], text_get("frameeditordriverschannel" + string(clamp(round(tl_edit.value[base + 1]), 0, 11))), sourcescript)
	tab_next()
	tab_control_menu()
	draw_button_menu("frameeditordriversdest", e_menu.LIST, dx, dy, dw, 24, tl_edit.value[base + 2], text_get("frameeditordriverschannel" + string(clamp(round(tl_edit.value[base + 2]), 0, 11))), destscript)
	tab_next()

	// Map a range + ? help
	axis_edit = slot
	tab_control_checkbox()
	draw_checkbox("frameeditordriversmap", dx, dy, tl_edit.value[mbase], action_tl_frame_driver_map, "frameeditordriversmaptip")
	tab_next()
	if (tl_edit.value[mbase])
	{
		var maplabels = ["frameeditordriversmapinmin", "frameeditordriversmapinmax", "frameeditordriversmapoutmin", "frameeditordriversmapoutmax"];
		for (var j = 0; j < 4; j++)
		{
			axis_edit = slot * 4 + j
			tab_control_dragger()
			draw_dragger(maplabels[j], dx, dy, dragger_width, tl_edit.value[mbase + 1 + j], 0.1, -no_limit, no_limit, (j = 1 || j = 3), snap_min, tab.constraints.tbx_driver_map[slot * 4 + j], action_tl_frame_driver_map_value)
			tab_next()
		}
	}

	tab_control_dragger()
	draw_dragger("frameeditordriversratio", dx, dy, dragger_width, tl_edit.value[base + 3], 0.01, -no_limit, no_limit, 1, snap_min, tab.constraints.tbx_driver_ratio[slot], ratioscript, null, true, tl_edit.value[base] = null)
	tab_next()
	tab_control_dragger()
	draw_dragger("frameeditordriversoffset", dx, dy, dragger_width, tl_edit.value[base + 4], 0.1, -no_limit, no_limit, 0, snap_min, tab.constraints.tbx_driver_offset[slot], offsetscript, null, true, tl_edit.value[base] = null)
	tab_next()

	tab_control(ui_px(32))
	if (draw_button_label("frameeditordriversremove", dx, dy, dw, icons.DELETE, e_button.SECONDARY, null, e_anchor.LEFT, tl_edit.value[base] = null))
		action_tl_frame_driver_remove(slot)
	tab_next()

	tab_collapse_end()
}

function tab_frame_editor_driver_tab(slot)
{
	tab.constraints.driver_tab = slot
}
