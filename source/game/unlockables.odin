package game

UNLOCKABLE_FIRST_AID_HEAL_AMOUNT :: 15
UNLOCKABLE_GREED_BONUS_AMOUNT :: 1.25

Unlockable :: enum {
	NONE,
	TIER_2_ATTACK_CARDS,
	TIER_3_ATTACK_CARDS,
	TIER_4_ATTACK_CARDS,
	TIER_5_ATTACK_CARDS,
	TIER_2_HEALTH_CARDS,
	TIER_3_HEALTH_CARDS,
	TIER_4_HEALTH_CARDS,
	TIER_5_HEALTH_CARDS,
	TIER_2_TRAP_CARDS,
	TIER_3_TRAP_CARDS,
	TIER_4_TRAP_CARDS,
	TIER_5_TRAP_CARDS,
	SPIN_ATTACK,
	SPIKE_TRAP,
	DASH,
	SIDESTEP,
	PURGE,
	GREED,
	BETTER_TRAPS,
	HEAD_START,
	FIRST_AID,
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

can_obtain_unlockable :: proc(game_state: ^GameState, unlockable: Unlockable) -> bool {
	info := PURCHASABLE_INFO[unlockable]
	if !info.is_previous_required {
		return true
	}

	return has_unlockable(game_state, info.required)
}

give_unlockable :: proc(game_state: ^GameState, unlockable: Unlockable) {
	if unlockable == .NONE {
		return
	}

	append(&game_state.progress.unlockables, unlockable)
	save_game_progress(game_state)
}
