#+feature dynamic-literals

package game

import rl "vendor:raylib"

Scene :: enum {
	MAIN_MENU,
	GAMEPLAY,
	DEATH_SCREEN,
	LEVEL_EDITOR,
	MARKET,
	TRAIT_SELECTION,
}

DragAxis :: enum {
	None, // pressed, but not decided yet (a click if released now)
	Horizontal, // discard slide
	Vertical, // reorder
}

GameplayState :: struct {
	// Interactive stuff
	is_moving_card:                  bool,
	moved_card_index:                i32,
	mouse_pos:                       rl.Vector2,
	moved_distance:                  f32,

	// Press / drag tracking
	is_pressing:                     bool,
	press_on_handle:                 bool,
	drag_axis:                       DragAxis,
	grab_offset_y:                   f32, // mouse y minus card top at press time

	// Transition
	is_level_transitioning:          bool,
	level_transition_t:              f32,
	level_transition_next_level:     string,
	level_transition_level_entrance: string,
}

SceneState :: union {
	GameplayState,
	LevelEditorState,
	MarketState,
	TraitSelectionState,
}

switch_scene :: proc(game_state: ^GameState, scene: Scene) {
	game_state.scene = scene
	switch scene {
	case .MAIN_MENU:
	case .GAMEPLAY:
		game_state.gameplay_state = {
			moved_card_index = -1,
		}
	case .DEATH_SCREEN:
	case .LEVEL_EDITOR:
		game_state.level_editor_state = {
			hovering_tile_selection = -1,
			selected_tile           = -1,
		}
	case .MARKET:
		game_state.market_state = {
			hovering_purchase_button = -1,
			purchasables             = {
				PurchasableCard {
					title = "Spin Attack",
					icon = CardIcon.SWORD,
					lines = {"Spin attack", "30 HP"},
					description = {"Attacks all 8", "surrounding tiles"},
					price = 50,
					unlockable = Unlockable.SPIN_ATTACK,
				},
				PurchasableUpgrade {
					title = "DMG Upgrade",
					description = {"All attack cards will", "be improved"},
					footer = {"1x -> 1.5x"},
					price = 90,
					unlockable = Unlockable.TIER_2_ATTACK_CARDS,
				},
				PurchasableCard {
					title = "Spike Trap",
					icon = CardIcon.SPIKES,
					lines = {"Place spike trap", "10 HP"},
					description = {"Places spike trap", "infront of you"},
					price = 60,
					unlockable = Unlockable.SPIKE_TRAP,
				},
			},
		}
	case .TRAIT_SELECTION:
		game_state.trait_selection_state = {
			traits               = {},
			selected_trait_index = -1,
		}
		generate_random_traits(game_state)
	}
}

update_gameplay_scene :: proc(dt: f32, game_state: ^GameState) {
	player := &game_state.player
	board := &game_state.board
	gameplay_state := &game_state.gameplay_state

	if gameplay_state.is_level_transitioning {
		gameplay_state.level_transition_t += dt / TRANSITION_DURATION
		if gameplay_state.level_transition_t >= 1 {
			gameplay_state.is_level_transitioning = false
			gameplay_state.level_transition_t = 0
		}
		if gameplay_state.level_transition_t >= 0.5 {
			if board.current_level_id != gameplay_state.level_transition_next_level {
				board.camera_offset = {0, 0}
				player.hop_y = 0.0
				player.jump_t = 0.0
				player.jump_start_offset = {0, 0}
				load_level_to_board(
					gameplay_state.level_transition_next_level,
					game_state,
					gameplay_state.level_transition_level_entrance,
				)
			}
		}
	} else {
		update_queue(game_state)
		update_player(dt, game_state)
		update_hud(game_state)
		update_simulation(dt, game_state)
		update_enemies(dt, game_state)

		// TODO: Remove
		if rl.IsKeyReleased(rl.KeyboardKey.W) {
			player.prev_grid_pos = player.grid_pos
			jump_player(game_state, CardinalDirection.UP, 1)
			tick_enemies(game_state)
		}
		if rl.IsKeyReleased(rl.KeyboardKey.S) {
			player.prev_grid_pos = player.grid_pos
			jump_player(game_state, CardinalDirection.DOWN, 1)
			tick_enemies(game_state)
		}
		if rl.IsKeyReleased(rl.KeyboardKey.A) {
			player.prev_grid_pos = player.grid_pos
			jump_player(game_state, CardinalDirection.LEFT, 1)
			tick_enemies(game_state)
		}
		if rl.IsKeyReleased(rl.KeyboardKey.D) {
			player.prev_grid_pos = player.grid_pos
			jump_player(game_state, CardinalDirection.RIGHT, 1)
			tick_enemies(game_state)
		}
		if rl.IsKeyReleased(rl.KeyboardKey.SPACE) {
			slash_player(game_state, 100)
			tick_enemies(game_state)
		}

		if rl.IsKeyReleased(rl.KeyboardKey.F3) {
			switch_scene(game_state, .LEVEL_EDITOR)
		}
	}
}

draw_gameplay_scene :: proc(game_state: ^GameState) {
	draw_board(game_state)
	draw_enemies(game_state)

	draw_queue(game_state)

	if game_state.gameplay_state.is_level_transitioning {
		if game_state.gameplay_state.level_transition_t < 0.5 {
			alpha := map_range(game_state.gameplay_state.level_transition_t, 0, 0.5, 0, 255)

			rl.DrawRectangle(70, 23, 232, 232, rl.Color{0, 0, 0, u8(alpha)})
		} else {
			alpha := map_range(game_state.gameplay_state.level_transition_t, 0.5, 1, 255, 0)

			rl.DrawRectangle(70, 23, 232, 232, rl.Color{0, 0, 0, u8(alpha)})
		}
	}

	draw_player(game_state)
	rl.DrawTexture(backdrop_texture, 0, 0, rl.WHITE)
	draw_hud(game_state)
}


draw_main_menu_screen :: proc() {

}

update_main_menu_screen :: proc() {

}

transition_to_scene :: proc(game_state: ^GameState, scene: Scene) {
	game_state.is_transitioning = true
	game_state.transition_t = 0
	game_state.next_transition_scene = scene
	game_state.transition_run = false
}
