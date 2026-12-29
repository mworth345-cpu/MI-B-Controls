/// tl_update_matrix([paths, updateik, updatepose])
/// @arg [paths
/// @arg updateik
/// @arg updatepose]
/// @desc Updates matrixes and positions.

function tl_update_matrix(usepaths = false, updateik = true, updatepose = false)
{
	var start, curtl, tlamount, bend, pos, rot, sca, par, matrixnoscale, hasik, lasttex, ikblend, posebend;
	var inhalpha, inhcolor, inhglowcolor, inhvis, inhbend, inhtex, inhsurf, inhsubsurf;
	tlamount = ds_list_size(app.project_timeline_list)
	posebend = [0, 0, 0]
	
	if (object_index = obj_timeline)
		start = ds_list_find_index(app.project_timeline_list, id)
	else
		start = 0
	
	if (start = -1)
		return 0

	// v19 Copy Transform constraints: a constrained timeline must
	// re-evaluate when only its TARGET moved (MICB left it stale
	// until something else dirtied it). v26 (Brooks, speed): do
	// NOT blanket re-mark every constrained timeline every
	// update -- only mark one when a target (or a target's
	// ancestor, whose update will move the target) is dirty, to
	// a fixpoint so chains A<-B<-C propagate. Own value changes
	// and parent updates already mark the timeline itself
	// (tl_update_values_ease / child propagation below), which
	// also covers Limit-only timelines (no target to watch).
	if (start = 0)
		copy_constraint_mark_dirty()

	// v66 (Brooks): v39 copy transform semantics unchanged,
	// only the evaluation order is faster to register. Children
	// of a constrained object used to trail it by a frame when
	// the loop had already passed them (they were only marked
	// dirty when the parent evaluated). Descendants are now
	// pre-marked in copy_constraint_mark_dirty, a dirty parent
	// or target ancestor evaluates first below, and this bounded
	// settle repeat catches anything marked mid-pass after the
	// loop passed it. It breaks as soon as nothing is dirty, so
	// a normal pass costs one extra list scan. Inherit-pose and
	// path timelines clear their flag when delayed, so they
	// never keep the settle alive.
	var _settle_pass = 0;
	repeat (4)
	{
	_settle_pass++
	if (start = 0)
		app.copy_perf_settle_passes++ // v72 measure only

	for (var i = start; i < tlamount; i++)
	{
		curtl = app.project_timeline_list[|i]
		
		// Update children (collect inherit-pose once, not per settle pass)
		if (_settle_pass = 1 && updateik && !updatepose && (curtl.type = e_tl_type.CHARACTER || curtl.type = e_tl_type.SPECIAL_BLOCK || curtl.type = e_tl_type.MODEL))
			for (var t = 0; t < ds_list_size(curtl.tree_list); t++)
				if (curtl.tree_list[|t].inherit_pose)
					array_add(app.project_inherit_pose_array, curtl.tree_list[|t])
		
		if (!curtl.update_matrix)
			continue

		// v66: parent first. A child must never evaluate with its
		// parent's old matrix: if an ancestor is still dirty (it
		// sits later in the list, or only became dirty mid-pass),
		// evaluate the highest dirty ancestor first. Its pass
		// updates the children after it, so re-check the flag.
		if (!array_contains(app.copy_constraint_evaluating, curtl))
		{
			var _anc = copy_constraint_dirty_ancestor(curtl);
			if (_anc != null && !array_contains(app.copy_constraint_evaluating, _anc))
			{
				array_add(app.copy_constraint_evaluating, curtl)
				with (_anc)
					tl_update_matrix(false, false, false)
				copy_constraint_evaluating_pop()
				if (!curtl.update_matrix)
					continue
			}
		}

		// v19: update constraint targets first if they sit later in
		// the list (MICB read last frame's matrix = one-frame lag /
		// random-looking results). Cycle guard: a target already
		// being evaluated up-stack is left as-is, never recursed.
		if (!array_contains(app.copy_constraint_evaluating, curtl))
		{
			var _targets;
			if (!app.copy_constraint_cache_dirty && is_array(curtl.copy_cached_targets))
				_targets = curtl.copy_cached_targets // v72: no 13-array rebuild per dirty timeline
			else
			{
			_targets = [];
			_targets[0] = curtl.value[e_value.POS_TARGET]
			_targets[1] = curtl.value[e_value.ROT_TARGET]
			_targets[2] = curtl.value[e_value.SCALE_TARGET]
			_targets[3] = curtl.value[e_value.BEND_TARGET]
			_targets[4] = curtl.value[e_value.BEND_IK_TARGET]
			_targets[5] = curtl.value[e_value.DRIVER1_TARGET]
			_targets[6] = curtl.value[e_value.DRIVER2_TARGET]
			_targets[7] = curtl.value[e_value.DRIVER3_TARGET]
			_targets[8] = curtl.value[e_value.DRIVER4_TARGET]
			_targets[9] = curtl.value[e_value.DRIVER5_TARGET]
			_targets[10] = curtl.value[e_value.LOOK_AT_TARGET]
			_targets[11] = curtl.value[e_value.IK_CHAIN_TARGET]
			_targets[12] = curtl.value[e_value.IK_CHAIN_POLE_TARGET]
			}
			for (var _ti = 0; _ti < 13; _ti++)
			{
				var _tgt = _targets[_ti];
				// v66: a target whose ancestor is dirty will move
				// when that ancestor evaluates, even if the target
				// itself is not marked yet (child of a constrained
				// object). Update the highest dirty ancestor first
				// instead of reading the target's old matrix.
				if (_tgt != null && _tgt != curtl && instance_exists(_tgt) && !_tgt.update_matrix)
				{
					var _tanc = copy_constraint_dirty_ancestor(_tgt);
					if (_tanc != null)
						_tgt = _tanc
				}
				if (_tgt != null && _tgt != curtl && instance_exists(_tgt) && _tgt.update_matrix && !array_contains(app.copy_constraint_evaluating, _tgt))
				{
					array_add(app.copy_constraint_evaluating, curtl)
					with (_tgt)
						tl_update_matrix(false, false, false)
					copy_constraint_evaluating_pop()
				}
			}
		}
		
		// Delay timeline update if we inherit pose
		if (updateik && !updatepose && (array_length(app.project_inherit_pose_array) > 0) && array_contains(app.project_inherit_pose_array, curtl))
		{
			curtl.update_matrix = false
			continue
		}
		
		if (usepaths && (curtl.type = e_tl_type.PATH || curtl.type = e_tl_type.PATH_POINT))
		{
			curtl.update_matrix = false
			continue
		}
		
		// v68: if other timelines constrain to this one, snapshot
		// what they read (matrix, final bend, driver finals) so
		// the end of the evaluation can tell whether it actually
		// changed. A dependent that already evaluated this call
		// (constraint cycle: Torso copies Body, Body Bend IK
		// targets Torso) is re-marked by copy_constraint_mark_dirty
		// only when this stamp moves, so the copy object itself
		// settles in the same frame instead of trailing the
		// target by a frame, and converged cycles stop instead
		// of ping-ponging through every settle pass while dragging.
		var _snap = null;
		if (app.copy_target_map != null && ds_map_exists(app.copy_target_map, curtl))
			_snap = [array_copy_1d(curtl.matrix), curtl.value_inherit[e_value.BEND_ANGLE_X], curtl.value_inherit[e_value.BEND_ANGLE_Y], curtl.value_inherit[e_value.BEND_ANGLE_Z], curtl.driver_eval_pos_x, curtl.driver_eval_pos_y, curtl.driver_eval_pos_z, curtl.driver_eval_rot_x, curtl.driver_eval_rot_y, curtl.driver_eval_rot_z, curtl.driver_eval_sca_x, curtl.driver_eval_sca_y, curtl.driver_eval_sca_z]

		with (curtl)
		{
			// Get parent matrix
			if (parent != app)
			{
				if (inherit_rot_point)
					matrix_parent = array_copy_1d(parent.matrix_render)
				else
					matrix_parent = array_copy_1d(parent.matrix)
				
				// Parent is a body part and we're locked to bended half
				if (parent.type = e_tl_type.BODYPART && lock_bend && parent.model_part != null && parent.model_part.bend_part != null)
				{
					bend = vec3(parent.value_inherit[e_value.BEND_ANGLE_X], parent.value_inherit[e_value.BEND_ANGLE_Y], parent.value_inherit[e_value.BEND_ANGLE_Z]);
					matrix_parent = matrix_multiply(copy_bend_matrix_cached(parent, bend), matrix_parent)
				}
			}
			else
				matrix_parent = MAT_IDENTITY
			
			// Orient to path object
			if (usepaths)
			{
				var path = value[e_value.PATH_OBJ];
				if (path != null && array_length(path.path_table) > 0)
				{
					var offset, angle, curpos, mat;
					offset = value[e_value.PATH_OFFSET]
					angle = 0
				
					// Get current position
					curpos = tl_path_offset_get_position(path, offset)
				
					// Make rotation matrix and add path position
					var n, t;
					n = vec3_normalize([curpos[PATH_NORMAL_X], curpos[PATH_NORMAL_Y], curpos[PATH_NORMAL_Z]])
					t = vec3_normalize([curpos[PATH_TANGENT_X], curpos[PATH_TANGENT_Y], curpos[PATH_TANGENT_Z]])
				
					mat = matrix_create_rotate_to(t, n)
				
					// If path is closed, check if object is before/after ends
					if (!path.path_closed)
					{
						if (value[e_value.PATH_OFFSET] <= 0)
							curpos = tl_path_offset_get_position(path, 0)
						else if (value[e_value.PATH_OFFSET] >= path.path_length)
							curpos = tl_path_offset_get_position(path, path.path_length)
					}
				
					mat = matrix_multiply(mat, matrix_create(curpos, vec3(0), vec3(1)))
				
					matrix_parent = matrix_multiply(matrix_parent, mat)
				
					if (is_array(path.matrix))
						matrix_parent = matrix_multiply(matrix_parent, path.matrix)
				}
			}
			
			// Add body part position and rotation
			if (type = e_tl_type.BODYPART && model_part != null)
			{
				// v26: part offset matrix is static per model part;
				// cache it instead of rebuilding (sin/cos) per update.
				if (!is_array(copy_cache_part_mat) || copy_cache_part_mat[0] != model_part || copy_cache_part_mat[1] != (part_of != null))
					copy_cache_part_mat = [model_part, (part_of != null), matrix_create((part_of != null ? model_part.position : point3D(0, 0, 0)), model_part.rotation, vec3(1))]
				matrix_parent = matrix_multiply(copy_cache_part_mat[2], matrix_parent)
			}
			
			// Create main matrix
			pos = point3D(value[e_value.POS_X], value[e_value.POS_Y], value[e_value.POS_Z])
			rot = vec3(value[e_value.ROT_X], value[e_value.ROT_Y], value[e_value.ROT_Z])
			sca = vec3(value[e_value.SCA_X], value[e_value.SCA_Y], value[e_value.SCA_Z])
			// v19 Copy Scale constraint: adjust local sca before the
			// matrix is built (MICB multiplied scale onto the finished
			// matrix, double-applying own scale and scaling in world
			// axes under rotation). v22: + COPY_SCALE_OFFSET_* on the
			// desired scale (default 0; a disabled axis / blend 0
			// keeps own scale, offset included, like pos/rot).
			var _scblend = clamp(value[e_value.COPY_SCALE_BLEND], 0, 1);
			if (_scblend > 0 && value[e_value.SCALE_TARGET] != null && value[e_value.SCALE_TARGET] != id && instance_exists(value[e_value.SCALE_TARGET]))
				for (var _sci = X; _sci <= Z; _sci++)
				{
					if (!value[e_value.COPY_SCALE_X + _sci])
						continue
					sca[_sci] = lerp(sca[_sci], value[e_value.SCALE_TARGET].value[e_value.SCA_X + _sci] + value[e_value.COPY_SCALE_OFFSET_X + _sci], _scblend)
					if (sca[_sci] = 0)
						sca[_sci] = 0.0001 // never a singular matrix
				}
			
			// v23 Drivers: driven local channels replace authored
			// pos/rot/sca (bend via driver_bend_* below).
			var _drv = tl_driver_apply(pos, rot, sca);
			pos = _drv[0]; rot = _drv[1]; sca = _drv[2]
			// v23 Limit Scale: after Copy Scale + Drivers, before
			// the matrix / driver_eval_sca_* finals are stored.
			sca = tl_limit_apply_group(sca, 2)
			for (var _di = X; _di <= Z; _di++)
				if (sca[_di] = 0) sca[_di] = 0.0001
			driver_eval_pos_x = pos[X]; driver_eval_pos_y = pos[Y]; driver_eval_pos_z = pos[Z];
			driver_eval_rot_x = rot[X]; driver_eval_rot_y = rot[Y]; driver_eval_rot_z = rot[Z];
			driver_eval_sca_x = sca[X]; driver_eval_sca_y = sca[Y]; driver_eval_sca_z = sca[Z];
			matrix_local = matrix_create(pos, rot, sca)
			matrix = matrix_multiply(matrix_local, matrix_parent)
			
			hasik = (array_length(part_joints_matrix) > 0 && value[e_value.IK_TARGET] != null)
			
			// Remove old rotation and re-add own
			if (!inherit_rotation)
			{
				matrix_remove_rotation(matrix)
				matrix = matrix_multiply(matrix_create(point3D(0, 0, 0), rot, vec3(1)), matrix) // v26: rot = post-driver, authored ROT would discard Drivers
			}
			
			// Get current matrix for IK
			matrix_parent_pre_ik = array_copy_1d(matrix)
			
			// Add IK orientation
			if (hasik)
				matrix = matrix_multiply(part_joints_matrix[0], matrix)
			
			// Check body part model timeline is "Inherit pose" is enabled, look at parent of root model and search for matching body parts to inherit from
			posebend = [0, 0, 0]
			
			if (updatepose && part_of != null && part_of.inherit_pose && part_of.parent != app)
			{
				var posetl = null;
				with (part_of.parent)
					posetl = tl_part_find(other.model_part_name);
				
				if (posetl != null)
				{
					// Local orientation
					matrix = matrix_multiply(posetl.matrix_local, matrix)
					
					// Bend
					for (var j = X; j <= Z; j++)
						posebend[j] = posetl.value_inherit[e_value.BEND_ANGLE_X + j]
					
					// IK
					if (array_length(posetl.part_joints_matrix) > 0 && posetl.value[e_value.IK_TARGET] != null)
						matrix = matrix_multiply(posetl.part_joints_matrix[0], matrix)
				}
			}
			
			// No scale or "resize" mode
			if (scale_resize || !inherit_scale || type = e_tl_type.PARTICLE_SPAWNER)
			{
				// Get actual scale
				tl = id
				
				while (true)
				{
					par = tl.parent;
					if (!tl.inherit_scale || par = app)
						break
					sca = vec3_mul(sca, vec3(par.value[e_value.SCA_X], par.value[e_value.SCA_Y], par.value[e_value.SCA_Z]))
					tl = par
				}
				
				// Remove scale
				var parmat;
				
				matrix_remove_scale(matrix_parent)
				parmat = array_copy_1d(matrix_parent)
				
				// Remove rotation
				if (!inherit_rotation)
					matrix_remove_rotation(parmat)
				
				matrixnoscale = matrix_multiply(matrix_create(pos, rot, vec3(1)), parmat);
				
				if (hasik)
					matrixnoscale = matrix_multiply(part_joints_matrix[0], matrixnoscale)
				
				for (var p = 0; p < 11; p++)
					matrix[p] = matrixnoscale[p]
				
				// Re-add calculated or own scale
				if (inherit_scale)
					matrix = matrix_multiply(matrix_create(point3D(0, 0, 0), vec3(0), sca), matrix)
				else
					// sca (not raw SCA values) so Copy Scale still
					// applies when inherit_scale is off; sca is the
					// un-multiplied own scale in this branch.
					matrix = matrix_multiply(matrix_create(point3D(0, 0, 0), vec3(0), sca), matrix)
			}
			
			// Replace position
			if (!inherit_position)
			{
				matrix_remove_rotation(matrix_parent)
				matrix[MAT_X] = pos[X]
				matrix[MAT_Y] = pos[Y]
				matrix[MAT_Z] = pos[Z]
			}
			
			// v19 Copy Transform constraints (live, per frame)
			tl_update_copy_constraints()
			// v24 Look-at constraint: after Copy, before Limit.
			tl_update_look_at_constraint()
			// v23 Limit Position/Rotation: evaluated LAST, after
			// authored + parent/IK/pose + Drivers + Copy Transform.
			tl_limit_apply_pos_rot()
			
			// v71 IK Chain (Brooks): apply the solver delta for
			// this joint (rotation about its authored origin,
			// composed after the parent chain total so children
			// settle same frame), capture the authored matrix
			// (pre-delta, ancestor deltas removed) the solver
			// reads, then run the solver when this timeline is
			// a chain end. Only tracked timelines pay for the
			// matrix inverses; plain scenes skip this entirely.
			var _ikc_parent_total = null;
			if (parent != app && is_array(parent.ik_chain_total_mat))
				_ikc_parent_total = parent.ik_chain_total_mat
			if (is_array(ik_chain_delta_mat) || ik_chain_in_chain || value[e_value.IK_CHAIN_TARGET] != null || _ikc_parent_total != null)
			{
				var _ikc_pre = array_copy_1d(matrix);
				if (_ikc_parent_total != null)
					ik_chain_authored_mat = matrix_multiply(_ikc_pre, matrix_inverse(array_copy_1d(_ikc_parent_total)))
				else
					ik_chain_authored_mat = _ikc_pre
				// Stored delta is the joint total: final =
				// authored * delta, so ancestor corrections are
				// already inside it and children settle exactly.
				if (is_array(ik_chain_delta_mat))
				{
					matrix = matrix_multiply(ik_chain_authored_mat, ik_chain_delta_mat)
					ik_chain_total_mat = ik_chain_delta_mat
				}
				else
					ik_chain_total_mat = _ikc_parent_total
			}
			else
			{
				ik_chain_authored_mat = null
				ik_chain_total_mat = null
			}
			tl_update_ik_chain_constraint()
			
			// Create rotation point
			if (type = e_tl_type.CAMERA && value[e_value.CAM_ROTATE])
			{
				world_pos_rotate = point3D(matrix[MAT_X], matrix[MAT_Y], matrix[MAT_Z])
				matrix[MAT_X] += lengthdir_x(value[e_value.CAM_ROTATE_DISTANCE], value[e_value.CAM_ROTATE_ANGLE_XY] + 90) * lengthdir_x(1, value[e_value.CAM_ROTATE_ANGLE_Z])
				matrix[MAT_Y] += lengthdir_y(value[e_value.CAM_ROTATE_DISTANCE], value[e_value.CAM_ROTATE_ANGLE_XY] + 90) * lengthdir_x(1, value[e_value.CAM_ROTATE_ANGLE_Z])
				matrix[MAT_Z] += lengthdir_z(value[e_value.CAM_ROTATE_DISTANCE], value[e_value.CAM_ROTATE_ANGLE_Z])
			}
			
			// Set world position
			world_pos = point3D(matrix[MAT_X], matrix[MAT_Y], matrix[MAT_Z])
			
			// Add rotation point
			matrix_render = matrix_multiply(matrix_create(point3D_mul(rot_point_render, -1), vec3(0), vec3(1)), matrix)
			
			// Scale for position controls
			value_inherit[e_value.SCA_X] = 1
			value_inherit[e_value.SCA_Y] = 1
			value_inherit[e_value.SCA_Z] = 1
			tl = id
			
			while (1)
			{
				par = tl.parent
				if (par = app)
					break
			
				value_inherit[e_value.SCA_X] *= par.value[e_value.SCA_X]
				value_inherit[e_value.SCA_Y] *= par.value[e_value.SCA_Y]
				value_inherit[e_value.SCA_Z] *= par.value[e_value.SCA_Z]
				
				if (!par.inherit_scale)
					break
				tl = par
			}
			
			// Inherit
			lasttex = value_inherit[e_value.TEXTURE_OBJ]
			ikblend = value[e_value.IK_BLEND] * hasik
			value_inherit[e_value.ALPHA] = value[e_value.ALPHA] // Multiplied
			value_inherit[e_value.RGB_ADD] = value[e_value.RGB_ADD] // Added
			value_inherit[e_value.RGB_SUB] = value[e_value.RGB_SUB] // Added
			value_inherit[e_value.RGB_MUL] = value[e_value.RGB_MUL] // Multiplied
			value_inherit[e_value.HSB_ADD] = value[e_value.HSB_ADD] // Added
			value_inherit[e_value.HSB_SUB] = value[e_value.HSB_SUB] // Added
			value_inherit[e_value.HSB_MUL] = value[e_value.HSB_MUL] // Multiplied
			value_inherit[e_value.MIX_COLOR] = value[e_value.MIX_COLOR] // Added
			value_inherit[e_value.GLOW_COLOR] = value[e_value.GLOW_COLOR] // Multiplied
			value_inherit[e_value.MIX_PERCENT] = value[e_value.MIX_PERCENT] // Added
			value_inherit[e_value.EMISSIVE] = value[e_value.EMISSIVE] // Added
			value_inherit[e_value.METALLIC] = value[e_value.METALLIC] // Added
			value_inherit[e_value.ROUGHNESS] = value[e_value.ROUGHNESS] // Added
			value_inherit[e_value.SUBSURFACE] = value[e_value.SUBSURFACE] // Added
			value_inherit[e_value.SUBSURFACE_RADIUS_RED] = value[e_value.SUBSURFACE_RADIUS_RED] // Multiplied
			value_inherit[e_value.SUBSURFACE_RADIUS_GREEN] = value[e_value.SUBSURFACE_RADIUS_GREEN] // Multiplied
			value_inherit[e_value.SUBSURFACE_RADIUS_BLUE] = value[e_value.SUBSURFACE_RADIUS_BLUE] // Multiplied
			value_inherit[e_value.SUBSURFACE_COLOR] = value[e_value.SUBSURFACE_COLOR] // Multiplied
			value_inherit[e_value.WIND_INFLUENCE] = value[e_value.WIND_INFLUENCE] // Multiplied
			value_inherit[e_value.VISIBLE] = value[e_value.VISIBLE]
			value_inherit[e_value.BEND_ANGLE_X] = driver_bend_x * (1 - ikblend) // v23 driver bend
			value_inherit[e_value.BEND_ANGLE_Y] = driver_bend_y * (1 - ikblend)
			value_inherit[e_value.BEND_ANGLE_Z] = driver_bend_z * (1 - ikblend)
			value_inherit[e_value.TEXTURE_OBJ] = value[e_value.TEXTURE_OBJ] // Overwritten
			value_inherit[e_value.TEXTURE_MATERIAL_OBJ] = value[e_value.TEXTURE_MATERIAL_OBJ] // Overwritten
			value_inherit[e_value.TEXTURE_NORMAL_OBJ] = value[e_value.TEXTURE_NORMAL_OBJ] // Overwritten
			
			inhalpha = true
			inhcolor = true
			inhglowcolor = true
			inhvis = true
			inhbend = true
			inhtex = true
			inhsurf = true
			inhsubsurf = true
			tl = id
			
			for (var j = X; j <= Z; j++)
				value_inherit[e_value.BEND_ANGLE_X + j] += posebend[j]
			
			while (true)
			{
				par = tl.parent;
				if (par = app)
					break
				
				if (!tl.inherit_alpha)
					inhalpha = false
				
				if (!tl.inherit_color)
					inhcolor = false
				
				if (!tl.inherit_glow_color)
					inhglowcolor = false
				
				if (!tl.inherit_visibility)
					inhvis = false
				
				if (!tl.inherit_bend)
					inhbend = false
				
				if (!tl.inherit_texture || tl.value[e_value.TEXTURE_OBJ] > 0)
					inhtex = false
				
				if (!tl.inherit_surface || tl.value[e_value.TEXTURE_MATERIAL_OBJ] > 0)
					inhsurf = false
				
				if (!tl.inherit_subsurface)
					inhsubsurf = false
				
				if (inhalpha)
					value_inherit[e_value.ALPHA] *= par.value[e_value.ALPHA]
				
				if (inhcolor)
				{
					if (par.value[e_value.RGB_ADD] != c_black)
						value_inherit[e_value.RGB_ADD] = color_add(value_inherit[e_value.RGB_ADD], par.value[e_value.RGB_ADD])
					
					if (par.value[e_value.RGB_SUB] != c_black)
						value_inherit[e_value.RGB_SUB] = color_add(value_inherit[e_value.RGB_SUB], par.value[e_value.RGB_SUB])
					
					if (par.value[e_value.RGB_MUL] != c_white)
						value_inherit[e_value.RGB_MUL] = color_multiply(value_inherit[e_value.RGB_MUL], par.value[e_value.RGB_MUL])
					
					if (par.value[e_value.HSB_ADD] != c_black)
						value_inherit[e_value.HSB_ADD] = color_add(value_inherit[e_value.HSB_ADD], par.value[e_value.HSB_ADD])
					
					if (par.value[e_value.HSB_SUB] != c_black)
						value_inherit[e_value.HSB_SUB] = color_add(value_inherit[e_value.HSB_SUB], par.value[e_value.HSB_SUB])
					
					if (par.value[e_value.HSB_MUL] != c_white)
						value_inherit[e_value.HSB_MUL] = color_multiply(value_inherit[e_value.HSB_MUL], par.value[e_value.HSB_MUL])
					
					if (par.value[e_value.MIX_COLOR] != c_black)
						value_inherit[e_value.MIX_COLOR] = color_add(value_inherit[e_value.MIX_COLOR], par.value[e_value.MIX_COLOR])
					
					value_inherit[e_value.MIX_PERCENT] = clamp(value_inherit[e_value.MIX_PERCENT] + par.value[e_value.MIX_PERCENT], 0, 1)
				}
				
				if (inhsurf)
				{
					value_inherit[e_value.TEXTURE_MATERIAL_OBJ] = par.value[e_value.TEXTURE_MATERIAL_OBJ]
					value_inherit[e_value.TEXTURE_NORMAL_OBJ] = par.value[e_value.TEXTURE_NORMAL_OBJ]
					value_inherit[e_value.METALLIC] = clamp(value_inherit[e_value.METALLIC] + par.value[e_value.METALLIC], 0, 1)
					value_inherit[e_value.ROUGHNESS] = clamp(value_inherit[e_value.ROUGHNESS] * par.value[e_value.ROUGHNESS], 0, 1)
					value_inherit[e_value.EMISSIVE] = (value_inherit[e_value.EMISSIVE] + par.value[e_value.EMISSIVE])
				}
				
				if (inhsubsurf)
				{
					value_inherit[e_value.SUBSURFACE] = value_inherit[e_value.SUBSURFACE] + par.value[e_value.SUBSURFACE]
					value_inherit[e_value.SUBSURFACE_RADIUS_RED] = clamp(value_inherit[e_value.SUBSURFACE_RADIUS_RED] * par.value[e_value.SUBSURFACE_RADIUS_RED], 0, 1)
					value_inherit[e_value.SUBSURFACE_RADIUS_GREEN] = clamp(value_inherit[e_value.SUBSURFACE_RADIUS_GREEN] * par.value[e_value.SUBSURFACE_RADIUS_GREEN], 0, 1)
					value_inherit[e_value.SUBSURFACE_RADIUS_BLUE] = clamp(value_inherit[e_value.SUBSURFACE_RADIUS_BLUE] * par.value[e_value.SUBSURFACE_RADIUS_BLUE], 0, 1)
					
					if (par.value[e_value.SUBSURFACE_COLOR] != c_white)
						value_inherit[e_value.SUBSURFACE_COLOR] = color_multiply(value_inherit[e_value.SUBSURFACE_COLOR], par.value[e_value.SUBSURFACE_COLOR])
				}
				
				if (inhglowcolor && (par.value[e_value.GLOW_COLOR] != c_white))
					value_inherit[e_value.GLOW_COLOR] = color_multiply(value_inherit[e_value.GLOW_COLOR], par.value[e_value.GLOW_COLOR])
				
				if (inhvis)
					value_inherit[e_value.VISIBLE] *= par.value[e_value.VISIBLE]
				
				if (inhbend)
				{
					value_inherit[e_value.BEND_ANGLE_X] += par.value[e_value.BEND_ANGLE_X]
					value_inherit[e_value.BEND_ANGLE_Y] += par.value[e_value.BEND_ANGLE_Y]
					value_inherit[e_value.BEND_ANGLE_Z] += par.value[e_value.BEND_ANGLE_Z]
				}
				
				if (inhtex)
					value_inherit[e_value.TEXTURE_OBJ] = par.value[e_value.TEXTURE_OBJ]
				
				value_inherit[e_value.WIND_INFLUENCE] *= par.value[e_value.WIND_INFLUENCE]
				
				tl = par
			}
			
			colors_ext = (value_inherit[e_value.ALPHA] < 1 ||
						  value_inherit[e_value.RGB_ADD] - value_inherit[e_value.RGB_SUB] != c_black ||
						  value_inherit[e_value.HSB_ADD] - value_inherit[e_value.HSB_SUB] != c_black ||
						  value_inherit[e_value.HSB_MUL] < c_white ||
						  value_inherit[e_value.MIX_PERCENT] > 0 ||
						  part_mixing_shapes)
			
			// Add bend angle from IK
			if (hasik)
				value_inherit[e_value.BEND_ANGLE_X] += part_joint_bend_angle * ikblend

			// v22 Copy Bend + v23 Bend IK constraints: after
			// own/pose/parent/IK bend inheritance, before the bend
			// shape update below (and before lock_bend children
			// read value_inherit). bend_pre_copy_* = bend before
			// BOTH constraints (Bake delta reference).
			bend_pre_copy_x = value_inherit[e_value.BEND_ANGLE_X]; bend_pre_copy_y = value_inherit[e_value.BEND_ANGLE_Y]; bend_pre_copy_z = value_inherit[e_value.BEND_ANGLE_Z];
			tl_update_bend_ik_constraint()
			tl_update_copy_bend_constraint()
			// v71 IK Chain bend share (mode Bend/Both): added
			// before Limit Bend so the limit still clamps it.
			if (is_array(ik_chain_bend_delta))
				for (var _ikbj = X; _ikbj <= Z; _ikbj++)
					value_inherit[e_value.BEND_ANGLE_X + _ikbj] += ik_chain_bend_delta[_ikbj]
			// v23 Limit Bend: after driver bend, Bend IK, Copy Bend.
			tl_limit_apply_bend()
			
			if ((value_inherit[e_value.ALPHA] * 1000) != 0)
			{
				// Update 3D planes if texture changed
				if (lasttex != value_inherit[e_value.TEXTURE_OBJ] && model_part != null && model_part.has_3d_plane)
					tl_update_model_shape()
				else
				// Update bend if angle changed
					tl_update_model_shape_bend()
			}
			
			// Update objects following this path
			if (type = e_tl_type.PATH)
			{
				with (obj_timeline)
				{
					if (value[e_value.PATH_OBJ] = other.id)
						update_matrix = true
				}
			}
			
			// Update path
			if (type = e_tl_type.PATH_POINT && parent != app && parent.type = e_tl_type.PATH)
				parent.path_update = true
			
			if (update_matrix)
			{
				// Update children
				for (var t = 0; t < ds_list_size(tree_list); t++)
					tree_list[|t].update_matrix = true
			}
			
			// Update render resource
			if (lasttex != value_inherit[e_value.TEXTURE_OBJ] && tl_get_visible())
				render_update_tl_resource()
			
			update_matrix = false
		}

		app.copy_eval_counter++
		curtl.copy_eval_seq = app.copy_eval_counter
		if (_snap = null || !matrix_equals(_snap[0], curtl.matrix)
			|| abs(_snap[1] - curtl.value_inherit[e_value.BEND_ANGLE_X]) > 0.0001
			|| abs(_snap[2] - curtl.value_inherit[e_value.BEND_ANGLE_Y]) > 0.0001
			|| abs(_snap[3] - curtl.value_inherit[e_value.BEND_ANGLE_Z]) > 0.0001
			|| abs(_snap[4] - curtl.driver_eval_pos_x) > 0.0001
			|| abs(_snap[5] - curtl.driver_eval_pos_y) > 0.0001
			|| abs(_snap[6] - curtl.driver_eval_pos_z) > 0.0001
			|| abs(_snap[7] - curtl.driver_eval_rot_x) > 0.0001
			|| abs(_snap[8] - curtl.driver_eval_rot_y) > 0.0001
			|| abs(_snap[9] - curtl.driver_eval_rot_z) > 0.0001
			|| abs(_snap[10] - curtl.driver_eval_sca_x) > 0.0001
			|| abs(_snap[11] - curtl.driver_eval_sca_y) > 0.0001
			|| abs(_snap[12] - curtl.driver_eval_sca_z) > 0.0001)
			curtl.copy_change_seq = app.copy_eval_counter
	}

	// v68: re-mark dependents whose target changed after they
	// evaluated (cycle back-edge), reusing the constrained list
	// built at the start of this call. No-op when nothing is
	// constrained, so plain drags pay no extra scan.
	if (start = 0 && array_length(app.copy_constrained_list) > 0)
		copy_constraint_mark_dirty(false)

	// v66 settle: anything still dirty was marked after the loop
	// passed it (child of a constrained object, dependent of a
	// mid-pass update). Repeat so it registers this frame.
	var _any_dirty = false;
	for (var _si = start; _si < tlamount; _si++)
		if (app.project_timeline_list[|_si].update_matrix)
		{
			_any_dirty = true
			break
		}
	if (!_any_dirty)
		break
	}

	update_matrix = false

	if (updateik)
	{
		if (app.project_ik_part_array = null)
		{
			app.project_ik_part_array = []
			with (obj_timeline)
				if (tl_supports_ik())
					array_add(app.project_ik_part_array, id)
		}
		
		tl_update_ik(app.project_ik_part_array)
	}
	
	// Update models with "inherit pose"
	if (updateik && !updatepose && array_length(app.project_inherit_pose_array) > 0)
	{
		for (var i = 0; i < array_length(app.project_inherit_pose_array); i++)
			app.project_inherit_pose_array[i].update_matrix = true
		
		with (app)
			tl_update_matrix(false, false, true)
		
		app.project_inherit_pose_array = []
	}
}

/// tl_update_copy_constraints()
/// @desc v19: live Copy Position/Rotation/Scale constraints (MICB
/// semantics, non-buggy evaluation). Runs inside with(curtl) in
/// tl_update_matrix, after the normal matrix is built; adjusts the
/// final matrix only, never keyframe values, so scrubbing/rendering
/// evaluate the same way and removing the target restores the
/// authored transform exactly. Fixes vs MICB: targets updated first
/// (no one-frame lag), constrained timelines re-marked every update
/// (no stale result when only the target moves), deleted/self/cycle
/// targets guarded, disabled rotation axis keeps own rotation
/// (MICB zeroed it), scale replaces own scale (MICB multiplied it
/// again on top of the matrix scale), blend is wrap-aware for
/// rotation. Stored as keyframe values with MICB names
/// (POS_TARGET etc.): stock Mine-imator ignores unknown values on
/// load (constraint lost if re-saved there, project still opens);
/// MICB/Simply Upscaled read the same names.
function tl_update_copy_constraints()
{
	var postarget = value[e_value.POS_TARGET];
	var rottarget = value[e_value.ROT_TARGET];
	var scataraget = value[e_value.SCALE_TARGET];
	if (postarget = null && rottarget = null && scataraget = null)
		return 0
	if (postarget = id || !instance_exists(postarget))
		postarget = null
	if (rottarget = id || !instance_exists(rottarget))
		rottarget = null
	if (scataraget = id || !instance_exists(scataraget))
		scataraget = null

	// Copy rotation: world orientation follows target (+offset)
	var rotblend = clamp(value[e_value.COPY_ROT_BLEND], 0, 1);
	if (rottarget != null && rotblend > 0 && (value[e_value.COPY_ROT_X] || value[e_value.COPY_ROT_Y] || value[e_value.COPY_ROT_Z]))
	{
		var tmat = array_copy_1d(rottarget.matrix);
		matrix_remove_scale(tmat)
		if (rottarget.type = e_tl_type.BODYPART && value[e_value.COPY_ROT_BEND] && rottarget.model_part != null && rottarget.model_part.bend_part != null)
		{
			var bendangle = vec3(rottarget.value_inherit[e_value.BEND_ANGLE_X], rottarget.value_inherit[e_value.BEND_ANGLE_Y], rottarget.value_inherit[e_value.BEND_ANGLE_Z]);
			tmat = matrix_multiply(copy_bend_matrix_cached(rottarget, bendangle), tmat)
		}
		tmat = matrix_multiply(copy_rot_offset_matrix_cached(), tmat)
		var ownmat = array_copy_1d(matrix);
		matrix_remove_scale(ownmat)
		var owneuler = view_control_rotate_euler_from_own(ownmat, vec3(value[e_value.ROT_X], value[e_value.ROT_Y], value[e_value.ROT_Z]));
		var deseuler = view_control_rotate_euler_from_own(tmat, owneuler);
		var finaleuler = vec3(0);
		for (var i = X; i <= Z; i++)
		{
			finaleuler[i] = owneuler[i]
			if (value[e_value.COPY_ROT_X + i])
				finaleuler[i] += angle_difference_fix(deseuler[i], owneuler[i]) * rotblend
		}
		matrix_remove_rotation(matrix)
		matrix = matrix_multiply(copy_euler_matrix_cached(finaleuler), matrix)
	}

	// Copy position: world position follows target
	var pblend = clamp(value[e_value.COPY_POS_BLEND], 0, 1);
	if (postarget != null && pblend > 0 && (value[e_value.COPY_POS_X] || value[e_value.COPY_POS_Y] || value[e_value.COPY_POS_Z]))
	{
		var desired;
		if (value[e_value.COPY_POS_CHILD])
		{
			// Child: own POS + offset expressed in target space
			var tmat2 = array_copy_1d(postarget.matrix);
			if (postarget.type = e_tl_type.BODYPART && value[e_value.COPY_POS_BEND] && postarget.model_part != null && postarget.model_part.bend_part != null)
			{
				var bendangle2 = vec3(postarget.value_inherit[e_value.BEND_ANGLE_X], postarget.value_inherit[e_value.BEND_ANGLE_Y], postarget.value_inherit[e_value.BEND_ANGLE_Z]);
				tmat2 = matrix_multiply(copy_bend_matrix_cached(postarget, bendangle2), tmat2)
			}
			desired = point3D_mul_matrix(point3D(driver_eval_pos_x + value[e_value.COPY_POS_OFFSET_X], driver_eval_pos_y + value[e_value.COPY_POS_OFFSET_Y], driver_eval_pos_z + value[e_value.COPY_POS_OFFSET_Z]), tmat2) // v26: post-driver base (MICB authored POS; Drivers compose, not overwritten)
		}
		else
			desired = point3D(driver_eval_pos_x + postarget.matrix[MAT_X] + value[e_value.COPY_POS_OFFSET_X],
				driver_eval_pos_y + postarget.matrix[MAT_Y] + value[e_value.COPY_POS_OFFSET_Y],
				driver_eval_pos_z + postarget.matrix[MAT_Z] + value[e_value.COPY_POS_OFFSET_Z])
		if (value[e_value.COPY_POS_X])
			matrix[MAT_X] = lerp(matrix[MAT_X], desired[X], pblend)
		if (value[e_value.COPY_POS_Y])
			matrix[MAT_Y] = lerp(matrix[MAT_Y], desired[Y], pblend)
		if (value[e_value.COPY_POS_Z])
			matrix[MAT_Z] = lerp(matrix[MAT_Z], desired[Z], pblend)
		// MICB isolation (checked vs Swooplezzz source): Copy
		// Rotation first, then Copy Position writes ONLY
		// matrix[MAT_X/Y/Z] translation -- rotation basis,
		// Drivers (pre-matrix), Bend IK (translation zeroed)
		// untouched. Look-at/Limit after by design.
		// v26 (Brooks): Rotate/Child is MICB orbit-only again --
		// position orbits in target space, own rotation keys
		// stay fully in charge (v25 orientation-follow broke
		// rigs that rotate the object themselves). Use Copy
		// Rotation separately to follow orientation.
	}

}


/// copy_constraint_dirty_ancestor(tl)
/// @desc v66: highest dirty ancestor of tl, or null. A timeline
/// with a dirty ancestor will move when that ancestor evaluates,
/// even if its own flag is still clean (children are only marked
/// when their parent evaluates).
function copy_constraint_dirty_ancestor(tl)
{
	var found = null;
	var par = tl.parent;
	while (par != null && par != app && instance_exists(par))
	{
		if (par.update_matrix)
			found = par
		par = par.parent
	}
	return found
}

/// copy_constraint_mark_descendants(tl)
/// @desc v66: mark every descendant of tl dirty, return true if
/// any was clean. Children of a constrained object move with it,
/// so they belong in the same pass from the start.
function copy_constraint_mark_descendants(tl)
{
	var changed = false;
	for (var t = 0; t < ds_list_size(tl.tree_list); t++)
	{
		var child = tl.tree_list[|t];
		if (!child.update_matrix)
		{
			child.update_matrix = true
			changed = true
		}
		if (copy_constraint_mark_descendants(child))
			changed = true
	}
	return changed
}

/// copy_constraint_mark_dirty([rebuild])
/// @desc v26: mark constrained timelines whose target (or a
/// target ancestor) will update this pass, to a fixpoint for
/// constraint chains. Unchanged constraints are skipped
/// entirely (their last matrix stands). v66: constrained
/// timelines are collected once, so the fixpoint only rescans
/// those instead of the whole timeline list, and descendants of
/// a dirty constrained timeline are pre-marked in the same
/// fixpoint so children and dependents of children register in
/// the same frame instead of trailing the parent. v68: the
/// collected list and the set of timelines used as targets are
/// cached on app, so settle passes re-mark without rescanning
/// the whole timeline list while dragging; a clean constrained
/// timeline is also marked when a target actually changed
/// (copy_change_seq) after it last evaluated, which is the
/// constraint-cycle case (copy object read the target's
/// previous-frame matrix/bend and trailed it by a frame).
/// scene_edit_invalidate()
/// @desc v74/v75: an edit happened. Motion-path signature cache
/// and playback constraint cache key off this revision, so any
/// edit (value set, history action incl. undo/redo, timeline
/// list rebuild, keyframe remove, project reset) makes both
/// rebuild instead of serving stale poses/paths. Playback and
/// scrubbing never call this.
function scene_edit_invalidate()
{
	app.scene_edit_revision++
	// v75: any edit throws the playback loop cache away, so a
	// stale pose can never be served. Cheap when already empty
	// (dragging calls this per value set).
	if (app.playback_cache_map != null && ds_map_size(app.playback_cache_map) > 0)
	{
		ds_map_destroy(app.playback_cache_map)
		app.playback_cache_map = null
		app.playback_cache_order = []
	}
}

function copy_constraint_is_target_value(vid)
{
	// v72: the 13 constraint target values; changing one
	// invalidates the cached constrained list/targets.
	return (vid = e_value.POS_TARGET || vid = e_value.ROT_TARGET || vid = e_value.SCALE_TARGET || vid = e_value.BEND_TARGET || vid = e_value.BEND_IK_TARGET || vid = e_value.LOOK_AT_TARGET || vid = e_value.DRIVER1_TARGET || vid = e_value.DRIVER2_TARGET || vid = e_value.DRIVER3_TARGET || vid = e_value.DRIVER4_TARGET || vid = e_value.DRIVER5_TARGET || vid = e_value.IK_CHAIN_TARGET || vid = e_value.IK_CHAIN_POLE_TARGET)
}

function copy_constraint_mark_dirty(rebuild = true)
{
	var amount = ds_list_size(app.project_timeline_list);
	// v72 (Brooks, speed, no behaviour change): stages 1-2.
	// Measure with counters, and stop rescanning: the
	// constrained list, target set and each timeline's 13
	// targets are cached and rebuilt only when a target value
	// changes (tl_update_values_ease / tl_value_set), the
	// timeline list is rebuilt (add/remove/duplicate/reparent/
	// load via tl_update_list), or the project resets. A dirty
	// cache rebuilds even on the settle re-mark, so results are
	// exactly the old every-call rebuild results.
	if (rebuild && !app.copy_constraint_cache_dirty && app.copy_target_map != null)
		rebuild = false
	if (app.copy_constraint_cache_dirty)
		rebuild = true
	if (rebuild)
	{
		app.copy_perf_rebuilds++
		app.copy_perf_scanned += amount
		app.copy_constraint_cache_dirty = false
		app.copy_constrained_list = []
		if (app.copy_target_map != null)
			ds_map_destroy(app.copy_target_map)
		app.copy_target_map = ds_map_create()
		for (var i = 0; i < amount; i++)
		{
			var tl = app.project_timeline_list[|i];
			var targets = [tl.value[e_value.POS_TARGET], tl.value[e_value.ROT_TARGET], tl.value[e_value.SCALE_TARGET], tl.value[e_value.BEND_TARGET], tl.value[e_value.BEND_IK_TARGET], tl.value[e_value.LOOK_AT_TARGET], tl.value[e_value.DRIVER1_TARGET], tl.value[e_value.DRIVER2_TARGET], tl.value[e_value.DRIVER3_TARGET], tl.value[e_value.DRIVER4_TARGET], tl.value[e_value.DRIVER5_TARGET], tl.value[e_value.IK_CHAIN_TARGET], tl.value[e_value.IK_CHAIN_POLE_TARGET]];
			tl.copy_cached_targets = targets // v72
			var constrained = false;
			for (var t = 0; t < 13; t++)
				if (targets[t] != null)
				{
					constrained = true
					if (instance_exists(targets[t]))
						app.copy_target_map[? targets[t]] = true
				}
			if (constrained)
				array_add(app.copy_constrained_list, tl)
		}
	}
	var constrained = app.copy_constrained_list;
	if (array_length(constrained) = 0)
		return 0
	app.copy_mark_call++
	var changed = true;
	var guard = 0;
	while (changed && guard <= amount)
	{
		changed = false;
		guard++
		app.copy_perf_mark_iterations++ // v72 measure only
		for (var i = 0; i < array_length(constrained); i++)
		{
			var tl = constrained[i];
			if (!tl.update_matrix)
			{
				var targets = tl.copy_cached_targets; // v72: cached at rebuild, no array per iteration
				for (var t = 0; t < 13; t++)
				{
					var tgt = targets[t];
					if (tgt != null && !instance_exists(tgt))
					{
						tl.update_matrix = true // deleted target: re-evaluate guards
						changed = true
						break
					}
					// v68: target changed after this timeline
					// evaluated (cycle back-edge read stale data)
					if (tgt != null && tgt.copy_change_seq > tl.copy_eval_seq)
					{
						tl.update_matrix = true
						changed = true
						break
					}
					while (tgt != null && tgt != app && instance_exists(tgt))
					{
						if (tgt.update_matrix)
						{
							tl.update_matrix = true
							changed = true
							break
						}
						tgt = tgt.parent
					}
					if (tl.update_matrix)
						break
				}
			}
			// Children move with a constrained parent: pre-mark
			// them so they register in this pass, and let the
			// fixpoint pick up dependents of those children.
			if (tl.update_matrix && tl.copy_desc_marked_call != app.copy_mark_call)
			{
				tl.copy_desc_marked_call = app.copy_mark_call
				if (copy_constraint_mark_descendants(tl))
					changed = true
			}
		}
	}
}

/// copy_bend_matrix_cached(target, bendangle)
/// @desc v26: model_part_get_bend_matrix rebuilds trig every
/// call; cache the last one per owner timeline, keyed by
/// target + model part + bend angles. matrix_multiply does
/// not mutate its inputs, so sharing the cached matrix is safe.
function copy_bend_matrix_cached(target, bendangle)
{
	if (is_array(copy_cache_bend) && copy_cache_bend[0] = target && copy_cache_bend[1] = target.model_part && copy_cache_bend[2] = bendangle[X] && copy_cache_bend[3] = bendangle[Y] && copy_cache_bend[4] = bendangle[Z])
		return copy_cache_bend[5]
	var mat = model_part_get_bend_matrix(target.model_part, bendangle, point3D(0, 0, 0));
	copy_cache_bend = [target, target.model_part, bendangle[X], bendangle[Y], bendangle[Z], mat]
	return mat
}

/// copy_rot_offset_matrix_cached()
/// @desc v26: Copy Rotation offset rotation matrix, cached
/// while the offset values are unchanged (no per-frame trig).
function copy_rot_offset_matrix_cached()
{
	if (is_array(copy_cache_rotoff) && copy_cache_rotoff[0] = value[e_value.COPY_ROT_OFFSET_X] && copy_cache_rotoff[1] = value[e_value.COPY_ROT_OFFSET_Y] && copy_cache_rotoff[2] = value[e_value.COPY_ROT_OFFSET_Z])
		return copy_cache_rotoff[3]
	var mat = matrix_create(vec3(0), vec3(value[e_value.COPY_ROT_OFFSET_X], value[e_value.COPY_ROT_OFFSET_Y], value[e_value.COPY_ROT_OFFSET_Z]), vec3(1));
	copy_cache_rotoff = [value[e_value.COPY_ROT_OFFSET_X], value[e_value.COPY_ROT_OFFSET_Y], value[e_value.COPY_ROT_OFFSET_Z], mat]
	return mat
}

/// copy_euler_matrix_cached(euler)
/// @desc v26: final-rotation matrix cached while the Euler
/// result is unchanged (static rigs skip the trig rebuild).
function copy_euler_matrix_cached(euler)
{
	if (is_array(copy_cache_euler) && copy_cache_euler[0] = euler[X] && copy_cache_euler[1] = euler[Y] && copy_cache_euler[2] = euler[Z])
		return copy_cache_euler[3]
	var mat = matrix_create(vec3(0), euler, vec3(1));
	copy_cache_euler = [euler[X], euler[Y], euler[Z], mat]
	return mat
}

/// tl_update_copy_bend_constraint()
/// @desc v22: live Copy Bend constraint, analogous to Copy
/// Position/Rotation/Scale (BEND_TARGET, COPY_BEND_X/Y/Z axis
/// toggles, COPY_BEND_OFFSET_X/Y/Z in degrees, COPY_BEND_BLEND).
/// Runs inside with(curtl) in tl_update_matrix after bend
/// inheritance (own/pose/parent/IK) is final in
/// value_inherit[BEND_ANGLE_*], which is what rendering and
/// lock_bend children read, so it blends that final bend toward
/// the target's final bend + offset. Bend is three independent
/// per-axis angles in this engine (no orientation matrix), so
/// per-axis wrap-aware blending is exact -- no Euler-component
/// addition of a composed rotation. A disabled axis keeps own
/// bend (offset not applied); blend 0 / no target / deleted /
/// self target leaves the authored bend untouched. Cycles are
/// guarded by the copy_constraint_evaluating stack in
/// tl_update_matrix (target updated first, never recursed into),
/// so A<->B reads the other side's previous-frame bend instead
/// of looping. Keyframe values are never written.
function tl_update_copy_bend_constraint()
{
	var bendtarget = value[e_value.BEND_TARGET];
	if (bendtarget = null || bendtarget = id || !instance_exists(bendtarget))
		return 0
	var bendblend = clamp(value[e_value.COPY_BEND_BLEND], 0, 1);
	if (bendblend = 0)
		return 0
	for (var i = X; i <= Z; i++)
		if (value[e_value.COPY_BEND_X + i])
			value_inherit[e_value.BEND_ANGLE_X + i] += angle_difference_fix(bendtarget.value_inherit[e_value.BEND_ANGLE_X + i] + value[e_value.COPY_BEND_OFFSET_X + i], value_inherit[e_value.BEND_ANGLE_X + i]) * bendblend
}


/// tl_update_bend_ik_constraint()
/// @desc v23 Bend inverse kinematics (Brooks, MICB semantics
/// re-engineered clean): the part bends parallel to the rotation
/// of a target timeline -- target world rotation converted into
/// bend (hand/foot IK in custom models). MICB formula: relative
/// rotation = target world rotation o inverse(own world matrix),
/// decomposed to Euler, bend_invert signs applied, replaces
/// value_inherit[BEND_ANGLE_*]. Clean fixes vs MICB: influence
/// blends authored bend -> desired (MICB multiplied desired by
/// influence, so influence 0 forced bend 0); Euler branch chosen
/// nearest the authored bend (MICB matrix_rotation flipped Y/Z
/// when X passed 90, their own noted issue); offset XYZ added
/// (auto-captured on target pick so the part does not snap, like
/// copy constraints); target updated first / re-marked every
/// update / deleted-self-cycle guarded like copy constraints;
/// authored keyframes never written. Only body parts with a bend
/// part evaluate. Values BEND_IK_TARGET / BEND_IK_INFLUENCE are
/// MICB's names (MICB/HCl projects load working; stock ignores
/// them, constraint lost if re-saved there -- Bake Bend first).
/// BEND_IK_OFFSET_* is ours: MICB ignores it, so a project using
/// a captured offset snaps in MICB (Bake for exact transfer).
function tl_update_bend_ik_constraint()
{
	var iktarget = value[e_value.BEND_IK_TARGET];
	if (iktarget = null || iktarget = id || !instance_exists(iktarget))
		return 0
	if (type != e_tl_type.BODYPART || model_part = null || model_part.bend_part = null)
		return 0
	var influence = clamp(value[e_value.BEND_IK_INFLUENCE], 0, 1);
	if (influence = 0)
		return 0
	// Relative rotation: target world rotation in own space.
	var tmat = array_copy_1d(iktarget.matrix);
	matrix_remove_scale(tmat)
	tmat[MAT_X] = 0; tmat[MAT_Y] = 0; tmat[MAT_Z] = 0
	var ownmat = array_copy_1d(matrix);
	matrix_remove_scale(ownmat)
	ownmat[MAT_X] = 0; ownmat[MAT_Y] = 0; ownmat[MAT_Z] = 0
	var relmat = matrix_multiply(tmat, matrix_inverse(ownmat));
	var authored = vec3(value_inherit[e_value.BEND_ANGLE_X], value_inherit[e_value.BEND_ANGLE_Y], value_inherit[e_value.BEND_ANGLE_Z]);
	// Reference with bend_invert undone so the Euler branch is
	// nearest the authored bend in relative-rotation space.
	var ref = vec3(0);
	for (var i = X; i <= Z; i++)
		ref[i] = authored[i] * (model_part.bend_invert[i] ? -1 : 1)
	var rel = view_control_rotate_euler_from_own(relmat, ref);
	for (var j = X; j <= Z; j++)
	{
		var desired = rel[j] * (model_part.bend_invert[j] ? -1 : 1) + value[e_value.BEND_IK_OFFSET_X + j];
		value_inherit[e_value.BEND_ANGLE_X + j] = authored[j] + angle_difference_fix(desired, authored[j]) * influence
	}
}


/// look_at_desired_euler(own, target, ref)
/// @desc v24: world Euler that faces own's +Y (Mine-imator
/// forward, same axis Follow path orients along its tangent)
/// toward target's world position, Z-up. Null when coincident.
function look_at_desired_euler(own, target, ref)
{
	var dir = point3D(target.matrix[MAT_X] - own.matrix[MAT_X], target.matrix[MAT_Y] - own.matrix[MAT_Y], target.matrix[MAT_Z] - own.matrix[MAT_Z]);
	var len = sqrt(dir[X] * dir[X] + dir[Y] * dir[Y] + dir[Z] * dir[Z]);
	if (len < 0.0001)
		return null
	dir = point3D(dir[X] / len, dir[Y] / len, dir[Z] / len)
	// Orthonormal basis: binormal = dir x world-up (fallback Y
	// when facing straight up/down), normal = binormal x dir.
	var up = point3D(0, 0, 1);
	if (abs(dir[Z]) > 0.999)
		up = point3D(0, 1, 0)
	var binormal = vec3_normalize(vec3_cross(dir, up));
	var normal = vec3_normalize(vec3_cross(binormal, dir));
	var mat = matrix_create_rotate_to(dir, normal);
	return view_control_rotate_euler_from_own(mat, ref)
}

/// tl_update_look_at_constraint()
/// @desc v24 Look-at constraint (Brooks): rotate the final
/// matrix to face LOOK_AT_TARGET, blended by LOOK_AT_BLEND,
/// plus LOOK_AT_OFFSET_X/Y/Z (auto-captured on target pick so
/// nothing snaps). Runs after Copy Transform, before Limit
/// (Limit still evaluated last and can block it). Authored
/// keyframes never written; stock ignores LOOK_AT_* values --
/// Bake the Look-at constraint before exporting. Blend is
/// wrap-aware Euler interpolation toward the desired facing.
function tl_update_look_at_constraint()
{
	var looktarget = value[e_value.LOOK_AT_TARGET];
	if (looktarget = null || looktarget = id || !instance_exists(looktarget))
		return 0
	var blend = clamp(value[e_value.LOOK_AT_BLEND], 0, 1);
	if (blend = 0)
		return 0
	var ownmat = array_copy_1d(matrix);
	matrix_remove_scale(ownmat)
	var cur = view_control_rotate_euler_from_own(ownmat, vec3(value[e_value.ROT_X], value[e_value.ROT_Y], value[e_value.ROT_Z]));
	var desired = look_at_desired_euler(id, looktarget, cur);
	if (desired = null)
		return 0
	var finalrot = vec3(0);
	for (var i = X; i <= Z; i++)
		finalrot[i] = cur[i] + angle_difference_fix(desired[i] + value[e_value.LOOK_AT_OFFSET_X + i], cur[i]) * blend
	// Preserve world position and column scale lengths.
	var sca = vec3(0);
	for (var c = 0; c < 3; c++)
		sca[c] = sqrt(matrix[c * 4] * matrix[c * 4] + matrix[c * 4 + 1] * matrix[c * 4 + 1] + matrix[c * 4 + 2] * matrix[c * 4 + 2])
	matrix = matrix_create(point3D(matrix[MAT_X], matrix[MAT_Y], matrix[MAT_Z]), finalrot, sca)
}

/// copy_constraint_capture_offset(target_value, target, [child_override])
/// @desc v23 (Brooks, MICB behaviour): when a copy-constraint
/// target is chosen, solve the OFFSET values that make the
/// constrained result equal the object's CURRENT evaluated
/// transform, so picking a target never makes the object jump --
/// it stays in its original position/rotation/scale/bend and
/// only follows the target's movement from there. The offset
/// fields then hold that captured difference (editable as
/// before). Exact at blend 1 / all axes on, and exact for a
/// fresh constraint at any blend/axes (current == authored, so
/// desired == authored). Returns a vec3 offset, or null when
/// target is null (clearing a target leaves offsets untouched).
/// Runs in app context; reads tl_edit (the edited timeline).
function copy_constraint_capture_offset(target_value, target, child_override = null)
{
	if (target = null || !instance_exists(target))
		return null
	// Make sure both matrices / inherited bends are this frame's
	with (app)
		tl_update_matrix()
	var own = tl_edit;
	if (target_value = e_value.POS_TARGET)
	{
		// desired world pos = current world pos (matrix translation)
		var cur = point3D(own.matrix[MAT_X], own.matrix[MAT_Y], own.matrix[MAT_Z]);
		var child = own.value[e_value.COPY_POS_CHILD];
		if (child_override != null)
			child = child_override
		if (child)
		{
			// Child: desired = (POS + offset) in target space, so
			// offset = inverse(target matrix) * current - POS.
			var tmat = array_copy_1d(target.matrix);
			if (target.type = e_tl_type.BODYPART && own.value[e_value.COPY_POS_BEND] && target.model_part != null && target.model_part.bend_part != null)
			{
				var bendangle = vec3(target.value_inherit[e_value.BEND_ANGLE_X], target.value_inherit[e_value.BEND_ANGLE_Y], target.value_inherit[e_value.BEND_ANGLE_Z]);
				tmat = matrix_multiply(model_part_get_bend_matrix(target.model_part, bendangle, point3D(0, 0, 0)), tmat)
			}
			var local = point3D_mul_matrix(cur, matrix_inverse(tmat));
			return point3D(local[X] - own.driver_eval_pos_x, local[Y] - own.driver_eval_pos_y, local[Z] - own.driver_eval_pos_z) // v26: matches post-driver base
		}
		// Non-child: desired = POS + target world + offset
		return point3D(cur[X] - own.driver_eval_pos_x - target.matrix[MAT_X],
			cur[Y] - own.driver_eval_pos_y - target.matrix[MAT_Y],
			cur[Z] - own.driver_eval_pos_z - target.matrix[MAT_Z])
	}
	if (target_value = e_value.ROT_TARGET)
	{
		// desired orientation = current orientation. Evaluation
		// builds tmat = offset-rotation applied first, then the
		// target rotation (matrix_multiply(offset, target)), so
		// offset rotation = inverse(target) o current, written
		// here in multiply order as multiply(current, inverse).
		var tmatr = array_copy_1d(target.matrix);
		matrix_remove_scale(tmatr)
		if (target.type = e_tl_type.BODYPART && own.value[e_value.COPY_ROT_BEND] && target.model_part != null && target.model_part.bend_part != null)
		{
			var bendangler = vec3(target.value_inherit[e_value.BEND_ANGLE_X], target.value_inherit[e_value.BEND_ANGLE_Y], target.value_inherit[e_value.BEND_ANGLE_Z]);
			tmatr = matrix_multiply(model_part_get_bend_matrix(target.model_part, bendangler, point3D(0, 0, 0)), tmatr)
		}
		var ownmat = array_copy_1d(own.matrix);
		matrix_remove_scale(ownmat)
		var offmat = matrix_multiply(ownmat, matrix_inverse(tmatr));
		return view_control_rotate_euler_from_own(offmat, vec3(0))
	}
	if (target_value = e_value.SCALE_TARGET)
	{
		// desired scale = current evaluated scale: own SCA blended
		// toward the OLD target + old offset, exactly as
		// tl_update_matrix computes sca. offset = that - new
		// target SCA (evaluation: desired = target SCA + offset).
		var off = vec3(0);
		var oldtarget = own.value[e_value.SCALE_TARGET];
		for (var i = X; i <= Z; i++)
		{
			var cursca = own.value[e_value.SCA_X + i];
			if (oldtarget != null && oldtarget != own && instance_exists(oldtarget))
				cursca = lerp(cursca, oldtarget.value[e_value.SCA_X + i] + own.value[e_value.COPY_SCALE_OFFSET_X + i], clamp(own.value[e_value.COPY_SCALE_BLEND], 0, 1) * own.value[e_value.COPY_SCALE_X + i])
			off[i] = cursca - target.value[e_value.SCA_X + i]
		}
		return off
	}
	if (target_value = e_value.BEND_IK_TARGET)
	{
		// desired bend (offset 0) from relative rotation, exactly
		// as tl_update_bend_ik_constraint computes it; offset =
		// wrap(current final bend - desired) so picking the
		// target does not snap the part.
		if (own.type != e_tl_type.BODYPART || own.model_part = null || own.model_part.bend_part = null)
			return vec3(0)
		var tmatb = array_copy_1d(target.matrix);
		matrix_remove_scale(tmatb)
		tmatb[MAT_X] = 0; tmatb[MAT_Y] = 0; tmatb[MAT_Z] = 0
		var ownmatb = array_copy_1d(own.matrix);
		matrix_remove_scale(ownmatb)
		ownmatb[MAT_X] = 0; ownmatb[MAT_Y] = 0; ownmatb[MAT_Z] = 0
		var cur = vec3(own.value_inherit[e_value.BEND_ANGLE_X], own.value_inherit[e_value.BEND_ANGLE_Y], own.value_inherit[e_value.BEND_ANGLE_Z]);
		var refb = vec3(0);
		for (var i = X; i <= Z; i++)
			refb[i] = cur[i] * (own.model_part.bend_invert[i] ? -1 : 1)
		var relb = view_control_rotate_euler_from_own(matrix_multiply(tmatb, matrix_inverse(ownmatb)), refb);
		var offik = vec3(0);
		for (var j = X; j <= Z; j++)
			offik[j] = angle_difference_fix(cur[j], relb[j] * (own.model_part.bend_invert[j] ? -1 : 1))
		return offik
	}
	if (target_value = e_value.LOOK_AT_TARGET)
	{
		// offset = wrap(current world Euler - desired facing) so
		// picking the target does not snap the rotation.
		var ownmatl = array_copy_1d(own.matrix);
		matrix_remove_scale(ownmatl)
		var curl = view_control_rotate_euler_from_own(ownmatl, vec3(own.value[e_value.ROT_X], own.value[e_value.ROT_Y], own.value[e_value.ROT_Z]));
		var desiredl = look_at_desired_euler(own, target, curl);
		if (desiredl = null)
			return vec3(0)
		var offl = vec3(0);
		for (var j = X; j <= Z; j++)
			offl[j] = angle_difference_fix(curl[j], desiredl[j])
		return offl
	}
	if (target_value = e_value.BEND_TARGET)
	{
		// desired bend = current final bend (value_inherit, after
		// any old copy bend). offset = wrap(current - target).
		var offb = vec3(0);
		for (var j = X; j <= Z; j++)
			offb[j] = angle_difference_fix(own.value_inherit[e_value.BEND_ANGLE_X + j], target.value_inherit[e_value.BEND_ANGLE_X + j])
		return offb
	}
	return null
}

function copy_constraint_evaluating_pop()
{
	var out = [];
	for (var i = 0; i < array_length(app.copy_constraint_evaluating) - 1; i++)
		out[array_length(out)] = app.copy_constraint_evaluating[i]
	app.copy_constraint_evaluating = out
}

/// driver_base(slot) / driver_map_base(slot) / driver_shown_mask(tl)
/// @desc v24: slots 0-3 are contiguous from DRIVER1; slot 4
/// (DRIVER5) was appended later so indices stay stable.
/// DRIVER_MASK bits mark added drivers; legacy projects with
/// targets but no mask derive shown slots from the targets.
function driver_base(slot)
{
	if (slot < 4)
		return e_value.DRIVER1_TARGET + slot * 5
	return e_value.DRIVER5_TARGET
}
function driver_map_base(slot)
{
	if (slot < 4)
		return e_value.DRIVER1_MAP + slot * 5
	return e_value.DRIVER5_MAP
}
function driver_shown_mask(tl)
{
	var mask = clamp(round(tl.value[e_value.DRIVER_MASK]), 0, 31);
	for (var i = 0; i < 5; i++)
		if (tl.value[driver_base(i)] != null)
			mask = mask | (1 << i)
	return mask
}

/// driver_value_is_target(vid)
/// @desc v23: DRIVER1..5_TARGET are object values (save_ids).
function driver_value_is_target(vid)
{
	return (vid = e_value.DRIVER1_TARGET || vid = e_value.DRIVER2_TARGET || vid = e_value.DRIVER3_TARGET || vid = e_value.DRIVER4_TARGET || vid = e_value.DRIVER5_TARGET)
}

/// driver_channel_value(tl, channel, authored)
/// @desc v23: evaluated channel 0-11 (Pos/Rot/Scale/Bend XYZ) of
/// a timeline. authored=true reads keyframe values (self-source,
/// avoids feedback); otherwise the driver_eval_*/value_inherit
/// finals from its last update, so drivers chain. Unset instance
/// vars read 0 in this GML; a never-updated source is updated
/// first by the targets-first pass in tl_update_matrix.
function driver_channel_value(tl, channel, authored)
{
	channel = clamp(round(channel), 0, 11)
	if (authored || tl = id)
	{
		if (channel < 3) return tl.value[e_value.POS_X + channel]
		if (channel < 6) return tl.value[e_value.ROT_X + channel - 3]
		if (channel < 9) return tl.value[e_value.SCA_X + channel - 6]
		return tl.value[e_value.BEND_ANGLE_X + channel - 9]
	}
	if (channel = 0) return tl.driver_eval_pos_x
	if (channel = 1) return tl.driver_eval_pos_y
	if (channel = 2) return tl.driver_eval_pos_z
	if (channel = 3) return tl.driver_eval_rot_x
	if (channel = 4) return tl.driver_eval_rot_y
	if (channel = 5) return tl.driver_eval_rot_z
	if (channel = 6) return tl.driver_eval_sca_x
	if (channel = 7) return tl.driver_eval_sca_y
	if (channel = 8) return tl.driver_eval_sca_z
	return tl.value_inherit[e_value.BEND_ANGLE_X + channel - 9]
}

/// driver_map_value(owner, slot, src)
/// @desc v24 Map a range (HCl-style): when enabled, src is
/// clamped into [in_min, in_max] and remapped onto
/// [out_min, out_max] (reversed ranges allowed, degenerate
/// in-range gives out_min), before ratio + offset. Disabled
/// passes src through unchanged.
function driver_map_value(owner, slot, src)
{
	var mbase = driver_map_base(slot);
	if (!owner.value[mbase])
		return src
	var inmin = owner.value[mbase + 1];
	var inmax = owner.value[mbase + 2];
	var outmin = owner.value[mbase + 3];
	var outmax = owner.value[mbase + 4];
	if (inmax = inmin)
		return outmin
	var t = clamp((src - inmin) / (inmax - inmin), 0, 1);
	return outmin + t * (outmax - outmin)
}

/// tl_driver_apply(pos, rot, sca)
/// @desc v23 Drivers (Brooks, Blender/HCl-style, clean): five
/// slots, driven channel = source channel * ratio + offset
/// (e.g. source Scale X -> driven Position Y). Runs inside
/// with(curtl) before the local matrix is built, after Copy
/// Scale, so pos/rot/sca drivers are exact local values and
/// Bake reads them from the matrix / driver_eval_sca_*. Bend
/// dest writes driver_bend_* (authored bend when undriven),
/// consumed by bend inheritance. Later slots override earlier
/// ones on the same dest. Self-source reads authored values
/// (own Scale -> own Position, no feedback loop); other sources
/// read evaluated finals (chaining). Targets updated first /
/// re-marked every update / cycle stack as copy constraints;
/// deleted targets ignored; keyframes never written.
function tl_driver_apply(pos, rot, sca)
{
	driver_bend_x = value[e_value.BEND_ANGLE_X]
	driver_bend_y = value[e_value.BEND_ANGLE_Y]
	driver_bend_z = value[e_value.BEND_ANGLE_Z]
	for (var slot = 0; slot < 5; slot++)
	{
		var base = driver_base(slot);
		var target = value[base];
		if (target = null || !instance_exists(target))
			continue
		var dest = clamp(round(value[base + 2]), 0, 11);
		var driven = driver_map_value(id, slot, driver_channel_value(target, value[base + 1], false)) * value[base + 3] + value[base + 4];
		if (dest < 3) pos[dest] = driven
		else if (dest < 6) rot[dest - 3] = driven
		else if (dest < 9) sca[dest - 6] = driven
		else if (dest = 9) driver_bend_x = driven
		else if (dest = 10) driver_bend_y = driven
		else driver_bend_z = driven
	}
	return [pos, rot, sca]
}

/// driver_capture_offset(slot, target, source, dest)
/// @desc v23: offset that keeps the driven channel at its
/// current evaluated value when a target/source/dest is picked
/// (no jump, like copy constraints). Null when clearing.
function driver_capture_offset(slot, target, source, dest)
{
	if (target = null || !instance_exists(target))
		return null
	with (app)
		tl_update_matrix()
	var base = driver_base(slot);
	var cur = driver_channel_value(tl_edit, dest, false);
	// Bend dest current = driver_bend_* (pre copy-bend/IK finals)
	if (dest = 9) cur = tl_edit.driver_bend_x
	if (dest = 10) cur = tl_edit.driver_bend_y
	if (dest = 11) cur = tl_edit.driver_bend_z
	return cur - driver_map_value(tl_edit, slot, driver_channel_value(target, source, target = tl_edit)) * tl_edit.value[base + 3]
}

/// tl_limit_any_enabled() / tl_limit_group_enabled(group)
/// @desc v23 Limit constraint (Brooks): per-axis enable/min/max
/// for Position (group 0), Rotation (1), Scale (2) and Bend (3).
/// Values are stride-9 groups from LIMIT_POS_ENABLE_X:
/// ENABLE_X/Y/Z, MIN_X/Y/Z, MAX_X/Y/Z. Keyframable; authored
/// keyframes are never written. Stock ignores the values (lost
/// if re-saved there -- Bake first).
function tl_limit_any_enabled()
{
	for (var g = 0; g < 4; g++)
		if (tl_limit_group_enabled(g))
			return true
	return false
}

function tl_limit_group_enabled(group)
{
	var base = e_value.LIMIT_POS_ENABLE_X + group * 9;
	return (value[base] || value[base + 1] || value[base + 2])
}

function tl_limit_clamp_value(group, axis, val)
{
	var base = e_value.LIMIT_POS_ENABLE_X + group * 9;
	if (!value[base + axis])
		return val
	var lo = min(value[base + 3 + axis], value[base + 6 + axis]);
	var hi = max(value[base + 3 + axis], value[base + 6 + axis]);
	return clamp(val, lo, hi)
}

/// tl_limit_apply_group(vec, group)
/// @desc Clamp a vec3 channel group (Scale uses this directly).
function tl_limit_apply_group(vec, group)
{
	if (!tl_limit_group_enabled(group))
		return vec
	var out = vec3(vec[X], vec[Y], vec[Z]);
	for (var i = X; i <= Z; i++)
		out[i] = tl_limit_clamp_value(group, i, out[i])
	return out
}

/// tl_limit_apply_pos_rot()
/// @desc Limit Position/Rotation on the FINAL matrix, after
/// Copy Transform (which writes world pos/orientation) and
/// Drivers (local pos/rot). Position is clamped in parent
/// space (the POS channel space, so a root cube's limit is its
/// world position and Copy Position cannot exceed it);
/// Rotation is clamped as own Euler relative to the parent
/// (the ROT channel space, branch nearest the driven/authored
/// rotation so 350 degrees reads as -10, not a 180 clamp).
/// Only a changed rotation rebuilds the basis (same
/// remove-rotation + multiply as Copy Rotation), so an
/// in-limit object is bit-identical. driver_eval_pos/rot_*
/// are updated to the limited finals when a group is enabled,
/// so chained drivers read the clamped result.
function tl_limit_apply_pos_rot()
{
	if (tl_limit_group_enabled(0))
	{
		var worldpos = point3D(matrix[MAT_X], matrix[MAT_Y], matrix[MAT_Z]);
		var localpos = worldpos;
		if (inherit_position)
			localpos = point3D_mul_matrix(worldpos, matrix_inverse(array_copy_1d(matrix_parent)))
		localpos = tl_limit_apply_group(localpos, 0)
		var limitedworld = localpos;
		if (inherit_position)
			limitedworld = point3D_mul_matrix(localpos, matrix_parent)
		matrix[MAT_X] = limitedworld[X]
		matrix[MAT_Y] = limitedworld[Y]
		matrix[MAT_Z] = limitedworld[Z]
		driver_eval_pos_x = localpos[X]; driver_eval_pos_y = localpos[Y]; driver_eval_pos_z = localpos[Z];
	}
	if (tl_limit_group_enabled(1))
	{
		var worldorient = array_copy_1d(matrix);
		matrix_remove_scale(worldorient)
		worldorient[MAT_X] = 0; worldorient[MAT_Y] = 0; worldorient[MAT_Z] = 0
		var parentrot = array_copy_1d(matrix_parent);
		if (!inherit_rotation)
			parentrot = MAT_IDENTITY
		matrix_remove_scale(parentrot)
		parentrot[MAT_X] = 0; parentrot[MAT_Y] = 0; parentrot[MAT_Z] = 0
		var ownfinal = matrix_multiply(worldorient, matrix_inverse(parentrot));
		var euler = view_control_rotate_euler_from_own(ownfinal, vec3(driver_eval_rot_x, driver_eval_rot_y, driver_eval_rot_z));
		var limited = tl_limit_apply_group(euler, 1);
		driver_eval_rot_x = limited[X]; driver_eval_rot_y = limited[Y]; driver_eval_rot_z = limited[Z];
		if (limited[X] != euler[X] || limited[Y] != euler[Y] || limited[Z] != euler[Z])
		{
			var desiredworld = matrix_multiply(matrix_create(vec3(0), limited, vec3(1)), parentrot);
			matrix_remove_rotation(matrix)
			matrix = matrix_multiply(desiredworld, matrix)
		}
	}
}

/// tl_limit_apply_bend()
/// @desc Limit Bend on the final inherited bend, after driver
/// bend, pose/parent/IK inheritance, Bend IK and Copy Bend --
/// the value rendering and lock_bend children read.
function tl_limit_apply_bend()
{
	if (!tl_limit_group_enabled(3))
		return 0
	for (var i = X; i <= Z; i++)
		value_inherit[e_value.BEND_ANGLE_X + i] = tl_limit_clamp_value(3, i, value_inherit[e_value.BEND_ANGLE_X + i])
	return 0
}

/// ik_chain_collect(endtl, length)
/// @desc v71 IK Chain (Brooks): joints from root to end by
/// walking the parent chain, so parented objects and body
/// parts inside one model both work the same way. Length is
/// the joint count including the end, clamped 1..16 (the
/// display limit in the UI). Stops at the scene root and at
/// folder/background/audio/path timelines, which have no
/// joint rotation to give.
function ik_chain_collect(endtl, length)
{
	var joints = [];
	var node = endtl;
	var limit = clamp(round(length), 1, 16);
	while (node != null && node != app && instance_exists(node) && array_length(joints) < limit)
	{
		if (node.type = e_tl_type.FOLDER || node.type = e_tl_type.BACKGROUND || node.type = e_tl_type.AUDIO || node.type = e_tl_type.PATH || node.type = e_tl_type.PATH_POINT)
			break
		array_add(joints, node)
		node = node.parent
	}
	// Reverse to root..end order.
	var out = [];
	for (var i = array_length(joints) - 1; i >= 0; i--)
		array_add(out, joints[i])
	return out
}

/// ik_chain_rotation_about(axis, angledeg, origin)
/// @desc v71: world-space rotation matrix about a point
/// (row-vector order: translate to origin, rotate, back).
/// matrix_create_axis_angle takes cos(angle) and matches
/// vec3_rotate_axis_angle's sense.
function ik_chain_rotation_about(axis, angledeg, origin)
{
	var mat = matrix_create(point3D_mul(origin, -1), vec3(0), vec3(1));
	mat = matrix_multiply(mat, matrix_create_axis_angle(axis, cos(degtorad(angledeg))))
	mat = matrix_multiply(mat, matrix_create(origin, vec3(0), vec3(1)))
	return mat
}

/// ik_chain_clear_joints(owner)
/// @desc v71: remove solver deltas from the owner's previous
/// joints and mark them dirty once, so removing the target,
/// blend 0, or shortening the chain restores the authored
/// pose in the same frame instead of leaving a stale bend.
function ik_chain_clear_joints(owner)
{
	for (var i = 0; i < array_length(owner.ik_chain_prev_joints); i++)
	{
		var joint = owner.ik_chain_prev_joints[i];
		if (joint != null && instance_exists(joint) && joint.ik_chain_owner = owner)
		{
			joint.ik_chain_delta_mat = null
			joint.ik_chain_bend_delta = null
			joint.ik_chain_in_chain = false
			joint.ik_chain_owner = null
			joint.update_matrix = true
		}
	}
	owner.ik_chain_prev_joints = []
}

/// tl_update_ik_chain_constraint()
/// @desc v71 IK Chain (Brooks, Blender-style): the end
/// timeline carries IK_CHAIN_TARGET / POLE_TARGET / LENGTH /
/// BLEND / MODE. A CCD solver (cyclic coordinate descent:
/// rotate each joint from the end side back to the root so
/// the end swings toward the target, repeat) runs on the
/// authored joint positions, so the result is stable across
/// settle passes and never feeds on its own delta. Segment
/// lengths stay fixed; an unreachable target leaves the
/// chain pointing straight at it without stretching. The
/// pole target rotates the whole chain around the
/// root-to-target line so elbows/knees point its way.
/// MODE: 0 Rotate joints, 1 Bend joints, 2 Both (half the
/// angle each). Blend scales every joint angle. Deltas are
/// stored on the joints and applied in tl_update_matrix;
/// changed joints are marked dirty so the copy object and
/// its children settle in the same frame. Picker filters
/// self/children (v61); constraint cycles between separate
/// objects stay allowed, but a target inside its own chain
/// is refused here. Authored keyframes are never written;
/// stock builds ignore IK_CHAIN_* values, Bake the chain
/// before exporting.
function tl_update_ik_chain_constraint()
{
	var target = value[e_value.IK_CHAIN_TARGET];
	var blend = clamp(value[e_value.IK_CHAIN_BLEND], 0, 1);
	if (target = null || target = id || !instance_exists(target) || blend <= 0)
	{
		if (array_length(ik_chain_prev_joints) > 0)
			ik_chain_clear_joints(id)
		return 0
	}
	var joints = ik_chain_collect(id, value[e_value.IK_CHAIN_LENGTH]);
	var amount = array_length(joints);
	if (amount < 2 || array_contains(joints, target))
	{
		if (array_length(ik_chain_prev_joints) > 0)
			ik_chain_clear_joints(id)
		return 0
	}
	// Authored positions must exist before solving; first
	// frame after picking a target, mark joints tracked and
	// dirty, the settle pass re-evaluates with them captured.
	var pos = [];
	for (var i = 0; i < amount; i++)
	{
		if (!is_array(joints[i].ik_chain_authored_mat))
		{
			joints[i].ik_chain_in_chain = true
			joints[i].ik_chain_owner = id
			joints[i].update_matrix = true
		}
		else
			pos[i] = point3D(joints[i].ik_chain_authored_mat[MAT_X], joints[i].ik_chain_authored_mat[MAT_Y], joints[i].ik_chain_authored_mat[MAT_Z])
	}
	if (array_length(pos) < amount)
	{
		ik_chain_prev_joints = joints
		return 0
	}
	var mode = clamp(round(value[e_value.IK_CHAIN_MODE]), 0, 2);
	var rot_share = 1;
	var bend_share = 0;
	if (mode = 1) { rot_share = 0; bend_share = 1 }
	else if (mode = 2) { rot_share = 0.5; bend_share = 0.5 }
	var target_pos = point3D(target.matrix[MAT_X], target.matrix[MAT_Y], target.matrix[MAT_Z]);
	// pos = full CCD simulation, pos_rot/frame_rot = the
	// rotate share of it. The stored delta per joint is the
	// total transform authored -> solved (frame_rot at
	// pos_rot), so applying it reproduces the solved pose
	// exactly instead of composing corrections in the wrong
	// order around moved origins.
	var pos_rot = [];
	var frame_rot = [];
	var bends = [];
	for (var i = 0; i < amount; i++)
	{
		pos_rot[i] = pos[i]
		var _fr = array_copy_1d(joints[i].ik_chain_authored_mat);
		matrix_remove_scale(_fr)
		_fr[MAT_X] = 0
		_fr[MAT_Y] = 0
		_fr[MAT_Z] = 0
		frame_rot[i] = _fr
		bends[i] = [0, 0, 0]
	}
	var end_pos = pos[amount - 1];
	repeat (12) // capped iterations protect FPS
	{
		if (point3D_distance(end_pos, target_pos) < 0.01)
			break
		for (var j = amount - 2; j >= 0; j--)
		{
			var to_end = point3D_sub(end_pos, pos[j]);
			var to_target = point3D_sub(target_pos, pos[j]);
			if (vec3_length(to_end) < 0.0001 || vec3_length(to_target) < 0.0001)
				continue
			var axis = vec3_cross(to_end, to_target);
			if (vec3_length(axis) < 0.0001)
			{
				if (vec3_dot(to_end, to_target) > 0)
					continue
				// Exactly opposite: pick any perpendicular axis.
				axis = vec3_cross(to_end, point3D(0, 0, 1))
				if (vec3_length(axis) < 0.0001)
					axis = vec3_cross(to_end, point3D(0, 1, 0))
			}
			axis = vec3_normalize(axis)
			var angle = point3D_angle_deg(to_end, to_target) * blend;
			if (angle < 0.001)
				continue
			for (var k = j + 1; k < amount; k++)
				pos[k] = point3D_add(pos[j], vec3_rotate_axis_angle(point3D_sub(pos[k], pos[j]), axis, degtorad(angle)))
			end_pos = pos[amount - 1]
			if (rot_share > 0)
			{
				var _rc = matrix_create_axis_angle(axis, cos(degtorad(angle * rot_share)));
				for (var k = j; k < amount; k++)
				{
					frame_rot[k] = matrix_multiply(frame_rot[k], _rc)
					if (k > j)
						pos_rot[k] = point3D_add(pos_rot[j], vec3_rotate_axis_angle(point3D_sub(pos_rot[k], pos_rot[j]), axis, degtorad(angle * rot_share)))
				}
			}
			if (bend_share > 0)
			{
				// Bend angles live in the part's local space:
				// bring the world axis into it (rotation only).
				var local_mat = array_copy_1d(joints[j].ik_chain_authored_mat);
				matrix_remove_scale(local_mat)
				local_mat[MAT_X] = 0
				local_mat[MAT_Y] = 0
				local_mat[MAT_Z] = 0
				var axis_local = vec3_normalize(vec3_mul_matrix(axis, matrix_inverse(local_mat)));
				for (var a = X; a <= Z; a++)
					bends[j][a] += axis_local[a] * angle * bend_share
			}
		}
	}
	// Pole target: rotate around the root-to-target line so
	// the middle joint points toward the pole; the end stays
	// on the target because it sits on that line.
	var pole = value[e_value.IK_CHAIN_POLE_TARGET];
	if (pole != null && pole != id && instance_exists(pole) && !array_contains(joints, pole) && amount >= 3)
	{
		var pole_pos = point3D(pole.matrix[MAT_X], pole.matrix[MAT_Y], pole.matrix[MAT_Z]);
		var line = point3D_sub(target_pos, pos[0]);
		if (vec3_length(line) > 0.0001)
		{
			var line_axis = vec3_normalize(line);
			var mid = pos[max(1, (amount - 1) div 2)];
			var mid_off = point3D_sub(mid, pos[0]);
			mid_off = point3D_sub(mid_off, vec3_mul(line_axis, vec3_dot(mid_off, line_axis)))
			var pole_off = point3D_sub(pole_pos, pos[0]);
			pole_off = point3D_sub(pole_off, vec3_mul(line_axis, vec3_dot(pole_off, line_axis)))
			if (vec3_length(mid_off) > 0.0001 && vec3_length(pole_off) > 0.0001)
			{
				var pole_angle = radtodeg(arctan2(vec3_dot(vec3_cross(mid_off, pole_off), line_axis), vec3_dot(mid_off, pole_off))) * blend;
				if (abs(pole_angle) > 0.001)
				{
					for (var k = 1; k < amount; k++)
						pos[k] = point3D_add(pos[0], vec3_rotate_axis_angle(point3D_sub(pos[k], pos[0]), line_axis, degtorad(pole_angle)))
					if (rot_share > 0)
					{
						var _pc = matrix_create_axis_angle(line_axis, cos(degtorad(pole_angle * rot_share)));
						for (var k = 0; k < amount; k++)
						{
							frame_rot[k] = matrix_multiply(frame_rot[k], _pc)
							if (k > 0)
								pos_rot[k] = point3D_add(pos_rot[0], vec3_rotate_axis_angle(point3D_sub(pos_rot[k], pos_rot[0]), line_axis, degtorad(pole_angle * rot_share)))
						}
					}
					if (bend_share > 0)
					{
						var root_local = array_copy_1d(joints[0].ik_chain_authored_mat);
						matrix_remove_scale(root_local)
						root_local[MAT_X] = 0
						root_local[MAT_Y] = 0
						root_local[MAT_Z] = 0
						var pole_local = vec3_normalize(vec3_mul_matrix(line_axis, matrix_inverse(root_local)));
						for (var a = X; a <= Z; a++)
							bends[0][a] += pole_local[a] * pole_angle * bend_share
					}
				}
			}
		}
	}
	// Total delta per joint: inverse(authored) * solved frame
	// (frame_rot with authored column scale, at pos_rot).
	var deltas = [];
	for (var i = 0; i < amount; i++)
	{
		var _auth = joints[i].ik_chain_authored_mat;
		var _final = array_copy_1d(_auth);
		for (var c = 0; c < 3; c++)
		{
			var _len = sqrt(_auth[c * 4] * _auth[c * 4] + _auth[c * 4 + 1] * _auth[c * 4 + 1] + _auth[c * 4 + 2] * _auth[c * 4 + 2]);
			for (var r = 0; r < 3; r++)
				_final[c * 4 + r] = frame_rot[i][c * 4 + r] * _len
		}
		_final[MAT_X] = pos_rot[i][X]
		_final[MAT_Y] = pos_rot[i][Y]
		_final[MAT_Z] = pos_rot[i][Z]
		deltas[i] = matrix_multiply(matrix_inverse(array_copy_1d(_auth)), _final)
	}
	// Clear joints that left the chain (length shortened,
	// reparented), then store changed deltas and mark those
	// joints dirty so they and their children settle now.
	for (var i = 0; i < array_length(ik_chain_prev_joints); i++)
	{
		var old_joint = ik_chain_prev_joints[i];
		if (old_joint != null && instance_exists(old_joint) && !array_contains(joints, old_joint) && old_joint.ik_chain_owner = id)
		{
			old_joint.ik_chain_delta_mat = null
			old_joint.ik_chain_bend_delta = null
			old_joint.ik_chain_in_chain = false
			old_joint.ik_chain_owner = null
			old_joint.update_matrix = true
		}
	}
	for (var i = 0; i < amount; i++)
	{
		var joint = joints[i];
		var changed = false;
		if (!joint.ik_chain_in_chain || joint.ik_chain_owner != id)
			changed = true
		if (rot_share > 0)
		{
			if (!is_array(joint.ik_chain_delta_mat) || !matrix_equals(joint.ik_chain_delta_mat, deltas[i]))
				changed = true
		}
		else if (is_array(joint.ik_chain_delta_mat))
			changed = true
		if (bend_share > 0)
		{
			if (!is_array(joint.ik_chain_bend_delta) || abs(joint.ik_chain_bend_delta[X] - bends[i][X]) > 0.01 || abs(joint.ik_chain_bend_delta[Y] - bends[i][Y]) > 0.01 || abs(joint.ik_chain_bend_delta[Z] - bends[i][Z]) > 0.01)
				changed = true
		}
		else if (is_array(joint.ik_chain_bend_delta))
			changed = true
		joint.ik_chain_in_chain = true
		joint.ik_chain_owner = id
		if (rot_share > 0)
			joint.ik_chain_delta_mat = deltas[i]
		else
			joint.ik_chain_delta_mat = null
		if (bend_share > 0)
			joint.ik_chain_bend_delta = bends[i]
		else
			joint.ik_chain_bend_delta = null
		if (changed)
			joint.update_matrix = true
	}
	ik_chain_prev_joints = joints
}
