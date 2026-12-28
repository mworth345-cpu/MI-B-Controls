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
	if (start = 0 && app.constraint_pass = 0)
		copy_constraint_mark_dirty()

	// v60 (Brooks): MICB-style two-pass constraint evaluation,
	// without MICB's one-frame lag. Pass 1 builds authored
	// matrices and applies Bend IK only (Copy Position/Rotation/
	// Scale/Bend, Drivers, Look-at and Limit are gated off), so
	// a controller Copy Positioning a body whose Bend IK targets
	// that controller reads the controller's authored rotation
	// and the bend cannot feed back and amplify. Pass 2 then
	// re-evaluates the collected closure (constrained timelines,
	// their descendants, everything depending on them, and
	// anything still dirty from pass 1) with constraints on.
	// Acyclic chains evaluate target-first in pass 2, so they
	// settle this frame in any list order (the v50 no-trail
	// fix). Inside a cycle, evaluation keeps list order and a
	// back-edge reads the pass 1 matrix, exactly like MICB:
	// no recursion, no settle iteration, no amplification.
	// Exactly two passes; pass 2 is skipped when nothing
	// constrained (or still dirty) was touched in pass 1.
	// Recursive partial calls inherit the current pass; a
	// direct partial call outside a top-level update runs as
	// pass 2, as before v60.
	var _two_pass = (start = 0 && app.constraint_pass = 0);
	var _pass = app.constraint_pass;
	var _pass1_seeds = [];
	if (_two_pass)
	{
		app.constraint_cycle_backedge = false
		app.constraint_pass1_evaluated = []
		for (var _si = 0; _si < tlamount; _si++)
		{
			var _stl = app.project_timeline_list[|_si];
			if (_stl.update_matrix && copy_constraint_pass2_seed(_stl))
				array_add(_pass1_seeds, _stl)
		}
	}
	else if (_pass = 0)
	{
		_pass = 2
		app.constraint_pass = 2
	}
	repeat (_two_pass ? 2 : 1)
	{
	if (_two_pass)
	{
		_pass++
		app.constraint_pass = _pass
	}

	for (var i = start; i < tlamount; i++)
	{
		curtl = app.project_timeline_list[|i]

		// Update children
		if (updateik && !updatepose && (curtl.type = e_tl_type.CHARACTER || curtl.type = e_tl_type.SPECIAL_BLOCK || curtl.type = e_tl_type.MODEL))
			for (var t = 0; t < ds_list_size(curtl.tree_list); t++)
				if (curtl.tree_list[|t].inherit_pose)
					array_add(app.project_inherit_pose_array, curtl.tree_list[|t])

		if (!curtl.update_matrix)
			continue

		// v52: the evaluating stack lives on app. Unqualified it
		// was per-instance: recursing with (target) checked that
		// timeline's own empty stack, so an imported A->B->A cycle
		// recursed until stack overflow. app.* is the one shared
		// stack, kept in v60 as a safety net.
		// v50: parent first. A child must never evaluate with
		// its parent's old matrix: if an ancestor is still
		// dirty (it sits later in the list, or only became
		// dirty mid-pass), evaluate the highest dirty ancestor
		// first. Its pass marks and updates the children after
		// it, so re-check the flag before evaluating curtl.
		// v60: in pass 2, if that ancestor depends back on
		// curtl (a parent/constraint cycle), do not recurse:
		// curtl evaluates in list order with the ancestor's
		// pass 1 matrix, like MICB, and the ancestor evaluates
		// later in the same pass. No iteration either way.
		{
			var _anc = copy_constraint_dirty_ancestor(curtl);
			if (_anc != null && array_contains(app.copy_constraint_evaluating, _anc))
				app.constraint_cycle_backedge = true // v60: parent cycle, pass 1 matrix
			if (_anc != null && !array_contains(app.copy_constraint_evaluating, _anc) && !(_pass = 2 && copy_constraint_depends_on(_anc, curtl)))
			{
				array_add(app.copy_constraint_evaluating, curtl)
				with (_anc)
					tl_update_matrix(false, false, false)
				copy_constraint_evaluating_pop()
				if (!curtl.update_matrix)
					continue
			}
		}

		// Target first, so chains settle this frame in any list
		// order (v19/v50). v60 pass 1: only the Bend IK target
		// is chased, because Bend IK is the one constraint that
		// applies in pass 1 (MICB order); every other target's
		// authored matrix is built by the pass 1 loop itself.
		// Pass 2: every target is chased, except a target that
		// depends back on curtl. That is a cycle back-edge: it
		// reads the target's pass 1 matrix and the target
		// evaluates later in list order, like MICB, instead of
		// recursing and iterating toward a fixed point.
		{
			var _targets = [];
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
			_targets[11] = curtl.value[e_value.IK_TARGET]
			_targets[12] = curtl.value[e_value.IK_TARGET_ANGLE]
			_targets[13] = curtl.value[e_value.ATTRACTOR]
			_targets[14] = curtl.value[e_value.PATH_OBJ]
			for (var _ti = 0; _ti < 15; _ti++)
			{
				if (_pass = 1 && _ti != 4)
					continue
				var _tgt = _targets[_ti];
				// v50: a target whose ancestor is dirty will move
				// when that ancestor evaluates, even if the target
				// itself is not marked yet (child of a Copy
				// Position object). Update the highest dirty
				// ancestor first, which updates the target after
				// it, instead of reading the target's old matrix.
				if (_tgt != null && _tgt != curtl && instance_exists(_tgt) && !_tgt.update_matrix)
				{
					var _tanc = copy_constraint_dirty_ancestor(_tgt);
					if (_tanc != null)
						_tgt = _tanc
				}
				if (_tgt != null && _tgt != curtl && instance_exists(_tgt) && array_contains(app.copy_constraint_evaluating, _tgt))
					app.constraint_cycle_backedge = true // v60: cycle back-edge, pass 1 matrix
				if (_tgt != null && _tgt != curtl && instance_exists(_tgt) && _tgt.update_matrix && !array_contains(app.copy_constraint_evaluating, _tgt) && !(_pass = 2 && copy_constraint_depends_on(_tgt, curtl)))
				{
					array_add(app.copy_constraint_evaluating, curtl)
					with (_tgt)
						tl_update_matrix(false, false, false)
					copy_constraint_evaluating_pop()
				}
			}
			if (!curtl.update_matrix)
				continue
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
			if (app.constraint_pass != 1 && _scblend > 0 && value[e_value.SCALE_TARGET] != null && value[e_value.SCALE_TARGET] != id && instance_exists(value[e_value.SCALE_TARGET]))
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
			// v60: remember constrained pass 1 evaluations;
			// they seed the pass 2 closure below. Seed-only
			// recording keeps bake/motion sampling (everything
			// dirty) from paying an all-timelines list scan.
			if (app.constraint_pass = 1 && copy_constraint_pass2_seed(id) && !array_contains(app.constraint_pass1_evaluated, id))
				array_add(app.constraint_pass1_evaluated, id)
		}
	}

	// v60 pass transition: after pass 1, collect the pass 2
	// closure and mark it dirty. Seeds are constrained
	// timelines touched in pass 1 (dirty at entry, or evaluated
	// because a parent/target moved) plus anything still dirty
	// (marked after the loop passed it, the v50 trail case).
	// The closure adds descendants and every dependent, to a
	// fixpoint, so children and dependents of children are in
	// pass 2 from the start and nothing trails a frame. With
	// no seeds, pass 2 is skipped entirely. After pass 2 there
	// is no third pass and no settle iteration: a cycle
	// back-edge already read the pass 1 matrix, like MICB.
	if (!_two_pass || _pass = 2)
		break
	var _seeds = [];
	for (var _ei = 0; _ei < array_length(_pass1_seeds); _ei++)
		if (!array_contains(_seeds, _pass1_seeds[_ei]))
			array_add(_seeds, _pass1_seeds[_ei])
	for (var _ei = 0; _ei < array_length(app.constraint_pass1_evaluated); _ei++)
	{
		var _etl = app.constraint_pass1_evaluated[_ei];
		if (!array_contains(_seeds, _etl))
			array_add(_seeds, _etl)
	}
	for (var _di = 0; _di < tlamount; _di++)
	{
		var _dtl = app.project_timeline_list[|_di];
		if (_dtl.update_matrix && !array_contains(_seeds, _dtl))
			array_add(_seeds, _dtl)
	}
	if (array_length(_seeds) = 0)
		break
	// v64: snapshot every pass 1 matrix before pass 2 changes
	// any of them. Bend IK in a cycle reads its target's
	// snapshot (authored orientation), so Copy Position
	// Rotate turning the controller in pass 2 cannot feed
	// back and bend the main part twice, either list order.
	for (var _pi = 0; _pi < tlamount; _pi++)
	{
		var _ptl = app.project_timeline_list[|_pi];
		if (is_array(_ptl.matrix))
			_ptl.matrix_pass1 = array_copy_1d(_ptl.matrix)
	}
	var _closure = copy_constraint_pass2_closure(_seeds);
	for (var _ci = 0; _ci < array_length(_closure); _ci++)
		_closure[_ci].update_matrix = true
	}
	if (_two_pass || (app.constraint_pass = 2 && start != 0))
	{
		// Top-level two-pass done (IK and inherit-pose below run
		// their own two-pass updates), or a direct partial call
		// that borrowed pass 2: hand the state back idle. A
		// recursive partial call inside a pass keeps the pass.
		if (_two_pass || array_length(app.copy_constraint_evaluating) = 0)
		{
			app.constraint_pass = 0
			app.constraint_pass1_evaluated = []
		}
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
/// authored transform exactly. v60 evaluation is MICB-style
/// two-pass (authored + Bend IK, then constraints) with the
/// pass 2 closure expanded so chains and children do not lag;
/// deleted/self/cycle
/// targets guarded, disabled rotation axis keeps own rotation
/// (MICB zeroed it), scale replaces own scale (MICB multiplied it
/// again on top of the matrix scale), blend is wrap-aware for
/// rotation. Stored as keyframe values with MICB names
/// (POS_TARGET etc.): stock Mine-imator ignores unknown values on
/// load (constraint lost if re-saved there, project still opens);
/// MICB/Simply Upscaled read the same names.
function tl_update_copy_constraints()
{
	if (app.constraint_pass = 1)
		return 0 // v60: MICB two-pass, copy applies in pass 2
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
		// v64 (Brooks): Rotate ON moves/orbits in target
		// space AND rotates the object with the target
		// (orientation block below). Rotate OFF: only the
		// position is copied, as a plain translation delta
		// (MICB not-child), so the object still moves with
		// the target but does not orbit or rotate with it.
		// The main part is protected from feedback: Bend IK
		// in a cycle reads the controller's pass 1 authored
		// matrix (snapshot at the pass transition), never
		// the pass 2 rotated matrix, so the Body bends once
		// from the authored rotation either list order.
		var desired;
		if (value[e_value.COPY_POS_ROTATE])
		{
			var tmat2 = array_copy_1d(postarget.matrix);
			if (postarget.type = e_tl_type.BODYPART && value[e_value.COPY_POS_BEND] && postarget.model_part != null && postarget.model_part.bend_part != null)
			{
				var bendangle2 = vec3(postarget.value_inherit[e_value.BEND_ANGLE_X], postarget.value_inherit[e_value.BEND_ANGLE_Y], postarget.value_inherit[e_value.BEND_ANGLE_Z]);
				tmat2 = matrix_multiply(copy_bend_matrix_cached(postarget, bendangle2), tmat2)
			}
			desired = point3D_mul_matrix(point3D(driver_eval_pos_x + value[e_value.COPY_POS_OFFSET_X], driver_eval_pos_y + value[e_value.COPY_POS_OFFSET_Y], driver_eval_pos_z + value[e_value.COPY_POS_OFFSET_Z]), tmat2); // v26: post-driver base (MICB authored POS; Drivers compose, not overwritten)
		}
		else
			desired = point3D(driver_eval_pos_x + postarget.matrix[MAT_X] + value[e_value.COPY_POS_OFFSET_X], driver_eval_pos_y + postarget.matrix[MAT_Y] + value[e_value.COPY_POS_OFFSET_Y], driver_eval_pos_z + postarget.matrix[MAT_Z] + value[e_value.COPY_POS_OFFSET_Z]);
		if (value[e_value.COPY_POS_X])
			matrix[MAT_X] = lerp(matrix[MAT_X], desired[X], pblend)
		if (value[e_value.COPY_POS_Y])
			matrix[MAT_Y] = lerp(matrix[MAT_Y], desired[Y], pblend)
		if (value[e_value.COPY_POS_Z])
			matrix[MAT_Z] = lerp(matrix[MAT_Z], desired[Z], pblend)
		// v64 Rotate ON also rotates the object: desired
		// orientation = target (Bent half included when on)
		// x captured offset x own rotation, so the target
		// turning turns the object and own rotation keys /
		// rotation Drivers still apply relative to that
		// (v53 composition; v25 overwrote own rotation).
		// Offset is captured on target pick / toggle-on
		// (rotate_own) so nothing snaps. Target scale is
		// removed and own scale lengths are preserved by
		// matrix_remove_rotation, so no scaling distortion.
		// Copy Rotation with its own target stays in charge
		// of orientation instead. Bend IK feedback into the
		// main part is isolated by the pass 1 snapshot.
		if (value[e_value.COPY_POS_ROTATE] && rottarget = null)
		{
			var tmat3 = array_copy_1d(postarget.matrix);
			matrix_remove_scale(tmat3)
			if (postarget.type = e_tl_type.BODYPART && value[e_value.COPY_POS_BEND] && postarget.model_part != null && postarget.model_part.bend_part != null)
			{
				var bendangle3 = vec3(postarget.value_inherit[e_value.BEND_ANGLE_X], postarget.value_inherit[e_value.BEND_ANGLE_Y], postarget.value_inherit[e_value.BEND_ANGLE_Z]);
				tmat3 = matrix_multiply(copy_bend_matrix_cached(postarget, bendangle3), tmat3)
			}
			// multiply(a, b) applies a first, then b, so this is
			// own rotation, then offset, then target orientation.
			var ownrot3 = matrix_create(vec3(0), vec3(driver_eval_rot_x, driver_eval_rot_y, driver_eval_rot_z), vec3(1));
			tmat3 = matrix_multiply(ownrot3, matrix_multiply(copy_rot_offset_matrix_cached(), tmat3))
			var ownmat3 = array_copy_1d(matrix);
			matrix_remove_scale(ownmat3)
			var owneuler3 = view_control_rotate_euler_from_own(ownmat3, vec3(driver_eval_rot_x, driver_eval_rot_y, driver_eval_rot_z));
			var deseuler3 = view_control_rotate_euler_from_own(tmat3, owneuler3);
			var finaleuler3 = vec3(0);
			for (var i3 = X; i3 <= Z; i3++)
				finaleuler3[i3] = owneuler3[i3] + angle_difference_fix(deseuler3[i3], owneuler3[i3]) * pblend
			matrix_remove_rotation(matrix)
			matrix = matrix_multiply(copy_euler_matrix_cached(finaleuler3), matrix)
		}
	}

}


/// copy_constraint_dirty_ancestor(tl)
/// @desc v50: highest dirty ancestor of tl, or null. A timeline
/// with a dirty ancestor will move when that ancestor
/// evaluates, even if its own flag is still clean (children
/// are only marked when their parent evaluates).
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
/// @desc v50: mark every descendant of tl dirty. Children of a
/// constrained object move with it, so they belong in the same
/// pass from the start, not only after the parent evaluates.
function copy_constraint_mark_descendants(tl)
{
	for (var t = 0; t < ds_list_size(tl.tree_list); t++)
	{
		tl.tree_list[|t].update_matrix = true
		copy_constraint_mark_descendants(tl.tree_list[|t])
	}
}

/// copy_constraint_mark_dirty()
/// @desc v26: mark constrained timelines whose target (or a
/// target ancestor) will update this pass, to a fixpoint for
/// constraint chains. Unchanged constraints are skipped
/// entirely (their last matrix stands), instead of the v19
/// blanket re-mark of every constrained timeline per update.
function copy_constraint_mark_dirty()
{
	var amount = ds_list_size(app.project_timeline_list);
	var changed = true;
	var guard = 0;
	while (changed && guard <= amount)
	{
		changed = false;
		guard++
		for (var i = 0; i < amount; i++)
		{
			var tl = app.project_timeline_list[|i];
			if (tl.update_matrix)
				continue
			if (tl.value[e_value.POS_TARGET] = null && tl.value[e_value.ROT_TARGET] = null && tl.value[e_value.SCALE_TARGET] = null && tl.value[e_value.BEND_TARGET] = null && tl.value[e_value.BEND_IK_TARGET] = null && tl.value[e_value.LOOK_AT_TARGET] = null && tl.value[e_value.DRIVER1_TARGET] = null && tl.value[e_value.DRIVER2_TARGET] = null && tl.value[e_value.DRIVER3_TARGET] = null && tl.value[e_value.DRIVER4_TARGET] = null && tl.value[e_value.DRIVER5_TARGET] = null && tl.value[e_value.IK_TARGET] = null && tl.value[e_value.IK_TARGET_ANGLE] = null && tl.value[e_value.ATTRACTOR] = null && tl.value[e_value.PATH_OBJ] = null)
				continue
			var targets = [tl.value[e_value.POS_TARGET], tl.value[e_value.ROT_TARGET], tl.value[e_value.SCALE_TARGET], tl.value[e_value.BEND_TARGET], tl.value[e_value.BEND_IK_TARGET], tl.value[e_value.LOOK_AT_TARGET], tl.value[e_value.DRIVER1_TARGET], tl.value[e_value.DRIVER2_TARGET], tl.value[e_value.DRIVER3_TARGET], tl.value[e_value.DRIVER4_TARGET], tl.value[e_value.DRIVER5_TARGET], tl.value[e_value.IK_TARGET], tl.value[e_value.IK_TARGET_ANGLE], tl.value[e_value.ATTRACTOR], tl.value[e_value.PATH_OBJ]];
			for (var t = 0; t < 15; t++)
			{
				var tgt = targets[t];
				if (tgt != null && !instance_exists(tgt))
				{
					tl.update_matrix = true // deleted target: re-evaluate guards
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
	}
	// v50: children of a constrained timeline that will update
	// this pass move with it, so mark them now (same pass, no
	// one-frame trail behind the parent).
	for (var i = 0; i < amount; i++)
	{
		var tl = app.project_timeline_list[|i];
		if (tl.update_matrix && (tl.value[e_value.POS_TARGET] != null || tl.value[e_value.ROT_TARGET] != null || tl.value[e_value.SCALE_TARGET] != null || tl.value[e_value.BEND_TARGET] != null || tl.value[e_value.BEND_IK_TARGET] != null || tl.value[e_value.LOOK_AT_TARGET] != null))
			copy_constraint_mark_descendants(tl)
	}
}

/// copy_constraint_targets(tl)
/// @desc v60: every timeline tl's evaluated transform can read:
/// Copy Position/Rotation/Scale/Bend, Bend IK, Drivers 1 to 5,
/// Look-at, stock IK target/pole, attractor and path object.
function copy_constraint_targets(tl)
{
	return [tl.value[e_value.POS_TARGET], tl.value[e_value.ROT_TARGET], tl.value[e_value.SCALE_TARGET], tl.value[e_value.BEND_TARGET], tl.value[e_value.BEND_IK_TARGET], tl.value[e_value.DRIVER1_TARGET], tl.value[e_value.DRIVER2_TARGET], tl.value[e_value.DRIVER3_TARGET], tl.value[e_value.DRIVER4_TARGET], tl.value[e_value.DRIVER5_TARGET], tl.value[e_value.LOOK_AT_TARGET], tl.value[e_value.IK_TARGET], tl.value[e_value.IK_TARGET_ANGLE], tl.value[e_value.ATTRACTOR], tl.value[e_value.PATH_OBJ]]
}

/// copy_constraint_depends_on(node, sought)
/// @desc v60: true when node's transform depends on sought,
/// through parent, part_of owner or any constraint target.
/// Pass 2 uses it to keep MICB list order inside a cycle: if
/// the target depends back on the owner, the owner evaluates
/// now with the target's pass 1 matrix instead of recursing
/// into the target first and iterating. Iterative with a
/// visited set, so cycles cannot loop here.
function copy_constraint_depends_on(node, sought)
{
	if (node = null || sought = null)
		return false
	var queue = [node];
	var visited = [];
	for (var head = 0; head < array_length(queue); head++)
	{
		var cur = queue[head];
		if (cur = null || cur = app || !instance_exists(cur))
			continue
		if (cur = sought)
			return true
		if (array_contains(visited, cur))
			continue
		array_add(visited, cur)
		if (cur.parent != null && cur.parent != app)
			array_add(queue, cur.parent)
		if (cur.part_of != null)
			array_add(queue, cur.part_of)
		var deps = copy_constraint_targets(cur);
		for (var d = 0; d < array_length(deps); d++)
			if (deps[d] != null && deps[d] != cur)
				array_add(queue, deps[d])
	}
	return false
}

/// copy_constraint_pass2_seed(tl)
/// @desc v60: true when tl's final transform differs between
/// pass 1 (authored + Bend IK) and pass 2, so touching it in
/// pass 1 collects it for pass 2. Bend IK alone is not a seed
/// (it applies in both passes, MICB order); a Bend IK owner
/// whose target changes in pass 2 joins through the closure.
/// Stock IK, path and attractor alone are not seeds either.
function copy_constraint_pass2_seed(tl)
{
	if (tl.value[e_value.POS_TARGET] != null || tl.value[e_value.ROT_TARGET] != null || tl.value[e_value.SCALE_TARGET] != null || tl.value[e_value.BEND_TARGET] != null || tl.value[e_value.LOOK_AT_TARGET] != null || tl.value[e_value.DRIVER1_TARGET] != null || tl.value[e_value.DRIVER2_TARGET] != null || tl.value[e_value.DRIVER3_TARGET] != null || tl.value[e_value.DRIVER4_TARGET] != null || tl.value[e_value.DRIVER5_TARGET] != null)
		return true
	var limited = false;
	with (tl)
		limited = tl_limit_any_enabled()
	return limited
}

/// copy_constraint_pass2_closure(seeds)
/// @desc v60: MICB collects constrained timelines plus their
/// tree children for its second pass. Ours expands further so
/// nothing trails a frame: descendants, part_of parts, and
/// every timeline depending on a collected timeline (copy,
/// Bend IK, driver, look-at, IK, path targets), to a fixpoint.
/// A dependent of a child of a constrained object is therefore
/// in pass 2 from the start, in any list order.
function copy_constraint_pass2_closure(seeds)
{
	var result = [];
	var queue = [];
	for (var i = 0; i < array_length(seeds); i++)
		if (seeds[i] != null && instance_exists(seeds[i]) && !array_contains(result, seeds[i]))
		{
			array_add(result, seeds[i])
			array_add(queue, seeds[i])
		}
	var amount = ds_list_size(app.project_timeline_list);
	var all_deps = [];
	for (var i = 0; i < amount; i++)
		all_deps[i] = copy_constraint_targets(app.project_timeline_list[|i])
	for (var head = 0; head < array_length(queue); head++)
	{
		var node = queue[head];
		// Descendants move with the collected timeline.
		for (var t = 0; t < ds_list_size(node.tree_list); t++)
		{
			var child = node.tree_list[|t];
			if (!array_contains(result, child))
			{
				array_add(result, child)
				array_add(queue, child)
			}
		}
		// Dependents read the collected timeline's final matrix
		// or bend, so they belong in the same pass 2.
		for (var i = 0; i < amount; i++)
		{
			var tl = app.project_timeline_list[|i];
			if (array_contains(result, tl))
				continue
			var joins = (tl.parent = node || tl.part_of = node);
			if (!joins)
			{
				var deps = all_deps[i];
				for (var d = 0; d < array_length(deps); d++)
					if (deps[d] = node)
					{
						joins = true
						break
					}
			}
			if (joins)
			{
				array_add(result, tl)
				array_add(queue, tl)
			}
		}
	}
	return result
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
/// self target leaves the authored bend untouched. v60:
/// Copy Bend applies in pass 2 only; a cycle back-edge reads
/// the other side's pass 1 bend, like MICB, instead of
/// iterating. Keyframe values are never written.
function tl_update_copy_bend_constraint()
{
	if (app.constraint_pass = 1)
		return 0 // v60: pass 2 only (Bend IK runs in both)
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
/// copy constraints); v60: Bend IK applies in both passes
/// (MICB order), deleted/self targets guarded;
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
	// v64: in pass 2, if the target depends back on this
	// part (Piglin: Torso Copy Positions the Body, Body Bend
	// IK targets Torso), read the target's pass 1 snapshot:
	// the authored controller orientation. Copy Position
	// Rotate turns the controller in pass 2; reading that
	// here would bend the main part twice. Acyclic Bend IK
	// still reads the final pass 2 matrix, no lag.
	var _iksrc = iktarget.matrix;
	if (app.constraint_pass = 2 && is_array(iktarget.matrix_pass1) && copy_constraint_depends_on(iktarget, id))
		_iksrc = iktarget.matrix_pass1
	var tmat = array_copy_1d(_iksrc);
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
	if (app.constraint_pass = 1)
		return 0 // v60: MICB two-pass, look-at applies in pass 2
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
function copy_constraint_capture_offset(target_value, target, child_override = null, rotate_own = false)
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
		// v63: capture matches the Rotate state being set
		// (child_override from the toggle, else the current
		// value), so toggling Rotate or picking a target is
		// snap-free in both directions. Rotate on (MICB
		// child): desired = (POS + offset) in target space,
		// so offset = inverse(target matrix) * current - POS.
		// Rotate off (MICB not-child): desired = POS +
		// target translation + offset, so offset = current
		// - POS - target translation.
		var _rotate = (child_override = null ? own.value[e_value.COPY_POS_ROTATE] : child_override);
		if (!_rotate)
			return point3D(cur[X] - own.driver_eval_pos_x - target.matrix[MAT_X], cur[Y] - own.driver_eval_pos_y - target.matrix[MAT_Y], cur[Z] - own.driver_eval_pos_z - target.matrix[MAT_Z])
		var tmat = array_copy_1d(target.matrix);
		if (target.type = e_tl_type.BODYPART && own.value[e_value.COPY_POS_BEND] && target.model_part != null && target.model_part.bend_part != null)
		{
			var bendangle = vec3(target.value_inherit[e_value.BEND_ANGLE_X], target.value_inherit[e_value.BEND_ANGLE_Y], target.value_inherit[e_value.BEND_ANGLE_Z]);
			tmat = matrix_multiply(model_part_get_bend_matrix(target.model_part, bendangle, point3D(0, 0, 0)), tmat)
		}
		var local = point3D_mul_matrix(cur, matrix_inverse(tmat));
		return point3D(local[X] - own.driver_eval_pos_x, local[Y] - own.driver_eval_pos_y, local[Z] - own.driver_eval_pos_z) // v26: matches post-driver base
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
		if (rotate_own)
		{
			// v64 Copy Position Rotate: evaluation is own
			// rotation, then offset, then target, so the
			// captured offset must also undo the current own
			// rotation, otherwise toggling Rotate on would
			// snap by that rotation and own keys would
			// double-apply.
			var ownrot = matrix_create(vec3(0), vec3(own.driver_eval_rot_x, own.driver_eval_rot_y, own.driver_eval_rot_z), vec3(1));
			offmat = matrix_multiply(matrix_inverse(ownrot), offmat)
		}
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
/// read evaluated finals (chaining). v60: drivers apply in
/// pass 2 only, sources evaluate first unless a cycle
/// back-edge reads their pass 1 finals; deleted targets
/// ignored; keyframes never written.
function tl_driver_apply(pos, rot, sca)
{
	driver_bend_x = value[e_value.BEND_ANGLE_X]
	driver_bend_y = value[e_value.BEND_ANGLE_Y]
	driver_bend_z = value[e_value.BEND_ANGLE_Z]
	if (app.constraint_pass = 1)
		return [pos, rot, sca] // v60: authored pass, drivers in pass 2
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
	if (app.constraint_pass = 1)
		return vec // v60: authored pass, limit in pass 2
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
	if (app.constraint_pass = 1)
		return 0 // v60: authored pass, limit in pass 2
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
	if (app.constraint_pass = 1)
		return 0 // v60: authored pass, limit in pass 2
	if (!tl_limit_group_enabled(3))
		return 0
	for (var i = X; i <= Z; i++)
		value_inherit[e_value.BEND_ANGLE_X + i] = tl_limit_clamp_value(3, i, value_inherit[e_value.BEND_ANGLE_X + i])
	return 0
}
