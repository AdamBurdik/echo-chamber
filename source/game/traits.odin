#+feature dynamic-literals

package game

import "core:log"
import "core:math"
import random "core:math/rand"
import "core:strings"
import rl "vendor:raylib"

TRAIT_COLUMN_WIDTH :: 106
TRAIT_COLUMN_HEIGHT :: 141

Trait :: enum {
	NONE,
	CHAIN_REACTION,
	LIFO,
	ANCHOR_POINT,
	SPECIALIST,
	GLASS_CANNON,
}

TraitInfo :: struct {
	title:       string,
	description: [dynamic]string,
}

TRAIT_INFO := [Trait]TraitInfo {
	.NONE           = {"none", {}},
	.CHAIN_REACTION = {
		"Chain Reaction",
		{"When an Echo kills an", "enemy, reduce the next", "Echo's countdown by 1."},
	},
	.LIFO           = {"LIFO", {"Reverses your Echo queue.", "Newest cards trigger first."}},
	.ANCHOR_POINT   = {
		"Anchor Point",
		{
			"Echo cards remember the tile",
			"they were played from.",
			"Standing there grants",
			"+100% power.",
		},
	},
	.SPECIALIST     = {
		"Specialist",
		{"-1 Echo queue slot.", "Max 1 card per type each", "turn. Echoes have +50%", "power."},
	},
	.GLASS_CANNON   = {"Glass Cannon", {"Take +25% more damage.", "Enemies drop +50% Echo", "Shards."}},
}

has_trait :: proc(game_state: ^GameState, trait: Trait) -> bool {
	return trait in game_state.trait_set
}

give_trait :: proc(game_state: ^GameState, trait: Trait) {
	game_state.trait_set += {trait}
}

get_trait_info :: proc(trait: Trait) -> TraitInfo {
	return TRAIT_INFO[trait]
}


TraitSelectionState :: struct {
	traits:               [3]Trait,
	selected_trait_index: i32,
}

generate_random_traits :: proc(game_state: ^GameState) {
	pool: [len(Trait) - 1]Trait
	count := 0

	for trait in Trait {
		if trait == .NONE {
			continue
		}

		if !has_trait(game_state, trait) {
			pool[count] = trait
			count += 1
		}
	}

	available := pool[:count]
	random.shuffle(available)

	for i in 0 ..< len(game_state.trait_selection_state.traits) {
		if i < count {
			game_state.trait_selection_state.traits[i] = available[i]
		} else {
			game_state.trait_selection_state.traits[i] = .NONE
		}
	}
}

update_trait_selection :: proc(game_state: ^GameState) {
	mouse_x := get_mouse_x()
	mouse_y := get_mouse_y()

	game_state.trait_selection_state.selected_trait_index = -1

	for trait, i in game_state.trait_selection_state.traits {
		if trait == .NONE {
			continue
		}

		origin: rl.Vector2 = {84 + f32(i * 121), 78}
		if rl.CheckCollisionPointRec({mouse_x, mouse_y}, {origin.x + 22, origin.y + 130, 59, 14}) {
			game_state.trait_selection_state.selected_trait_index = i32(i)

			if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
				give_trait(game_state, trait)
				transition_out_of_trait_selection(game_state)
				return
			}
		}
	}

	update_traits_controls(game_state)
}

draw_trait_card :: proc(game_state: ^GameState, trait: Trait, origin: rl.Vector2, index: i32) {
	if trait == .NONE {
		return
	}

	is_selected := index == game_state.trait_selection_state.selected_trait_index

	trait_info := get_trait_info(trait)
	raw_title := strings.clone_to_cstring(trait_info.title, context.temp_allocator)

	title_size := rl.MeasureTextEx(tiny5_font, raw_title, 18, 0)

	rl.DrawTextEx(
		tiny5_font,
		strings.clone_to_cstring(trait_info.title, context.temp_allocator),
		{math.round(origin.x + (TRAIT_COLUMN_WIDTH - title_size.x) / 2), origin.y},
		18,
		0,
		COLOR_PEACH,
	)

	// Draw description
	text_offset_y := 0
	for line in trait_info.description {
		raw := strings.clone_to_cstring(line, allocator = context.temp_allocator)

		text_size := rl.MeasureTextEx(tiny5_font, raw, 9, 0)

		rl.DrawTextEx(
			tiny5_font,
			raw,
			{math.round(origin.x + 6), origin.y + 23 + f32(text_offset_y)},
			9,
			0,
			COLOR_CHARTREUSE,
		)

		text_offset_y += 9
	}

	// Draw select text
	select_text_size := rl.MeasureTextEx(tiny5_font, "Select", 18, 0)

	rl.DrawTextEx(
		tiny5_font,
		"Select",
		{
			math.round(origin.x + (TRAIT_COLUMN_WIDTH - select_text_size.x) / 2),
			origin.y + TRAIT_COLUMN_HEIGHT - 13,
		},
		18,
		0,
		COLOR_ROSE if is_selected else COLOR_DUST_PURPLE,
	)

	if index == game_state.controls.traits_element_index {
		rl.DrawRectangleLinesEx({origin.x + 21, origin.y + 129, 61, 16}, 1, COLOR_PEACH)
	}
}

draw_trait_selection :: proc(game_state: ^GameState) {
	rl.DrawTexture(trait_selection_backdrop, 0, 0, rl.WHITE)
	draw_hud(game_state, false)

	for trait, i in game_state.trait_selection_state.traits {
		origin: rl.Vector2 = {84 + f32(i * 121), 78}
		draw_trait_card(game_state, trait, origin, i32(i))
	}
}

transition_to_trait_selection :: proc(game_state: ^GameState) {
	transition_to_scene(game_state, .TRAIT_SELECTION)
}

transition_out_of_trait_selection :: proc(game_state: ^GameState) {
	transition_to_scene(game_state, .GAMEPLAY)
}

get_trait_element_count :: proc(game_state: ^GameState) -> i32 {
	amount: i32 = 0

	for trait in game_state.trait_selection_state.traits {
		if trait != .NONE {
			amount += 1
		}
	}

	return amount
}

has_echo_card_been_player_at :: proc(game_state: ^GameState, target: Coord) -> bool {
	for coord in game_state.gameplay_state.echo_cards_played_at {
		if coord == target {
			return true
		}
	}
	return false
}
