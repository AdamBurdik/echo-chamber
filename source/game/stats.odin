package game

scale_player_attack_damage :: proc(game_state: ^GameState, base: i32) -> i32 {
	multiplier: f32 = 1

	if has_unlockable(game_state, .TIER_2_ATTACK_CARDS) {
		multiplier = 1.25
	}
	if has_unlockable(game_state, .TIER_3_ATTACK_CARDS) {
		multiplier = 1.5
	}
	if has_unlockable(game_state, .TIER_4_ATTACK_CARDS) {
		multiplier = 1.75
	}
	if has_unlockable(game_state, .TIER_5_ATTACK_CARDS) {
		multiplier = 2
	}

	return i32(f32(base) * multiplier)
}

scale_player_health_amount :: proc(game_state: ^GameState, base: i32) -> i32 {
	multiplier: f32 = 1

	if has_unlockable(game_state, .TIER_2_HEALTH_CARDS) {
		multiplier = 1.25
	}
	if has_unlockable(game_state, .TIER_3_HEALTH_CARDS) {
		multiplier = 1.5
	}
	if has_unlockable(game_state, .TIER_4_HEALTH_CARDS) {
		multiplier = 1.75
	}
	if has_unlockable(game_state, .TIER_5_HEALTH_CARDS) {
		multiplier = 2
	}

	return i32(f32(base) * multiplier)
}
