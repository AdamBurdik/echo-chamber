package game

import "core:encoding/json"
import "core:log"
import utils "../utils"

ECHO_SHARDS_ON_LEVEL_DISCOVERY :: 4
ECHO_SHARDS_ON_KILL :: 8
XP_ON_LEVEL_DISCOVERY :: 15

GameProgress :: struct {
	echo_shards: i32,
	unlockables: [dynamic]Unlockable,
}

load_game_progress :: proc(game_state: ^GameState) -> GameProgress {
	success, data := utils.read_persistent_file("echo_chamber_datasave_v1", context.temp_allocator)
	if !success {
		log.info("No game progress file, creating new one")
		return {}
	}

	progress: GameProgress = {}

	err := json.unmarshal(data, &progress)
	if err != nil {
		log.panicf("Failed to parse game progress data: %v", err)
	}

	return progress
}

save_game_progress :: proc(game_state: ^GameState) {
	data, err := json.marshal(game_state.progress, {pretty = true}, context.temp_allocator)
	if err != nil {
		log.panicf("Failed to marshal level: %v", err)
	}

	if !utils.write_persistent_file("echo_chamber_datasave_v1", data) {
		log.panicf("Failed to save game progress")
	}
	log.info("Game progress saved")
}

give_echo_shards :: proc(game_state: ^GameState, amount: i32) {
	multiplier: f32 = 1
	if has_trait(game_state, .GLASS_CANNON) {
		multiplier *= 1.5
	}

	game_state.progress.echo_shards += i32(f32(amount) * multiplier)
	save_game_progress(game_state)

}
