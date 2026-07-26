package main

import "core:math"
import "base:intrinsics"
import "core:slice"
import "vendor:raylib"
import b2 "vendor:box2d"

/*
    The world will be filled with all sorts of things
    For instance
        Platforms
        Moving Platforms
        Doors
        Coins
        Triggers
    
    These things can all have a color associated with them, or no color

    if there is a color associated with them, they will only "appear" when
    the player interacts with the Trigger of the associated color
    When interaction with the Trigger happens, the Trigger dissapears, and all items with the associated color are instanced
    they will dissapear after the timer associated with that color reaches 0

    If there is no color associated with them, they are permanently instanced in the world and not removed

    Now because levels will be relatively small, a simple way to represent our levels is to just have a list of typed unions

    One thing is that if we never add or remove objects from our world, they always have a fixed array index
    This means we can associate a particular object with a physics object or smth, and it will never change where it points to
*/

// We need to be able to map an entity to a box2d rigid body for some types of entities
// this is so we can do things like push the player around, or move a moving platform

// we need to be able to do the following
// for instance we need to know if the player is touching the ground
// we need to know if the player is touching a door or a coin etc
// grab the players active location for drawing purposes

// we can store a pointer to our entity on the rigidbody

// Used when drawing stuff when they need an outline
OUTLINE_SIZE :: 0.1

// Player circumference/width in world units
PLAYER_RADIUS :: 1.0

// Door width + height
// The total height will be the rects height + the door width / 2
DOOR_WIDTH :: 2.0
DOOR_RECT_HEIGHT :: 1.25
DOOR_HEIGHT :: DOOR_RECT_HEIGHT + (DOOR_WIDTH / 2.0)
DOOR_Y_OFFSET :: (DOOR_HEIGHT - intrinsics.constant_floor(DOOR_HEIGHT)) / 2 // Use this if you want it to be aligned to the grid
DOOR_HANDLE_WIDTH :: 0.4

TRIGGER_RADIUS :: 0.8
TRIGGER_NOTCH_WIDTH :: 0.2
TRIGGER_NOTCH_HEIGHT :: 0.2
TRIGGER_Y_OFFSET :: TRIGGER_RADIUS - intrinsics.constant_ceil(TRIGGER_RADIUS) // Use this if you want it to be aligned to the grid

INACTIVE_OPACITY :: 0.2

Collision_Categories :: enum u64 {
    // 0x1 is for the default shapes created
    Platforms = 0x00000002,
    Player    = 0x00000004
};

// When we initialize the world, we need to create all of the box2d bodies for all of our entities
// so basically all we do is iterate through every entity in entities
// and based on the type of the entity, we create a specific box2d body, and set as active based on whether or not it is an active color
init_world :: proc(template: WorldTemplate) -> World {
    world := World {
        camera_pos = template.camera_pos,
        entities = slice.clone(template.entities),
        start_time = f32(raylib.GetTime())
    }

    world_def := b2.DefaultWorldDef();
    world_id := b2.CreateWorld(world_def);
    world.box_world_id = world_id;

    for &entity in world.entities {
        if entity.is_deleted {
            continue; // Always ignore deleted entities
        }

        body_def := b2.DefaultBodyDef();
        body_def.userData = &entity;
        shape_def := b2.DefaultShapeDef();
        shape_def.userData = &entity;

        switch &variant in entity.data {
            case Player: {
                body_def.type = b2.BodyType.dynamicBody;
                body_def.position = entity.start_position;
                body_def.fixedRotation = true;
                body_def.gravityScale = 0.0;

                entity.body_id = b2.CreateBody(world_id, body_def);

                circle := b2.Circle {
                    radius = PLAYER_RADIUS
                };

                shape_def.enableSensorEvents = true;
                shape_def.material.friction = 0.0;

                shape_def.filter.categoryBits = u64(Collision_Categories.Player);
                
                entity.shape_id = b2.CreateCircleShape(entity.body_id, shape_def, circle);
            }
            case Door: {
                body_def.type = b2.BodyType.staticBody;
                body_def.position = entity.start_position;
                entity.body_id = b2.CreateBody(world_id, body_def);

                box_shape := b2.MakeBox(DOOR_WIDTH / 2.0, DOOR_HEIGHT / 2.0);
                shape_def.isSensor = true;
                shape_def.enableSensorEvents = true;

                entity.shape_id = b2.CreatePolygonShape(entity.body_id, shape_def, box_shape);
            }
            case Trigger: {
                body_def.type = b2.BodyType.staticBody;
                body_def.position = entity.start_position;
                entity.body_id = b2.CreateBody(world_id, body_def);

                circle := b2.Circle {
                    radius = TRIGGER_RADIUS
                };

                shape_def.isSensor = true;
                shape_def.enableSensorEvents = true;

                entity.shape_id = b2.CreateCircleShape(entity.body_id, shape_def, circle);
            }
            case Shape: {
                body_def.type = (variant.is_dynamic) ? b2.BodyType.dynamicBody : b2.BodyType.staticBody;
                body_def.position = entity.start_position;
                entity.body_id = b2.CreateBody(world_id, body_def);

                switch shape in variant.data {
                    case Rectangle: {
                        box_shape := b2.MakeBox(shape.size[0] * 0.5, shape.size[1] * 0.5);
                        entity.shape_id = b2.CreatePolygonShape(entity.body_id, shape_def, box_shape);
                    }
                    case Circle: {
                        circle := b2.Circle {
                            radius = shape.radius
                        };

                        entity.shape_id = b2.CreateCircleShape(entity.body_id, shape_def, circle);
                    }
                }
            }
        }

        set_active(&entity, entity.is_active); // Initializes the entities collision layers etc based on its activity level
    }

    world.timers = make([dynamic]Timer, 0, 8);

    return world;
}

delete_world :: proc(world: ^World) {
    b2.DestroyWorld(world.box_world_id);
    delete(world.timers);
}

// @TODO: Some sort of world destroy and also destroy box 2d world or smth, so you can change levels

world_to_screen_pos :: proc(state: ^GameState, world_pos: [2]f32) -> [2]f32 {
    screen_pos := world_pos - state.world.camera_pos;
    screen_pos *= PIXEL_PER_WORLD_UNIT;
    screen_pos[1] *= -1.0;
    screen_pos += {CAMERA_WIDTH * PIXEL_PER_WORLD_UNIT, CAMERA_HEIGHT * PIXEL_PER_WORLD_UNIT} * 0.5;

    return screen_pos;
}

SHADOW_LEVEL :: 0.8
SHADOW_DIST :: 0.6
SHADOW_ANGLE :: math.PI * 0.25 * 5 // in degrees

// is_shadow: Whether the current draw world call is for the shadow pass or not
// The shadow pass just draws a drop shadow
draw_world :: proc(state: ^GameState, is_shadow: bool) {
    for entity in state.world.entities {
        if entity.is_deleted {
            continue; // Always ignore deleted entities
        }

        // Note: Raylib treats the top left corner as (0, 0)
        // However we want to treat the center of the screen as (0, 0)
        // this way when our camera is at (0, 0) it looks proper

        color_light: raylib.Color;
        color_dark: raylib.Color;

        shadow_color := BACKGROUND_COLOR;
        shadow_color.r = u8(f32(shadow_color.r) * SHADOW_LEVEL);
        shadow_color.g = u8(f32(shadow_color.g) * SHADOW_LEVEL);
        shadow_color.b = u8(f32(shadow_color.b) * SHADOW_LEVEL);

        if is_shadow {
            color_light = shadow_color;
            color_dark = shadow_color;
        }
        else {
            color_light = COLOR_MAP_LIGHT[entity.color];
            color_dark = COLOR_MAP_DARK[entity.color];
        }

        if !entity.is_active {
            // Inactive entities dont get shadows
            if is_shadow {
                continue;
            }

            // @TODO: Maybe change this so that we premultiply the color components instead of the alpha
            color_light.a = u8(math.round(f32(255 * INACTIVE_OPACITY)))
            color_dark.a = u8(math.round(f32(255 * INACTIVE_OPACITY)))
        }

        entity_pos := b2.Body_GetPosition(entity.body_id);

        if is_shadow {
            entity_pos += {math.cos_f32(SHADOW_ANGLE), math.sin_f32(SHADOW_ANGLE)} * SHADOW_DIST;
        }

        switch variant in entity.data {
            case Player: {
                draw_pos := world_to_screen_pos(state, entity_pos);
                raylib.DrawCircleV(draw_pos, PLAYER_RADIUS * PIXEL_PER_WORLD_UNIT, color_dark);
                raylib.DrawCircleV(draw_pos, (PLAYER_RADIUS - OUTLINE_SIZE) * PIXEL_PER_WORLD_UNIT, color_light);
            }
            case Door: {
                // Shape is composed of a rectangle + semi circle
                // Rectangle takes up 2 units, semi circle take up 1 unit
                rectangle_top_left := world_to_screen_pos(state, entity_pos + {-DOOR_WIDTH * 0.5, DOOR_RECT_HEIGHT - (DOOR_HEIGHT / 2.0)});
                circle_center := world_to_screen_pos(state, entity_pos + {0.0, DOOR_RECT_HEIGHT - (DOOR_HEIGHT / 2.0)});
                inset_top_left := world_to_screen_pos(state, entity_pos + {-DOOR_WIDTH * 0.5 + OUTLINE_SIZE, DOOR_RECT_HEIGHT - (DOOR_HEIGHT / 2.0)});
                crack_top_left := world_to_screen_pos(state, entity_pos + {-OUTLINE_SIZE * 0.5, DOOR_HEIGHT * 0.5});
                handle_a_top_left := world_to_screen_pos(state, entity_pos + {-DOOR_HANDLE_WIDTH - OUTLINE_SIZE * 1.5, 0});
                handle_b_top_left := world_to_screen_pos(state, entity_pos + {OUTLINE_SIZE * 1.5, 0});

                // Base shape
                raylib.DrawRectangleV(rectangle_top_left, {DOOR_WIDTH, DOOR_RECT_HEIGHT} * PIXEL_PER_WORLD_UNIT, color_dark);
                raylib.DrawCircleSector(circle_center, (DOOR_WIDTH / 2.0) * PIXEL_PER_WORLD_UNIT, 0.0, -180.0, 45, color_dark);

                // Inset shape
                raylib.DrawRectangleV(inset_top_left, {DOOR_WIDTH - 2.0 * OUTLINE_SIZE, DOOR_RECT_HEIGHT - OUTLINE_SIZE} * PIXEL_PER_WORLD_UNIT, color_light);
                raylib.DrawCircleSector(circle_center, (DOOR_WIDTH / 2.0 - OUTLINE_SIZE) * PIXEL_PER_WORLD_UNIT, 0.0, -180.0, 45, color_light);

                raylib.DrawRectangleV(crack_top_left, {OUTLINE_SIZE, DOOR_HEIGHT} * PIXEL_PER_WORLD_UNIT, color_dark); // Door Crack
                raylib.DrawRectangleV(handle_a_top_left, {DOOR_HANDLE_WIDTH, OUTLINE_SIZE} * PIXEL_PER_WORLD_UNIT, color_dark); // Door Handles
                raylib.DrawRectangleV(handle_b_top_left, {DOOR_HANDLE_WIDTH, OUTLINE_SIZE} * PIXEL_PER_WORLD_UNIT, color_dark);
            }
            case Trigger: {
                draw_pos := world_to_screen_pos(state, entity_pos);
                notch_top_left := world_to_screen_pos(state, entity_pos + {-TRIGGER_NOTCH_WIDTH * 0.5, TRIGGER_RADIUS + TRIGGER_NOTCH_HEIGHT});
                
                raylib.DrawRectangleV(notch_top_left, {TRIGGER_NOTCH_WIDTH, TRIGGER_NOTCH_HEIGHT + TRIGGER_RADIUS} * PIXEL_PER_WORLD_UNIT, color_dark); // Notch shape
                raylib.DrawCircleV(draw_pos, TRIGGER_RADIUS * PIXEL_PER_WORLD_UNIT, color_dark); // Outline
                raylib.DrawCircleV(draw_pos, (TRIGGER_RADIUS - OUTLINE_SIZE) * PIXEL_PER_WORLD_UNIT, color_light); // Base shape
                raylib.DrawCircleSector(draw_pos, (TRIGGER_RADIUS - 2.0 * OUTLINE_SIZE) * PIXEL_PER_WORLD_UNIT, -90, -400, 45, color_dark);

            }
            case Shape: {
                switch shape in variant.data {
                    case Rectangle: {
                        rectangle_top_left := world_to_screen_pos(state, entity_pos + {-shape.size[0], shape.size[1]} * 0.5);
                        inset_size := shape.size - OUTLINE_SIZE * 2.0;
                        inset_top_left := world_to_screen_pos(state, entity_pos + {-inset_size[0], inset_size[1]} * 0.5);

                        raylib.DrawRectangleV(rectangle_top_left, shape.size * PIXEL_PER_WORLD_UNIT, color_dark);
                        raylib.DrawRectangleV(inset_top_left, inset_size * PIXEL_PER_WORLD_UNIT, color_light);
                    }
                    case Circle: {
                        draw_pos := world_to_screen_pos(state, entity_pos);
                        raylib.DrawCircleV(draw_pos, shape.radius * PIXEL_PER_WORLD_UNIT, color_dark);
                        raylib.DrawCircleV(draw_pos, (shape.radius - OUTLINE_SIZE) * PIXEL_PER_WORLD_UNIT, color_light);
                    }
                }
                
            }
        }

        if(state.debug_mode) {
            // draw_pos := world_to_screen_pos(state, entity_pos)
            // raylib.DrawCircleV(draw_pos, 10.0, raylib.PURPLE);
        }
    }
}

// Used to initialize a new World
// Contains all of the initial state that you want a world to contain
WorldTemplate :: struct {
    entities: []Entity,
    camera_pos: [2]f32,
}

// The world should contain everything that would be reset upon starting a new level
World :: struct {
    box_world_id: b2.WorldId,
    entities: []Entity,
    camera_pos: [2]f32,
    timers: [dynamic]Timer,  // List of all active timers
    start_time: f32,         // Time at which this world was initialized
}

Timer :: struct {
    color: Color,     // Associated color
    allotted_time: f32, // How much time this timer starts with
    start_time: f32   // The time at which this timer started, we can use this to calculate the elapsed time
}

// An entity is anything in the world
Entity :: struct {
    // @TODO: Add a start_rotation field
    start_position: [2]f32, // This is the objects initial position, dont change this and expect the entity to move
    body_id: b2.BodyId,     // Reference to the box2d body
    shape_id: b2.ShapeId,   // Reference to the box2d shape
    color: Color,           // Associated color
    is_active: bool,        // Whether this should be treated as active. You can set this field when you initialize the entity, however, do not set this field directly, otherwise collision stuff will be screwed
    is_deleted: bool,       // Whether this entity should be treated as deleted from the world (this helps us get around the issue of reallocating entities etc)
    data: union {
        Player,
        Door,
        Trigger,
        Shape,
    }
};

// Switches the activity level of the entity
set_active :: proc(entity: ^Entity, is_active: bool) {
    if entity.is_deleted {
        // This should only be called on non deleted entities (but i added a check anyways)
        return;
    }

    entity.is_active = is_active;

    filter := b2.DefaultFilter();

    #partial switch variant in entity.data {
        case Shape: {
            if entity.is_active {
                filter.maskBits = ~u64(0);                                  // Collide with everything
                filter.categoryBits = u64(Collision_Categories.Platforms);  // Make this a platform collider
                b2.Shape_SetFilter(entity.shape_id, filter);

                // @TODO: Check if this is currently intersecting a player
                // if so kill the player

                // for this intersection we can check against a sphere that is slightly smaller than the player, this way we afford them leeway
                // we may also want to move this test to be a general check that is performed every frame, so the player can get crushed by stuff
                
                // b2.test
            }
            else {
                // Inactive shapes do not interact with the player (maybe make it so they dont interact with anything)
                filter.maskBits &~= u64(Collision_Categories.Player);       // Collide with everything but the player
                filter.categoryBits = 0x1                                   // Put this in the default collider group
                b2.Shape_SetFilter(entity.shape_id, filter);
            }
        }
        case Trigger, Door: {
            if entity.is_active {
                b2.Shape_EnableSensorEvents(entity.shape_id, true);
            }
            else {
                b2.Shape_EnableSensorEvents(entity.shape_id, false);
            }
        }
    }
}

// Flips the active state for all entities that have this color
toggle_associated :: proc(state: ^GameState, color: Color) {
    for &entity in state.world.entities {
        if entity.is_deleted {
            continue; // Always ignore deleted entities
        }

        if entity.color == color {
            set_active(&entity, !entity.is_active);
        }
    }
}

Color :: enum {
    none,
    red,
    blue,
    yellow,
    purple,
    orange,
}

COLOR_MAP_LIGHT := [Color]raylib.Color{
	.none = {186, 186, 186, 255},
    .red = {255, 140, 140, 255},
    .blue = {207, 233, 255, 255},
    .yellow = {255, 250, 150, 255},
    .purple = {186, 123, 209, 255},
    .orange = {255, 194, 133, 255},
};

COLOR_MAP_DARK := [Color]raylib.Color{
	.none = {143, 143, 143, 255},
    .red = {214, 86, 86, 255},
    .blue = {116, 171, 219, 255},
    .yellow = {245, 237, 95, 255},
    .purple = {152, 60, 186, 255},
    .orange = {245, 159, 73, 255},
};

Player :: struct {

}

Door :: struct {

}

Trigger :: struct {
    allotted_time: f32 // When we create a timer for this trigger, how much time should it have
}

Shape :: struct {
    // @TODO: Dynamic shapes should be drawn with a different overlay texture
    is_dynamic: bool, // Whether this should be treated as a dynamic moveable object with gravity etc
    guide_points: [][2]f32, // A list of points this shape moves towards in order, when dynamic, the shape can rotate but not be pushed around

    data: union {
        Rectangle,
        Circle
    }
}

Rectangle :: struct {
    size: [2]f32
}

Circle :: struct {
    radius: f32
}