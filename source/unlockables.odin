package game

Unlockable :: enum {
	TIER_2_CARDS,
	TIER_3_CARDS,
	TIER_4_CARDS,
	TIER_5_CARDS,
	SPIN_ATTACK,
	SPIKE_TRAP,

}

has_unlockable :: proc(game_state: ^GameState, unlockable: Unlockable) -> bool {
	for e in game_state.progress.unlockables {
		if e == unlockable {
			return true
		}
	}
	return false
}

give_unlockable :: proc(game_state: ^GameState, unlockable: Unlockable) {
    append(&game_state.progress.unlockables, unlockable)
    save_game_progress(game_state)
}