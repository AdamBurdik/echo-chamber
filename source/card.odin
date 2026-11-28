#+feature dynamic-literals

package game

import random "core:math/rand"
import "core:slice"
import rl "vendor:raylib"

CardIcon :: enum {
	ANTI_CLOCKWISE,
	CLOCKWISE,
	ARROW,
	CURSE,
	HEART,
	PLUS,
	SPIKES,
	SWORD,
}

CardActionType :: enum {
	MOVE,
	ROTATE,
	INSTANT_HEAL,
	REGEN,
}

ActionMove :: struct {
	distance: i32,
}

ActionInstantHeal :: struct {
	amount: i32,
}

ActionRegen :: struct {
	amount:  i32,
	seconds: i32,
}

ActionRotate :: struct {
	anti_clockwise: bool,
}

ActionSlash :: struct {
	amount: i32,
}

CardAction :: union {
	ActionMove,
	ActionInstantHeal,
	ActionRegen,
	ActionRotate,
	ActionSlash,
}

Card :: struct {
	icon:          CardIcon,
	lines:         [dynamic]string,
	actions:       [dynamic]CardAction,
	is_selected:   bool,
	is_echo:       bool,
	is_hovered:    bool,
	echo_cooldown: i32,
}

CardRect :: struct {
	rect: rl.Rectangle,
	card: ^Card,
}

get_icon_texture :: proc(icon: CardIcon) -> rl.Texture {
	switch icon {
	case CardIcon.ANTI_CLOCKWISE:
		return anti_clockwise_icon_texture
	case CardIcon.CLOCKWISE:
		return clockwise_icon_texture
	case CardIcon.ARROW:
		return arrow_icon_texture
	case CardIcon.CURSE:
		return curse_icon_texture
	case CardIcon.HEART:
		return heart_icon_texture
	case CardIcon.PLUS:
		return plus_icon_texture
	case CardIcon.SPIKES:
		return spikes_icon_texture
	case CardIcon.SWORD:
		return sword_icon_texture
	}

	panic("unhandled CardIcon type")
}

create_card_bag :: proc(player: ^Player) -> [dynamic]Card {
	bag := make([dynamic]Card)


	append(
		&bag,
		Card {
			icon = .ARROW,
			lines = [dynamic]string{"Move 1 tile", "forward"},
			actions = {ActionMove{distance = 1}},
		},
	)
	append(
		&bag,
		Card {
			icon = .ARROW,
			lines = [dynamic]string{"Move 1 tile", "forward"},
			actions = {ActionMove{distance = 1}},
		},
	)
	append(
		&bag,
		Card {
			icon = .ARROW,
			lines = [dynamic]string{"Move 1 tile", "forward"},
			actions = {ActionMove{distance = 1}},
		},
	)
	append(
		&bag,
		Card {
			icon = .ARROW,
			lines = [dynamic]string{"Move 1 tile", "forward"},
			actions = {ActionMove{distance = 1}},
		},
	)
	append(
		&bag,
		Card {
			icon = .CLOCKWISE,
			lines = [dynamic]string{"Rotate right"},
			actions = {ActionRotate{anti_clockwise = false}},
		},
	)
	append(
		&bag,
		Card {
			icon = .ANTI_CLOCKWISE,
			lines = [dynamic]string{"Rotate left"},
			actions = {ActionRotate{anti_clockwise = true}},
		},
	)
	append(
		&bag,
		Card {
			icon = .ANTI_CLOCKWISE,
			lines = [dynamic]string{"Rotate left"},
			actions = {ActionRotate{anti_clockwise = true}},
		},
	)

	health_pct := f32(player.health / player.max_health)

	if health_pct < 0.8 {
		append(
			&bag,
			Card {
				icon = .HEART,
				lines = [dynamic]string{"Instant heal", "25HP"},
				actions = {ActionInstantHeal{amount = 25}},
			},
		)
	}
	if health_pct < 0.3 {
		for i := 0; i < 3; i += 1 {
			append(
				&bag,
				Card {
					icon = .HEART,
					lines = [dynamic]string{"Instant heal", "30HP"},
					actions = {ActionInstantHeal{amount = 30}},
				},
			)
		}
	}

	append(
		&bag,
		Card {
			icon = .SWORD,
			lines = [dynamic]string{"Attack forward", "30HP"},
			actions = {ActionSlash{amount = 30}},
		},
	)
	append(
		&bag,
		Card {
			icon = .SWORD,
			lines = [dynamic]string{"Attack forward", "25HP"},
			actions = {ActionSlash{amount = 25}},
		},
	)

	shuffle_slice(bag)
	return bag
}

give_end_turn_cards :: proc(queue: ^Queue, player: ^Player, player_card_amount: i32) {
	bag := create_card_bag(player)
	defer delete(bag)

	amount_to_give := i32(1)
	if (len(queue.stack) < 3) {
		amount_to_give = 3
	}

	if player_card_amount >= 3 {
		amount_to_give += 1
	}
	if player_card_amount >= 5 {
		amount_to_give += 2
	}

	for i := i32(0); i < amount_to_give; i += 1 {
		random_index := random.int_range(0, len(bag))
		template := bag[random_index]

		new_card := Card {
			icon    = template.icon,
			lines   = slice.clone_to_dynamic(template.lines[:]),
			actions = slice.clone_to_dynamic(template.actions[:]),
		}

		append(&queue.stack, new_card)
	}
}
