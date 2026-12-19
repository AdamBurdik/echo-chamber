package game

start_screen_shake :: proc(game_state: ^GameState, duration: f32, intensity: f32) {
    game_state.screen_shake_duration = duration
    game_state.screen_shake_intensity = intensity
    game_state.screen_shake_t = 1
}

stop_screen_shake :: proc(game_state: ^GameState) {
    game_state.screen_shake_t = 0   
    game_state.screen_shake_duration = 0
    game_state.screen_shake_intensity = 0
}

update_effects :: proc(dt: f32, game_state: ^GameState) {
    if game_state.screen_shake_t > 0 {
        game_state.screen_shake_t -= dt / game_state.screen_shake_duration
    }
}