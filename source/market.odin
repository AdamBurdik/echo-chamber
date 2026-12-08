#+feature dynamic-literals

package game

import "core:fmt"
import "core:log"
import "core:math"
import "core:strings"
import rl "vendor:raylib"

MARKET_ELEMENT_ORIGIN :: rl.Vector2{93, 78}
MARKET_ELEMENT_WIDTH :: 100
MARKET_ELEMENT_HEIGHT :: 55
MARKET_ELEMENT_HORIZONTAL_GAP :: 15
MARKET_ELEMENT_VERTICLA_GAP :: 25

MarketState :: struct {
	elements:                 [6]Unlockable,
	hovering_purchase_button: i32,
}

PurchasableInfo :: struct {
	title:       string,
	description: [dynamic]string,
	price:       i32,
}

PURCHASABLE_INFO := [Unlockable]PurchasableInfo {
	.NONE = {title = "none", description = {}, price = 999999},
	.SPIN_ATTACK = {
		title = "Spin Attack",
		description = {"Attack all eight", "surrounding tiles", "30 damage"},
		price = 5,
	},
	.SPIKE_TRAP = {
		title = "Spike Trap",
		description = {"Place spike trap infront", "of you that deals", "30 damage"},
		price = 60,
	},
	.TIER_2_ATTACK_CARDS = {
		title = "DMG Upgrade",
		description = {"All attack cards will", "be improved by 25%"},
		price = 999,
	},
}

get_purchasable_info :: proc(unlockable: Unlockable) -> PurchasableInfo {
	return PURCHASABLE_INFO[unlockable]
}

draw_purchasable_element :: proc(
	game_state: ^GameState,
	unlockable: Unlockable,
	origin: rl.Vector2,
	index: i32,
) {
	if unlockable == .NONE {
		return
	}

	is_hovering := index == game_state.market_state.hovering_purchase_button

	purchasable_info := get_purchasable_info(unlockable)

	rl.DrawTextureEx(market_element_bg, {origin.x - 4, origin.y - 4}, 0, 1, rl.WHITE)

	// Draw title
	raw_title := strings.clone_to_cstring(purchasable_info.title, context.temp_allocator)
	title_size := rl.MeasureTextEx(tiny5_font, raw_title, 18, 0)
	rl.DrawTextEx(
		tiny5_font,
		raw_title,
		{origin.x + (MARKET_ELEMENT_WIDTH - title_size.x) / 2, origin.y},
		18,
		0,
		COLOR_PEACH,
	)

	// Draw description
	text_offset_y := 0
	for line in purchasable_info.description {
		raw := strings.clone_to_cstring(line, allocator = context.temp_allocator)

		text_size := rl.MeasureTextEx(tiny5_font, raw, 9, 0)

		rl.DrawTextEx(
			tiny5_font,
			raw,
			{
				math.round(origin.x + (MARKET_ELEMENT_WIDTH - text_size.x) / 2),
				origin.y + 21 + f32(text_offset_y),
			},
			9,
			0,
			COLOR_CHARTREUSE,
		)

		text_offset_y += 9
	}

	if has_unlockable(game_state, unlockable) {
		// Draw sold out text

		sold_out_size := rl.MeasureTextEx(tiny5_font, "Sold Out", 9, 0)
		rl.DrawTextEx(
			tiny5_font,
			"Sold Out",
			{
				math.round(origin.x + (MARKET_ELEMENT_WIDTH - sold_out_size.x) / 2),
				origin.y + MARKET_ELEMENT_HEIGHT - 4,
			},
			9,
			0,
			COLOR_DUST_PURPLE,
		)

	} else {
		// Draw buy text
		buy_prefix := cstring("buy - ")
		price_text := strings.clone_to_cstring(
			fmt.tprintf("%d", purchasable_info.price),
			context.temp_allocator,
		)

		prefix_size := rl.MeasureTextEx(tiny5_font, buy_prefix, 9, 0)
		price_size := rl.MeasureTextEx(tiny5_font, price_text, 9, 0)

		total_text_width := prefix_size.x + price_size.x
		icon_padding := f32(2)

		start_x :=
			origin.x +
			(MARKET_ELEMENT_WIDTH -
					(total_text_width + f32(echo_shards_icon_texture.width) + icon_padding)) /
				2
		text_y := origin.y + MARKET_ELEMENT_HEIGHT - 4

		rl.DrawTextEx(
			tiny5_font,
			buy_prefix,
			{start_x, text_y},
			9,
			0,
			COLOR_ROSE if is_hovering else COLOR_DUST_PURPLE,
		)

		rl.DrawTextEx(
			tiny5_font,
			price_text,
			{start_x + prefix_size.x, text_y},
			9,
			0,
			COLOR_ECHO_BG,
		)

		rl.DrawTextureEx(
			echo_shards_icon_texture,
			{start_x + total_text_width + icon_padding, origin.y + MARKET_ELEMENT_HEIGHT - 2},
			0,
			1,
			COLOR_ECHO_BG,
		)
	}

	if index == game_state.controls.market_element_index {
		rl.DrawRectangleLinesEx(
			{origin.x + 25, origin.y + MARKET_ELEMENT_HEIGHT - 5, 50, 11},
			1,
			COLOR_PEACH,
		)
	}
}

draw_market :: proc(game_state: ^GameState) {
	rl.DrawTexture(market_backdrop_texture, 0, 0, rl.WHITE)
	draw_hud(game_state, false)

	origin := rl.Vector2{MARKET_ELEMENT_ORIGIN.x, MARKET_ELEMENT_ORIGIN.y}

	for unlockable, i in game_state.market_state.elements {
		draw_purchasable_element(game_state, unlockable, origin, i32(i))

		origin.x += MARKET_ELEMENT_WIDTH + MARKET_ELEMENT_HORIZONTAL_GAP
		if i == 2 {
			origin.x = MARKET_ELEMENT_ORIGIN.x
			origin.y += MARKET_ELEMENT_HEIGHT + MARKET_ELEMENT_VERTICLA_GAP
		}
	}

	draw_market_controls(game_state)
}

buy_purchasable :: proc(game_state: ^GameState, unlockable: Unlockable) {
	if has_unlockable(game_state, unlockable) {
		return
	}

	info := get_purchasable_info(unlockable)

	if game_state.progress.echo_shards < info.price {
		log.infof("Not enough echo shards")
		return
	}
	game_state.progress.echo_shards -= info.price
	give_unlockable(game_state, unlockable)
}

update_market :: proc(dt: f32, game_state: ^GameState) {
	market_state := &game_state.market_state

	mouse_x := get_mouse_x()
	mouse_y := get_mouse_y()

	market_state.hovering_purchase_button = -1

	origin := rl.Vector2{MARKET_ELEMENT_ORIGIN.x, MARKET_ELEMENT_ORIGIN.y}
	for i in 0 ..< 6 {
		unlockale := market_state.elements[i]

		if rl.CheckCollisionPointRec({mouse_x, mouse_y}, {origin.x + 24, origin.y + 51, 49, 9}) {
			market_state.hovering_purchase_button = i32(i)

			if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) &&
			   !has_unlockable(game_state, unlockale) {
				buy_purchasable(game_state, unlockale)
			}
		}

		origin.x += MARKET_ELEMENT_WIDTH + MARKET_ELEMENT_HORIZONTAL_GAP
		if i == 2 {
			origin.x = MARKET_ELEMENT_ORIGIN.x
			origin.y += MARKET_ELEMENT_HEIGHT + MARKET_ELEMENT_VERTICLA_GAP
		}
	}

	update_market_controls(game_state, dt)
}

transition_to_market :: proc(game_state: ^GameState) {
	transition_to_scene(game_state, .MARKET)
}

transition_out_of_market :: proc(game_state: ^GameState) {
	transition_to_scene(game_state, .GAMEPLAY)
}

get_market_element_count :: proc(game_state: ^GameState) -> i32 {
	amount: i32 = 0

	for element in game_state.market_state.elements {
		if element != .NONE {
			amount += 1
		}
	}
	return amount
}
