package game

Unlockable :: enum {
	NONE,
	TIER_2_ATTACK_CARDS,
	SPIN_ATTACK,
	SPIKE_TRAP,
}

has_unlockable :: proc(game_state: ^GameState, unlockable: Unlockable) -> bool {
	for e in game_state.progress.unlockables {
		if unlockable == .NONE {
			continue
		}

		if e == unlockable {
			return true
		}
	}
	return false
}

give_unlockable :: proc(game_state: ^GameState, unlockable: Unlockable) {
	if unlockable == .NONE {
		return
	}

	append(&game_state.progress.unlockables, unlockable)
	save_game_progress(game_state)
}
