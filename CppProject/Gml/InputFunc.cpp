#include "Generated/GmlFunc.hpp"

#include "AppHandler.hpp"
#include "AppWindow.hpp"

namespace CppProject
{
	// Windows delivers Alt/Ctrl/Shift side keys through the
	// native scan-code path (AppHandler::SetWinKeyDown), which
	// records vk_lalt/vk_ralt/etc. in keyWinStateMap. Nothing
	// read that map, so keyboard_check(vk_alt) could stay false
	// while Alt was held (graph Alt+wheel Y-scale did nothing,
	// Alt+G/R/S clear and keybind Alt capture were affected
	// too). Consult it as a fallback for the modifier keys.
	static BoolType win_modifier_down(IntType key)
	{
	#ifdef OS_WINDOWS
		if (key == vk_alt)
			return App->keyWinStateMap[vk_lalt].down || App->keyWinStateMap[vk_ralt].down;
		if (key == vk_control)
			return App->keyWinStateMap[vk_lcontrol].down || App->keyWinStateMap[vk_rcontrol].down;
		if (key == vk_shift)
			return App->keyWinStateMap[vk_lshift].down || App->keyWinStateMap[vk_rshift].down;
		if (key == vk_ralt || key == vk_lalt ||
			key == vk_rcontrol || key == vk_lcontrol ||
			key == vk_rshift || key == vk_lshift)
			return App->keyWinStateMap[key].down;
	#endif
		return false;
	}

	BoolType keyboard_check_direct(IntType key)
	{
		return App->keyStateMap[key].down || win_modifier_down(key);
	}

	BoolType keyboard_check_pressed(IntType key)
	{
		return (App->keyStateMap[key].pressed);
	}

	BoolType keyboard_check_released(IntType key)
	{
		return (!App->keyStateMap[key].released);
	}

	BoolType keyboard_check(IntType key)
	{
		return App->keyStateMap[key].down || win_modifier_down(key);
	}

	void keyboard_clear(IntType key)
	{
		App->keyStateMap[key] = { false, false, false };
	#ifdef OS_WINDOWS
		App->keyWinStateMap[key] = { false, false, false };
		if (key == vk_alt)
		{
			App->keyWinStateMap[vk_lalt] = { false, false, false };
			App->keyWinStateMap[vk_ralt] = { false, false, false };
		}
		if (key == vk_control)
		{
			App->keyWinStateMap[vk_lcontrol] = { false, false, false };
			App->keyWinStateMap[vk_rcontrol] = { false, false, false };
		}
		if (key == vk_shift)
		{
			App->keyWinStateMap[vk_lshift] = { false, false, false };
			App->keyWinStateMap[vk_rshift] = { false, false, false };
		}
	#endif
	}

	BoolType mouse_check_button(IntType button)
	{
		return AppWin->mouseDown[button];
	}

	BoolType mouse_clear(IntType button)
	{
		AppWin->mouseDown[button] = false;
		return false;
	}

	BoolType mouse_wheel_down()
	{
		return (AppWin->mouseWheel < 0);
	}

	BoolType mouse_wheel_up()
	{
		return (AppWin->mouseWheel > 0);
	}
}