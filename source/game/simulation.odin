package game

import "core:log"
import math "core:math"
import random "core:math/rand"

SIMULATION_COOLDOWN: f32 : 1 // in seconds

CULTIST_MIN_SUMMON_DISTNACE :: 5
CULTIST_MAX_SUMMON_DISTNACE :: 7
CULTIST_SUMMONING_DURATION :: 3
CULTIST_SUMMONING_COOLDOWN :: 5

SPIKE_TRAP_DAMAGE :: 30


is_simulation_running := false
simulation_cooldown := f32(0)
rotation_streak := 0
played_card_count: i32 = 0

execute_curse_card :: proc(card: ^Card, game_state: ^GameState) {
	#partial switch card.curse {
	case .BACKFIRE:
		damage_player(game_state, CURSE_BACKFIRE_AMOUNT)
	case .SLIP:
		jump_player(game_state, game_state.player.direction, -1)
	case .SPIN:
		turn(&game_state.player, get_oposite_direction(game_state.player.direction))
	}
}

execute_card :: proc(card: ^Card, game_state: ^GameState) {
	if card.is_curse {
		execute_curse_card(card, game_state)
		return
	}

	multiplier: f32 = 1
	if card.is_echo &&
	   has_trait(game_state, .ANCHOR_POINT) &&
	   has_echo_card_been_player_at(game_state, game_state.player.grid_pos) {
		// +100% power for echo cards - Anchor Point trait
		multiplier *= 2
	}
	if has_trait(game_state, .SPECIALIST) {
		multiplier *= 1.5
	}

	switch act in card.action {
	case ActionMove:
		jump_player(game_state, game_state.player.direction, act.distance)
		rotation_streak = 0
		hp_to_drain := count_curse_cards(game_state, .DRAIN) * CURSE_DRAIN_AMOUNT
		if hp_to_drain > 0 {
			damage_player(game_state, hp_to_drain)
		}
	case ActionSidestep:
		original_dir := game_state.player.direction
		side_dir := get_rotated_direction(original_dir, act.direction)
		jump_player(game_state, side_dir, 1)
		game_state.player.direction = original_dir

		rotation_streak = 0
		hp_to_drain := count_curse_cards(game_state, .DRAIN) * CURSE_DRAIN_AMOUNT
		if hp_to_drain > 0 {
			damage_player(game_state, hp_to_drain)
		}


	case ActionInstantHeal:
		heal_player(game_state, i32(f32(act.amount) * multiplier))
		rotation_streak = 0
	case ActionRegen:
		rotation_streak = 0
	case ActionRotate:
		rotate_player(game_state, act.anti_clockwise)
		rotation_streak += 1

		if rotation_streak > 3 {
			player_say(game_state, "spin me right round")
			rotation_streak = 0
		}

	case ActionSlash:
		slash_player(game_state, i32(f32(act.amount) * multiplier))
		rotation_streak = 0
	case ActionSpinAttack:
		spin_attack(game_state, i32(f32(act.damage) * multiplier))
		rotation_streak = 0
	case ActionSpikeTrap:
		player := &game_state.player
		dir_vector := get_direction_vector(player.direction)
		dx := i32(dir_vector.x)
		dy := i32(dir_vector.y)

		forward := Coord{player.grid_pos.x + i32(dx), player.grid_pos.y + i32(dy)}
		place_spikes(game_state, forward)
	}
}

process_card :: proc(card: ^Card, game_state: ^GameState) {
	execute_card(card, game_state)

	if card.is_echo {
		card.echo_cooldown = 3
		// Reset the stuff, just in case
		card.is_hovered = false
		card.is_selected = false
		// TODO: Check if echo actually has capacity
		give_echo_card(game_state, card^)

		if has_trait(game_state, .CHAIN_REACTION) {
			next_echo_card := &game_state.queue.echo[0]
			next_echo_card.echo_cooldown -= 1
		}

		// Append player position to list of player echo cards
		append(&game_state.gameplay_state.echo_cards_played_at, game_state.player.grid_pos)
	} else {
		delete_card(card^)
		played_card_count += 1
	}
}

tick_goblin_enemy :: proc(enemy: ^Enemy, game_state: ^GameState) {
	if get_distance(enemy.coord, game_state.player.grid_pos) == 1 {
		player_dir := get_direction_between(enemy.coord, game_state.player.grid_pos)
		if enemy.direction != player_dir {
			enemy.direction = player_dir
			return
		}

		attack_enemy(enemy, 10, game_state)
		return
	}

	if get_distance(game_state.player.prev_grid_pos, enemy.coord) > 5 {
		// When enemy is too far away from player, it should just move randomly

		if random.int32_range(0, 100) <= 60 {
			// 60% chance that enemy wont do the next step
			return
		}

		dx := random.int32_range(-4, 4)
		dy := random.int32_range(-4, 4)

		path := search_path(game_state, enemy.coord, {enemy.coord.x + dx, enemy.coord.y + dy})
		if len(path) > 0 {
			next_step := path[0]
			jump_enemy(enemy, get_direction_between(enemy.coord, next_step), 1, game_state)
		} else {
			// Enemy cant go to the random offset
			// TODO: Do some idle animation or smth
		}

		return
	}

	path := search_path(game_state, enemy.coord, game_state.player.grid_pos)
	if len(path) < 1 {
		return
	}

	if random.int32_range(0, 100) <= 30 {
		// 30% chance that enemy wont do the next step
		return
	}

	next_step := path[0]
	jump_enemy(enemy, get_direction_between(enemy.coord, next_step), 1, game_state)
}

tick_cultist_enemy :: proc(enemy: ^Enemy, game_state: ^GameState) {
	if enemy.is_summoning {
		// When cultist is summoning, it should just stand on place
		return
	}

	distance_from_player := get_distance_from_player(&game_state.player, enemy.coord)

	if distance_from_player > 20 && enemy.summoning_cooldown > 0 {
		// Cultist is far away from player, and also is on summoning cooldown
		// So we return to make sure it does not run way too far
		return
	}

	if distance_from_player < CULTIST_MIN_SUMMON_DISTNACE || enemy.summoning_cooldown > 0 {
		// Get away from player
		// When enemy is too close, or is on summoning cooldown

		// This fincs angle from enemy to player
		// flip the angle by 180 degrees (or PI) to face away from player
		// Then finds some tile by distance
		// The cultist tries to get to the tile
		// The result is cultist escaping away from the player
		angle_to_player := get_coord_angle(enemy.coord, game_state.player.grid_pos)
		rotated_angle_to_player := angle_to_player + math.PI // Rotate the angle to face away from player

		target := get_tile_from_angle(enemy.coord, rotated_angle_to_player, 10)

		path := search_path(game_state, enemy.coord, target)
		if len(path) < 1 {
			// The path is not accessable
			// Probably the enemy is stuck or smth idk
			return
		}

		next_step := path[0]
		jump_enemy(enemy, get_direction_between(enemy.coord, next_step), 1, game_state)

	} else if distance_from_player > CULTIST_MAX_SUMMON_DISTNACE {
		// Get closer to player
		path := get_path_to_player(game_state, enemy.coord)

		if len(path) < 1 {
			// Enemy is next to player, which should not happen, cause the previous check
			// should be activate frist, so this in theory never happens. But shit happens
			return
		}

		next_step := path[0]
		jump_enemy(enemy, get_direction_between(enemy.coord, next_step), 1, game_state)
	} else {
		// Summon
		enemy.is_summoning = true
		enemy.summoning_cooldown = 1
		enemy.summoning_t = 0
	}
}

tick_slime_enemy :: proc(enemy: ^Enemy, game_state: ^GameState) {
	// Slime is exactly the same as goblin, so we can just call that
	tick_goblin_enemy(enemy, game_state)
}

tick_enemies :: proc(game_state: ^GameState) {
	level := get_current_level(game_state)
	for &enemy in level.enemies {
		switch enemy.type {
		case .GOBLIN:
			tick_goblin_enemy(&enemy, game_state)

		case .SLIME_FULL, .SLIME_HALF, .SLIME_QUARTER:
			tick_slime_enemy(&enemy, game_state)
		// TODO: implement this ig
		case .CULTIST:
			tick_cultist_enemy(&enemy, game_state)
		// TODO: implement this ig
		case .VILLAGER:
		// Villager should be just idle
		}
	}

	// Loop through all levels, so all enemeis will actually move or smth idk
	// for _, level in board.cached_levels {
	// 	for &enemy in level.enemies {
	// 		switch enemy.type {
	// 		case .GOBLIN:
	// 			tick_goblin_enemy(&enemy, board, player)

	// 		case .SLIME_FULL, .SLIME_HALF, .SLIME_QUARTER:
	// 			tick_slime_enemy(&enemy, board, player)
	// 		// TODO: implement this ig
	// 		case .CULTIST:
	// 			tick_cultist_enemy(&enemy, board, player)
	// 		// TODO: implement this ig
	// 		}
	// 	}
	// }
}

update_echo_queue :: proc(game_state: ^GameState) {
	// Execute and remove the first ready card
	reverse := has_trait(game_state, .LIFO)

	n := len(game_state.queue.echo)
	start := reverse ? n - 1 : 0
	end := reverse ? -1 : n
	step := reverse ? -1 : 1

	for i := start; i != end; i += step {
		card := &game_state.queue.echo[i]
		if card.echo_cooldown < 1 {
			execute_card(card, game_state)
			tick_enemies(game_state)
			ordered_remove(&game_state.queue.echo, i)
			return
		}
	}
}

tick_simulation :: proc(game_state: ^GameState) {
	if game_state.gameplay_state.echo_explosion_scheduled {
		game_state.gameplay_state.echo_explosion_scheduled = false
		start_echo_explosion(game_state)
		return
	}

	if len(game_state.queue.selected) < 1 {
		is_simulation_running = false
		simulation_cooldown = 0
		end_turn(game_state)
		return
	}

	update_echo_queue(game_state)

	game_state.player.prev_grid_pos = game_state.player.grid_pos

	card := pop_front(&game_state.queue.selected)
	process_card(&card, game_state)

	tick_enemies(game_state)

	if i32(len(game_state.queue.echo)) >= get_echo_capacity(game_state) {
		game_state.gameplay_state.echo_explosion_scheduled = true
		return
	}
}

tick_echo_explosion :: proc(game_state: ^GameState) {
	if len(game_state.queue.echo) < 1 {
		stop_echo_explosion(game_state)
		return
	}

	card := pop_front(&game_state.queue.echo)

	execute_card(&card, game_state)
}

update_simulation :: proc(dt: f32, game_state: ^GameState) {
	if !is_simulation_running {
		return
	}

	if game_state.gameplay_state.echo_explosion_state == .EXECUTION {
		simulation_cooldown -= dt

		if simulation_cooldown <= 0 {
			tick_echo_explosion(game_state)
			simulation_cooldown += SIMULATION_COOLDOWN / 2
		}
	} else {
		simulation_cooldown -= dt

		if simulation_cooldown <= 0 {
			tick_simulation(game_state)
			simulation_cooldown += SIMULATION_COOLDOWN
		}
	}
}

run_simulation :: proc(game_state: ^GameState) {
	if (len(game_state.queue.selected) < 1) {
		update_echo_queue(game_state)
		tick_enemies(game_state)
		end_turn(game_state)
		return
	}

	is_simulation_running = true

	// Drop countdown of all echo cards
	for &card in game_state.queue.echo {
		card.echo_cooldown -= 1
	}
}

end_turn :: proc(game_state: ^GameState) {
	give_end_turn_cards(game_state, played_card_count)
	played_card_count = 0
	hp_to_take := count_curse_cards(game_state, .FEEDBACK) * CURSE_FEEDBACK_AMOUNT
	if hp_to_take > 0 {
		damage_player(game_state, hp_to_take)
	}

	if is_tutorial_active(game_state) && get_tutorial_state(game_state) == .BEGIN_RUN {
		next_tutorial_state(game_state)
	}
}
