/// view_shape_line_draw(point1, point2)
/// @arg point1
/// @arg point2

function view_shape_line_draw(point1, point2)
{
	if (view_control_gizmo_draw_hidden) // v11: hidden gizmo, state updates still ran
		return 0
	
	render_set_culling(false)
	// v11: points are content px; primitive coords are surface px, so
	// scale at the draw boundary (1 at 100% viewport resolution scale)
	draw_line_width(point1[@ X] * app.view_overlay_scale_x, point1[@ Y] * app.view_overlay_scale_y, point2[@ X] * app.view_overlay_scale_x, point2[@ Y] * app.view_overlay_scale_y, max(1, 2 * app.view_overlay_scale_x))
	render_set_culling(true)
}
