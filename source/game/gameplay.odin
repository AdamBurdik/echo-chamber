package game

import "core:slice"
import "core:strings"
import rl "vendor:raylib"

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

	// Generation
	threat_budget:                   i32,

	// This keeps count of how many exits have not generated level yet
	// Used for avoiding dead ends
	non_explored_branches:           i32,
	last_discarded_cards:            [4]CardActionType,

	// Used for anchor point trait
	echo_cards_played_at:            [dynamic]Coord,

	// Echo explosion
	// TODO: Comment
	echo_explosion_state:            EchoExplosionState,
	echo_explosion_animation_t:      f32,
	echo_explosion_scheduled:        bool,

	// Simulation
	simulation_speed:                f32,

	// Crystal opening
	is_crystal_opening:              bool,
	crystal_opening_timer:           f32,
	crystal_opening_transition_t:    f32,
	crystal_opening_revealed:        bool,
	spark_spawn_cooldown:            f32,
	sparks:                          [MAX_SPARKS]Spark,
	crystal_opening_reward:          Reward,

	// Tutorial
	tutorial_state:                  TutorialState,
}

update_gameplay_scene :: proc(dt: f32, game_state: ^GameState) {
	if game_state.gameplay_state.is_crystal_opening {
		update_crystal_opening_modal(dt, game_state)
		return
	}

	update_gameplay_controls(game_state, dt)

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
				spawn_level_to_board(
					game_state,
					gameplay_state.level_transition_next_level,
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

		if ODIN_DEBUG {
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
			if rl.IsKeyPressed(rl.KeyboardKey.F6) {
				give_random_curse(game_state)
			}
			if rl.IsKeyPressed(rl.KeyboardKey.F7) {
				card := make_move_card(game_state)
				card.is_echo = true
				card.echo_cooldown = 10
				give_echo_card(game_state, card)
			}
			if rl.IsKeyPressed(rl.KeyboardKey.F8) {
				open_crystal_opening_modal(game_state)
			}
		}
	}

	// Echo explosion
	if game_state.gameplay_state.echo_explosion_state == .ANIMATION {
		game_state.gameplay_state.echo_explosion_animation_t -=
			dt / ECHO_EXPLOSION_ANIMATIONS_SPEED
		if game_state.gameplay_state.echo_explosion_animation_t <= 0 {
			// Damage all enemies in range
			damage_all_enemies_in_range(
				game_state,
				game_state.player.grid_pos,
				2,
				ECHO_EXPLOSION_DAMAGE,
			)


			game_state.gameplay_state.echo_explosion_state = .EXECUTION
			game_state.gameplay_state.echo_explosion_animation_t = 0
			is_simulation_running = true
			simulation_cooldown = 0
			start_screen_shake(game_state, 60, 1.5)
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
	draw_gameplay_controls(game_state)

	if game_state.gameplay_state.is_crystal_opening {
		draw_crystal_opening_modal(game_state)
	}

	if should_show_tutorial(game_state) {
		draw_tutorial(game_state)
	}
}

calculate_initial_threat_level :: proc(game_state: ^GameState) -> i32 {
	// TODO: Use run amount, playtime and other stuff to determinate starting threat level
	return 30
}

start_run :: proc(game_state: ^GameState) {
	game_state.queue = Queue{}

	game_state.trait_set = {}
	game_state.player = create_player()
	game_state.gameplay_state = GameplayState {
		moved_card_index      = -1,
		non_explored_branches = 1,
	}
	game_state.controls = {
		selected_card_index  = -1,
		market_element_index = -1,
		traits_element_index = -1,
	}
	create_board(game_state)

	load_initial_level(game_state)
	give_card(
		game_state,
		Card {
			icon = .CLOCKWISE,
			lines = slice.clone_to_dynamic([]string{strings.clone("Rotate left")}),
			action = ActionRotate{anti_clockwise = true},
		},
	)
	give_card(
		game_state,
		Card {
			icon = .ARROW,
			lines = slice.clone_to_dynamic(
				[]string{strings.clone("Move 1 tile"), strings.clone("forward")},
			),
			action = ActionMove{distance = 1},
		},
	)
	give_card(
		game_state,
		Card {
			icon = .ARROW,
			lines = slice.clone_to_dynamic(
				[]string{strings.clone("Move 1 tile"), strings.clone("forward")},
			),
			action = ActionMove{distance = 1},
		},
	)
	give_card(
		game_state,
		Card {
			icon = .ARROW,
			lines = slice.clone_to_dynamic(
				[]string{strings.clone("Move 1 tile"), strings.clone("forward")},
			),
			action = ActionMove{distance = 1},
		},
	)

	// give_end_turn_cards(game_state, 10)


	transition_to_scene(game_state, .GAMEPLAY)

	start_tutorial(game_state)
}

restart_run :: proc(game_state: ^GameState) {
	is_simulation_running = false
	simulation_cooldown = 0
	rotation_streak = 0
	played_card_count = 0

	delete(game_state.queue.stack)
	delete(game_state.queue.selected)
	delete(game_state.queue.echo)
	start_run(game_state)
}

push_discarded_card :: proc(gameplay: ^GameplayState, card_type: CardActionType) {
	for i := len(gameplay.last_discarded_cards) - 1; i > 0; i -= 1 {
		gameplay.last_discarded_cards[i] = gameplay.last_discarded_cards[i - 1]
	}
	gameplay.last_discarded_cards[0] = card_type
}

open_crystal_opening_modal :: proc(game_state: ^GameState) {
	game_state.gameplay_state.is_crystal_opening = true
	game_state.gameplay_state.crystal_opening_timer = 0
	game_state.gameplay_state.crystal_opening_transition_t = 0
	game_state.gameplay_state.crystal_opening_revealed = false
	game_state.gameplay_state.spark_spawn_cooldown = 0
	game_state.gameplay_state.sparks = {}
	game_state.gameplay_state.crystal_opening_reward = generate_random_reward(game_state)
	spawn_random_sparks(game_state)
}
