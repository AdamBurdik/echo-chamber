package game

import rl "vendor:raylib"

PLAY_BUTTON_ORIGIN :: rl.Vector2{35, 121}
QUIT_BUTTON_ORIGIN :: rl.Vector2{35, 214}

BUTTON_WIDTH :: 71
BUTTON_HEIGHT :: 20

MainMenuState :: struct {}

draw_main_menu :: proc(game_state: ^GameState) {
	rl.DrawTextureEx(main_menu_backdrop, {0, 0}, 0, 1, rl.WHITE)

	// title_size := rl.MeasureTextEx(tiny5_font, "Echo Chamber", 36, 0)

	// rl.DrawTextEx(
	// 	tiny5_font,
	// 	"Echo Chamber",
	// 	{(VIRTUAL_WIDTH - title_size.x) / 2, (VIRTUAL_HEIGHT - title_size.y) / 2 - 25},
	// 	36,
	// 	0,
	// 	COLOR_CHARTREUSE,
	// )

	// rl.DrawTextEx(tiny5_font, "Press SPACE to play", {195, 250}, 9, 0, COLOR_ROSE)
}

update_main_menu :: proc(dt: f32, game_state: ^GameState) {
	if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
		mouse_x := get_mouse_x()
		mouse_y := get_mouse_y()
		if rl.CheckCollisionPointRec(
			{mouse_x, mouse_y},
			{PLAY_BUTTON_ORIGIN.x, PLAY_BUTTON_ORIGIN.y, BUTTON_WIDTH, BUTTON_HEIGHT},
		) {
			transition_to_scene(game_state, .GAMEPLAY)
			start_run(game_state)
		}

		if rl.CheckCollisionPointRec(
			{mouse_x, mouse_y},
			{QUIT_BUTTON_ORIGIN.x, QUIT_BUTTON_ORIGIN.y, BUTTON_WIDTH, BUTTON_HEIGHT},
		) {
			shutdown()
		}
	}
}
