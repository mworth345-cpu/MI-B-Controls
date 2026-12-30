#include "Generated/GmlFunc.hpp"

#include "AppHandler.hpp"
#include "AppWindow.hpp"

#ifdef OS_WINDOWS
#include <windows.h>
#endif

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
		// v82: the v79 map fallback was not enough on Brooks's
		// laptop: Alt is the Windows system-menu key, and its
		// press is not reliably delivered to the hidden
		// KeyChecker widget, so both key maps can stay false
		// while Alt is physically held and Alt+wheel still
		// fell through to plain pan. Poll the OS key state
		// directly; it cannot miss a held modifier. The maps
		// stay as a fallback for synthetic/keybind states.
		auto os_down = [](int vk) { return (GetAsyncKeyState(vk) & 0x8000) != 0; };
		if (key == vk_alt)
			return os_down(VK_MENU) || os_down(VK_LMENU) || os_down(VK_RMENU) ||
				App->keyWinStateMap[vk_lalt].down || App->keyWinStateMap[vk_ralt].down;
		if (key == vk_control)
			return os_down(VK_CONTROL) || os_down(VK_LCONTROL) || os_down(VK_RCONTROL) ||
				App->keyWinStateMap[vk_lcontrol].down || App->keyWinStateMap[vk_rcontrol].down;
		if (key == vk_shift)
			return os_down(VK_SHIFT) || os_down(VK_LSHIFT) || os_down(VK_RSHIFT) ||
				App->keyWinStateMap[vk_lshift].down || App->keyWinStateMap[vk_rshift].down;
		if (key == vk_lalt)
			return os_down(VK_LMENU) || App->keyWinStateMap[key].down;
		if (key == vk_ralt)
			return os_down(VK_RMENU) || App->keyWinStateMap[key].down;
		if (key == vk_lcontrol)
			return os_down(VK_LCONTROL) || App->keyWinStateMap[key].down;
		if (key == vk_rcontrol)
			return os_down(VK_RCONTROL) || App->keyWinStateMap[key].down;
		if (key == vk_lshift)
			return os_down(VK_LSHIFT) || App->keyWinStateMap[key].down;
		if (key == vk_rshift)
			return os_down(VK_RSHIFT) || App->keyWinStateMap[key].down;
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