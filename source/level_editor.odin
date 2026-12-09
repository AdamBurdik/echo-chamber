package game

import "core:encoding/json"
import "core:fmt"
import "core:log"
import "core:math"
import "core:slice"
import "core:strconv"
import "core:strings"
import rl "vendor:raylib"

TILE_TEXTURE_COUNT :: 5
TILE_SELECTION_MARGIN_TOP: f32 : 30
TILE_SELECTION_MARGIN_LEFT: f32 : 5
TILE_SELECTION_GAP: i32 : 3

ENEMY_MARGIN_TOP: f32 : 100

SPECIAL_MARGIN_TOP: f32 : 150
SPECIAL_BUTTON_WIDTH: f32 : 90
SPECIAL_BUTTON_HEIGHT: f32 : 20

BROWSER_ROWS :: 8
BROWSER_ROW_HEIGHT: f32 : 14

SpecialTool :: enum {
	None,
	Entrance,
	Exit,
	Trigger,
	Spawn,
}

SPECIAL_TOOLS :: [4]SpecialTool{.Entrance, .Exit, .Trigger, .Spawn}

// Value stored in next_level / entrance_id for generated exits
GENERATED_ID :: "-1"

TRIGGER_BUTTON_INDEX :: 2
TRIGGER_MENU_WIDTH: f32 : 120
TRIGGER_ROW_HEIGHT: f32 : 20

PromptKind :: enum {
	None,
	Entrance,
	Exit,
	Enemy,
	Saving,
	Spawn,
	Triggers,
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
	fields:         [3]PromptField,
	count:          int,
	current:        int,
	with_direction: bool,
	with_mode:      bool,
	with_toggle:    bool,
	toggle:         bool,
	generated:      bool,
	with_picker:    bool,
	enemy_picks:    [EnemyType]bool,
	deletable:      bool,
	enemy_type:     EnemyType,
	direction:      CardinalDirection,
	trigger_count:  int,
	trigger_slots:  [8]int,
}

LevelBrowser :: struct {
	active: bool,
	scroll: int,
}

LevelEditorState :: struct {
	working_directory:       string,
	current_level:           string,
	cannot_be_generated:     bool, // inverted so the default (zero value) is "can be generated"
	levels:                  [dynamic]string,
	browser:                 LevelBrowser,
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
	spawns:                  map[Coord]LevelSpawn,
	special_direction:       CardinalDirection,
	special_tool:            SpecialTool,
	prompt:                  Prompt,

	// For moving the camera
	camera_offset:           rl.Vector2,
	is_moving_camera:        bool,
	moving_mouse_pos:        rl.Vector2,
	is_saving_level:         bool,
	wait_mouse_release:      bool,

	// Triggers
	triggers:                [dynamic]LevelTrigger,
	trigger_type:            LevelTriggerType,
	trigger_menu_open:       bool,
}

load_level_to_level_editor :: proc(state: ^LevelEditorState, path: string) -> bool {
	data, ok := read_entire_file(path, context.temp_allocator)
	if !ok {
		log.errorf("Failed to read level file: %s", path)
		return false
	}

	level: Level
	err := json.unmarshal(data, &level)
	if err != nil {
		log.errorf("Failed to parse level data: %v", err)
		return false
	}

	clear_level(state)
	state.cannot_be_generated = !level.can_be_generated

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
	for trigger in level.triggers {
		append(&state.triggers, trigger)
	}
	for spawn in level.spawns {
		state.spawns[spawn.coord] = spawn
	}

	state.camera_offset = {}
	return true
}

level_path :: proc(state: ^LevelEditorState, id: string) -> string {
	if state.working_directory == "" {
		return fmt.tprintf("%s.json", id)
	}
	return fmt.tprintf("%s/%s.json", state.working_directory, id)
}

refresh_levels :: proc(state: ^LevelEditorState) {
	for name in state.levels {
		delete(name)
	}
	clear(&state.levels)

	if state.working_directory == "" {
		return
	}

	dir := strings.clone_to_cstring(state.working_directory, context.temp_allocator)
	files := rl.LoadDirectoryFilesEx(dir, ".json", false)
	defer rl.UnloadDirectoryFiles(files)

	for i in 0 ..< int(files.count) {
		name := rl.GetFileNameWithoutExt(files.paths[i])
		append(&state.levels, strings.clone_from_cstring(name))
	}
	slice.sort(state.levels[:])
}

clear_level :: proc(state: ^LevelEditorState) {
	clear(&state.tiles)
	clear(&state.entities)
	clear(&state.entrances)
	clear(&state.exits)
	clear(&state.spawns)
	clear(&state.triggers)
}

new_level :: proc(state: ^LevelEditorState) {
	clear_level(state)
	delete(state.current_level)
	state.current_level = ""
	state.cannot_be_generated = false
	state.camera_offset = {}
}

open_level :: proc(state: ^LevelEditorState, id: string) {
	if !load_level_to_level_editor(state, level_path(state, id)) {
		return
	}
	delete(state.current_level)
	state.current_level = strings.clone(id)
}

open_browser :: proc(state: ^LevelEditorState) {
	refresh_levels(state)
	state.browser = {
		active = true,
	}
}

clear_selection :: proc(state: ^LevelEditorState) {
	state.selected_tile = -1
	state.is_placing_tiles = false
	state.is_placing_enemies = false
	state.special_tool = .None
	state.trigger_menu_open = false
}

special_button_rect :: proc(i: int) -> rl.Rectangle {
	return {
		TILE_SELECTION_MARGIN_LEFT,
		SPECIAL_MARGIN_TOP + f32(i) * (SPECIAL_BUTTON_HEIGHT + f32(TILE_SELECTION_GAP)),
		SPECIAL_BUTTON_WIDTH,
		SPECIAL_BUTTON_HEIGHT,
	}
}

levels_button_rect :: proc() -> rl.Rectangle {
	return {TILE_SELECTION_MARGIN_LEFT, 245, SPECIAL_BUTTON_WIDTH, SPECIAL_BUTTON_HEIGHT}
}

browser_box :: proc() -> rl.Rectangle {
	return {VIRTUAL_WIDTH / 2 - 110, VIRTUAL_HEIGHT / 2 - 90, 220, 180}
}

browser_row_rect :: proc(i: int) -> rl.Rectangle {
	box := browser_box()
	return {
		box.x + 6,
		box.y + 30 + f32(i) * BROWSER_ROW_HEIGHT,
		box.width - 18,
		BROWSER_ROW_HEIGHT - 1,
	}
}

browser_button_rect :: proc(i: int) -> rl.Rectangle {
	box := browser_box()
	width := (box.width - 12 - 12) / 4
	return {box.x + 6 + f32(i) * (width + 4), box.y + box.height - 24, width, 18}
}

special_tool_name :: proc(tool: SpecialTool) -> cstring {
	switch tool {
	case .Entrance:
		return "Entrance"
	case .Exit:
		return "Exit"
	case .Trigger:
		return "Triggers >"
	case .Spawn:
		return "Spawn"
	case .None:
		return ""
	}
	return ""
}

trigger_menu_rect :: proc() -> rl.Rectangle {
	anchor := special_button_rect(TRIGGER_BUTTON_INDEX)
	height := f32(len(LevelTriggerType)) * (SPECIAL_BUTTON_HEIGHT + f32(TILE_SELECTION_GAP)) + 3
	return {anchor.x + anchor.width + 5, anchor.y, TRIGGER_MENU_WIDTH, height}
}

trigger_menu_item_rect :: proc(i: int) -> rl.Rectangle {
	menu := trigger_menu_rect()
	return {
		menu.x + 3,
		menu.y + 3 + f32(i) * (SPECIAL_BUTTON_HEIGHT + f32(TILE_SELECTION_GAP)),
		menu.width - 6,
		SPECIAL_BUTTON_HEIGHT,
	}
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

set_field :: proc(field: ^PromptField, value: any) {
	text := fmt.bprintf(field.buf[:], "%v", value)
	field.len = len(text)
}

parse_field :: proc(field: ^PromptField) -> i32 {
	value, ok := strconv.parse_int(field_text(field), 10)
	if !ok {
		return 1
	}
	return i32(value)
}

parse_chance :: proc(field: ^PromptField) -> f32 {
	value, ok := strconv.parse_f32(field_text(field))
	if !ok {
		return 1
	}
	return clamp(value, 0, 1)
}

set_labels :: proc(p: ^Prompt, labels: ..string) {
	p.count = len(labels)
	for label, i in labels {
		p.fields[i].label = label
	}
}

trigger_type_name :: proc(type: LevelTriggerType) -> string {
	switch type {
	case .BLOCK_ENEMY:
		return "Block Enemy"
	case .ENTER_BASIC_MARKET:
		return "Enter Basic Market"
	}
	return ""
}

trigger_type_label :: proc(type: LevelTriggerType) -> string {
	switch type {
	case .BLOCK_ENEMY:
		return "Block"
	case .ENTER_BASIC_MARKET:
		return "Market"
	}
	return ""
}

add_trigger :: proc(state: ^LevelEditorState, coord: Coord, type: LevelTriggerType) {
	for trigger in state.triggers {
		if trigger.coord == coord && trigger.type == type {
			return
		}
	}
	append(&state.triggers, LevelTrigger{coord = coord, type = type})
}

refresh_trigger_prompt :: proc(state: ^LevelEditorState) -> bool {
	p := &state.prompt
	p.trigger_count = 0
	for trigger, i in state.triggers {
		if trigger.coord != p.coord || p.trigger_count >= len(p.trigger_slots) {
			continue
		}
		p.trigger_slots[p.trigger_count] = i
		p.trigger_count += 1
	}
	return p.trigger_count > 0
}

open_triggers_prompt :: proc(state: ^LevelEditorState, coord: Coord) {
	open_prompt(state, .Triggers, coord)
	if !refresh_trigger_prompt(state) {
		state.prompt.active = false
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
		p.with_direction = true
		p.direction = state.special_direction
	case .Exit:
		set_labels(p, "Exit id", "Next level id", "Entrance id")
		p.with_direction = true
		p.direction = state.special_direction
		p.with_mode = true
		p.generated = true
	case .Enemy:
		set_labels(p, "Health", "Max health")
		p.with_direction = true
		p.enemy_type = EnemyType(state.selected_enemy)
	case .Saving:
		set_labels(p, "Level name")
	case .Spawn:
		set_labels(p, "Spawn chance (0-1)")
		p.with_picker = true
		set_field(&p.fields[0], 1)
	case .Triggers, .None:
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
	case .Spawn:
		return .Spawn
	case .None, .Trigger:
	}
	return .None
}

submit_prompt :: proc(state: ^LevelEditorState) {
	p := &state.prompt

	switch p.kind {
	case .Entrance:
		state.entrances[p.coord] = LevelEntrance {
			id        = strings.clone(field_text(&p.fields[0])),
			coord     = p.coord,
			direction = p.direction,
		}
		state.special_direction = p.direction
	case .Exit:
		new_exit := LevelExit {
			id        = strings.clone(field_text(&p.fields[0])),
			coord     = p.coord,
			direction = p.direction,
		}
		if p.generated {
			new_exit.next_level = strings.clone(GENERATED_ID)
			new_exit.entrance_id = strings.clone(GENERATED_ID)
		} else {
			new_exit.next_level = strings.clone(field_text(&p.fields[1]))
			new_exit.entrance_id = strings.clone(field_text(&p.fields[2]))
		}
		state.exits[p.coord] = new_exit
		state.special_direction = p.direction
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
	case .Spawn:
		possibilities := make([dynamic]EnemyType)
		for enemy in EnemyType {
			if p.enemy_picks[enemy] {
				append(&possibilities, enemy)
			}
		}
		if len(possibilities) > 0 {
			state.spawns[p.coord] = LevelSpawn {
				coord         = p.coord,
				possibilities = possibilities[:],
				chance        = parse_chance(&p.fields[0]),
			}
		}
	case .Saving:
		state.cannot_be_generated = !p.toggle
		save_level(state, field_text(&p.fields[0]))
	case .Triggers, .None:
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
	case .Saving, .Spawn, .Triggers, .None:
	}

	p.active = false
}

// Number of text fields currently shown (generated exits only have the id field)
prompt_field_count :: proc(p: ^Prompt) -> int {
	if p.with_mode && p.generated {
		return 1
	}
	return p.count
}

// Y offset (relative to the box) where the content below the mode toggle starts
prompt_top :: proc(p: ^Prompt) -> f32 {
	return p.with_mode ? 28 : 6
}

prompt_box :: proc(p: ^Prompt) -> rl.Rectangle {
	if p.kind == .Triggers {
		height := 26 + f32(p.trigger_count) * TRIGGER_ROW_HEIGHT
		return {VIRTUAL_WIDTH / 2 - 100, VIRTUAL_HEIGHT / 2 - height / 2, 200, height}
	}

	height := f32(prompt_field_count(p)) * 26 + 10
	if p.with_mode {
		height += 22
	}
	if p.with_toggle {
		height += 22
	}
	if p.with_direction {
		height += 26
	}
	if p.with_picker {
		height += f32(TILE_SIZE) + 16
	}
	if p.deletable {
		height += 22
	}
	return {VIRTUAL_WIDTH / 2 - 100, VIRTUAL_HEIGHT / 2 - height / 2, 200, height}
}

toggle_rect :: proc(p: ^Prompt) -> rl.Rectangle {
	box := prompt_box(p)
	y := box.y + prompt_top(p) + f32(prompt_field_count(p)) * 26 + 2
	return {box.x + 6, y, box.width - 12, 16}
}

mode_rect :: proc(p: ^Prompt, i: int) -> rl.Rectangle {
	box := prompt_box(p)
	width := (box.width - 12 - 2) / 2
	return {box.x + 6 + f32(i) * (width + 2), box.y + 6, width, 16}
}

direction_rect :: proc(p: ^Prompt, i: int) -> rl.Rectangle {
	box := prompt_box(p)
	n := len(CardinalDirection)
	width := (box.width - 12 - f32(n - 1) * 2) / f32(n)
	return {
		box.x + 6 + f32(i) * (width + 2),
		box.y + prompt_top(p) + f32(prompt_field_count(p)) * 26 + 12,
		width,
		14,
	}
}

enemy_pick_rect :: proc(p: ^Prompt, i: int) -> rl.Rectangle {
	box := prompt_box(p)
	size := f32(TILE_SIZE)
	return {
		box.x + 6 + f32(i) * (size + 3),
		box.y + prompt_top(p) + f32(prompt_field_count(p)) * 26 + 12,
		size,
		size,
	}
}

trigger_row_rect :: proc(p: ^Prompt, i: int) -> rl.Rectangle {
	box := prompt_box(p)
	return {
		box.x + 6,
		box.y + 20 + f32(i) * TRIGGER_ROW_HEIGHT,
		box.width - 12,
		TRIGGER_ROW_HEIGHT - 4,
	}
}

trigger_delete_rect :: proc(p: ^Prompt, i: int) -> rl.Rectangle {
	row := trigger_row_rect(p, i)
	return {row.x + row.width - 44, row.y, 44, row.height}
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

	if p.kind == .Triggers {
		if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
			mouse := rl.Vector2{get_mouse_x(), get_mouse_y()}
			for i in 0 ..< p.trigger_count {
				if rl.CheckCollisionPointRec(mouse, trigger_delete_rect(p, i)) {
					ordered_remove(&state.triggers, p.trigger_slots[i])
					if !refresh_trigger_prompt(state) {
						p.active = false
					}
					return
				}
			}
		}
		return
	}

	if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
		mouse := rl.Vector2{get_mouse_x(), get_mouse_y()}

		if p.with_mode {
			for i in 0 ..< 2 {
				if rl.CheckCollisionPointRec(mouse, mode_rect(p, i)) {
					p.generated = i == 0
					p.current = min(p.current, prompt_field_count(p) - 1)
					field = &p.fields[p.current]
				}
			}
		}

		if p.with_toggle && rl.CheckCollisionPointRec(mouse, toggle_rect(p)) {
			p.toggle = !p.toggle
		}

		if p.with_direction {
			for i in 0 ..< len(CardinalDirection) {
				if rl.CheckCollisionPointRec(mouse, direction_rect(p, i)) {
					p.direction = CardinalDirection(i)
				}
			}
		}

		if p.with_picker {
			for enemy in EnemyType {
				if rl.CheckCollisionPointRec(mouse, enemy_pick_rect(p, int(enemy))) {
					p.enemy_picks[enemy] = !p.enemy_picks[enemy]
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
		if prompt_field_count(p) > 0 && ch >= 32 && ch < 127 && field.len < len(field.buf) {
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
		if p.current >= prompt_field_count(p) {
			submit_prompt(state)
		}
	}
}

prompt_ui :: proc(state: ^LevelEditorState) {
	p := &state.prompt
	rl.DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT, rl.Fade(rl.BLACK, 0.5))

	box := prompt_box(p)
	rl.DrawRectangleRec(box, rl.DARKGRAY)
	rl.DrawRectangleLinesEx(box, 1, rl.WHITE)

	mouse := rl.Vector2{get_mouse_x(), get_mouse_y()}

	if p.kind == .Triggers {
		title := fmt.ctprintf("Triggers (%d, %d)", p.coord.x, p.coord.y)
		rl.DrawText(title, i32(box.x) + 6, i32(box.y) + 6, 10, rl.WHITE)

		for i in 0 ..< p.trigger_count {
			trigger := state.triggers[p.trigger_slots[i]]
			row := trigger_row_rect(p, i)
			name := strings.clone_to_cstring(
				trigger_type_name(trigger.type),
				allocator = context.temp_allocator,
			)

			rl.DrawRectangleRec(row, rl.GRAY)
			rl.DrawText(name, i32(row.x) + 4, i32(row.y) + 3, 10, rl.WHITE)

			del := trigger_delete_rect(p, i)
			rl.DrawRectangleRec(del, rl.MAROON)
			rl.DrawText("Delete", i32(del.x) + 6, i32(del.y) + 4, 8, rl.WHITE)
			if rl.CheckCollisionPointRec(mouse, del) {
				rl.DrawRectangleLinesEx(del, 1, rl.ORANGE)
			}
		}
		return
	}

	if p.with_mode {
		modes := [2]cstring{"Generated", "Manual"}
		for i in 0 ..< 2 {
			rect := mode_rect(p, i)
			name := modes[i]

			rl.DrawRectangleRec(rect, rl.GRAY)
			rl.DrawText(
				name,
				i32(rect.x + rect.width / 2) - rl.MeasureText(name, 8) / 2,
				i32(rect.y) + 4,
				8,
				rl.WHITE,
			)

			if rl.CheckCollisionPointRec(mouse, rect) {
				rl.DrawRectangleLinesEx(rect, 1, rl.ORANGE)
			}
			if p.generated == (i == 0) {
				rl.DrawRectangleLinesEx(rect, 1, rl.RED)
			}
		}
	}

	for i in 0 ..< prompt_field_count(p) {
		field := &p.fields[i]
		x := i32(box.x) + 6
		y := i32(box.y + prompt_top(p)) + i32(i) * 26

		label := strings.clone_to_cstring(field.label, allocator = context.temp_allocator)
		text := strings.clone_to_cstring(field_text(field), allocator = context.temp_allocator)

		rl.DrawText(label, x, y, 10, rl.LIGHTGRAY)
		rl.DrawText(text, x, y + 11, 10, rl.WHITE)

		if i == p.current && i32(rl.GetTime() * 2) % 2 == 0 {
			rl.DrawRectangle(x + rl.MeasureText(text, 10) + 1, y + 11, 1, 10, rl.WHITE)
		}
	}

	if p.with_toggle {
		rect := toggle_rect(p)
		text := p.toggle ? cstring("Can be generated: ON") : cstring("Can be generated: OFF")

		rl.DrawRectangleRec(rect, p.toggle ? rl.DARKGREEN : rl.GRAY)
		rl.DrawText(
			text,
			i32(rect.x + rect.width / 2) - rl.MeasureText(text, 8) / 2,
			i32(rect.y) + 4,
			8,
			rl.WHITE,
		)
		if rl.CheckCollisionPointRec(mouse, rect) {
			rl.DrawRectangleLinesEx(rect, 1, rl.ORANGE)
		}
	}

	if p.with_direction {
		rl.DrawText(
			"Direction",
			i32(box.x) + 6,
			i32(box.y + prompt_top(p)) + i32(prompt_field_count(p)) * 26,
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

	if p.with_picker {
		rl.DrawText(
			"Enemies",
			i32(box.x) + 6,
			i32(box.y + prompt_top(p)) + i32(prompt_field_count(p)) * 26,
			10,
			rl.LIGHTGRAY,
		)
		for enemy in EnemyType {
			rect := enemy_pick_rect(p, int(enemy))
			texture := enemy_preview_texture(int(enemy))
			pos := rl.Vector2 {
				rect.x + (rect.width - f32(texture.width)) / 2,
				rect.y + (rect.height - f32(texture.height)) / 2,
			}

			rl.DrawRectangleRec(rect, rl.GRAY)
			rl.DrawTextureEx(texture, pos, 0, 1, rl.WHITE)

			if rl.CheckCollisionPointRec(mouse, rect) {
				rl.DrawRectangleLinesEx(rect, 1, rl.ORANGE)
			}
			if p.enemy_picks[enemy] {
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

open_save_prompt :: proc(state: ^LevelEditorState) {
	open_prompt(state, .Saving)
	state.prompt.with_toggle = true
	state.prompt.toggle = !state.cannot_be_generated
	set_field(&state.prompt.fields[0], state.current_level)
}

update_browser :: proc(state: ^LevelEditorState) {
	b := &state.browser

	if rl.IsKeyPressed(rl.KeyboardKey.ESCAPE) {
		b.active = false
		return
	}

	max_scroll := max(len(state.levels) - BROWSER_ROWS, 0)
	b.scroll = clamp(b.scroll - int(math.sign(rl.GetMouseWheelMove())), 0, max_scroll)

	if !rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
		return
	}

	mouse := rl.Vector2{get_mouse_x(), get_mouse_y()}

	for i in 0 ..< BROWSER_ROWS {
		index := b.scroll + i
		if index >= len(state.levels) {
			break
		}
		if rl.CheckCollisionPointRec(mouse, browser_row_rect(i)) {
			open_level(state, state.levels[index])
			b.active = false
			return
		}
	}

	if rl.CheckCollisionPointRec(mouse, browser_button_rect(0)) {
		new_level(state)
		b.active = false
	}
	if rl.CheckCollisionPointRec(mouse, browser_button_rect(1)) && state.current_level != "" {
		save_level(state, state.current_level)
	}
	if rl.CheckCollisionPointRec(mouse, browser_button_rect(2)) {
		b.active = false
		open_save_prompt(state)
	}
	if rl.CheckCollisionPointRec(mouse, browser_button_rect(3)) {
		b.active = false
	}
}

browser_ui :: proc(state: ^LevelEditorState) {
	b := &state.browser

	rl.DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT, rl.Fade(rl.BLACK, 0.5))

	box := browser_box()
	rl.DrawRectangleRec(box, rl.DARKGRAY)
	rl.DrawRectangleLinesEx(box, 1, rl.WHITE)

	mouse := rl.Vector2{get_mouse_x(), get_mouse_y()}

	rl.DrawText("Levels", i32(box.x) + 6, i32(box.y) + 6, 10, rl.WHITE)

	dir := "no working directory"
	if state.working_directory != "" {
		dir = state.working_directory
	}
	if len(dir) > 36 {
		dir = dir[len(dir) - 36:]
	}
	rl.DrawText(fmt.ctprintf("%s", dir), i32(box.x) + 6, i32(box.y) + 18, 8, rl.LIGHTGRAY)

	if len(state.levels) == 0 {
		rl.DrawText("No levels found", i32(box.x) + 6, i32(box.y) + 34, 8, rl.LIGHTGRAY)
	}

	for i in 0 ..< BROWSER_ROWS {
		index := b.scroll + i
		if index >= len(state.levels) {
			break
		}

		name := state.levels[index]
		rect := browser_row_rect(i)

		if state.current_level == name {
			rl.DrawRectangleRec(rect, rl.DARKBLUE)
		}
		if rl.CheckCollisionPointRec(mouse, rect) {
			rl.DrawRectangleLinesEx(rect, 1, rl.ORANGE)
		}

		text := strings.clone_to_cstring(name, allocator = context.temp_allocator)
		rl.DrawText(text, i32(rect.x) + 4, i32(rect.y) + 2, 10, rl.WHITE)
	}

	if len(state.levels) > BROWSER_ROWS {
		track_height := f32(BROWSER_ROWS) * BROWSER_ROW_HEIGHT
		thumb_height := track_height * f32(BROWSER_ROWS) / f32(len(state.levels))
		scrollable := f32(len(state.levels) - BROWSER_ROWS)
		thumb_y := box.y + 30 + (track_height - thumb_height) * f32(b.scroll) / scrollable
		rl.DrawRectangle(
			i32(box.x + box.width) - 8,
			i32(thumb_y),
			2,
			i32(thumb_height),
			rl.LIGHTGRAY,
		)
	}

	labels := [4]cstring{"New", "Save", "Save as", "Close"}
	for label, i in labels {
		rect := browser_button_rect(i)
		disabled := i == 1 && state.current_level == ""

		rl.DrawRectangleRec(rect, rl.Fade(rl.GRAY, disabled ? 0.4 : 1))
		rl.DrawText(
			label,
			i32(rect.x + rect.width / 2) - rl.MeasureText(label, 10) / 2,
			i32(rect.y) + 4,
			10,
			rl.WHITE,
		)

		if !disabled && rl.CheckCollisionPointRec(mouse, rect) {
			rl.DrawRectangleLinesEx(rect, 1, rl.ORANGE)
		}
	}
}

update_level_editor :: proc(state: ^LevelEditorState) {
	if state.prompt.active {
		update_prompt(state)
		state.wait_mouse_release = true
		return
	}
	if state.browser.active {
		update_browser(state)
		state.wait_mouse_release = true
		return
	}
	if state.wait_mouse_release {
		if rl.IsMouseButtonDown(rl.MouseButton.LEFT) ||
		   rl.IsMouseButtonDown(rl.MouseButton.RIGHT) {
			return
		}
		state.wait_mouse_release = false
	}

	mouse_x := get_mouse_x()
	mouse_y := get_mouse_y()

	state.hovering_tile_selection = -1
	state.hovering_enemy = -1

	if state.trigger_menu_open && rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
		mouse := rl.Vector2{mouse_x, mouse_y}
		state.trigger_menu_open = false
		state.wait_mouse_release = true

		for trigger_type in LevelTriggerType {
			if rl.CheckCollisionPointRec(mouse, trigger_menu_item_rect(int(trigger_type))) {
				clear_selection(state)
				state.special_tool = .Trigger
				state.trigger_type = trigger_type
				return
			}
		}
		if rl.CheckCollisionPointRec(mouse, special_button_rect(TRIGGER_BUTTON_INDEX)) ||
		   mouse_x > 100 {
			return
		}
	}

	if rl.IsKeyDown(rl.KeyboardKey.LEFT_CONTROL) {
		if rl.IsKeyPressed(rl.KeyboardKey.D) {
			clear_selection(state)
		}

		if rl.IsKeyPressed(rl.KeyboardKey.S) {
			open_save_prompt(state)
		}

		if rl.IsKeyPressed(rl.KeyboardKey.O) {
			open_browser(state)
		}

		if rl.IsKeyPressed(rl.KeyboardKey.N) {
			new_level(state)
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

		if state.special_tool == .Trigger {
			if rl.IsMouseButtonDown(rl.MouseButton.LEFT) {
				add_trigger(state, coord, state.trigger_type)
			}
			if rl.IsMouseButtonPressed(rl.MouseButton.RIGHT) {
				open_triggers_prompt(state, coord)
				if state.prompt.active {
					return
				}
			}
		}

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
			switch state.special_tool {
			case .Entrance, .Exit:
				delete_key(&state.entrances, coord)
				delete_key(&state.exits, coord)
			case .Trigger:
			case .Spawn:
				delete_key(&state.spawns, coord)
			case .None:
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
				if tool == .Trigger {
					state.trigger_menu_open = true
				} else {
					clear_selection(state)
					state.special_tool = tool
				}
			}
		}
	}

	if rl.CheckCollisionPointRec({mouse_x, mouse_y}, levels_button_rect()) {
		if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
			open_browser(state)
		}
	}
}

draw_special_tile :: proc(
	coord: Coord,
	offset: rl.Vector2,
	label: string,
	color: rl.Color,
	line: i32 = 0,
) {
	x := coord.x * TILE_SIZE + i32(offset.x)
	y := coord.y * TILE_SIZE + i32(offset.y)

	rl.DrawRectangle(x, y, TILE_SIZE, TILE_SIZE, rl.Fade(color, 0.5))
	rl.DrawRectangleLines(x, y, TILE_SIZE, TILE_SIZE, color)
	rl.DrawText(
		strings.clone_to_cstring(label, allocator = context.temp_allocator),
		x + 2,
		y + 2 + line * 8,
		8,
		rl.WHITE,
	)
}

draw_level_editor :: proc(game_state: ^GameState) {
	state := &game_state.level_editor_state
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
		target := exit.next_level == GENERATED_ID ? "Auto" : exit.next_level
		label := fmt.tprintf("%s\n%s", exit.id, target)
		draw_special_tile(coord, state.camera_offset, label, rl.SKYBLUE)
	}
	stacked := make(map[Coord]i32, allocator = context.temp_allocator)
	for trigger in state.triggers {
		line := stacked[trigger.coord]
		stacked[trigger.coord] = line + 1
		draw_special_tile(
			trigger.coord,
			state.camera_offset,
			trigger_type_label(trigger.type),
			rl.YELLOW,
			line,
		)
	}
	for coord, spawn in state.spawns {
		label := fmt.tprintf("S %d%%", i32(spawn.chance * 100))
		draw_special_tile(coord, state.camera_offset, label, rl.PURPLE)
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
		name := special_tool_name(tool)
		if tool == .Trigger && state.special_tool == .Trigger {
			name = fmt.ctprintf("Trig: %s", trigger_type_label(state.trigger_type))
		}
		rl.DrawRectangleRec(rect, rl.DARKGRAY)
		rl.DrawText(name, i32(rect.x) + 4, i32(rect.y) + 5, 10, rl.WHITE)

		if rl.CheckCollisionPointRec(mouse, rect) {
			rl.DrawRectangleLinesEx(rect, 1, rl.ORANGE)
		}
		if state.special_tool == tool {
			rl.DrawRectangleLinesEx(rect, 1, rl.RED)
		}
	}

	if state.trigger_menu_open {
		menu := trigger_menu_rect()
		rl.DrawRectangleRec(menu, rl.DARKGRAY)
		rl.DrawRectangleLinesEx(menu, 1, rl.WHITE)

		for trigger_type in LevelTriggerType {
			rect := trigger_menu_item_rect(int(trigger_type))
			name := strings.clone_to_cstring(
				trigger_type_name(trigger_type),
				allocator = context.temp_allocator,
			)

			rl.DrawRectangleRec(rect, rl.GRAY)
			rl.DrawText(name, i32(rect.x) + 4, i32(rect.y) + 5, 10, rl.WHITE)

			if rl.CheckCollisionPointRec(mouse, rect) {
				rl.DrawRectangleLinesEx(rect, 1, rl.ORANGE)
			}
			if state.special_tool == .Trigger && state.trigger_type == trigger_type {
				rl.DrawRectangleLinesEx(rect, 1, rl.RED)
			}
		}
	}

	levels_rect := levels_button_rect()
	rl.DrawRectangleRec(levels_rect, rl.DARKGRAY)
	rl.DrawText("Levels", i32(levels_rect.x) + 4, i32(levels_rect.y) + 5, 10, rl.WHITE)
	if rl.CheckCollisionPointRec(mouse, levels_rect) {
		rl.DrawRectangleLinesEx(levels_rect, 1, rl.ORANGE)
	}

	if state.browser.active {
		browser_ui(state)
	}

	if state.prompt.active {
		prompt_ui(state)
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
	if id == "" {
		return
	}

	tiles := make([]LevelTile, len(state.tiles), context.temp_allocator)
	i := 0
	for coord, tile in state.tiles {
		tiles[i] = LevelTile{coord, tile.tile_id}
		i += 1
	}

	level := Level {
		id               = id,
		can_be_generated = !state.cannot_be_generated,
		tiles            = tiles,
		exits            = map_values(state.exits),
		entrances        = map_values(state.entrances),
		entities         = map_values(state.entities),
		triggers         = state.triggers[:],
		spawns           = map_values(state.spawns),
	}

	data, err := json.marshal(level, {pretty = true}, context.temp_allocator)
	if err != nil {
		log.errorf("Failed to marshal level: %v", err)
		return
	}

	filename := level_path(state, id)
	if !write_entire_file(filename, data) {
		log.errorf("Failed to write level file: %s", filename)
		return
	}
	log.infof("Level %s saved to %s", id, filename)

	if state.current_level != id {
		delete(state.current_level)
		state.current_level = strings.clone(id)
	}
	refresh_levels(state)
}
