package game

import "core:log"
import "core:math"
import random "core:math/rand"
import "core:strings"
import rl "vendor:raylib"

CRYSTAL_OPENING_MODAL_WIDTH :: 130
CRYSTAL_OPENING_MODAL_HEIGHT :: 72

CRYSTAL_OPENING_DURATION :: 2.5
CRYSTAL_OPENING_TRANSITION_DURATION :: 0.5

CRYSTAL_FLASH_IN_END :: 0.15
CRYSTAL_FLASH_HOLD_END :: 0.25

CRYSTAL_REVEAL_POP_DURATION :: 0.15
CRYSTAL_MONEY_COUNT_DURATION :: 0.45

SPARK_HORIZONTAL_RADIUS :: 25
SPARK_VERTICAL_RADIUS :: 10
SPARK_DURATION :: 0.45

SPARK_COOLDOWN_MIN :: 0.25
SPARK_COOLDOWN_MAX :: 0.5
MAX_SPARKS :: 6

Spark :: struct {
	active: bool,
	t:      f32,
	pos:    rl.Vector2,
	type:   i32,
}

MoneyReward :: struct {
	amount: i32,
}

UnlockableReward :: struct {
	unlockable: Unlockable,
}

Reward :: union {
	MoneyReward,
	UnlockableReward,
}

get_crystal_claim_button_rect :: proc() -> rl.Rectangle {
	x := f32(VIRTUAL_WIDTH - CRYSTAL_OPENING_MODAL_WIDTH) / 2
	y := f32(VIRTUAL_HEIGHT - CRYSTAL_OPENING_MODAL_HEIGHT) / 2
	return {x + 39, y + 60, 52, 9}
}

claim_crystal_reward :: proc(state: ^GameState) {
	switch r in state.gameplay_state.crystal_opening_reward {
	case MoneyReward:
		give_echo_shards(state, r.amount)
		save_game_progress(state)
	case UnlockableReward:
		give_unlockable(state, r.unlockable)
	}

	state.gameplay_state.is_crystal_opening = false
}

draw_crystal_opening_reward :: proc(state: ^GameState) {
	x := f32(VIRTUAL_WIDTH - CRYSTAL_OPENING_MODAL_WIDTH) / 2
	y := f32(VIRTUAL_HEIGHT - CRYSTAL_OPENING_MODAL_HEIGHT) / 2
	center_x := x + f32(CRYSTAL_OPENING_MODAL_WIDTH) / 2
	center_y := y + f32(CRYSTAL_OPENING_MODAL_HEIGHT) / 2

	reveal_start: f32 =
		CRYSTAL_OPENING_DURATION + CRYSTAL_OPENING_TRANSITION_DURATION * CRYSTAL_FLASH_IN_END
	reveal_elapsed: f32 = max(f32(0), state.gameplay_state.crystal_opening_timer - reveal_start)

	pop_t: f32 = clamp(reveal_elapsed / CRYSTAL_REVEAL_POP_DURATION, 0, 1)
	inv_pop: f32 = 1.0 - pop_t
	pop_offset_y: f32 = math.round(inv_pop * inv_pop * 3.0)

	title_size: f32 = 18
	body_size: f32 = 9
	spacing: f32 = 1

	switch r in state.gameplay_state.crystal_opening_reward {
	case MoneyReward:
		title: cstring = "ECHO SHARDS"
		title_w := rl.MeasureTextEx(tiny5_font, title, body_size, spacing).x
		rl.DrawTextEx(
			tiny5_font,
			title,
			{math.round(center_x - title_w / 2), center_y - 16 + pop_offset_y},
			body_size,
			spacing,
			COLOR_ECHO_HIGHLIGHT,
		)

		count_t: f32 = clamp(reveal_elapsed / CRYSTAL_MONEY_COUNT_DURATION, 0, 1)
		inv_count: f32 = 1.0 - count_t
		eased_count: f32 = 1.0 - inv_count * inv_count * inv_count
		display_amount := i32(math.round(f32(r.amount) * eased_count))

		amount_text := rl.TextFormat("+%d", display_amount)
		amount_size := rl.MeasureTextEx(tiny5_font, amount_text, title_size, spacing)
		icon := echo_shards_double_icon_texture
		gap: f32 = 2
		total_w := amount_size.x + gap + f32(icon.width)
		start_x := math.round(center_x - total_w / 2)
		text_y: f32 = center_y - 4 + pop_offset_y

		rl.DrawTextEx(
			tiny5_font,
			amount_text,
			{start_x, text_y},
			title_size,
			spacing,
			COLOR_ECHO_BG,
		)
		rl.DrawTextureEx(
			icon,
			{
				start_x + amount_size.x + gap,
				math.round(text_y + (amount_size.y - f32(icon.height)) / 2),
			},
			0,
			1,
			COLOR_ECHO_BG,
		)

	case UnlockableReward:
		info := PURCHASABLE_INFO[r.unlockable]

		title_cstr := strings.clone_to_cstring(info.title, context.temp_allocator)
		title_w := rl.MeasureTextEx(tiny5_font, title_cstr, title_size, spacing).x
		rl.DrawTextEx(
			tiny5_font,
			title_cstr,
			{math.round(center_x - title_w / 2), y + 8 + pop_offset_y},
			title_size,
			spacing,
			COLOR_PEACH,
		)

		line_y: f32 = y + 28 + pop_offset_y
		for line in info.description {
			line_cstr := strings.clone_to_cstring(line, context.temp_allocator)
			line_w := rl.MeasureTextEx(tiny5_font, line_cstr, body_size, spacing).x
			rl.DrawTextEx(
				tiny5_font,
				line_cstr,
				{math.round(center_x - line_w / 2), line_y},
				body_size,
				spacing,
				COLOR_CHARTREUSE,
			)
			line_y += body_size + 2
		}
	}
}

draw_crystal_opening_modal :: proc(state: ^GameState) {
	rl.DrawRectangleRec({0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT}, {0, 0, 0, 150})

	x := f32(VIRTUAL_WIDTH - CRYSTAL_OPENING_MODAL_WIDTH) / 2
	y := f32(VIRTUAL_HEIGHT - CRYSTAL_OPENING_MODAL_HEIGHT) / 2

	rl.DrawRectangleRec(
		{x + 2, y + 2, CRYSTAL_OPENING_MODAL_WIDTH - 4, CRYSTAL_OPENING_MODAL_HEIGHT - 9},
		COLOR_DEEP_NIGHT,
	)

	if !state.gameplay_state.crystal_opening_revealed {
		progress: f32 = clamp(
			state.gameplay_state.crystal_opening_timer / CRYSTAL_OPENING_DURATION,
			0,
			1,
		)

		bob_y: f32 =
			math.sin(state.gameplay_state.crystal_opening_timer * 6.0) * 1.5 * (1.0 - progress)

		shake_mag: f32 = progress * progress * 2.5
		shake_x: f32 = (random.float32() * 2.0 - 1.0) * shake_mag
		shake_y: f32 = (random.float32() * 2.0 - 1.0) * shake_mag

		crystal_x: f32 = math.round(
			x + f32(CRYSTAL_OPENING_MODAL_WIDTH - blue_crystal.width * 2) / 2 + shake_x,
		)
		crystal_y: f32 = math.round(
			y +
			f32(CRYSTAL_OPENING_MODAL_HEIGHT - blue_crystal.height * 2) / 2 -
			5 +
			bob_y +
			shake_y,
		)

		rl.DrawTextureEx(blue_crystal, {crystal_x, crystal_y}, 0, 2, rl.WHITE)

		for spark in state.gameplay_state.sparks {
			if !spark.active {
				continue
			}

			spark_frames: AnimationFrames
			switch spark.type {
			case 1:
				spark_frames = spark1_effect
			case 2:
				spark_frames = spark2_effect
			case 3:
				spark_frames = spark3_effect
			case:
				log.panicf("Unknown spark type: %d", spark.type)
			}

			frame_index := i32(map_range(spark.t, 0, f32(spark_frames.frame_count - 1)))
			frame_index = clamp(frame_index, 0, i32(spark_frames.frame_count - 1))

			texture := spark_frames.frames[frame_index]
			rl.DrawTextureEx(texture, spark.pos, 0, 1, COLOR_CHARTREUSE)
		}
	} else {
		draw_crystal_opening_reward(state)
	}

	transition_t: f32 = state.gameplay_state.crystal_opening_transition_t
	if transition_t > 0 && transition_t < 1 {
		alpha: f32
		if transition_t < CRYSTAL_FLASH_IN_END {
			alpha = map_range(transition_t, 0, CRYSTAL_FLASH_IN_END, 0, 255)
		} else if transition_t < CRYSTAL_FLASH_HOLD_END {
			alpha = 255
		} else {
			fade_t: f32 = map_range(transition_t, CRYSTAL_FLASH_HOLD_END, 1, 0, 1)
			inv_fade: f32 = 1.0 - fade_t
			alpha = inv_fade * inv_fade * 255
		}

		overlay_color := rl.Color {
			COLOR_CHARTREUSE.r,
			COLOR_CHARTREUSE.g,
			COLOR_CHARTREUSE.b,
			u8(clamp(alpha, 0, 255)),
		}
		rl.DrawRectangleRec(
			{x + 2, y + 2, CRYSTAL_OPENING_MODAL_WIDTH - 4, CRYSTAL_OPENING_MODAL_HEIGHT - 9},
			overlay_color,
		)
	}

	rl.DrawTextureEx(crystal_opening_frame_texture, {x, y}, 0, 1, COLOR_SHADOW)

	claim_rect := get_crystal_claim_button_rect()
	rl.DrawRectangleRec(claim_rect, COLOR_DEEP_NIGHT)

	mouse_x := get_mouse_x()
	mouse_y := get_mouse_y()
	is_hovered := rl.CheckCollisionPointRec({mouse_x, mouse_y}, claim_rect)
	text_color := is_hovered ? COLOR_DUST_PURPLE : COLOR_ROSE

	label: cstring = "Claim"
	font_size: f32 = 9
	spacing: f32 = 1
	text_size := rl.MeasureTextEx(tiny5_font, label, font_size, spacing)

	rl.DrawTextEx(
		tiny5_font,
		label,
		{
			math.round(claim_rect.x + (claim_rect.width - text_size.x) / 2),
			math.round(claim_rect.y + (claim_rect.height - text_size.y) / 2),
		},
		font_size,
		spacing,
		text_color,
	)
}

spawn_random_sparks :: proc(state: ^GameState) {
	center_x := f32(VIRTUAL_WIDTH) / 2
	center_y := f32(VIRTUAL_HEIGHT) / 2

	progress: f32 = clamp(
		state.gameplay_state.crystal_opening_timer / CRYSTAL_OPENING_DURATION,
		0,
		1,
	)

	max_burst := i32(math.round(1.0 + progress * f32(MAX_SPARKS - 1)))
	to_spawn := random.int32_range(1, max_burst + 1)
	spawned: i32 = 0

	for &spark in state.gameplay_state.sparks {
		if spark.active {
			continue
		}

		spark = Spark {
			active = true,
			t      = 0,
			pos    = {
				center_x +
				f32(random.int32_range(-SPARK_HORIZONTAL_RADIUS, SPARK_HORIZONTAL_RADIUS)) -
				8,
				center_y +
				f32(random.int32_range(-SPARK_VERTICAL_RADIUS, SPARK_VERTICAL_RADIUS)) -
				8,
			},
			type   = random.int32_range(1, 4),
		}

		spawned += 1
		if spawned >= to_spawn {
			break
		}
	}

	cooldown_scale: f32 = 1.0 - progress * 0.75
	state.gameplay_state.spark_spawn_cooldown =
		random.float32_range(SPARK_COOLDOWN_MIN, SPARK_COOLDOWN_MAX) * cooldown_scale
}

update_crystal_opening_modal :: proc(dt: f32, state: ^GameState) {
	state.gameplay_state.crystal_opening_timer += dt

	// Update active sparks
	for &spark in state.gameplay_state.sparks {
		if !spark.active {
			continue
		}

		spark.t += dt / SPARK_DURATION
		if spark.t >= 1 {
			spark.active = false
		}
	}

	state.gameplay_state.spark_spawn_cooldown -= dt
	if state.gameplay_state.spark_spawn_cooldown <= 0 &&
	   state.gameplay_state.crystal_opening_timer < CRYSTAL_OPENING_DURATION {
		spawn_random_sparks(state)
	}

	if state.gameplay_state.crystal_opening_timer >= CRYSTAL_OPENING_DURATION &&
	   state.gameplay_state.crystal_opening_transition_t < 1 {
		state.gameplay_state.crystal_opening_transition_t +=
			dt / CRYSTAL_OPENING_TRANSITION_DURATION

		if state.gameplay_state.crystal_opening_transition_t >= CRYSTAL_FLASH_IN_END &&
		   !state.gameplay_state.crystal_opening_revealed {
			state.gameplay_state.crystal_opening_revealed = true
		}

		if state.gameplay_state.crystal_opening_transition_t >= 1 {
			state.gameplay_state.crystal_opening_transition_t = 1
		}
	}

	claim_rect := get_crystal_claim_button_rect()
	if rl.CheckCollisionPointRec({get_mouse_x(), get_mouse_y()}, claim_rect) &&
	   rl.IsMouseButtonReleased(.LEFT) {
		claim_crystal_reward(state)
		return
	}
}

get_max_money_reward :: proc(state: ^GameState) -> i32 {
	// TODO: Scale threat level
	// y = a * x^p
	// a = 10
	// p = .58
	return i32(10 * math.pow_f32(f32(state.gameplay_state.threat_budget), 0.58))
}

generate_random_reward :: proc(state: ^GameState) -> Reward {
	available: [dynamic]Unlockable
	defer delete(available)

	for u in Unlockable {
		if u == .NONE {
			continue
		}
		if !has_unlockable(state, u) && can_obtain_unlockable(state, u) {
			append(&available, u)
		}
	}

	give_unlockable_reward := len(available) > 0 && random.int32_range(0, 2) == 0

	if give_unlockable_reward {
		idx := random.int32_range(0, i32(len(available)))
		return UnlockableReward{unlockable = available[idx]}
	}

	max_money := get_max_money_reward(state)
	return MoneyReward{amount = random.int32_range(1, max_money + 1)}
}
