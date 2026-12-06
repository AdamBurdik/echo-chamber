#+feature dynamic-literals

package game

import random "core:math/rand"

Curse :: enum {
	RUST, // Shrinsk stack capacity by 1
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

give_random_curse :: proc(game_state: ^GameState) {
	random_index := random.int_range(0, len(Curse))
	curse := Curse(random_index)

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
