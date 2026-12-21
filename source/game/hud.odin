package game

import "core:fmt"
import math "core:math"
import "core:strconv"
import "core:strings"
import rl "vendor:raylib"

BEGIN_BUTTON_WIDTH :: 137
BEGIN_BUTTON_HEIGHT :: 14

PLAYER_HEALTH_BAR_ORIGIN :: rl.Vector2{11, 60}
PLAYER_HEALTH_BAR_WIDTH :: 47
PLAYER_HEALTH_BAR_HEIGHT :: 7

PLAYER_XP_BAR_ORIGIN :: rl.Vector2{11, 77}
PLAYER_XP_BAR_WIDTH :: 47
PLAYER_XP_BAR_HEIGHT :: 7

PLAYER_PROFILE_CARD_ORIGIN :: rl.Vector2{10, 32}

begin_button_hovering := false

draw_player_health_bar :: proc(game_state: ^GameState) {
	player := &game_state.player

	heatlh_text := strings.clone_to_cstring(
		fmt.tprintf("%d HP", player.health),
		allocator = context.temp_allocator,
	)

	rl.DrawTextEx(
		tiny5_font,
		heatlh_text,
		{PLAYER_HEALTH_BAR_ORIGIN.x, PLAYER_HEALTH_BAR_ORIGIN.y + 6},
		9,
		0,
		COLOR_RED,
	)

	// 100%         player.max_health
	// x  %         player.current_health
	health_pct := f32(player.health) / f32(player.max_health)
	rl.DrawRectangleRec(
		{
			PLAYER_HEALTH_BAR_ORIGIN.x,
			PLAYER_HEALTH_BAR_ORIGIN.y,
			PLAYER_HEALTH_BAR_WIDTH,
			PLAYER_HEALTH_BAR_HEIGHT,
		},
		COLOR_DEEP_NIGHT,
	)
	rl.DrawRectangleLines(
		i32(PLAYER_HEALTH_BAR_ORIGIN.x),
		i32(PLAYER_HEALTH_BAR_ORIGIN.y),
		i32(PLAYER_HEALTH_BAR_WIDTH),
		PLAYER_HEALTH_BAR_HEIGHT,
		COLOR_TWILIGHT,
	)

	if player.health > 0 {
		rl.DrawRectangleRec(
			{
				PLAYER_HEALTH_BAR_ORIGIN.x,
				PLAYER_HEALTH_BAR_ORIGIN.y,
				PLAYER_HEALTH_BAR_WIDTH * health_pct,
				PLAYER_HEALTH_BAR_HEIGHT,
			},
			COLOR_DARK_RED,
		)
		// Left line
		rl.DrawRectangleLinesEx(
			{PLAYER_HEALTH_BAR_ORIGIN.x, PLAYER_HEALTH_BAR_ORIGIN.y, 1, PLAYER_HEALTH_BAR_HEIGHT},
			1,
			COLOR_RED,
		)
		// Top line
		rl.DrawRectangleLinesEx(
			{
				PLAYER_HEALTH_BAR_ORIGIN.x,
				PLAYER_HEALTH_BAR_ORIGIN.y,
				PLAYER_HEALTH_BAR_WIDTH * health_pct,
				1,
			},
			1,
			COLOR_RED,
		)
		rl.DrawRectangleLinesEx(
			{
				PLAYER_HEALTH_BAR_ORIGIN.x,
				PLAYER_HEALTH_BAR_ORIGIN.y + PLAYER_HEALTH_BAR_HEIGHT - 1,
				PLAYER_HEALTH_BAR_WIDTH * health_pct,
				1,
			},
			1,
			COLOR_RED,
		)
		if player.health >= player.max_health {
			rl.DrawRectangleLinesEx(
				{
					PLAYER_HEALTH_BAR_ORIGIN.x + PLAYER_HEALTH_BAR_WIDTH,
					PLAYER_HEALTH_BAR_ORIGIN.y,
					1,
					PLAYER_HEALTH_BAR_HEIGHT,
				},
				1,
				COLOR_RED,
			)
		}
	}
}

draw_player_xp_bar :: proc(game_state: ^GameState) {
	player := &game_state.player

	xp_text := strings.clone_to_cstring(
		fmt.tprintf("%d XP", player.experience),
		allocator = context.temp_allocator,
	)

	rl.DrawTextEx(
		tiny5_font,
		xp_text,
		{11, PLAYER_XP_BAR_ORIGIN.y + 6},
		9,
		0,
		COLOR_ECHO_HIGHLIGHT,
	)

	rl.DrawTextEx(
		tiny5_font,
		strings.clone_to_cstring(
			fmt.tprintf("%3d", player.xp_level),
			allocator = context.temp_allocator,
		),
		{51, PLAYER_XP_BAR_ORIGIN.y + 6},
		9,
		0,
		COLOR_ECHO_HIGHLIGHT,
	)

	// 100%         player.max_health
	// x  %         player.current_health
	xp_pct := f32(player.experience) / f32(player.required_xp)
	rl.DrawRectangleRec(
		{
			PLAYER_XP_BAR_ORIGIN.x,
			PLAYER_XP_BAR_ORIGIN.y,
			PLAYER_XP_BAR_WIDTH,
			PLAYER_XP_BAR_HEIGHT,
		},
		COLOR_DEEP_NIGHT,
	)
	rl.DrawRectangleLines(
		i32(PLAYER_XP_BAR_ORIGIN.x),
		i32(PLAYER_XP_BAR_ORIGIN.y),
		i32(PLAYER_XP_BAR_WIDTH),
		PLAYER_XP_BAR_HEIGHT,
		COLOR_TWILIGHT,
	)

	if player.experience > 0 {
		rl.DrawRectangleRec(
			{
				PLAYER_XP_BAR_ORIGIN.x,
				PLAYER_XP_BAR_ORIGIN.y,
				PLAYER_XP_BAR_WIDTH * xp_pct,
				PLAYER_XP_BAR_HEIGHT,
			},
			COLOR_ECHO_FG,
		)
		// Left line
		rl.DrawRectangleLinesEx(
			{PLAYER_XP_BAR_ORIGIN.x, PLAYER_XP_BAR_ORIGIN.y, 1, PLAYER_XP_BAR_HEIGHT},
			1,
			COLOR_ECHO_HIGHLIGHT,
		)
		// Top line
		rl.DrawRectangleLinesEx(
			{PLAYER_XP_BAR_ORIGIN.x, PLAYER_XP_BAR_ORIGIN.y, PLAYER_XP_BAR_WIDTH * xp_pct, 1},
			1,
			COLOR_ECHO_HIGHLIGHT,
		)
		rl.DrawRectangleLinesEx(
			{
				PLAYER_XP_BAR_ORIGIN.x,
				PLAYER_XP_BAR_ORIGIN.y + PLAYER_XP_BAR_HEIGHT - 1,
				PLAYER_XP_BAR_WIDTH * xp_pct,
				1,
			},
			1,
			COLOR_ECHO_HIGHLIGHT,
		)
		if player.experience >= player.required_xp {
			rl.DrawRectangleLinesEx(
				{
					PLAYER_XP_BAR_ORIGIN.x + PLAYER_XP_BAR_WIDTH,
					PLAYER_XP_BAR_ORIGIN.y,
					1,
					PLAYER_XP_BAR_HEIGHT,
				},
				1,
				COLOR_ECHO_HIGHLIGHT,
			)
		}
	}
}

draw_player_profile_card :: proc(game_state: ^GameState) {
	rl.DrawTextEx(
		tiny5_font,
		"alice",
		{PLAYER_PROFILE_CARD_ORIGIN.x + 18, PLAYER_PROFILE_CARD_ORIGIN.y},
		9,
		0,
		COLOR_ROSE,
	)

	buf: [32]u8
	text := strconv.write_int(buf[:], i64(game_state.progress.echo_shards), 10)
	text_raw := strings.clone_to_cstring(text, context.temp_allocator)

	text_size := rl.MeasureTextEx(tiny5_font, text_raw, 9, 0)

	rl.DrawTextEx(
		tiny5_font,
		text_raw,
		{PLAYER_PROFILE_CARD_ORIGIN.x + 18, PLAYER_PROFILE_CARD_ORIGIN.y + 8},
		9,
		0,
		COLOR_ECHO_BG,
	)

	rl.DrawTextureEx(
		echo_shards_icon_texture,
		{PLAYER_PROFILE_CARD_ORIGIN.x + 19 + text_size.x, PLAYER_PROFILE_CARD_ORIGIN.y + 10},
		0,
		1,
		COLOR_ECHO_BG,
	)
}

draw_hud :: proc(game_state: ^GameState, draw_queue: bool = true) {
	player := &game_state.player

	// Draw begin button
	begin_button_x := ACTION_QUEUE_ORIGIN.x + 8
	begin_button_y := ACTION_QUEUE_ORIGIN.y + ACTION_QUEUE_HEIGHT + 1

	text_size := rl.MeasureTextEx(tiny5_font, "<< BEGIN RUN >>", 18, 0)

	text_color := COLOR_DUST_PURPLE
	if begin_button_hovering {
		text_color = COLOR_ROSE
	}

	if draw_queue {
		rl.DrawTextEx(
			tiny5_font,
			"<< BEGIN RUN >>",
			{
				// Again... rounding cause the text is wierd when doing using factions idk
				begin_button_x + math.round((BEGIN_BUTTON_WIDTH - text_size.x) / 2),
				begin_button_y + (math.round(BEGIN_BUTTON_HEIGHT - text_size.y) / 2),
			},
			18,
			0,
			text_color,
		)

		// Overlay rectangle when it should be blocked
		if is_simulation_running {
			rl.DrawRectangle(
				i32(begin_button_x),
				i32(begin_button_y),
				BEGIN_BUTTON_WIDTH,
				BEGIN_BUTTON_HEIGHT,
				COLOR_BLOCKED_OVERLAY,
			)
		}

		// Stack title
		text_size = rl.MeasureTextEx(tiny5_font, "Stack", 18, 0)

		rl.DrawTextEx(
			tiny5_font,
			"Stack",
			{
				ACTION_QUEUE_ORIGIN.x + math.round((ACTION_QUEUE_WIDTH - text_size.x) / 2),
				ACTION_QUEUE_ORIGIN.y - text_size.y + 1,
			},
			18,
			1,
			COLOR_CHARTREUSE,
		)

		// Echo title
		text_size = rl.MeasureTextEx(tiny5_font, "Echo", 18, 0)

		rl.DrawTextEx(
			tiny5_font,
			"Echo",
			{
				ECHO_QUEUE_ORIGIN.x + math.round((ECHO_QUEUE_WIDTH - text_size.x) / 2),
				ECHO_QUEUE_ORIGIN.y - text_size.y + 1,
			},
			18,
			1,
			COLOR_CHARTREUSE,
		)
	}

	draw_player_health_bar(game_state)
	draw_player_xp_bar(game_state)
	draw_player_profile_card(game_state)
}

update_hud :: proc(game_state: ^GameState) {
	mouse_x := get_mouse_x()
	mouse_y := get_mouse_y()

	begin_button_x := ACTION_QUEUE_ORIGIN.x
	begin_button_y := ACTION_QUEUE_ORIGIN.y + ACTION_QUEUE_HEIGHT + 4

	if !is_simulation_running &&
	   rl.CheckCollisionPointRec(
		   {mouse_x, mouse_y},
		   {begin_button_x, begin_button_y, BEGIN_BUTTON_WIDTH, BEGIN_BUTTON_HEIGHT},
	   ) {
		begin_button_hovering = true

		if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
			run_simulation(game_state)

			if is_tutorial_active(game_state) && get_tutorial_state(game_state) == .SELECT_MULTIPLE_CARDS {
				next_tutorial_state(game_state)
			}
		}
	} else {
		begin_button_hovering = false
	}
}
