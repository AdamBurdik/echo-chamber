package game

place_spikes :: proc(game_state: ^GameState, coord: Coord) {
	exists, enemy := get_enemy_at(game_state, coord)
	if exists {
		// When enemy is on the target, dont place trap and immediately damage enemy
		damage_enemy(enemy, game_state, SPIKE_TRAP_DAMAGE)
		return
	}

	// Unlockable: BETTER_TRAPS
	trap_health: i32 = 1
	if has_unlockable(game_state, .BETTER_TRAPS) {
		trap_health += 1
	}

	level := get_current_level(game_state)
	level.traps[coord] = {
		coord  = coord,
		type   = .SPIKES,
		health = 1,
	}
}
