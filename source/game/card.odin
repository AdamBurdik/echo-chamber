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
	NONE,
	MOVE,
	ROTATE,
	INSTANT_HEAL,
	REGEN,
}

ActionMove :: struct {
	distance: i32,
}

ActionSidestep :: struct {
	direction: bool, // True = Left, False = Right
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
	ActionSidestep,
}

Card :: struct {
	icon:          CardIcon,
	lines:         [dynamic]string,
	action:        CardAction,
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

give_card :: proc(game_state: ^GameState, card: Card) {
	if i32(len(game_state.queue.stack)) >= get_stack_capacity(game_state) {
		return
	}
	append(&game_state.queue.stack, card)
}

get_card_action_type :: proc(card: Card) -> (CardActionType, bool) {
	switch _ in card.action {
	case ActionMove:
		return .MOVE, true
	case ActionRotate:
		return .ROTATE, true
	case ActionInstantHeal:
		return .INSTANT_HEAL, true
	case ActionRegen:
		return .REGEN, true
	case ActionSlash, ActionSpinAttack, ActionSpikeTrap:
		return .NONE, false
	case ActionSidestep:
		return .MOVE, true
	}

	return .NONE, false
}

is_card_selectable :: proc(game_state: ^GameState, target: ^Card) -> bool {
	if has_trait(game_state, .SPECIALIST) {
		for &card in game_state.queue.selected {
			if card.action == target.action {
				return false
			}
		}
	}

	return true	
}

delete_card :: proc(card: Card) {
	for line in card.lines {
		delete(line)
	}
	delete(card.lines)
}