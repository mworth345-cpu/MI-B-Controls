import pathlib
R = pathlib.Path(__file__).resolve().parent.parent
def read(p): return (R / p).read_text()
fails = []
def check(n, c):
    print(("PASS " if c else "FAIL ") + n)
    if not c: fails.append(n)

fonts = read("GmProject/scripts/app_startup_fonts/app_startup_fonts.gml")
view = read("GmProject/scripts/view_update_surface/view_update_surface.gml")

# Dedicated font: 24pt * UI scale = caption 8pt at max 3x setting
check("font init -1", "font_motion_path_number = -1" in fonts)
check("font 24pt ui scale", 'font_motion_path_number = font_add(fonts_directory + "noto_regular.ttf", 24 * ui_scale' in fonts)
check("caption still 8pt", 'font_caption = font_add(fonts_directory + "noto_regular.ttf", 8 * ui_scale' in fonts)
# UI-scale reload path: old saved, replaced in ui_fonts_load, deleted after
check("old saved", "old_motion_path_number = font_motion_path_number" in fonts)
check("old deleted", "if (font_exists(old_motion_path_number)) font_delete(old_motion_path_number)" in fonts)
check("reload only on scale change", "if (ui_scale != ui_scale_applied)" in fonts and "ui_fonts_load()" in fonts)
check("load inside ui_fonts_load", fonts.index("function ui_fonts_load()") < fonts.index("24 * ui_scale") < fonts.index("font_delete(old_motion_path_number)"))

# Downscale maths: draw scale = numscale * 8/24, never above 1
for ns, expect in [(0.5, 0.5 * 8 / 24), (1, 8 / 24), (3, 1.0)]:
    check(f"downscale at {ns}x = {expect:.4f}", abs(ns * 8 / 24 - expect) < 1e-9 and expect <= 1)
check("draw scale formula", "var _numdrawscale = _numscale * 8 / 24;" in view)
check("setting clamp unchanged", "clamp(setting_motion_path_number_scale, 0.5, 3)" in view)
check("no caption stretch left", "draw_set_font(font_caption)" not in view.split("motion path draw")[1].split("custom origin")[0])
check("dedicated font drawn", "draw_set_font(font_motion_path_number)" in view)

# Anchor: centred above point, fixed gap, no scale-multiplied offset
check("halign centre", "draw_set_halign(fa_center)" in view)
check("valign bottom", "draw_set_valign(fa_bottom)" in view)
check("centred fixed gap draw", "draw_text_transformed(_px, _py - 4, string(motion_path_cache_frames[_i]), _numdrawscale, _numdrawscale, 0)" in view)
check("no drift offset", "_px + 4 * _numscale" not in view and "_py - 4 * _numscale" not in view)

# Smoothing once around loop, previous state restored
mp = view.split("motion path draw")[1].split("custom origin")[0]
check("filter saved", "var _numoldfilter = gpu_get_tex_filter();" in mp)
check("font saved", "var _numoldfont = draw_get_font();" in mp)
check("filter on once", mp.count("gpu_set_tex_filter(true)") == 1)
check("filter restored", "gpu_set_tex_filter(_numoldfilter)" in mp)
check("font restored", "draw_set_font(_numoldfont)" in mp)
check("align restored", "draw_set_halign(fa_left)" in mp and "draw_set_valign(fa_top)" in mp)
check("setup before loop", mp.index("gpu_set_tex_filter(true)") < mp.index("for (var _i"))
check("restore after loop", mp.index("gpu_set_tex_filter(_numoldfilter)") > mp.index("_prev = [_px, _py];"))

# Untouched: colours, filters, sampling gate
check("tag colour kept", "_numcol = setting_theme.accent_list[_ptag - 1];" in mp)
check("path colour kept", "var _numcol = tl_edit.value[e_value.MOTION_PATH_COLOR];" in mp)
check("filters kept", "_mp_tag_filter" in mp and "_mp_keyed_filter" in mp and "MOTION_PATH_RANGE" in mp)
for p in ["GmProject/scripts/view_update_surface/view_update_surface.gml",
          "GmProject/scripts/app_startup_fonts/app_startup_fonts.gml"]:
    s = read(p); check("braces " + p, s.count("{") == s.count("}"))
print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
raise SystemExit(1 if fails else 0)
