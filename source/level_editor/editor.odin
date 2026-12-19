package level_editor

import game "../game"
import "core:log"
import rl "vendor:raylib"

LevelEditorState :: struct {
	is_running:                bool,
	placing_tile_id:           i32,
	placing_wall_id:           i32,
	is_placing_entrance:       bool,
	is_placing_spawn:          bool,
	is_placing_trigger:        bool,
	is_placing_entity:         bool,
	is_placing_lootable_spawn: bool,
	placing_entity_type:       game.EnemyType,
	placing_trigger:           game.LevelTrigger,
	tiles:                     map[game.Coord]game.Tile,
	walls:                     map[game.Coord]game.Wall,
	entrances:                 map[game.Coord]game.LevelEntrance,
	exits:                     map[game.Coord]game.LevelExit,
	spawns:                    map[game.Coord]game.LevelSpawn,
	entities:                  map[game.Coord]game.Enemy,
	triggers:                  [dynamic]game.LevelTrigger,
	lootable_spawns:           map[game.Coord]game.LevelLootableSpawn,
	camera_offset:             rl.Vector2,
	is_moving_camera:          bool,
	moving_mouse_pos:          rl.Vector2,
	spawns_dropdown_active:    bool,
	spawns_selected:           i32,
	zoom_level:                f32,
	modal:                     ModalType,
	tile_pos:                  game.Coord,
	levels:                    [dynamic]string,
	working_dir:               string,
	current_level_id:          string,
	text_buf:                  [64]byte,
	edit_mode:                 bool,
	submitted_text:            string,
	can_level_be_generated:    bool,
	trigger_list_coord:        game.Coord,
	scroll_index:              i32,
	selected_entity_index:     i32,
	direction:                 game.CardinalDirection,
}

state: LevelEditorState = {
	is_running            = true,
	placing_tile_id       = -1,
	placing_wall_id       = -1,
	zoom_level            = 1,
	modal                 = .NONE,
	current_level_id      = "",
	submitted_text        = "",
	selected_entity_index = -1,
}

color_to_style :: proc(c: rl.Color) -> i32 {
	return i32(rl.ColorToInt(c))
}

apply_ui_theme :: proc() {
	// 1. Global defaults & dropdown popup background
	rl.GuiSetStyle(
		.DEFAULT,
		i32(rl.GuiDefaultProperty.BACKGROUND_COLOR),
		color_to_style(game.COLOR_DEEP_NIGHT),
	)
	rl.GuiSetStyle(
		.DEFAULT,
		i32(rl.GuiDefaultProperty.LINE_COLOR),
		color_to_style(game.COLOR_SHADOW),
	)

	rl.GuiSetStyle(
		.DEFAULT,
		i32(rl.GuiControlProperty.BASE_COLOR_DISABLED),
		color_to_style(game.COLOR_VOID),
	)
	rl.GuiSetStyle(
		.DEFAULT,
		i32(rl.GuiControlProperty.BORDER_COLOR_DISABLED),
		color_to_style(game.COLOR_DEEP_NIGHT),
	)
	rl.GuiSetStyle(
		.DEFAULT,
		i32(rl.GuiControlProperty.TEXT_COLOR_DISABLED),
		color_to_style(game.COLOR_DUST_PURPLE),
	)

	// 2. DropdownBox & Button (dark slate/purple palette, thick borders)
	interactive_controls := []rl.GuiControl{.DROPDOWNBOX, .BUTTON}
	for ctrl in interactive_controls {
		rl.GuiSetStyle(ctrl, i32(rl.GuiControlProperty.BORDER_WIDTH), 2) // Change to 3 for even thicker borders

		// Normal (Idle)
		rl.GuiSetStyle(
			ctrl,
			i32(rl.GuiControlProperty.BASE_COLOR_NORMAL),
			color_to_style(game.COLOR_DEEP_NIGHT),
		)
		rl.GuiSetStyle(
			ctrl,
			i32(rl.GuiControlProperty.BORDER_COLOR_NORMAL),
			color_to_style(game.COLOR_SHADOW),
		)
		rl.GuiSetStyle(
			ctrl,
			i32(rl.GuiControlProperty.TEXT_COLOR_NORMAL),
			color_to_style(game.COLOR_PEACH),
		)

		// Focused (Hovered)
		rl.GuiSetStyle(
			ctrl,
			i32(rl.GuiControlProperty.BASE_COLOR_FOCUSED),
			color_to_style(game.COLOR_TWILIGHT),
		)
		rl.GuiSetStyle(
			ctrl,
			i32(rl.GuiControlProperty.BORDER_COLOR_FOCUSED),
			color_to_style(game.COLOR_PEACH),
		)
		rl.GuiSetStyle(
			ctrl,
			i32(rl.GuiControlProperty.TEXT_COLOR_FOCUSED),
			color_to_style(game.COLOR_CHARTREUSE),
		)

		// Pressed (Clicked / Open dropdown header & active item)
		rl.GuiSetStyle(
			ctrl,
			i32(rl.GuiControlProperty.BASE_COLOR_PRESSED),
			color_to_style(game.COLOR_SHADOW),
		)
		rl.GuiSetStyle(
			ctrl,
			i32(rl.GuiControlProperty.BORDER_COLOR_PRESSED),
			color_to_style(game.COLOR_PEACH),
		)
		rl.GuiSetStyle(
			ctrl,
			i32(rl.GuiControlProperty.TEXT_COLOR_PRESSED),
			color_to_style(game.COLOR_CHARTREUSE),
		)
	}

	// 3. TextBox (input field)
	rl.GuiSetStyle(.TEXTBOX, i32(rl.GuiControlProperty.BORDER_WIDTH), 2)

	rl.GuiSetStyle(
		.TEXTBOX,
		i32(rl.GuiControlProperty.BASE_COLOR_NORMAL),
		color_to_style(game.COLOR_VOID),
	)
	rl.GuiSetStyle(
		.TEXTBOX,
		i32(rl.GuiControlProperty.BORDER_COLOR_NORMAL),
		color_to_style(game.COLOR_SHADOW),
	)
	rl.GuiSetStyle(
		.TEXTBOX,
		i32(rl.GuiControlProperty.TEXT_COLOR_NORMAL),
		color_to_style(game.COLOR_PEACH),
	)

	rl.GuiSetStyle(
		.TEXTBOX,
		i32(rl.GuiControlProperty.BASE_COLOR_FOCUSED),
		color_to_style(game.COLOR_DEEP_NIGHT),
	)
	rl.GuiSetStyle(
		.TEXTBOX,
		i32(rl.GuiControlProperty.BORDER_COLOR_FOCUSED),
		color_to_style(game.COLOR_DUST_PURPLE),
	)
	rl.GuiSetStyle(
		.TEXTBOX,
		i32(rl.GuiControlProperty.TEXT_COLOR_FOCUSED),
		color_to_style(game.COLOR_PEACH),
	)

	rl.GuiSetStyle(
		.TEXTBOX,
		i32(rl.GuiControlProperty.BASE_COLOR_PRESSED),
		color_to_style(game.COLOR_DEEP_NIGHT),
	)
	rl.GuiSetStyle(
		.TEXTBOX,
		i32(rl.GuiControlProperty.BORDER_COLOR_PRESSED),
		color_to_style(game.COLOR_PEACH),
	)
	rl.GuiSetStyle(
		.TEXTBOX,
		i32(rl.GuiControlProperty.TEXT_COLOR_PRESSED),
		color_to_style(game.COLOR_CHARTREUSE),
	)
}

init :: proc(working_directory: string) {
	state.working_dir = working_directory
	rl.SetConfigFlags({.FULLSCREEN_MODE, .WINDOW_RESIZABLE, .VSYNC_HINT})
	rl.InitWindow(1920, 1080, "Echo Chamber - Level Editor")
	rl.SetExitKey(.KEY_NULL)
	apply_ui_theme()

	game.init_assets()
	game.load_assets()
}

update :: proc() {
	// --- Update ---
	if state.modal == .NONE {
		update_side_panel(&state)
		update_level(&state)
	} else {
		update_modal(&state)
	}


	// --- Render ---
	rl.BeginDrawing()

	rl.ClearBackground(rl.BLACK)

	draw_level(&state)
	draw_side_panel(&state)
	if state.modal != .NONE {
		draw_modal(&state)
	}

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
