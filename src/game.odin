package main

import "vendor:ENet"
import "vendor:raylib"
import b2 "vendor:box2d"
import "core:fmt"
import "core:math"
import "core:strings"

// The camera dimensions are in world units
CAMERA_WIDTH :: 30.0
CAMERA_HEIGHT :: 18.0
CAMERA_PADDING :: 4.0 // Denotes how close the player can get to the "edges" of the camera before we shift its position

// If you go this far in any direction away from the origin, you die and fail the level
DEATH_BOUNDARY :: 150.0

// We directly compute how big the window we display to the user is
// based on the dimensions of the camera scaled up by some number of pixels
PIXEL_PER_WORLD_UNIT :: 40.0
WORLD_UNIT_PER_PIXEL :: 1.0 / PIXEL_PER_WORLD_UNIT

WINDOW_WIDTH :: CAMERA_WIDTH * PIXEL_PER_WORLD_UNIT
WINDOW_HEIGHT :: CAMERA_HEIGHT * PIXEL_PER_WORLD_UNIT

TARGET_FPS :: 60
SIMULATION_DT :: 1.0 / 120.0
SUBSTEPS :: 4

levels: []WorldTemplate = {
    WorldTemplate {
        entities = {
            Entity {
                color = .red,
                is_active = true,
                data = RectPlatform {
                    size = {10.0, 2.0}
                }
            },
            Entity {
                color = .red,
                start_position = {0.0, -5},
                is_active = false,
                data = RectPlatform {
                    size = {10.0, 2.0}
                }
            },
            Entity {
                color = .none,
                start_position = {0.0, 10.0},
                is_active = true,
                data = Player {}
            },
            Entity {
                color = .purple,
                start_position = {0.0, 2.0 + TRIGGER_Y_OFFSET},
                is_active = true,
                data = Trigger {
                    allotted_time = 3.0
                }
            },
            Entity {
                color = .blue,
                start_position = {4.0, 2.0 + DOOR_Y_OFFSET},
                is_active = false,
                data = Door {}
            },
            Entity {
                color = .blue,
                start_position = {6.0, 2.0 + TRIGGER_Y_OFFSET},
                is_active = true,
                data = Trigger {
                    allotted_time = 3.0
                }
            }
        }
    }
};

GameState :: struct {
    debug_mode: bool,
    level_index: uint,       // The current level
    world: World,            // The currently active world
    current_time: f32,       // Always use this instead of using raylib get time, so that everything in the same "frame" uses the same current time
    last_input_time: f32,    // if this exceeds input time threshold, then we show the controls
    should_restart: bool,    // When this is enabled, the world is restarted using the set "level" on the next update
    level_complete: bool,    // Whether the current level is completed
}

main :: proc() {
    raylib.SetConfigFlags({.MSAA_4X_HINT, .VSYNC_HINT})
    raylib.InitWindow(WINDOW_WIDTH, WINDOW_HEIGHT, "Count Down");
    // raylib.SetTargetFPS(TARGET_FPS);

    state: GameState;
    state.debug_mode = false;

    state.world = init_world(levels[state.level_index]);
    state.last_input_time = f32(raylib.GetTime());

    last_frame_time := f32(raylib.GetTime());
    current_frame_time: f32;
    accumulated_time: f32 = 0.0; // How much time we have to simulate

    for !raylib.WindowShouldClose() {
        state.current_time = f32(raylib.GetTime());

        // Handle user inputs
        if state.debug_mode {
            if raylib.IsKeyDown(raylib.KeyboardKey.RIGHT) {
                state.world.camera_pos[0] += 0.1;
            }
            if raylib.IsKeyDown(raylib.KeyboardKey.LEFT) {
                state.world.camera_pos[0] -= 0.1;
            } 
            if raylib.IsKeyDown(raylib.KeyboardKey.UP) {
                state.world.camera_pos[1] -= 0.1;
            } 
            if raylib.IsKeyDown(raylib.KeyboardKey.DOWN) {
                state.world.camera_pos[1] += 0.1;
            }
        }
        else { // Nothing updates or moves when in debug mode
            if state.level_complete {
                state.level_complete = false;
                state.should_restart = true;
                state.level_index += 1;

                if state.level_index >= len(levels) {
                    // @TODO: Handle completing all levels more gracefully
                    break;
                }
            }

            if state.should_restart {
                state.should_restart = false;
                delete_world(&state.world);
                state.world = init_world(levels[state.level_index]);
                accumulated_time = 0.0;
            }
        
            // Do game / physics update
            current_frame_time = state.current_time;
            elapsed_time := current_frame_time - last_frame_time;
            last_frame_time = current_frame_time; // Set up for next frame
            accumulated_time += elapsed_time;

            for accumulated_time >= SIMULATION_DT {
                accumulated_time -= SIMULATION_DT;

                b2.World_Step(state.world.box_world_id, SIMULATION_DT, SUBSTEPS);

                // These game updates are also tied to the physics update (may have to reorder them later idk)
                handle_inputs(&state);
                update_player(&state);
                update_camera(&state);
                handle_events(&state);
                update_timers(&state);
                check_completion(&state);
            }
        }

        // Do drawing
        raylib.BeginDrawing();

        raylib.ClearBackground(raylib.WHITE);
        draw_world(&state);

        draw_screen_widgets(&state);

        raylib.EndDrawing();
    }

    raylib.CloseWindow();
}

// Most input related stuff
handle_inputs :: proc(state: ^GameState) {
    // Track the last input time the user inputted something
    keys := []raylib.KeyboardKey {
        raylib.KeyboardKey.RIGHT,
        raylib.KeyboardKey.LEFT,
        raylib.KeyboardKey.UP,
        raylib.KeyboardKey.DOWN,
        raylib.KeyboardKey.R,
    };

    for key in keys {
        if raylib.IsKeyDown(key) {
            state.last_input_time = state.current_time;
        }
    }

    if raylib.IsKeyPressed(raylib.KeyboardKey.R) {
        // Mark the level to restart
        state.should_restart = true;
    }
}

PLAYER_GROUNDED_DISTANCE :: 0.01
PLAYER_JUMP_VELOCITY :: 20.0
PLAYER_MOVE_VELOCITY :: 5.0
PLAYER_GRAVITY :: 0.4

// Handles input for the player and deals with player world interactions
update_player :: proc(state: ^GameState) {
    // Input related updates
    for entity in state.world.entities {
        if entity.is_deleted {
            continue; // Always ignore deleted entities
        }

        if player, ok := entity.data.(Player); ok && entity.is_active {
            // Ray cast down to determine if the player is grounded or not
            player_pos := b2.Body_GetPosition(entity.body_id)

            // We should only check for platforms
            filter := b2.DefaultQueryFilter();
            filter.maskBits = u64(Collision_Categories.Platforms);

            raycast_result := b2.World_CastRayClosest(state.world.box_world_id, player_pos, {0, -(PLAYER_RADIUS + PLAYER_GROUNDED_DISTANCE)}, filter)
            is_grounded := raycast_result.hit;

            velocity := b2.Body_GetLinearVelocity(entity.body_id);

            velocity[0] = 0;

            if !is_grounded {
                velocity[1] -=PLAYER_GRAVITY;
            }

            if raylib.IsKeyDown(raylib.KeyboardKey.RIGHT) {
                velocity[0] = PLAYER_MOVE_VELOCITY;
            }
            if raylib.IsKeyDown(raylib.KeyboardKey.LEFT) {
                velocity[0] = -PLAYER_MOVE_VELOCITY;
            } 
            if raylib.IsKeyDown(raylib.KeyboardKey.UP) && is_grounded {
                velocity[1] = PLAYER_JUMP_VELOCITY;
            } 
            if raylib.IsKeyDown(raylib.KeyboardKey.DOWN) {
                
            }

            b2.Body_SetLinearVelocity(entity.body_id, velocity);

            // Death boundary check
            if player_pos.x > DEATH_BOUNDARY || player_pos.y > DEATH_BOUNDARY || player_pos.x < -DEATH_BOUNDARY || player_pos.y < -DEATH_BOUNDARY {
                // Mark the level to restart
                state.should_restart = true;
            }
        }
    }
}

update_camera :: proc(state: ^GameState) {
    // Because there can technically be multiple controlleable players
    // We use the first player as the decided for when to "push" the camera
    // However, if the first player is aready perfectly in frame or is deleted or inactive, other players can have a say in this

    for entity in state.world.entities {
        if entity.is_deleted || !entity.is_active {
            continue; // Always ignore deleted entities + ignore inactive entities
        }

        if player, ok := entity.data.(Player); ok {
            // Check if the current player is outside the camera "bounds" based on the padding value
            // if they are shift the camera over accordingly
            // break out of the loop

            player_pos := b2.Body_GetPosition(entity.body_id)

            touching_bounds := false;

            diff_x_left := (player_pos[0] - PLAYER_RADIUS) - (state.world.camera_pos[0] - (CAMERA_WIDTH * 0.5) + CAMERA_PADDING);
            if diff_x_left < 0 {
                state.world.camera_pos[0] += diff_x_left;
                touching_bounds = true;
            }
            diff_x_right := (player_pos[0] + PLAYER_RADIUS) - (state.world.camera_pos[0] + (CAMERA_WIDTH * 0.5) - CAMERA_PADDING);
            if diff_x_right > 0 {
                state.world.camera_pos[0] += diff_x_right;
                touching_bounds = true;
            }
            diff_y_bottom := (player_pos[1] - PLAYER_RADIUS) - (state.world.camera_pos[1] - (CAMERA_HEIGHT * 0.5) + CAMERA_PADDING);
            if diff_y_bottom < 0 {
                state.world.camera_pos[1] += diff_y_bottom;
                touching_bounds = true;
            }
            diff_y_top := (player_pos[1] + PLAYER_RADIUS) - (state.world.camera_pos[1] + (CAMERA_HEIGHT * 0.5) - CAMERA_PADDING);
            state.world.camera_pos[1] += max(0.0, diff_y_top);
            if diff_y_top > 0 {
                state.world.camera_pos[1] += diff_y_top;
                touching_bounds = true;
            }

            if touching_bounds {
                break;
            }
        }
    }
}

// Box2d Event handler
handle_events :: proc(state: ^GameState) {
    // Check for interaction events (Doors, Triggers, Collectibles)
    events := b2.World_GetSensorEvents(state.world.box_world_id)

    for i in 0..< events.beginCount {
        event := events.beginEvents[i];

        sensor := (^Entity)(b2.Shape_GetUserData(event.sensorShapeId));
        visitor := (^Entity)(b2.Shape_GetUserData(event.visitorShapeId));

        if player, ok := visitor.data.(Player); ok && visitor.is_active {
            #partial switch &variant in sensor.data {
                // If the player touches a trigger then toggle all associated entities
                // Also play a sound and start a count down timer widget thingy
                case Trigger: {
                    fmt.println("Triggered");

                    toggle_associated(state, sensor.color);

                    append(&state.world.timers, Timer {
                        color = sensor.color,
                        allotted_time = variant.allotted_time,
                        start_time = state.current_time
                    });
                    
                    // Mark this trigger as deleted so we dont draw it or get events from it
                    sensor.is_deleted = true;

                    // Make this trigger no longer send events
                    // We must always maintain the rep invariant that a deleted sensor should no longer have sensor events
                    b2.Shape_EnableSensorEvents(event.sensorShapeId, false);
                }
                // If the player touches a door, then the level is completed
                case Door: {
                    fmt.println("Door");

                    // Mark this door as deleted so we dont draw it or get events from it
                    sensor.is_deleted = true;

                    // Make the door no longer send events
                    b2.Shape_EnableSensorEvents(event.sensorShapeId, false);
                }
            }
        }
    }
}

// Check all active timers for whether they are complete
// Also draw timers on the screen
// If a timer finished we toggle all associated entities
update_timers :: proc(state: ^GameState) {
    // Cleanup any old timers first
    new_timers := make([dynamic]Timer, 0, len(state.world.timers));

    for timer, index in state.world.timers {
        elapsed_time := state.current_time - timer.start_time;

        // Toggle the associated objects
        if elapsed_time > timer.allotted_time {
            fmt.println("Elapsed");

            toggle_associated(state, timer.color);
        }
        else {
            append(&new_timers, timer);
        }
    }

    delete(state.world.timers);
    state.world.timers = new_timers;
}

LAST_INPUT_THRESHOLD :: 5.0
UI_TRANSITION_TIME :: 1.0
UI_MARGIN :: 20
UI_PADDING :: 6
BUTTON_SIZE :: 40
UI_ALPHA :: 150
FONT_COLOR :: raylib.Color {0, 255, 255, 255}
FONT_SIZE :: 40
FONT_SPACE :: 1

draw_screen_widgets :: proc(state: ^GameState) {
    // Draw all of the current timers
    for timer, index in state.world.timers {
        elapsed_time := state.current_time - timer.start_time;
        fraction := elapsed_time / timer.allotted_time;


    }

    // Draw the level label
    // use the elapsed time for a smooth transition in
    {
        transition := (state.current_time - state.world.start_time) / UI_TRANSITION_TIME;
        alpha := u8(UI_ALPHA * math.smoothstep(f32(0.0), 1.0, transition));

        label_top_left := [2]f32 {UI_MARGIN, UI_MARGIN}
        text := strings.clone_to_cstring(fmt.tprint(state.level_index));
        defer delete(text);

        color := raylib.Color {FONT_COLOR.x, FONT_COLOR.y, FONT_COLOR.z, alpha};

        raylib.DrawTextEx(raylib.GetFontDefault(), text, label_top_left, FONT_SIZE, FONT_SPACE, color)
    }

    // Draw the controls helpers if the user hasnt inputted anything recently
    if (state.current_time - state.last_input_time) > LAST_INPUT_THRESHOLD {
        transition := ((state.current_time - state.last_input_time) - LAST_INPUT_THRESHOLD) / UI_TRANSITION_TIME;
        alpha := u8(UI_ALPHA * math.smoothstep(f32(0.0), 1.0, transition));

        helper_size := [2]f32 {3 * BUTTON_SIZE + 4 * UI_PADDING, 4 * BUTTON_SIZE + 5 * UI_PADDING};
        helper_top_left := [2]f32 {UI_MARGIN, WINDOW_HEIGHT * 0.5 - 0.5 * helper_size[1]};

        color := raylib.Color {0, 0, 0, alpha};

        raylib.DrawRectangleV(helper_top_left, helper_size, color);
    }
}

// Checks the levels win condition
// Current win condition is if all of the doors have been visited
check_completion :: proc(state: ^GameState) {
    // Technically we can make this alot more efficient by counting the total doors once at the beginning
    // and then decrementing whenever we delete a door, but alas
    door_remaining: bool = false;

    for entity in state.world.entities {
        if entity.is_deleted {
            continue; // Always ignore deleted entities
        }

        if door, ok := entity.data.(Door); ok {
            door_remaining = true;
        }
    }

    state.level_complete = !door_remaining;
}