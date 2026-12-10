package game

import rl "vendor:raylib"

MainMenuState :: struct {

}

draw_main_menu :: proc(game_state: ^GameState) {
    title_size := rl.MeasureTextEx(
        tiny5_font,
        "Echo Chamber",
        36,
        0,
    )

    rl.DrawTextEx(
        tiny5_font,
        "Echo Chamber",
        {
            (VIRTUAL_WIDTH - title_size.x) / 2,
            (VIRTUAL_HEIGHT - title_size.y) / 2 - 25,
        },
        36,
        0,
        COLOR_CHARTREUSE,
    )

    rl.DrawTextEx(
        tiny5_font,
        "Press SPACE to play",
        {
            195,
            250,
        },
        9,
        0,
        COLOR_ROSE,
    )
}

update_main_menu :: proc(dt: f32, game_state: ^GameState) {
    if rl.IsKeyPressed(rl.KeyboardKey.SPACE) {
        transition_to_scene(game_state, .GAMEPLAY)
        start_run(game_state)
    }
}