/// app_event_draw()

function app_event_draw()
{
	delta = clamp(delta_time / (1000000 / 60), 0.5, 1.5)
	
	// v10 idle frame cap (default off): skip only the draw; step already ran
	// this tick, and C++ skips Present via idle_cap_skip_present so the last
	// presented frame stays on screen (no swapchain flip flicker).
	if (app_idle_frame_cap())
		return 0
	
	draw_set_font(font_label)
	draw_set_color(c_text_main)
	
	window_draw()
}
