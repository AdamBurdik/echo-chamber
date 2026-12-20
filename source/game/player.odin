package game

import "core:log"
import math "core:math"
import "core:strings"
import rl "vendor:raylib"

PLAYER_WIDTH :: 8
PLAYER_HEIGHT :: 16
PLAYER_JUMP_DURATION :: 0.35
PLAYER_JUMP_HEIGHT :: 8
PLAYER_HIT_TINT_DURATION :: ENEMY_HIT_TINT_DURATION
PLAYER_MESSAGE_DURATION :: 3

PLAYER_SLASHING_DURATION :: 0.4

Player :: struct {
	health:             i32,
	max_health:         i32,
	grid_pos:           Coord,
	prev_grid_pos:      Coord, // Used for enemies, so they are not always next to the player
	direction:          CardinalDirection,
	target_grid_pos:    Coord,

	// Jumping stuff
	is_jumping:         bool,
	jump_start_offset:  rl.Vector2,
	jump_t:             f32,
	hop_y:              f32,

	// Slashing stuff
	is_slashing:        bool,
	slashing_t:         f32, // From 0 to 1

	// Spin slash
	is_spin_slashing:   bool,

	// Hit overlay
	hit_overlay_t:      f32,

	// XP
	experience:         i32,
	xp_level:           i32,
	required_xp:        i32,
	level_multiplier:   f32,

	// Fun stuff
	message:            string,
	message_cooldown_t: f32,
}

create_player :: proc() -> Player {
	return Player {
		grid_pos = {0, 0},
		direction = .DOWN,
		max_health = 100,
		health = 100,
		experience = 0,
		required_xp = 100,
		xp_level = 0,
		level_multiplier = 1,
	}
}

draw_slash_effect :: proc(
	player: ^Player,
	player_center: rl.Vector2,
	direction: CardinalDirection,
) {
	frame_index := i32(map_range(player.slashing_t, 0, f32(slash_effect.frame_count)))

	effect := slash_effect.frames[frame_index]

	width := f32(effect.width)
	height := f32(effect.height)

	source := rl.Rectangle{0, 0, f32(effect.width), f32(effect.height)}
	// dest := rl.Rectangle{x - f32(effect.width) / 3, y - f32(effect.height) / 1.2, f32(effect.width), f32(effect.height)}
	dest := rl.Rectangle{player_center.x, player_center.y, width, height}
	origin := rl.Vector2{width / 2, height / 2 + PLAYER_HEIGHT / 1.1}


	rl.DrawTexturePro(effect, source, dest, origin, get_direction_rotation(direction), rl.WHITE)
}

draw_player :: proc(game_state: ^GameState) {
	player := &game_state.player

	texture := player_idle.front
	switch player.direction {
	case CardinalDirection.UP:
		texture = player_idle.back
	case CardinalDirection.DOWN:
		texture = player_idle.front
	case CardinalDirection.LEFT:
		texture = player_idle.left
	case CardinalDirection.RIGHT:
		texture = player_idle.right
	}

	x := BOARD_ORIGIN.x + f32(TILE_SIZE - PLAYER_WIDTH) / 2
	y := BOARD_ORIGIN.y - f32(PLAYER_HEIGHT) / 3 + player.hop_y
	player_center := rl.Vector2{x + (PLAYER_WIDTH / 2), y + (PLAYER_HEIGHT / 2)}

	tint := rl.WHITE
	if player.hit_overlay_t > 0 {
		tint = COLOR_HIT_OVERLAY
	}

	rl.DrawTextureEx(texture, {x, y}, 0, 1, tint)

	if player.is_slashing {
		draw_slash_effect(player, player_center, player.direction)
	}
	if player.is_spin_slashing {
		draw_slash_effect(player, player_center, .UP)
		draw_slash_effect(player, player_center, .DOWN)
		draw_slash_effect(player, player_center, .LEFT)
		draw_slash_effect(player, player_center, .RIGHT)
	}

	if player.message_cooldown_t > 0 {
		text := strings.clone_to_cstring(player.message, allocator = context.temp_allocator)

		text_size := rl.MeasureTextEx(tiny5_font, text, 9, 0)

		rl.DrawTextEx(
			tiny5_font,
			text,
			{math.round(player_center.x - text_size.x / 2), y - 9},
			9,
			0,
			COLOR_CHARTREUSE,
		)
	}

	if game_state.gameplay_state.echo_explosion_state == .ANIMATION {
		frame_index := i32(
			map_range(
				game_state.gameplay_state.echo_explosion_animation_t,
				0,
				f32(echo_explosion_effect.frame_count),
			),
		)
		// Flip the index so the animation is in reverse (which is the correct way, so its not reversed... yeah)
		flipped_index := echo_explosion_effect.frame_count - 1 - frame_index

		effect := echo_explosion_effect.frames[flipped_index]

		rl.DrawTextureEx(
			effect,
			{player_center.x - f32(effect.width) / 2, player_center.y - f32(effect.height) / 2},
			0,
			1,
			rl.WHITE,
		)
	}
}

update_player :: proc(dt: f32, game_state: ^GameState) {
	player := &game_state.player

	if game_state.player.is_jumping {
		game_state.player.jump_t = min(
			1.0,
			game_state.player.jump_t +
			dt / (PLAYER_JUMP_DURATION * game_state.gameplay_state.simulation_speed),
		)
		t := game_state.player.jump_t

		remaining := 1.0 - ease_in_out_cubic(t)
		start := game_state.player.jump_start_offset
		game_state.board.camera_offset = {start.x * remaining, start.y * remaining}

		game_state.player.hop_y = -math.sin(math.PI * t) * PLAYER_JUMP_HEIGHT

		if t >= 1.0 {
			game_state.player.is_jumping = false
			game_state.board.camera_offset = {0, 0}
			game_state.player.hop_y = 0.0
			game_state.player.jump_t = 0.0
			game_state.player.jump_start_offset = {0, 0}

			target_pos := game_state.player.target_grid_pos

			// Check exits
			exists, exit := get_level_exit_at(target_pos, game_state)
			if exists {
				transition_to_level(game_state, exit.next_level, exit.entrance_id)
			}

			// Check triggers
			for trigger in get_triggers_at(target_pos, game_state) {
				#partial switch trigger.type {
				case .ENTER_MARKET:
					game_state.market_state.current_instance_id = trigger.market_instance_id
					transition_to_market(game_state)
				}
			}
			// Check traps
			trap_exists, trap := get_trap_at(game_state, game_state.player.target_grid_pos)
			if trap_exists {
				switch trap.type {
				case .SPIKES:
					damage_player(game_state, SPIKE_TRAP_DAMAGE)
					attemp_to_delete_trap(game_state, game_state.player.target_grid_pos)
				}
			}

			// Check lootables
			lootable_exist, lootable := get_lootable_at(game_state, target_pos)
			if lootable_exist {
				switch lootable {
				case .CRYSTAL:
					open_crystal_opening_modal(game_state)
					level := get_current_level(game_state)
					delete_key(&level.lootables, target_pos)
				}
			}
		}
	}

	if player.is_slashing || player.is_spin_slashing {
		player.slashing_t +=
			dt / (PLAYER_SLASHING_DURATION * game_state.gameplay_state.simulation_speed)

		if player.slashing_t >= 1 {
			player.is_slashing = false
			player.is_spin_slashing = false
			player.slashing_t = 0
		}
	}

	if player.hit_overlay_t > 0 {
		player.hit_overlay_t -= dt
	}

	if player.message_cooldown_t > 0 {
		player.message_cooldown_t -= dt / PLAYER_MESSAGE_DURATION
		if player.message_cooldown_t <= 0 {
			player.message_cooldown_t = 0
			player.message = ""
		}
	}
}

move_player :: proc(player: ^Player, direction: CardinalDirection) {
	dir_vector := get_direction_vector(direction)

	player.grid_pos.x += i32(dir_vector.x)
	player.grid_pos.y += i32(dir_vector.y)
}

turn :: proc(player: ^Player, direction: CardinalDirection) {
	player.direction = direction
}

jump_player :: proc(game_state: ^GameState, direction: CardinalDirection, amount: i32) {
	if game_state.player.is_jumping || amount == 0 {return}

	actual_dir := direction
	actual_amount := amount
	if amount < 0 {
		actual_dir = get_oposite_direction(direction)
		actual_amount = -amount
	}

	dir_vector := get_direction_vector(actual_dir)
	target_grid_pos := Coord {
		game_state.player.grid_pos.x + i32(dir_vector.x) * actual_amount,
		game_state.player.grid_pos.y + i32(dir_vector.y) * actual_amount,
	}

	if !is_tile_walkable(game_state, target_grid_pos, is_player = true) {
		return
	}

	turn(&game_state.player, direction)

	old_grid_pos := game_state.player.grid_pos
	game_state.player.target_grid_pos = target_grid_pos
	game_state.player.grid_pos = game_state.player.target_grid_pos

	dx := f32((game_state.player.grid_pos.x - old_grid_pos.x) * TILE_SIZE)
	dy := f32((game_state.player.grid_pos.y - old_grid_pos.y) * TILE_SIZE)

	game_state.player.jump_start_offset = {dx, dy}
	game_state.board.camera_offset = game_state.player.jump_start_offset
	game_state.player.is_jumping = true
	game_state.player.jump_t = 0.
}

rotate_player :: proc(game_state: ^GameState, anti_clockwise: bool) {
	game_state.player.direction = get_rotated_direction(
		game_state.player.direction,
		anti_clockwise,
	)
}

slash_player :: proc(game_state: ^GameState, damage: i32) {
	if game_state.player.is_slashing {
		return
	}
	game_state.player.is_slashing = true
	game_state.player.slashing_t = 0

	dir_vector := get_direction_vector(game_state.player.direction)
	dx := i32(dir_vector.x)
	dy := i32(dir_vector.y)

	forward := Coord {
		game_state.player.grid_pos.x + i32(dx),
		game_state.player.grid_pos.y + i32(dy),
	}

	forward_left := Coord{forward.x - dy, forward.y + dx}
	forward_right := Coord{forward.x + dy, forward.y - dx}

	coords := [4]Coord{game_state.player.grid_pos, forward, forward_left, forward_right}

	for coord in coords {
		exists, enemy := get_enemy_at(game_state, coord)

		if !exists {
			continue
		}

		damage_enemy(enemy, game_state, damage)

	}
}

spin_attack :: proc(game_state: ^GameState, damage: i32) {
	if game_state.player.is_spin_slashing {
		return
	}
	game_state.player.is_spin_slashing = true
	game_state.player.slashing_t = 0

	for coord in get_surrounding_coords(game_state.player.grid_pos, 1) {
		exists, enemy := get_enemy_at(game_state, coord)

		if !exists {
			continue
		}

		damage_enemy(enemy, game_state, damage)
	}
}

damage_player :: proc(game_state: ^GameState, damage: i32) {
	if damage <= 0 {
		return
	}

	multiplier: f32 = 1
	if has_trait(game_state, .GLASS_CANNON) {
		multiplier *= 1.25
	}

	player := &game_state.player

	if player.health <= 0 {
		return
	}

	player.hit_overlay_t = PLAYER_HIT_TINT_DURATION
	player.health -= i32(f32(damage) * multiplier)

	if player.health <= 0 {
		player.health = 0
		transition_to_death_screen(game_state)
	}
}

heal_player :: proc(game_state: ^GameState, amount: i32) {
	game_state.player.health = math.min(
		game_state.player.max_health,
		game_state.player.health + amount,
	)
}

player_say :: proc(game_state: ^GameState, message: string) {
	game_state.player.message = message
	game_state.player.message_cooldown_t = 1
}

give_xp :: proc(game_state: ^GameState, amount: i32) {
	game_state.player.experience += i32(f32(amount) * game_state.player.level_multiplier)
	if game_state.player.experience >= game_state.player.required_xp {
		game_state.player.experience = math.max(
			0,
			game_state.player.experience - game_state.player.required_xp,
		)
		game_state.player.xp_level += 1
		game_state.player.level_multiplier += 0.25
		transition_to_trait_selection(game_state)
	}
}
