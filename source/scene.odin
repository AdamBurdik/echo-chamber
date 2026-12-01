package game

import rl "vendor:raylib"

Scene :: enum {
	MAIN_MENU,
	GAMEPLAY,
	DEATH_SCREEN,
	LEVEL_EDITOR,
}

DragAxis :: enum {
	None, // pressed, but not decided yet (a click if released now)
	Horizontal, // discard slide
	Vertical, // reorder
}

GameplayState :: struct {
	// Interactive stuff
	is_moving_card:   bool,
	moved_card_index: i32,
	mouse_pos:        rl.Vector2,
	moved_distance:   f32,

	// Press / drag tracking
	is_pressing:      bool,
	press_on_handle:  bool,
	drag_axis:        DragAxis,
	grab_offset_y:    f32, // mouse y minus card top at press time
}

SceneState :: union {
	GameplayState,
	LevelEditorState,
}

switch_scene :: proc(game_state: ^GameState, scene: Scene) {
	game_state.scene = scene
	switch scene {
	case .MAIN_MENU:
		game_state.scene_state = {}
	case .GAMEPLAY:
		game_state.scene_state = GameplayState {
			moved_card_index = -1,
		}
	case .DEATH_SCREEN:
		game_state.scene_state = {}
	case .LEVEL_EDITOR:
		game_state.scene_state = LevelEditorState {
			hovering_tile_selection = -1,
			selected_tile           = -1,
		}
	}
}

update_gameplay_scene :: proc(
	dt: f32,
	queue: ^Queue,
	player: ^Player,
	board: ^Board,
	game_state: ^GameState,
	gameplay_state: ^GameplayState,
) {
	if is_level_transitioning {
		level_transition_t += dt / LEVEL_TRANSITION_DURATION
		if level_transition_t >= 1 {
			is_level_transitioning = false
			level_transition_t = 0
		}
		if level_transition_t >= 0.5 {
			if board.current_level_id != next_level_transtion {
				board.camera_offset = {0, 0}
				player.hop_y = 0.0
				player.jump_t = 0.0
				player.jump_start_offset = {0, 0}
				load_level_to_board(next_level_transtion, board, player, next_level_entrance)

			}
		}
	} else {
		update_queue(queue, gameplay_state)
		update_player(dt, player, board)
		update_hud(queue)
		update_simulation(dt, queue, player, board)
		update_enemies(dt, board)

		// TODO: Remove
		if rl.IsKeyReleased(rl.KeyboardKey.W) {
			player.prev_grid_pos = player.grid_pos
			jump_player(player, CardinalDirection.UP, 1, board)
			tick_enemies(board, player)
		}
		if rl.IsKeyReleased(rl.KeyboardKey.S) {
			player.prev_grid_pos = player.grid_pos
			jump_player(player, CardinalDirection.DOWN, 1, board)
			tick_enemies(board, player)
		}
		if rl.IsKeyReleased(rl.KeyboardKey.A) {
			player.prev_grid_pos = player.grid_pos
			jump_player(player, CardinalDirection.LEFT, 1, board)
			tick_enemies(board, player)
		}
		if rl.IsKeyReleased(rl.KeyboardKey.D) {
			player.prev_grid_pos = player.grid_pos
			jump_player(player, CardinalDirection.RIGHT, 1, board)
			tick_enemies(board, player)
		}
		if rl.IsKeyReleased(rl.KeyboardKey.SPACE) {
			slash_player(player, board, 100)
			tick_enemies(board, player)
		}

		if rl.IsKeyReleased(rl.KeyboardKey.F3) {
			switch_scene(game_state, .LEVEL_EDITOR)
		}
	}
}

draw_gameplay_scene :: proc(
	queue: ^Queue,
	player: ^Player,
	board: ^Board,
	gameplay_state: ^GameplayState,
) {
	// TODO: Actually draw backdrop
	draw_board(board, player)
	draw_enemies(board, player)

	draw_queue(queue, gameplay_state)

	if is_level_transitioning {
		if level_transition_t < 0.5 {
			alpha := map_range(level_transition_t, 0, 0.5, 0, 255)

			rl.DrawRectangle(65, 20, 240, 240, rl.Color{0, 0, 0, u8(alpha)})
		} else {
			alpha := map_range(level_transition_t, 0.5, 1, 255, 0)

			rl.DrawRectangle(65, 20, 240, 240, rl.Color{0, 0, 0, u8(alpha)})
		}
	}

	rl.DrawTexture(backdrop_texture, 0, 0, rl.WHITE)

	draw_player(player)
	draw_hud(player)
}


draw_main_menu_screen :: proc() {

}

update_main_menu_screen :: proc() {

}
