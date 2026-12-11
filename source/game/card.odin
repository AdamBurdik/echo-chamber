#+feature dynamic-literals

package game

import "core:log"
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

ActionSpikeTrap :: struct {}

ActionSpinAttack :: struct {
	damage: i32,
}

CardAction :: union {
	ActionMove,
	ActionInstantHeal,
	ActionRegen,
	ActionRotate,
	ActionSlash,
	ActionSpikeTrap,
	ActionSpinAttack,
}

Card :: struct {
	icon:          CardIcon,
	lines:         [dynamic]string,
	actions:       [dynamic]CardAction,
	is_selected:   bool,
	is_echo:       bool,
	is_hovered:    bool,
	echo_cooldown: i32,
	is_curse:      bool,
	curse:         Curse,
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

create_card_bag :: proc(game_state: ^GameState) -> [dynamic]Card {
	bag := make([dynamic]Card)

	// Analyze game context
	level := get_current_level(game_state)
	enemy_nearby := false
	for enemy in level.enemies {
		if get_distance(game_state.player.grid_pos, enemy.coord) <= 5 {
			enemy_nearby = true
			break
		}
	}

	health_pct := f32(game_state.player.health) / f32(game_state.player.max_health)

	// Movement Cards (More common when exploring, fewer when fighting)
	move_count := enemy_nearby ? 2 : 5
	for i := 0; i < move_count; i += 1 {
		append(
			&bag,
			Card {
				icon = .ARROW,
				lines = [dynamic]string{"Move 1 tile", "forward"},
				actions = {ActionMove{distance = 1}},
			},
		)
	}

	// Utility / Rotation Cards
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

	// Attack Cards (Heavily weighted when enemies are nearby, sparse otherwise)
	attack_count := enemy_nearby ? 5 : 1
	for i := 0; i < attack_count; i += 1 {
		append(
			&bag,
			Card {
				icon = .SWORD,
				lines = [dynamic]string{"Attack forward", "30HP"},
				actions = {ActionSlash{amount = 30}},
			},
		)
	}

	// Unlockable: Spin Attack
	if has_unlockable(game_state, .SPIN_ATTACK) {
		spin_count := enemy_nearby ? 2 : 1
		for i := 0; i < spin_count; i += 1 {
			append(
				&bag,
				Card {
					icon = .SWORD,
					lines = [dynamic]string{"Spin attack", "30 HP"},
					actions = {ActionSpinAttack{damage = 30}},
				},
			)
		}
	}

	// Unlockable: Spike Trap
	if has_unlockable(game_state, .SPIKE_TRAP) {
		trap_count := enemy_nearby ? 2 : 1
		for i := 0; i < trap_count; i += 1 {
			append(
				&bag,
				Card {
					icon = .SPIKES,
					lines = [dynamic]string{"Place spike trap", "10 HP"},
					actions = {ActionSpikeTrap{}},
				},
			)
		}
	}

	// Healing Cards (Scaled dynamically based on health)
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

	for &card in bag {
		if random.int32_range(0, 100) < 15 {
			card.is_echo = true
		}
	}

	shuffle_slice(bag)

	return bag
}

give_card :: proc(game_state: ^GameState, card: Card) {
	if i32(len(game_state.queue.stack)) >= get_stack_capacity(game_state) {
		return
	}
	append(&game_state.queue.stack, card)
}

give_end_turn_cards :: proc(game_state: ^GameState, player_card_amount: i32) {
	if i32(len(game_state.queue.stack)) >= get_stack_capacity(game_state) {
		return
	}

	bag := create_card_bag(game_state)
	defer delete(bag)

	amount_to_give := i32(1)
	if (len(game_state.queue.stack) < 3) {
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
			is_echo = template.is_echo,
		}

		give_card(game_state, new_card)
	}
}
