/// point3D_plane_intersect(origin, normal, raypos, direction)
/// @arg origin
/// @arg normal
/// @arg raypos
/// @arg direction

function point3D_plane_intersect(planepos, planenormal, raypos, raydir)
{
	// v19: signed denominator. max(dot, 0.0001) turned every negative
	// dot (camera on the other side of the plane normal, e.g. Shift+X
	// plane lock viewed from -X) into a near-zero divisor, flinging
	// the object to a huge random location. Near-parallel ray: no move.
	var denom = vec3_dot(planenormal, raydir);
	if (abs(denom) < 0.0001)
		return planepos
	var dist = vec3_dot(vec3_sub(planepos, raypos), planenormal) / denom;
	
	return vec3_add(raypos, vec3_mul(raydir, dist))
}
