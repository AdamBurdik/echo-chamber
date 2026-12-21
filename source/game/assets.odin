package game

import "base:runtime"
import "core:fmt"
import "core:log"
import "core:strings"
import rl "vendor:raylib"

Load_Directory_File :: runtime.Load_Directory_File

ASSETS_ROOT: []Load_Directory_File = #load_directory("../../assets")
ASSETS_TILES := #load_directory("../../assets/tiles")
ASSETS_WALLS := #load_directory("../../assets/walls")
ASSETS_IDLE_PLAYER := #load_directory("../../assets/player/idle")
ASSETS_FONTS := #load_directory("../../assets/fonts")
ASSETS_ICONS := #load_directory("../../assets/icons")

ASSETS_IDLE_GOBLIN := #load_directory("../../assets/goblin/idle")
ASSETS_IDLE_CULTIST := #load_directory("../../assets/cultist/idle")
ASSETS_SUMMON_CULTIST := #load_directory("../../assets/cultist/summon")
ASSETS_FULL_IDLE_SLIME := #load_directory("../../assets/slime/full/idle")
ASSETS_HALF_IDLE_SLIME := #load_directory("../../assets/slime/full/idle")
ASSETS_QUARTER_IDLE_SLIME := #load_directory("../../assets/slime/full/idle")
ASSETS_EFFECTS_SLASH := #load_directory("../../assets/effects/slash")
ASSETS_EFFECTS_SUMMONING_CIRCLE := #load_directory("../../assets/effects/summoning_circle")
ASSETS_EFFECTS_ECHO_EXPLOSION := #load_directory("../../assets/effects/echo_explosion")
ASSETS_EFFECTS_SPARK1 := #load_directory("../../assets/effects/spark1")
ASSETS_EFFECTS_SPARK2 := #load_directory("../../assets/effects/spark2")
ASSETS_EFFECTS_SPARK3 := #load_directory("../../assets/effects/spark3")
ASSETS_TRAPS := #load_directory("../../assets/traps")
ASSETS_UI := #load_directory("../../assets/ui")
ASSETS_SHADERS := #load_directory("../../assets/shaders")
ASSETS_LOOTABLE := #load_directory("../../assets/lootable")

// Color pallete
COLOR_VOID :: rl.Color{13, 12, 21, 255}
COLOR_DEEP_NIGHT :: rl.Color{33, 29, 56, 255}
COLOR_TWILIGHT :: rl.Color{46, 42, 79, 255}
COLOR_SHADOW :: rl.Color{59, 64, 94, 255}
COLOR_DUST_PURPLE :: rl.Color{96, 85, 110, 255}
COLOR_ROSE :: rl.Color{154, 92, 120, 255}
COLOR_TERRACOTTA :: rl.Color{199, 120, 111, 255}
COLOR_PEACH :: rl.Color{207, 169, 138, 255}
COLOR_CHARTREUSE :: rl.Color{205, 212, 165, 255}

COLOR_ECHO_BG :: rl.Color{40, 118, 153, 255}
COLOR_ECHO_FG :: rl.Color{0, 152, 219, 255}
COLOR_ECHO_HIGHLIGHT :: rl.Color{12, 230, 242, 255}

COLOR_HOVERED :: rl.Color{207, 169, 138, 25}
COLOR_CARD_HOVERED :: rl.Color{96, 85, 110, 50}

COLOR_BLOCKED_OVERLAY :: rl.Color{0, 0, 0, 50}

COLOR_RED :: rl.Color{156, 23, 59, 255}
COLOR_DARK_RED :: rl.Color{102, 15, 49, 255}

COLOR_HIT_OVERLAY :: rl.Color{183, 59, 93, 255}

COLOR_CURSE_BG :: rl.Color{61, 38, 102, 255}
COLOR_CURSE_FG :: rl.Color{106, 47, 160, 255}
COLOR_CURSE_HIGHLIGHT :: rl.Color{181, 108, 255, 255}
COLOR_CURSE_TEXT :: rl.Color{230, 212, 255, 255}

asset_map: map[string][]byte

run: bool // Why is run defined here?

TILE_AMOUNT :: 24
WALL_AMOUNT :: 21

tile_atlas: rl.Texture
wall_atlas: rl.Texture

player_idle: DirectionalEntity
backdrop_texture: rl.Texture
market_backdrop_texture: rl.Texture
trait_selection_backdrop: rl.Texture
main_menu_backdrop: rl.Texture

// Icons
anti_clockwise_icon_texture: rl.Texture
clockwise_icon_texture: rl.Texture
arrow_icon_texture: rl.Texture
curse_icon_texture: rl.Texture
heart_icon_texture: rl.Texture
plus_icon_texture: rl.Texture
spikes_icon_texture: rl.Texture
sword_icon_texture: rl.Texture
bin_icon_texture: rl.Texture
echo_shards_icon_texture: rl.Texture
echo_shards_double_icon_texture: rl.Texture

enter_icon_texture: rl.Texture
up_down_icon_texture: rl.Texture
space_icon_texture: rl.Texture
shift_icon_texture: rl.Texture
delete_icon_texture: rl.Texture
cancel_icon_texture: rl.Texture
left_right_icon_texture: rl.Texture

// Fonts
tiny5_font: rl.Font
m3x6_font: rl.Font

// Enemies
goblin_idle: DirectionalEntity
cultist_idle: DirectionalEntity
cultist_summon: DirectionalEntity
slime_full: DirectionalEntity
slime_half: DirectionalEntity
slime_quarter: DirectionalEntity
villager_idle: DirectionalEntity

// Effects
slash_effect: AnimationFrames
summoning_circle_effect: AnimationFrames
echo_explosion_effect: AnimationFrames
spark1_effect: AnimationFrames
spark2_effect: AnimationFrames
spark3_effect: AnimationFrames

// Traps
spike_trap: rl.Texture

// UI
market_element_bg: rl.Texture
blocked_overlay: rl.Texture
crystal_opening_frame_texture: rl.Texture
tutorial_frame_header: rl.Texture
tutorial_frame_footer: rl.Texture

icon: rl.Image

// Shaders
echo_explosion_shader: rl.Shader

// Lootable
blue_crystal: rl.Texture

DirectionalEntity :: struct {
	front: rl.Texture,
	back:  rl.Texture,
	left:  rl.Texture,
	right: rl.Texture,
}

AnimationFrames :: struct {
	frames:      [dynamic]rl.Texture,
	frame_count: i32,
}

get_texture_from_directional_entity :: proc(
	entity: ^DirectionalEntity,
	direction: CardinalDirection,
) -> rl.Texture {
	switch direction {
	case .UP:
		return entity.back
	case .DOWN:
		return entity.front
	case .RIGHT:
		return entity.right
	case .LEFT:
		return entity.left
	}
	panic("Unhandleded CardinalDirection case")
}

add_assets :: proc(folder: string, files: []Load_Directory_File) {
	for file in files {
		key := fmt.aprintf("%s/%s", folder, file.name)
		asset_map[key] = file.data
	}
}

init_assets :: proc() {
	add_assets("root", ASSETS_ROOT)
	add_assets("tiles", ASSETS_TILES)
	add_assets("walls", ASSETS_WALLS)
	add_assets("player_idle", ASSETS_IDLE_PLAYER)
	add_assets("fonts", ASSETS_FONTS)
	add_assets("icons", ASSETS_ICONS)

	add_assets("goblin_idle", ASSETS_IDLE_GOBLIN)
	add_assets("cultist_idle", ASSETS_IDLE_CULTIST)
	add_assets("cultist_summon", ASSETS_SUMMON_CULTIST)
	add_assets("slime_full_idle", ASSETS_FULL_IDLE_SLIME)
	add_assets("slime_half_idle", ASSETS_HALF_IDLE_SLIME)
	add_assets("slime_quarter_idle", ASSETS_QUARTER_IDLE_SLIME)
	add_assets("villager_idle", ASSETS_IDLE_PLAYER)
	add_assets("effects_slash", ASSETS_EFFECTS_SLASH)
	add_assets("effects_summoning_circle", ASSETS_EFFECTS_SUMMONING_CIRCLE)
	add_assets("effects_echo_explosion", ASSETS_EFFECTS_ECHO_EXPLOSION)
	add_assets("effects_spark1", ASSETS_EFFECTS_SPARK1)
	add_assets("effects_spark2", ASSETS_EFFECTS_SPARK2)
	add_assets("effects_spark3", ASSETS_EFFECTS_SPARK3)
	add_assets("traps", ASSETS_TRAPS)
	add_assets("ui", ASSETS_UI)
	add_assets("shaders", ASSETS_SHADERS)
	add_assets("lootable", ASSETS_LOOTABLE)
}

load_assets :: proc() {
	icon = load_image("root/icon.png")
	rl.ImageFormat(&icon, .UNCOMPRESSED_R8G8B8A8)

	tile_atlas = load_texture("tiles/atlas.png")
	wall_atlas = load_texture("walls/atlas.png")

	player_idle = load_directional_entity("player_idle")
	backdrop_texture = load_texture("root/backdrop.png")
	market_backdrop_texture = load_texture("root/market_backdrop.png")
	trait_selection_backdrop = load_texture("root/trait_selection_backdrop.png")
	main_menu_backdrop = load_texture("root/main_menu_backdrop.png")
	// tiny5_font = load_font("fonts/tiny5.ttf", 32)
	// m3x6_font = load_font("fonts/m3x6_font.ttf", 32)
	// TODO: Load fonts from bundled directory somehow idk
	tiny5_font = rl.LoadFontEx("./assets/fonts/Tiny5-Regular.ttf", 9, nil, 0)
	rl.SetTextureFilter(tiny5_font.texture, rl.TextureFilter.POINT)
	m3x6_font = rl.LoadFont("./assets/fonts/m3x6.ttf")

	if tiny5_font.texture.id == 0 {
		log.error("Failed to load tiny5_font!")
	}

	anti_clockwise_icon_texture = load_texture("icons/anti_clockwise.png")
	clockwise_icon_texture = load_texture("icons/clockwise.png")
	arrow_icon_texture = load_texture("icons/arrow.png")
	curse_icon_texture = load_texture("icons/curse.png")
	heart_icon_texture = load_texture("icons/heart.png")
	plus_icon_texture = load_texture("icons/plus.png")
	spikes_icon_texture = load_texture("icons/spikes.png")
	sword_icon_texture = load_texture("icons/sword.png")
	bin_icon_texture = load_texture("icons/bin.png")
	echo_shards_icon_texture = load_texture("icons/echo_shards.png")
	echo_shards_double_icon_texture = load_texture("icons/echo_shards_2x.png")

	enter_icon_texture = load_texture("icons/enter.png")
	up_down_icon_texture = load_texture("icons/up_down.png")
	space_icon_texture = load_texture("icons/space.png")
	shift_icon_texture = load_texture("icons/shift.png")
	delete_icon_texture = load_texture("icons/delete.png")
	cancel_icon_texture = load_texture("icons/cancel.png")
	left_right_icon_texture = load_texture("icons/left_right.png")

	goblin_idle = load_directional_entity("goblin_idle")
	cultist_idle = load_directional_entity("cultist_idle")
	cultist_summon = load_directional_entity("cultist_summon")
	slime_full = load_directional_entity("slime_full_idle")
	slime_half = load_directional_entity("slime_half_idle")
	slime_quarter = load_directional_entity("slime_quarter_idle")
	villager_idle = load_directional_entity("villager_idle")

	slash_effect = load_frames("effects_slash")
	summoning_circle_effect = load_frames("effects_summoning_circle")
	echo_explosion_effect = load_frames("effects_echo_explosion")
	spark1_effect = load_frames("effects_spark1")
	spark2_effect = load_frames("effects_spark2")
	spark3_effect = load_frames("effects_spark3")

	spike_trap = load_texture("traps/spikes.png")

	market_element_bg = load_texture("ui/market_element.png")
	blocked_overlay = load_texture("ui/blocked_overlay.png")
	crystal_opening_frame_texture = load_texture("ui/crystal_opening_frame.png")
	tutorial_frame_header = load_texture("ui/tutorial_frame_header.png")
	tutorial_frame_footer = load_texture("ui/tutorial_frame_footer.png")

	echo_explosion_shader = load_shader("shaders/echo_explosion_shader.fs")

	blue_crystal = load_texture("lootable/blue_crystal.png")
}

// load_texture :: proc(bytes: []u8) -> rl.Texture {
// 	img := rl.LoadImageFromMemory(".png", raw_data(bytes), i32(len(bytes)))
// 	texture := rl.LoadTextureFromImage(img)
// 	rl.UnloadImage(img)
// 	return texture
// }

load_texture :: proc(name: string) -> rl.Texture {
	data := get_asset_data(name)
	img := rl.LoadImageFromMemory(".png", raw_data(data), i32(len(data)))
	texture := rl.LoadTextureFromImage(img)
	rl.UnloadImage(img)
	return texture
}

load_image :: proc(name: string) -> rl.Image {
	data := get_asset_data(name)
	return rl.LoadImageFromMemory(".png", raw_data(data), i32(len(data)))
}

load_directional_entity :: proc(name: string) -> DirectionalEntity {
	return DirectionalEntity {
		load_texture(strings.concatenate({name, "/front.png"})),
		load_texture(strings.concatenate({name, "/back.png"})),
		load_texture(strings.concatenate({name, "/left.png"})),
		load_texture(strings.concatenate({name, "/right.png"})),
	}
}

load_font :: proc(name: string, font_size: i32) -> rl.Font {
	data := get_asset_data(name)
	return rl.LoadFontFromMemory(".ttf", raw_data(data), i32(len(data)), font_size, nil, 0)
}

load_frames :: proc(name: string) -> AnimationFrames {
	frames := make([dynamic]rl.Texture)

	for i := 0; i < 16; i += 1 {
		data, exists := asset_map[fmt.tprintf("%s/%d.png", name, i)]
		if !exists {
			break
		}

		img := rl.LoadImageFromMemory(".png", raw_data(data), i32(len(data)))
		tex := rl.LoadTextureFromImage(img)
		append(&frames, tex)
		rl.UnloadImage(img)
	}

	count := i32(len(frames))
	log.infof("Loaded animation %d frames for %s", count, name)

	return {frames, count}
}

get_asset_data :: proc(name: string) -> []u8 {
	return asset_map[name]
}

draw_tile_texture :: proc(tile_id: i32, pos: rl.Vector2, scale: f32 = 1.0) {
	cols := tile_atlas.width / TILE_SIZE

	grid_x := (tile_id % cols) * TILE_SIZE
	grid_y := (tile_id / cols) * TILE_SIZE

	sprite_rect := rl.Rectangle {
		x      = f32(grid_x),
		y      = f32(grid_y),
		width  = f32(TILE_SIZE),
		height = f32(TILE_SIZE),
	}

	dest_rect := rl.Rectangle {
		x      = pos.x,
		y      = pos.y,
		width  = f32(TILE_SIZE) * scale,
		height = f32(TILE_SIZE) * scale,
	}

	rl.DrawTexturePro(tile_atlas, sprite_rect, dest_rect, {0, 0}, 0.0, rl.WHITE)
}

draw_wall_texture :: proc(wall_id: i32, pos: rl.Vector2, scale: f32 = 1.0) {
	cols := wall_atlas.width / TILE_SIZE

	grid_x := (wall_id % cols) * TILE_SIZE
	grid_y := (wall_id / cols) * TILE_SIZE

	sprite_rect := rl.Rectangle {
		x      = f32(grid_x),
		y      = f32(grid_y),
		width  = f32(TILE_SIZE),
		height = f32(TILE_SIZE),
	}

	dest_rect := rl.Rectangle {
		x      = pos.x,
		y      = pos.y,
		width  = f32(TILE_SIZE) * scale,
		height = f32(TILE_SIZE) * scale,
	}

	rl.DrawTexturePro(wall_atlas, sprite_rect, dest_rect, {0, 0}, 0.0, rl.WHITE)
}

load_shader :: proc(fs_name: string) -> rl.Shader {
	data := get_asset_data(fs_name)
	fs_code := strings.clone_to_cstring(string(data), context.temp_allocator)
	return rl.LoadShaderFromMemory(nil, fs_code)
}

unload_assets :: proc() {
	rl.UnloadShader(echo_explosion_shader)
}
