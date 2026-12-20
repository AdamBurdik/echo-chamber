#+feature dynamic-literals

package game

import rl "vendor:raylib"

Scene :: enum {
	MAIN_MENU,
	GAMEPLAY,
	DEATH_SCREEN,
	MARKET,
	TRAIT_SELECTION,
}

SceneState :: union {
	GameplayState,
	MarketState,
	TraitSelectionState,
	MainMenuState,
}

switch_scene :: proc(game_state: ^GameState, scene: Scene) {
	game_state.scene = scene
	switch scene {
	case .MAIN_MENU:
		game_state.main_menu_state = {
			
		}
	case .GAMEPLAY:
		game_state.gameplay_state = {
			moved_card_index = -1,
			threat_budget = calculate_initial_threat_level(game_state),
			simulation_speed = 1,
			is_crystal_opening = false,
		}
	case .DEATH_SCREEN:
	case .MARKET:
		game_state.market_state.hovering_purchase_button = -1
		
		// game_state.market_state = {
		// 	hovering_purchase_button = -1,
			// current_instance_id = -1,
		// }
	case .TRAIT_SELECTION:
		game_state.trait_selection_state = {
			traits               = {},
			selected_trait_index = -1,
		}
		generate_random_traits(game_state)
	}
}

transition_to_scene :: proc(game_state: ^GameState, scene: Scene) {
	if game_state.scene == scene || game_state.is_transitioning{
		return
	}
	game_state.is_transitioning = true
	game_state.transition_t = 0
	game_state.next_transition_scene = scene
	game_state.transition_run = false
}
