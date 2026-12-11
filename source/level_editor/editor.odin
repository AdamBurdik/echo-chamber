package level_editor

import game "../game"
import "core:log"
import rl "vendor:raylib"

LevelEditorState :: struct {
	is_running:             bool,
	placing_tile_id:        i32,
	tiles:                  map[game.Coord]game.Tile,
	camera_offset:          rl.Vector2,
	is_moving_camera:       bool,
	moving_mouse_pos:       rl.Vector2,
	spawns_dropdown_active: bool,
	spawns_selected:        i32,
}

state: LevelEditorState = {
	is_running      = true,
	placing_tile_id = -1,
}

color_to_style :: proc(c: rl.Color) -> i32 {
	return i32(rl.ColorToInt(c))
}

apply_ui_theme :: proc() {
    // 1. Global defaults & dropdown popup background
    rl.GuiSetStyle(.DEFAULT, i32(rl.GuiDefaultProperty.BACKGROUND_COLOR), color_to_style(game.COLOR_DEEP_NIGHT))
    rl.GuiSetStyle(.DEFAULT, i32(rl.GuiDefaultProperty.LINE_COLOR),       color_to_style(game.COLOR_SHADOW))

    rl.GuiSetStyle(.DEFAULT, i32(rl.GuiControlProperty.BASE_COLOR_DISABLED),   color_to_style(game.COLOR_VOID))
    rl.GuiSetStyle(.DEFAULT, i32(rl.GuiControlProperty.BORDER_COLOR_DISABLED), color_to_style(game.COLOR_DEEP_NIGHT))
    rl.GuiSetStyle(.DEFAULT, i32(rl.GuiControlProperty.TEXT_COLOR_DISABLED),   color_to_style(game.COLOR_DUST_PURPLE))

    // 2. DropdownBox & Button (dark slate/purple palette, thick borders)
    interactive_controls := []rl.GuiControl{.DROPDOWNBOX, .BUTTON}
    for ctrl in interactive_controls {
        rl.GuiSetStyle(ctrl, i32(rl.GuiControlProperty.BORDER_WIDTH), 2) // Change to 3 for even thicker borders

        // Normal (Idle)
        rl.GuiSetStyle(ctrl, i32(rl.GuiControlProperty.BASE_COLOR_NORMAL),   color_to_style(game.COLOR_DEEP_NIGHT))
        rl.GuiSetStyle(ctrl, i32(rl.GuiControlProperty.BORDER_COLOR_NORMAL), color_to_style(game.COLOR_SHADOW))
        rl.GuiSetStyle(ctrl, i32(rl.GuiControlProperty.TEXT_COLOR_NORMAL),   color_to_style(game.COLOR_PEACH))

        // Focused (Hovered)
        rl.GuiSetStyle(ctrl, i32(rl.GuiControlProperty.BASE_COLOR_FOCUSED),  color_to_style(game.COLOR_TWILIGHT))
        rl.GuiSetStyle(ctrl, i32(rl.GuiControlProperty.BORDER_COLOR_FOCUSED), color_to_style(game.COLOR_PEACH))
        rl.GuiSetStyle(ctrl, i32(rl.GuiControlProperty.TEXT_COLOR_FOCUSED),  color_to_style(game.COLOR_CHARTREUSE))

        // Pressed (Clicked / Open dropdown header & active item)
        rl.GuiSetStyle(ctrl, i32(rl.GuiControlProperty.BASE_COLOR_PRESSED),  color_to_style(game.COLOR_SHADOW))
        rl.GuiSetStyle(ctrl, i32(rl.GuiControlProperty.BORDER_COLOR_PRESSED), color_to_style(game.COLOR_PEACH))
        rl.GuiSetStyle(ctrl, i32(rl.GuiControlProperty.TEXT_COLOR_PRESSED),  color_to_style(game.COLOR_CHARTREUSE))
    }

    // 3. TextBox (input field)
    rl.GuiSetStyle(.TEXTBOX, i32(rl.GuiControlProperty.BORDER_WIDTH), 2)

    rl.GuiSetStyle(.TEXTBOX, i32(rl.GuiControlProperty.BASE_COLOR_NORMAL),   color_to_style(game.COLOR_VOID))
    rl.GuiSetStyle(.TEXTBOX, i32(rl.GuiControlProperty.BORDER_COLOR_NORMAL), color_to_style(game.COLOR_SHADOW))
    rl.GuiSetStyle(.TEXTBOX, i32(rl.GuiControlProperty.TEXT_COLOR_NORMAL),   color_to_style(game.COLOR_PEACH))

    rl.GuiSetStyle(.TEXTBOX, i32(rl.GuiControlProperty.BASE_COLOR_FOCUSED),  color_to_style(game.COLOR_DEEP_NIGHT))
    rl.GuiSetStyle(.TEXTBOX, i32(rl.GuiControlProperty.BORDER_COLOR_FOCUSED), color_to_style(game.COLOR_DUST_PURPLE))
    rl.GuiSetStyle(.TEXTBOX, i32(rl.GuiControlProperty.TEXT_COLOR_FOCUSED),  color_to_style(game.COLOR_PEACH))

    rl.GuiSetStyle(.TEXTBOX, i32(rl.GuiControlProperty.BASE_COLOR_PRESSED),  color_to_style(game.COLOR_DEEP_NIGHT))
    rl.GuiSetStyle(.TEXTBOX, i32(rl.GuiControlProperty.BORDER_COLOR_PRESSED), color_to_style(game.COLOR_PEACH))
    rl.GuiSetStyle(.TEXTBOX, i32(rl.GuiControlProperty.TEXT_COLOR_PRESSED),  color_to_style(game.COLOR_CHARTREUSE))
}

init :: proc(working_directory: string) {
    rl.SetConfigFlags({.FULLSCREEN_MODE, .WINDOW_RESIZABLE, .VSYNC_HINT})
	rl.InitWindow(1920, 1080, "Echo Chamber - Level Editor")
    apply_ui_theme()

	game.init_assets()
	game.load_assets()
}

update :: proc() {
	// --- Update ---
	update_side_panel(&state)
	update_level(&state)


	// --- Render ---
	rl.BeginDrawing()

	rl.ClearBackground(rl.BLACK)

	draw_level(&state)
	draw_side_panel(&state)

	rl.EndDrawing()
}

run :: proc() {
	for state.is_running && !rl.WindowShouldClose() {
		update()
	}
}

shutdown :: proc() {

}

is_mouse_in_sidepanel :: proc() -> bool {
	return rl.CheckCollisionPointRec(
		rl.GetMousePosition(),
		{0, 0, SIDE_PANEL_WIDTH, f32(rl.GetScreenHeight())},
	)
}
