#+feature dynamic-literals

package game

import "core:fmt"
import random "core:math/rand"
import "core:slice"
import "core:strings"

Situation :: enum {
	EXPLORING, // No enemies nearby (> 5 tiles)
	APPROACHING, // Enemy is 2-5 tiles away
	IN_COMBAT, // Enemy is right next to player (<= 1 tile)
}

get_situation :: proc(game_state: ^GameState) -> (Situation, i32) {
	level := get_current_level(game_state)
	min_dist: i32 = 999

	for enemy in level.enemies {
		d := get_distance(game_state.player.grid_pos, enemy.coord)
		if d < min_dist {
			min_dist = d
		}
	}

	if min_dist <= 1 {
		return .IN_COMBAT, min_dist
	} else if min_dist <= 5 {
		return .APPROACHING, min_dist
	}
	return .EXPLORING, min_dist
}

was_recently_discarded :: proc(game_state: ^GameState, action_type: CardActionType) -> bool {
	for t in game_state.gameplay_state.last_discarded_cards {
		if t == action_type {
			return true
		}
	}
	return false
}

pick_from_pool :: proc(pool: [dynamic]Card) -> Card {
	chosen := random.int_range(0, len(pool))
	for card, i in pool {
		if i != chosen {
			delete_card(card)
		}
	}
	return pool[chosen]
}

make_move_card :: proc(game_state: ^GameState) -> Card {
	pool := make([dynamic]Card, context.temp_allocator)
	fallback := make([dynamic]Card, context.temp_allocator)

	move_card := Card {
		icon = .ARROW,
		lines = slice.clone_to_dynamic(
			[]string{strings.clone("Move 1 tile"), strings.clone("forward")},
		),
		action = ActionMove{distance = 1},
	}

	if !was_recently_discarded(game_state, .MOVE) {
		append(&pool, move_card)
	} else {
		append(&fallback, move_card)
	}

	if has_unlockable(game_state, .DASH) {
		append(
			&pool,
			Card {
				icon = .ARROW,
				lines = slice.clone_to_dynamic(
					[]string{strings.clone("Move 2 tiles"), strings.clone("forward")},
				),
				action = ActionMove{distance = 2},
			},
		)
	}

	if has_unlockable(game_state, .SIDESTEP) {
		append(
			&pool,
			Card {
				icon = .ARROW,
				lines = slice.clone_to_dynamic(
					[]string{strings.clone("Move 1 tile left"), strings.clone("without turning")},
				),
				action = ActionSidestep{true},
			},
		)
		append(
			&pool,
			Card {
				icon = .ARROW,
				lines = slice.clone_to_dynamic(
					[]string{strings.clone("Move 1 tile right"), strings.clone("without turning")},
				),
				action = ActionSidestep{false},
			},
		)
	}

	if len(pool) > 0 {
		for card in fallback {
			delete_card(card)
		}
		return pick_from_pool(pool)
	}
	return pick_from_pool(fallback)
}

make_rotate_card :: proc(game_state: ^GameState) -> Card {
	pool := make([dynamic]Card, context.temp_allocator)
	fallback := make([dynamic]Card, context.temp_allocator)

	cards := [2]Card {
		Card {
			icon = .CLOCKWISE,
			lines = slice.clone_to_dynamic([]string{strings.clone("Rotate right")}),
			action = ActionRotate{anti_clockwise = false},
		},
		Card {
			icon = .ANTI_CLOCKWISE,
			lines = slice.clone_to_dynamic([]string{strings.clone("Rotate left")}),
			action = ActionRotate{anti_clockwise = true},
		},
	}

	if !was_recently_discarded(game_state, .ROTATE) {
		append(&pool, cards[0], cards[1])
	} else {
		append(&fallback, cards[0], cards[1])
	}

	if len(pool) > 0 {
		for card in fallback {
			delete_card(card)
		}
		return pick_from_pool(pool)
	}
	return pick_from_pool(fallback)
}

make_combat_card :: proc(game_state: ^GameState) -> Card {
	pool := make([dynamic]Card, context.temp_allocator)

	append(
		&pool,
		Card {
			icon = .SWORD,
			lines = slice.clone_to_dynamic(
				[]string {
					strings.clone("Attack forward"),
					fmt.aprintf("%dHP", scale_player_attack_damage(game_state, 30)),
				},
			),
			action = ActionSlash{amount = 30},
		},
	)

	if has_unlockable(game_state, .SPIN_ATTACK) {
		append(
			&pool,
			Card {
				icon = .SWORD,
				lines = slice.clone_to_dynamic(
					[]string {
						strings.clone("Spin attack"),
						fmt.aprintf("%dHP", scale_player_attack_damage(game_state, 30)),
					},
				),
				action = ActionSpinAttack{damage = 30},
			},
		)
	}

	return pick_from_pool(pool)
}

make_tactical_card :: proc(game_state: ^GameState) -> Card {
	pool := make([dynamic]Card, context.temp_allocator)
	fallback := make([dynamic]Card, context.temp_allocator)

	rot_cards := [2]Card {
		Card {
			icon = .CLOCKWISE,
			lines = slice.clone_to_dynamic([]string{strings.clone("Rotate right")}),
			action = ActionRotate{anti_clockwise = false},
		},
		Card {
			icon = .ANTI_CLOCKWISE,
			lines = slice.clone_to_dynamic([]string{strings.clone("Rotate left")}),
			action = ActionRotate{anti_clockwise = true},
		},
	}

	if !was_recently_discarded(game_state, .ROTATE) {
		append(&pool, rot_cards[0], rot_cards[1])
	} else {
		append(&fallback, rot_cards[0], rot_cards[1])
	}

	if has_unlockable(game_state, .SPIKE_TRAP) {
		append(
			&pool,
			Card {
				icon = .SPIKES,
				lines = slice.clone_to_dynamic(
					[]string{strings.clone("Place spike trap"), strings.clone("10 HP")},
				),
				action = ActionSpikeTrap{},
			},
		)
	}

	if len(pool) > 0 {
		for card in fallback {
			delete_card(card)
		}
		return pick_from_pool(pool)
	}
	return pick_from_pool(fallback)
}

give_end_turn_cards :: proc(game_state: ^GameState, player_card_amount: i32) {
	if i32(len(game_state.queue.stack)) >= get_stack_capacity(game_state) {
		return
	}

	amount_to_give := i32(1)
	if len(game_state.queue.stack) < 3 {
		amount_to_give = 3
	}
	if player_card_amount >= 3 {amount_to_give += 1}
	if player_card_amount >= 5 {amount_to_give += 2}

	if has_unlockable(game_state, .HEAD_START) {
		amount_to_give += 1
	}

	situation, _ := get_situation(game_state)
	health_pct := f32(game_state.player.health) / f32(game_state.player.max_health)

	cards_given := make([dynamic]Card, context.temp_allocator)

	// Emergency Heal Guarantee (skip if player just discarded instant heal)
	if health_pct < 0.35 &&
	   amount_to_give > 0 &&
	   !was_recently_discarded(game_state, .INSTANT_HEAL) {
		append(
			&cards_given,
			Card {
				icon = .HEART,
				lines = slice.clone_to_dynamic(
					[]string {
						strings.clone("Instant heal"),
						fmt.aprintf("%dHP", scale_player_health_amount(game_state, 30)),
					},
				),
				action = ActionInstantHeal{amount = 30},
			},
		)
		amount_to_give -= 1
	}

	// Fill remaining slots based on board state
	for i := i32(0); i < amount_to_give; i += 1 {
		card: Card

		switch situation {
		case .EXPLORING:
			if i % 3 == 2 {
				card = make_rotate_card(game_state)
			} else {
				card = make_move_card(game_state)
			}

		case .APPROACHING:
			switch i % 3 {
			case 0:
				card = make_move_card(game_state)
			case 1:
				card = make_tactical_card(game_state)
			case 2:
				card = make_combat_card(game_state)
			}

		case .IN_COMBAT:
			switch i % 3 {
			case 0:
				card = make_combat_card(game_state)
			case 1:
				card = make_tactical_card(game_state)
			case 2:
				card = make_combat_card(game_state)
			}
		}

		if random.int32_range(0, 100) < 15 {
			card.is_echo = true
		}

		append(&cards_given, card)
	}

	shuffle_slice(cards_given)

	for card in cards_given {
		give_card(game_state, card)
	}

	push_discarded_card(&game_state.gameplay_state, .NONE)
}
