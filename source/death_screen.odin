package game

import rl "vendor:raylib"

transition_to_death_screen :: proc(game_state: ^GameState) {
	is_simulation_running = false
	simulation_cooldown = 0
	transition_to_scene(game_state, .DEATH_SCREEN)
}

restart_run :: proc(game_state: ^GameState) {
	is_simulation_running = false
	simulation_cooldown = 0
	rotation_streak = 0
	played_card_count = 0

	delete(game_state.queue.stack)
	delete(game_state.queue.selected)
	delete(game_state.queue.echo)
	game_state.queue = Queue{}

	game_state.trait_set = {}
	game_state.player = create_player()
	game_state.gameplay_state = GameplayState {
		moved_card_index = -1,
	}
	game_state.controls = ControlsState {
		selected_card_index = -1,
	}
	game_state.board = create_board("0")

	load_level_to_board("0", game_state, "0", false)
	give_end_turn_cards(game_state, 10)

	transition_to_scene(game_state, .GAMEPLAY)
}

update_death_screen :: proc(game_state: ^GameState) {
	if game_state.is_transitioning {
		return
	}

	if rl.IsKeyPressed(rl.KeyboardKey.R) || rl.IsKeyPressed(rl.KeyboardKey.ENTER) {
		restart_run(game_state)
	}
}

draw_death_screen :: proc() {
	rl.ClearBackground(COLOR_VOID)
	rl.DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT, {156, 23, 59, 35})

	title: cstring = "YOU DIED"
	title_size := rl.MeasureTextEx(tiny5_font, title, 36, 0)
	rl.DrawTextEx(
		tiny5_font,
		title,
		{(VIRTUAL_WIDTH - title_size.x) / 2, VIRTUAL_HEIGHT / 2 - 45},
		36,
		0,
		COLOR_RED,
	)

	hint: cstring = "Press R to restart"
	hint_size := rl.MeasureTextEx(tiny5_font, hint, 18, 0)
	rl.DrawTextEx(
		tiny5_font,
		hint,
		{(VIRTUAL_WIDTH - hint_size.x) / 2, VIRTUAL_HEIGHT / 2 + 45},
		18,
		0,
		COLOR_CHARTREUSE,
	)
}
