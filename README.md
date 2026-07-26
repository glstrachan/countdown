A platforming game about count downs.

There will be buttons the user can press.

A button can trigger certain objects in the world to be spawned.

For instance pressing a blue button can spawn in a blue door, or a blue collectible, or a blue platform.

When you press a button, the associated items will despawn after some time based on a countdown.

So a really simple level could have a blue button, which you press, it spawns in a blue door, which allows you to complete the level.

A more complex level could be, you press a blue button which makes a platform appear. The plaform allows you to jump across to the other side to exit via a door.

Levels requirements can become more complex, for instance you may need to press a button, which causes a platform to spawn, allowing you to reach another button.

We can target one screen resolution to keep things simple.

TODO:
Make it so that when an inactive platform respawns where the player is, the player gets killed
Add moving platforms
Add dynamic physics objects
L4: Disable an obstacle
L5: Collect timers in the correct order
L6: 

Later:
Get foreground and background system working
Get AO working
Can probably merge like almost all of the for each entity loops into one loop
Make it so when u respawn, the players position on the screen doesnt change

Player
    Active
    Can be controlled
    Inactive
    Cannot be controlled

Platforms
    Active
    Can collide with the player
    Inactive
    Cannot collide with the player

Door
    Active
    Can collide with the player
    Inactive
    Cannot collide with the player