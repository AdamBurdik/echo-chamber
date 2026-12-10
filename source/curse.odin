#+feature dynamic-literals

package game

import random "core:math/rand"
import "base:runtime"
import "core:log"

Curse :: enum {
	RUST, // Shrinks stack capacity by 1
}

CurseTarget :: enum {
	STACK,
	ECHO,
}

CurseInfo :: struct {
	target: CurseTarget,
	lines:  [dynamic]string,
}

CURSE_INFO := [Curse]CurseInfo {
	.RUST = {target = .ECHO, lines = {"-1 Stack slot"}},
}

get_curse_info :: proc(curse: Curse) -> CurseInfo {
	return CURSE_INFO[curse]
}

can_cast_curse :: proc(game_state: ^GameState, curse: Curse) -> bool {
	#partial switch curse {
	case .RUST:
		stack_capacity := get_stack_capacity(game_state)
		stack_size := i32(len(game_state.queue.stack))
		if stack_size + 1 >= stack_capacity {
			return false
		}
		return true
	}

	return false
}

// Returns all curses that can be cast right now.
get_all_possible_curses :: proc(game_state: ^GameState, allocator: runtime.Allocator = context.temp_allocator) -> [dynamic]Curse {
	all := make([dynamic]Curse)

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

	card := Card {
		icon          = .CURSE,
		lines         = curse_info.lines,
		is_curse      = true,
		curse         = curse,
		echo_cooldown = 5,
	}

	if curse_info.target == .STACK {
		append(&game_state.queue.stack, card)
	} else {
		append(&game_state.queue.echo, card)
	}
}
