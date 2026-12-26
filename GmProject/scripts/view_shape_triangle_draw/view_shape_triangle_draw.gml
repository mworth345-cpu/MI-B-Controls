/// view_shape_triangle_draw(p1, p2, p3)
/// @arg p1
/// @arg p2
/// @arg p3

function view_shape_triangle_draw(p1, p2, p3)
{
	if (view_control_gizmo_draw_hidden) // v11: hidden gizmo, state updates still ran
		return 0
	
	var color, alpha;
	color = draw_get_color()
	alpha = draw_get_alpha()

	// v11: content px -> surface px at the draw boundary (see view_update_surface)
	draw_vertex_color(p1[X] * app.view_overlay_scale_x, p1[Y] * app.view_overlay_scale_y, color, alpha)
	draw_vertex_color(p2[X] * app.view_overlay_scale_x, p2[Y] * app.view_overlay_scale_y, color, alpha)
	draw_vertex_color(p3[X] * app.view_overlay_scale_x, p3[Y] * app.view_overlay_scale_y, color, alpha)
}
