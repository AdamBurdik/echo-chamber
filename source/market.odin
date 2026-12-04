package game

import "core:fmt"
import "core:log"
import "core:math"
import "core:strings"
import rl "vendor:raylib"

COLUMN_ORIGIN :: rl.Vector2{101, 97}
COLUMN_WIDTH :: 93
COLUMN_HEIGHT :: 120
GAP :: 21

MarketState :: struct {
	purchasables:               [3]Purchasable,
	hovering_purchase_button: i32,
}

PurchasableCard :: struct {
	title:       string,
	icon:        CardIcon,
	lines:       [dynamic]string,
	description: [dynamic]string,
	price:       i32,
	unlockable:  Unlockable,
}

PurchasableUpgrade :: struct {
	title:       string,
	description: [dynamic]string,
	footer:      [dynamic]string,
	price:       i32,
	unlockable:  Unlockable,
}

Purchasable :: union {
	PurchasableCard,
	PurchasableUpgrade,
}

draw_purchasable_card :: proc(
	game_state: ^GameState,
	card: ^PurchasableCard,
	origin: rl.Vector2,
	is_hovering: bool,
	is_sold_out: bool,
) {
	card_x := origin.x + (COLUMN_WIDTH - CARD_WIDTH) / 2
	card_y := origin.y + 13

	// Draw background
	rl.DrawRectangleRec({card_x, card_y, CARD_WIDTH, CARD_HEIGHT}, COLOR_DUST_PURPLE)

	raw_title := strings.clone_to_cstring(card.title, allocator = context.temp_allocator)
	title_size := rl.MeasureTextEx(tiny5_font, raw_title, 18, 0)

	// Draw title
	rl.DrawTextEx(
		tiny5_font,
		raw_title,
		{math.round(origin.x + (COLUMN_WIDTH - title_size.x) / 2), origin.y - 19},
		18,
		0,
		COLOR_TERRACOTTA,
	)

	// Draw text
	text_offset_y := f32(0)
	for line in card.lines {
		rl.DrawTextEx(
			tiny5_font,
			strings.clone_to_cstring(line, allocator = context.temp_allocator),
			{card_x + 2, card_y + text_offset_y},
			9,
			0,
			COLOR_CHARTREUSE,
		)

		text_offset_y += 9
	}

	// Draw description
	text_offset_y = 0
	for line in card.description {
		raw := strings.clone_to_cstring(line, allocator = context.temp_allocator)

		text_size := rl.MeasureTextEx(tiny5_font, raw, 9, 0)

		rl.DrawTextEx(
			tiny5_font,
			raw,
			{math.round(origin.x + (COLUMN_WIDTH - text_size.x) / 2), card_y + 20 + text_offset_y},
			9,
			0,
			COLOR_ROSE,
		)

		text_offset_y += 8
	}

	// Draw price
	price_text := fmt.tprintf("%d", card.price)
	raw_price := strings.clone_to_cstring(price_text, allocator = context.temp_allocator)
	price_size := rl.MeasureTextEx(tiny5_font, raw_price, 18, 0)

	rl.DrawTextEx(
		tiny5_font,
		raw_price,
		{
			math.round(origin.x + (COLUMN_WIDTH - (price_size.x + 14)) / 2),
			origin.y + COLUMN_HEIGHT - 16,
		},
		18,
		0,
		COLOR_ECHO_BG,
	)

	rl.DrawTextureEx(
		echo_shards_double_icon_texture,
		{
			math.round(origin.x + (COLUMN_WIDTH - (price_size.x + 14)) / 2 + price_size.x + 2),
			origin.y + COLUMN_HEIGHT - 12,
		},
		0,
		1,
		COLOR_ECHO_BG,
	)

	// Draw purchase button
	if is_sold_out {
		purchase_size := rl.MeasureTextEx(tiny5_font, "Sold out", 18, 0)
		rl.DrawTextEx(
			tiny5_font,
			"Sold out",
			{
				math.round(origin.x + (COLUMN_WIDTH - purchase_size.x) / 2),
				origin.y + COLUMN_HEIGHT + 1,
			},
			18,
			0,
			COLOR_DUST_PURPLE,
		)
	} else {
		purchase_size := rl.MeasureTextEx(tiny5_font, "Purchase", 18, 0)
		purchase_color := COLOR_DUST_PURPLE
		if is_hovering {
			purchase_color = COLOR_ROSE
		}

		rl.DrawTextEx(
			tiny5_font,
			"Purchase",
			{
				math.round(origin.x + (COLUMN_WIDTH - purchase_size.x) / 2),
				origin.y + COLUMN_HEIGHT + 1,
			},
			18,
			0,
			purchase_color,
		)
	}
}

draw_purchasable_upgrade :: proc(
	game_state: ^GameState,
	upgrade: ^PurchasableUpgrade,
	origin: rl.Vector2,
	is_hovering: bool,
	is_sold_out: bool,
) {
	// Draw title
	raw_title := strings.clone_to_cstring(upgrade.title, allocator = context.temp_allocator)
	title_size := rl.MeasureTextEx(tiny5_font, raw_title, 18, 0)

	rl.DrawTextEx(
		tiny5_font,
		raw_title,
		{math.round(origin.x + (COLUMN_WIDTH - title_size.x) / 2), origin.y - 19},
		18,
		0,
		COLOR_TERRACOTTA,
	)

	// Draw description
	text_offset_y := 0
	for line in upgrade.description {
		raw := strings.clone_to_cstring(line, allocator = context.temp_allocator)

		text_size := rl.MeasureTextEx(tiny5_font, raw, 9, 0)

		rl.DrawTextEx(
			tiny5_font,
			raw,
			{
				math.round(origin.x + (COLUMN_WIDTH - text_size.x) / 2),
				origin.y + 8 + f32(text_offset_y),
			},
			9,
			0,
			COLOR_ROSE,
		)

		text_offset_y += 8
	}

	// Draw footer
	text_offset_y = 0
	for line in upgrade.footer {
		raw := strings.clone_to_cstring(line, allocator = context.temp_allocator)

		text_size := rl.MeasureTextEx(tiny5_font, raw, 18, 0)

		rl.DrawTextEx(
			tiny5_font,
			raw,
			{
				math.round(origin.x + (COLUMN_WIDTH - text_size.x) / 2),
				origin.y + 35 + f32(text_offset_y),
			},
			18,
			0,
			COLOR_ROSE,
		)

		text_offset_y += 8
	}

	// Draw price
	price_text := fmt.tprintf("%d", upgrade.price)
	raw_price := strings.clone_to_cstring(price_text, allocator = context.temp_allocator)
	price_size := rl.MeasureTextEx(tiny5_font, raw_price, 18, 0)

	rl.DrawTextEx(
		tiny5_font,
		raw_price,
		{
			math.round(origin.x + (COLUMN_WIDTH - (price_size.x + 14)) / 2),
			origin.y + COLUMN_HEIGHT - 16,
		},
		18,
		0,
		COLOR_ECHO_BG,
	)

	rl.DrawTextureEx(
		echo_shards_double_icon_texture,
		{
			math.round(origin.x + (COLUMN_WIDTH - (price_size.x + 14)) / 2 + price_size.x + 2),
			origin.y + COLUMN_HEIGHT - 12,
		},
		0,
		1,
		COLOR_ECHO_BG,
	)

	// Draw purchase button
	if is_sold_out {
		purchase_size := rl.MeasureTextEx(tiny5_font, "Sold out", 18, 0)
		rl.DrawTextEx(
			tiny5_font,
			"Sold out",
			{
				math.round(origin.x + (COLUMN_WIDTH - purchase_size.x) / 2),
				origin.y + COLUMN_HEIGHT + 1,
			},
			18,
			0,
			COLOR_DUST_PURPLE,
		)
	} else {
		purchase_size := rl.MeasureTextEx(tiny5_font, "Purchase", 18, 0)
		purchase_color := COLOR_DUST_PURPLE
		if is_hovering {
			purchase_color = COLOR_ROSE
		}

		rl.DrawTextEx(
			tiny5_font,
			"Purchase",
			{
				math.round(origin.x + (COLUMN_WIDTH - purchase_size.x) / 2),
				origin.y + COLUMN_HEIGHT + 1,
			},
			18,
			0,
			purchase_color,
		)
	}
}

draw_market :: proc(game_state: ^GameState) {
	rl.DrawTexture(market_backdrop_texture, 0, 0, rl.WHITE)
	draw_hud(game_state, false)

	for &purchasable, i in game_state.market_state.purchasables {
		origin := rl.Vector2{COLUMN_ORIGIN.x + f32(i * COLUMN_WIDTH + i * GAP), COLUMN_ORIGIN.y}

		switch &p in purchasable {
		case PurchasableCard:
			draw_purchasable_card(
				game_state,
				&p,
				origin,
				i32(i) == game_state.market_state.hovering_purchase_button,
				has_unlockable(game_state, p.unlockable),
			)
		case PurchasableUpgrade:
			draw_purchasable_upgrade(
				game_state,
				&p,
				origin,
				i32(i) == game_state.market_state.hovering_purchase_button,
				has_unlockable(game_state, p.unlockable),
			)
		}
	}

	// if game_state.gameplay_state.is_transitioning {
	// 	if game_state.gameplay_state.transition_t < 0.5 {
	// 		alpha := map_range(game_state.gameplay_state.transition_t, 0, 0.5, 0, 255)

	// 		// rl.DrawRectangle(70, 23, 376, 232, rl.Color{0, 0, 0, u8(alpha)})
	// 		rl.DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT, rl.Color{0, 0, 0, u8(alpha)})
	// 	} else {
	// 		alpha := map_range(game_state.gameplay_state.transition_t, 0.5, 1, 255, 0)
	// 		rl.DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT, rl.Color{0, 0, 0, u8(alpha)})
	// 	}
	// }

	// TODO: Fix the transition
	// if game_state.market_state.transitioning_state != .DISABLED {
	// 	rl.DrawRectangleRec(
	// 		{0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT},
	// 		{0, 0, 0, u8(255 * game_state.market_state.transition_t)},
	// 	)
	// }
}

buy_purchasable_card :: proc(game_state: ^GameState, price: i32, unlockable: Unlockable) {
	if game_state.progress.echo_shards < price {
		log.infof("Not enough echo shards")
		return
	}

	game_state.progress.echo_shards -= price
	give_unlockable(game_state, unlockable)
}

buy_purchasable :: proc(game_state: ^GameState, purchasable: ^Purchasable) {
	switch &p in purchasable {
	case PurchasableCard:
		buy_purchasable_card(game_state, p.price, p.unlockable)
	case PurchasableUpgrade:
		buy_purchasable_card(game_state, p.price, p.unlockable)
	}
}

update_market :: proc(dt: f32, game_state: ^GameState) {
	market_state := &game_state.market_state

	mouse_x := get_mouse_x()
	mouse_y := get_mouse_y()

	market_state.hovering_purchase_button = -1
	for i in 0 ..< 3 {
		origin := rl.Vector2{COLUMN_ORIGIN.x + f32(i * COLUMN_WIDTH + i * GAP), COLUMN_ORIGIN.y}

		if rl.CheckCollisionPointRec(
			{mouse_x, mouse_y},
			{origin.x + 2, origin.y + COLUMN_HEIGHT + 1, COLUMN_WIDTH - 4, 18},
		) {
			market_state.hovering_purchase_button = i32(i)

			if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
				buy_purchasable(game_state, &market_state.purchasables[i])
			}
		}
	}

	if rl.IsKeyPressed(rl.KeyboardKey.ESCAPE) {
		transition_out_of_market(game_state)
	}
}

transition_to_market :: proc(game_state: ^GameState) {
	game_state.is_transitioning = true
	game_state.transition_t = 0
	game_state.next_transition_scene = .MARKET
}

transition_out_of_market :: proc(game_state: ^GameState) {
	game_state.is_transitioning = true
	game_state.transition_t = 0
	game_state.next_transition_scene = .GAMEPLAY
}
