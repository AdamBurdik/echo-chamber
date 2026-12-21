#+feature dynamic-literals

package game

import "base:runtime"
import "core:log"
import random "core:math/rand"
import "core:strings"

MAX_CURSE_AMOUNT :: 4

CURSE_DRAIN_AMOUNT :: 5
CURSE_FEEDBACK_AMOUNT :: 5

CURSE_BACKFIRE_AMOUNT :: 15

Curse :: enum {
	// Echo curses
	RUST, // Shrinks stack capacity by 1
	DRAIN, // Every move card costs 5HP
	FEEDBACK, // Take 5HP on turn end

	// Stack curses
	BACKFIRE, // Hit self for 15Hp
	SLIP, // Move 1 tile backwards
	SPIN, // Turns 180 degree
}

CurseTarget :: enum {
	STACK,
	ECHO,
}

CurseInfo :: struct {
	target:     CurseTarget,
	lines:      [dynamic]string,
	max_amount: i32,
}

CURSE_INFO := [Curse]CurseInfo {
	// Echo curses
	.RUST = {target = .ECHO, lines = {"-1 Stack slot"}, max_amount = 2},
	.DRAIN = {target = .ECHO, lines = {"Move costs", "5HP each"}, max_amount = 3},
	.FEEDBACK = {target = .ECHO, lines = {"End of turn", "Take 5HP DMG"}, max_amount = 2},

	// Stack curses
	.BACKFIRE = {target = .STACK, lines = {"Hit self", "Take 15HP DMG"}, max_amount = 2},
	.SLIP = {target = .STACK, lines = {"Move 1 tile", "backwards"}, max_amount = 2},
	.SPIN = {target = .STACK, lines = {"Rotate", "180 degree"}, max_amount = 2},
}

get_curse_info :: proc(curse: Curse) -> CurseInfo {
	return CURSE_INFO[curse]
}

can_cast_curse :: proc(game_state: ^GameState, curse: Curse) -> bool {
	curse_count := count_curse_cards(game_state, curse)
	curse_info := CURSE_INFO[curse]
	if curse_count >= curse_info.max_amount {
		return false
	}

	#partial switch curse {
	case .RUST:
		stack_capacity := get_stack_capacity(game_state)
		stack_size := i32(len(game_state.queue.stack))
		if stack_size + 1 >= stack_capacity {
			return false
		}
		return true
	case .DRAIN:
		return game_state.player.health > 10
	case .FEEDBACK:
		return game_state.player.health > 10
	}
	return true
}

// Returns all curses that can be cast right now.
get_all_possible_curses :: proc(
	game_state: ^GameState,
	allocator: runtime.Allocator = context.temp_allocator,
) -> [dynamic]Curse {
	all := make([dynamic]Curse, allocator = allocator)

	if count_all_curse_cards(game_state) >= MAX_CURSE_AMOUNT {
		return all
	}

	for curse in Curse {
		if can_cast_curse(game_state, curse) {
			append(&all, curse)
		}
	}

	return all
}

give_random_curse :: proc(game_state: ^GameState) {
	// TODO: Make better picking algorithm. Random is nice but curses can repeat a lot
	all := get_all_possible_curses(game_state)
	if len(all) < 1 {
		log.errorf("No curse can be cast right now")
		// TODO: Do something different, like damage player or something more fun
		return
	}

	curse := random.choice(all[:])
	curse_info := get_curse_info(curse)

	lines := make([dynamic]string, 0, len(curse_info.lines))
	for line in curse_info.lines {
		append(&lines, strings.clone(line))
	}

	card := Card {
		icon          = .CURSE,
		lines         = lines,
		is_curse      = true,
		curse         = curse,
		echo_cooldown = 5,
	}

	if curse_info.target == .STACK {
		append(&game_state.queue.stack, card)
	} else {
		give_echo_card(game_state, card)
	}
}

count_curse_cards :: proc(game_state: ^GameState, curse: Curse) -> i32 {
	count: i32 = 0

	for card in game_state.queue.stack {
		if card.is_curse && card.curse == curse {
			count += 1
		}
	}

	for card in game_state.queue.echo {
		if card.is_curse && card.curse == curse {
			count += 1
		}
	}

	return count
}

count_all_curse_cards :: proc(game_state: ^GameState) -> i32 {
	count: i32 = 0

	for card in game_state.queue.stack {
		if card.is_curse {
			count += 1
		}
	}

	for card in game_state.queue.echo {
		if card.is_curse {
			count += 1
		}
	}

	return count
}
