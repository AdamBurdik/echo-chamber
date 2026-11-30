package game

import "core:encoding/json"
import "core:fmt"
import "core:log"
import "core:math"
import "core:strconv"
import "core:strings"
import rl "vendor:raylib"

TILE_TEXTURE_COUNT :: 4
TILE_SELECTION_MARGIN_TOP: f32 : 30
TILE_SELECTION_MARGIN_LEFT: f32 : 5
TILE_SELECTION_GAP: i32 : 3

ENEMY_MARGIN_TOP: f32 : 100

SPECIAL_MARGIN_TOP: f32 : 220
SPECIAL_BUTTON_WIDTH: f32 : 90
SPECIAL_BUTTON_HEIGHT: f32 : 20

SpecialTool :: enum {
	None,
	Entrance,
	Exit,
}

SPECIAL_TOOLS :: [2]SpecialTool{.Entrance, .Exit}

PromptKind :: enum {
	None,
	Entrance,
	Exit,
	Enemy,
	Saving,
}

PromptField :: struct {
	label: string,
	buf:   [64]u8,
	len:   int,
}

Prompt :: struct {
	active:         bool,
	kind:           PromptKind,
	coord:          Coord,
	fields:         [2]PromptField,
	count:          int,
	current:        int,
	with_direction: bool,
	deletable:      bool,
	enemy_type:     EnemyType,
	direction:      CardinalDirection,
}

LevelEditorState :: struct {
	is_placing_tiles:        bool,
	hovering_tile_selection: i32,
	selected_tile:           i32,
	tiles:                   map[Coord]Tile,

	// Enemies
	is_placing_enemies:      bool,
	hovering_enemy:          i32,
	selected_enemy:          i32,
	enemy_direction:         CardinalDirection,
	entities:                map[Coord]LevelEntity,

	// Special
	entrances:               map[Coord]LevelEntrance,
	exits:                   map[Coord]LevelExit,
	special_tool:            SpecialTool,
	prompt:                  Prompt,

	// For moving the camera
	camera_offset:           rl.Vector2,
	is_moving_camera:        bool,
	moving_mouse_pos:        rl.Vector2,
	is_saving_level:         bool,
}

load_level :: proc(state: ^LevelEditorState, path: string) {
	data, ok := read_entire_file(path, context.temp_allocator)
	if !ok {
		log.errorf("Failed to read level file: %s", path)
		return
	}

	level: Level
	err := json.unmarshal(data, &level)
	if err != nil {
		log.panicf("Failed to parse level data: %v", err)
	}

	clear(&state.tiles)
	clear(&state.entities)
	clear(&state.entrances)
	clear(&state.exits)

	for tile in level.tiles {
		state.tiles[tile.coord] = Tile{tile.type}
	}
	for entity in level.entities {
		state.entities[entity.coord] = entity
	}
	for entrance in level.entrances {
		state.entrances[entrance.coord] = entrance
	}
	for exit in level.exits {
		state.exits[exit.coord] = exit
	}

	state.camera_offset = {}
}

clear_selection :: proc(state: ^LevelEditorState) {
	state.selected_tile = -1
	state.is_placing_tiles = false
	state.is_placing_enemies = false
	state.special_tool = .None
}

special_button_rect :: proc(i: int) -> rl.Rectangle {
	return {
		TILE_SELECTION_MARGIN_LEFT,
		SPECIAL_MARGIN_TOP + f32(i) * (SPECIAL_BUTTON_HEIGHT + f32(TILE_SELECTION_GAP)),
		SPECIAL_BUTTON_WIDTH,
		SPECIAL_BUTTON_HEIGHT,
	}
}

special_tool_name :: proc(tool: SpecialTool) -> cstring {
	switch tool {
	case .Entrance:
		return "Entrance"
	case .Exit:
		return "Exit"
	case .None:
		return ""
	}
	return ""
}

enemy_cell_pos :: proc(i: int) -> rl.Vector2 {
	x := i32(i % 5)
	y := i32(i / 5)
	return {
		f32(x * TILE_SIZE + x * TILE_SELECTION_GAP) + TILE_SELECTION_MARGIN_LEFT,
		ENEMY_MARGIN_TOP + f32(y * TILE_SIZE + y * TILE_SELECTION_GAP),
	}
}

enemy_preview_texture :: proc(i: int) -> rl.Texture {
	enemy := Enemy {
		type = EnemyType(i),
	}
	return get_enemy_texture(&enemy)
}

field_text :: proc(field: ^PromptField) -> string {
	return string(field.buf[:field.len])
}

set_field :: proc(field: ^PromptField, value: i32) {
	text := fmt.bprintf(field.buf[:], "%d", value)
	field.len = len(text)
}

parse_field :: proc(field: ^PromptField) -> i32 {
	value, ok := strconv.parse_int(field_text(field), 10)
	if !ok {
		return 1
	}
	return i32(value)
}

set_labels :: proc(p: ^Prompt, labels: ..string) {
	p.count = len(labels)
	for label, i in labels {
		p.fields[i].label = label
	}
}

open_prompt :: proc(state: ^LevelEditorState, kind: PromptKind, coord := Coord{}) {
	p := &state.prompt
	p^ = {
		active    = true,
		kind      = kind,
		coord     = coord,
		direction = state.enemy_direction,
	}

	switch kind {
	case .Entrance:
		set_labels(p, "Entrance id")
	case .Exit:
		set_labels(p, "Next level id", "Entrance id")
	case .Enemy:
		set_labels(p, "Health", "Max health")
		p.with_direction = true
		p.enemy_type = EnemyType(state.selected_enemy)
	case .Saving:
		set_labels(p, "Level name")
	case .None:
	}

	// drop the key that opened the prompt (ctrl+S would type an "s")
	for rl.GetCharPressed() != 0 {}
}

open_edit_prompt :: proc(state: ^LevelEditorState, entity: LevelEntity) {
	open_prompt(state, .Enemy, entity.coord)

	p := &state.prompt
	p.deletable = true
	p.enemy_type = entity.type
	p.direction = entity.direction
	set_field(&p.fields[0], entity.health)
	set_field(&p.fields[1], entity.max_health)
}

placement_prompt :: proc(state: ^LevelEditorState) -> PromptKind {
	if state.is_placing_enemies {
		return .Enemy
	}
	switch state.special_tool {
	case .Entrance:
		return .Entrance
	case .Exit:
		return .Exit
	case .None:
	}
	return .None
}

submit_prompt :: proc(state: ^LevelEditorState) {
	p := &state.prompt

	switch p.kind {
	case .Entrance:
		state.entrances[p.coord] = LevelEntrance {
			id    = strings.clone(field_text(&p.fields[0])),
			coord = p.coord,
		}
	case .Exit:
		state.exits[p.coord] = LevelExit {
			coord       = p.coord,
			next_level  = strings.clone(field_text(&p.fields[0])),
			entrance_id = strings.clone(field_text(&p.fields[1])),
		}
	case .Enemy:
		max_health := parse_field(&p.fields[1])
		state.entities[p.coord] = LevelEntity {
			coord      = p.coord,
			type       = p.enemy_type,
			health     = min(parse_field(&p.fields[0]), max_health),
			max_health = max_health,
			direction  = p.direction,
		}
		state.enemy_direction = p.direction
	case .Saving:
		save_level(state, field_text(&p.fields[0]))
	case .None:
	}

	p.active = false
}

delete_prompt_target :: proc(state: ^LevelEditorState) {
	p := &state.prompt

	switch p.kind {
	case .Entrance:
		delete_key(&state.entrances, p.coord)
	case .Exit:
		delete_key(&state.exits, p.coord)
	case .Enemy:
		delete_key(&state.entities, p.coord)
	case .Saving, .None:
	}

	p.active = false
}

prompt_box :: proc(p: ^Prompt) -> rl.Rectangle {
	height := f32(p.count) * 26 + 10
	if p.with_direction {
		height += 26
	}
	if p.deletable {
		height += 22
	}
	return {VIRTUAL_WIDTH / 2 - 100, VIRTUAL_HEIGHT / 2 - height / 2, 200, height}
}

direction_rect :: proc(p: ^Prompt, i: int) -> rl.Rectangle {
	box := prompt_box(p)
	n := len(CardinalDirection)
	width := (box.width - 12 - f32(n - 1) * 2) / f32(n)
	return {box.x + 6 + f32(i) * (width + 2), box.y + 6 + f32(p.count) * 26 + 12, width, 14}
}

delete_rect :: proc(p: ^Prompt) -> rl.Rectangle {
	box := prompt_box(p)
	return {box.x + 6, box.y + box.height - 20, 60, 16}
}

update_prompt :: proc(state: ^LevelEditorState) {
	p := &state.prompt
	field := &p.fields[p.current]

	if rl.IsKeyPressed(rl.KeyboardKey.ESCAPE) {
		p.active = false
		return
	}

	if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
		mouse := rl.Vector2{get_mouse_x(), get_mouse_y()}

		if p.with_direction {
			for i in 0 ..< len(CardinalDirection) {
				if rl.CheckCollisionPointRec(mouse, direction_rect(p, i)) {
					p.direction = CardinalDirection(i)
				}
			}
		}

		if p.deletable && rl.CheckCollisionPointRec(mouse, delete_rect(p)) {
			delete_prompt_target(state)
			return
		}
	}

	for {
		ch := rl.GetCharPressed()
		if ch == 0 {
			break
		}
		if ch >= 32 && ch < 127 && field.len < len(field.buf) {
			field.buf[field.len] = u8(ch)
			field.len += 1
		}
	}

	if rl.IsKeyPressed(rl.KeyboardKey.BACKSPACE) ||
	   rl.IsKeyPressedRepeat(rl.KeyboardKey.BACKSPACE) {
		if field.len > 0 {
			field.len -= 1
		}
	}

	if rl.IsKeyPressed(rl.KeyboardKey.ENTER) {
		p.current += 1
		if p.current >= p.count {
			submit_prompt(state)
		}
	}
}

prompt_ui :: proc(p: ^Prompt) {
	rl.DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT, rl.Fade(rl.BLACK, 0.5))

	box := prompt_box(p)
	rl.DrawRectangleRec(box, rl.DARKGRAY)
	rl.DrawRectangleLinesEx(box, 1, rl.WHITE)

	mouse := rl.Vector2{get_mouse_x(), get_mouse_y()}

	for i in 0 ..< p.count {
		field := &p.fields[i]
		x := i32(box.x) + 6
		y := i32(box.y) + 6 + i32(i) * 26

		label := strings.clone_to_cstring(field.label, allocator = context.temp_allocator)
		text := strings.clone_to_cstring(field_text(field), allocator = context.temp_allocator)

		rl.DrawText(label, x, y, 10, rl.LIGHTGRAY)
		rl.DrawText(text, x, y + 11, 10, rl.WHITE)

		if i == p.current && i32(rl.GetTime() * 2) % 2 == 0 {
			rl.DrawRectangle(x + rl.MeasureText(text, 10) + 1, y + 11, 1, 10, rl.WHITE)
		}
	}

	if p.with_direction {
		rl.DrawText(
			"Direction",
			i32(box.x) + 6,
			i32(box.y) + 6 + i32(p.count) * 26,
			10,
			rl.LIGHTGRAY,
		)
		for i in 0 ..< len(CardinalDirection) {
			rect := direction_rect(p, i)
			name := fmt.ctprintf("%v", CardinalDirection(i))

			rl.DrawRectangleRec(rect, rl.GRAY)
			rl.DrawText(
				name,
				i32(rect.x + rect.width / 2) - rl.MeasureText(name, 8) / 2,
				i32(rect.y) + 3,
				8,
				rl.WHITE,
			)

			if rl.CheckCollisionPointRec(mouse, rect) {
				rl.DrawRectangleLinesEx(rect, 1, rl.ORANGE)
			}
			if p.direction == CardinalDirection(i) {
				rl.DrawRectangleLinesEx(rect, 1, rl.RED)
			}
		}
	}

	if p.deletable {
		rect := delete_rect(p)
		rl.DrawRectangleRec(rect, rl.MAROON)
		rl.DrawText("Delete", i32(rect.x) + 12, i32(rect.y) + 4, 8, rl.WHITE)
		if rl.CheckCollisionPointRec(mouse, rect) {
			rl.DrawRectangleLinesEx(rect, 1, rl.ORANGE)
		}
	}
}

update_level_editor :: proc(state: ^LevelEditorState) {
	if state.prompt.active {
		update_prompt(state)
		return
	}

	mouse_x := get_mouse_x()
	mouse_y := get_mouse_y()

	state.hovering_tile_selection = -1
	state.hovering_enemy = -1

	if rl.IsKeyDown(rl.KeyboardKey.LEFT_CONTROL) {
		if rl.IsKeyPressed(rl.KeyboardKey.D) {
			clear_selection(state)
		}

		if rl.IsKeyPressed(rl.KeyboardKey.S) {
			open_prompt(state, .Saving)
		}
	}

	// Camera movement
	if rl.IsMouseButtonPressed(rl.MouseButton.MIDDLE) {
		state.moving_mouse_pos = {mouse_x, mouse_y}
		state.is_moving_camera = true
	}
	if rl.IsMouseButtonReleased(rl.MouseButton.MIDDLE) {
		state.is_moving_camera = false
	}

	if state.is_moving_camera {
		delta_x := mouse_x - state.moving_mouse_pos.x
		delta_y := mouse_y - state.moving_mouse_pos.y
		state.camera_offset.x += delta_x
		state.camera_offset.y += delta_y
		state.moving_mouse_pos = {mouse_x, mouse_y}
	}

	grid_x := i32(math.floor((mouse_x - state.camera_offset.x) / f32(TILE_SIZE)))
	grid_y := i32(math.floor((mouse_y - state.camera_offset.y) / f32(TILE_SIZE)))
	coord := Coord{grid_x, grid_y}

	if mouse_x > 100 {
		if state.is_placing_tiles && rl.IsMouseButtonDown(rl.MouseButton.LEFT) {
			state.tiles[coord] = Tile{state.selected_tile}
		}

		kind := placement_prompt(state)
		if kind != .None && rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
			open_prompt(state, kind, coord)
			return
		}

		// needs_prompt := state.is_placing_enemies || state.special_tool != .None
		// if needs_prompt && rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
		// 	open_prompt(state, coord)
		// 	return
		// }

		if state.is_placing_enemies && rl.IsMouseButtonPressed(rl.MouseButton.RIGHT) {
			if entity, ok := state.entities[coord]; ok {
				open_edit_prompt(state, entity)
				return
			}
		}

		if rl.IsMouseButtonDown(rl.MouseButton.RIGHT) {
			if state.is_placing_tiles {
				delete_key(&state.tiles, coord)
			}
			if state.special_tool != .None {
				delete_key(&state.entrances, coord)
				delete_key(&state.exits, coord)
			}
		}
	}

	// Sidebar tiles
	i: i32 = 0
	for y: i32 = 0; y < 5; y += 1 {
		for x: i32 = 0; x < 5; x += 1 {
			if i > TILE_TEXTURE_COUNT {
				break
			}

			texture := get_tile_texture(i)
			x_pos := f32(x * TILE_SIZE + x * TILE_SELECTION_GAP) + TILE_SELECTION_MARGIN_LEFT
			y_pos := f32(y * TILE_SIZE + y * TILE_SELECTION_GAP) + TILE_SELECTION_MARGIN_TOP

			if rl.CheckCollisionPointRec(
				{mouse_x, mouse_y},
				{x_pos, y_pos, f32(texture.width), f32(texture.height)},
			) {
				state.hovering_tile_selection = i
				if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
					clear_selection(state)
					state.selected_tile = i
					state.is_placing_tiles = true
				}
			}

			i += 1
		}
	}

	// Sidebar enemies
	for i in 0 ..< len(EnemyType) {
		texture := enemy_preview_texture(i)
		pos := enemy_cell_pos(i)

		if rl.CheckCollisionPointRec(
			{mouse_x, mouse_y},
			{pos.x, pos.y, f32(texture.width), f32(texture.height)},
		) {
			state.hovering_enemy = i32(i)
			if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
				clear_selection(state)
				state.selected_enemy = i32(i)
				state.is_placing_enemies = true
			}
		}
	}

	// Sidebar special
	for tool, idx in SPECIAL_TOOLS {
		if rl.CheckCollisionPointRec({mouse_x, mouse_y}, special_button_rect(idx)) {
			if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
				clear_selection(state)
				state.special_tool = tool
			}
		}
	}
}

draw_special_tile :: proc(coord: Coord, offset: rl.Vector2, label: string, color: rl.Color) {
	x := coord.x * TILE_SIZE + i32(offset.x)
	y := coord.y * TILE_SIZE + i32(offset.y)

	rl.DrawRectangle(x, y, TILE_SIZE, TILE_SIZE, rl.Fade(color, 0.5))
	rl.DrawRectangleLines(x, y, TILE_SIZE, TILE_SIZE, color)
	rl.DrawText(strings.clone_to_cstring(label, allocator = context.temp_allocator), x + 2, y + 2, 8, rl.WHITE)
}

draw_level_editor :: proc(state: ^LevelEditorState) {
	for coord, tile in state.tiles {
		texture := get_tile_texture(tile.tile_id)

		rl.DrawTextureEx(
			texture,
			{
				f32(coord.x * TILE_SIZE) + state.camera_offset.x,
				f32(coord.y * TILE_SIZE) + state.camera_offset.y,
			},
			0,
			1,
			rl.WHITE,
		)
	}

	for coord, entrance in state.entrances {
		draw_special_tile(coord, state.camera_offset, entrance.id, rl.GREEN)
	}
	for coord, exit in state.exits {
		draw_special_tile(coord, state.camera_offset, exit.next_level, rl.SKYBLUE)
	}

	for coord, entity in state.entities {
		enemy := Enemy {
			type      = entity.type,
			direction = entity.direction,
		}
		texture := get_enemy_texture(&enemy)
		pos := rl.Vector2 {
			f32(coord.x * TILE_SIZE + (TILE_SIZE - texture.width) / 2) + state.camera_offset.x,
			f32(coord.y * TILE_SIZE + (TILE_SIZE - texture.height) / 2) + state.camera_offset.y,
		}
		rl.DrawTextureEx(texture, pos, 0, 1, rl.WHITE)
	}

	// Side panel
	rl.DrawRectangle(0, 0, 100, VIRTUAL_HEIGHT, rl.GRAY)

	i: i32 = 0
	for y: i32 = 0; y < 5; y += 1 {
		for x: i32 = 0; x < 5; x += 1 {
			if i > TILE_TEXTURE_COUNT {
				break
			}
			texture := get_tile_texture(i)
			x := f32(x * TILE_SIZE + x * TILE_SELECTION_GAP) + TILE_SELECTION_MARGIN_LEFT
			y := f32(y * TILE_SIZE + y * TILE_SELECTION_GAP) + TILE_SELECTION_MARGIN_TOP

			rl.DrawTextureEx(texture, {x, y}, 0, 1, rl.WHITE)
			if state.hovering_tile_selection == i {
				rl.DrawRectangleLinesEx(
					{x, y, f32(texture.width), f32(texture.height)},
					1,
					rl.ORANGE,
				)
			}
			if state.selected_tile == i {
				rl.DrawRectangleLinesEx({x, y, f32(texture.width), f32(texture.height)}, 1, rl.RED)
			}

			i += 1
		}
	}

	rl.DrawText(
		"Enemies",
		i32(TILE_SELECTION_MARGIN_LEFT),
		i32(ENEMY_MARGIN_TOP) - 14,
		10,
		rl.WHITE,
	)
	for i in 0 ..< len(EnemyType) {
		texture := enemy_preview_texture(i)
		pos := enemy_cell_pos(i)
		rect := rl.Rectangle{pos.x, pos.y, f32(texture.width), f32(texture.height)}

		rl.DrawTextureEx(texture, pos, 0, 1, rl.WHITE)
		if state.hovering_enemy == i32(i) {
			rl.DrawRectangleLinesEx(rect, 1, rl.ORANGE)
		}
		if state.is_placing_enemies && state.selected_enemy == i32(i) {
			rl.DrawRectangleLinesEx(rect, 1, rl.RED)
		}
	}

	rl.DrawText(
		"Special",
		i32(TILE_SELECTION_MARGIN_LEFT),
		i32(SPECIAL_MARGIN_TOP) - 14,
		10,
		rl.WHITE,
	)
	mouse := rl.Vector2{get_mouse_x(), get_mouse_y()}
	for tool, idx in SPECIAL_TOOLS {
		rect := special_button_rect(idx)
		rl.DrawRectangleRec(rect, rl.DARKGRAY)
		rl.DrawText(special_tool_name(tool), i32(rect.x) + 4, i32(rect.y) + 5, 10, rl.WHITE)

		if rl.CheckCollisionPointRec(mouse, rect) {
			rl.DrawRectangleLinesEx(rect, 1, rl.ORANGE)
		}
		if state.special_tool == tool {
			rl.DrawRectangleLinesEx(rect, 1, rl.RED)
		}
	}

	if state.prompt.active {
		prompt_ui(&state.prompt)
	}
}

map_values :: proc(m: map[Coord]$T) -> []T {
	values := make([]T, len(m), context.temp_allocator)
	i := 0
	for _, value in m {
		values[i] = value
		i += 1
	}
	return values
}

save_level :: proc(state: ^LevelEditorState, id: string) {
	tiles := make([]LevelTile, len(state.tiles), context.temp_allocator)
	i := 0
	for coord, tile in state.tiles {
		tiles[i] = LevelTile{coord, tile.tile_id}
		i += 1
	}

	level := Level {
		id        = id,
		tiles     = tiles,
		exits     = map_values(state.exits),
		entrances = map_values(state.entrances),
		entities  = map_values(state.entities),
	}

	data, err := json.marshal(level, {pretty = true}, context.temp_allocator)
	if err != nil {
		log.errorf("Failed to marshal level: %v", err)
		return
	}

	filename := fmt.tprintf("%s.json", id)
	if !write_entire_file(filename, data) {
		log.errorf("Failed to write level file: %s", filename)
		return
	}
	log.infof("Level %s saved to %s", id, filename)
}
