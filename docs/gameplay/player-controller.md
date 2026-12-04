# Patchesse player controller — Phase B

## Scene and authority

`scenes/player/player.tscn` attaches `scripts/player_controller.gd` to a
`CharacterBody2D`. The root character scene has a `CapsuleShape2D`, an
`InteractionArea`, a `Camera2D`, and a separate vector-drawn
`PatchessePlaceholder`. The controller owns only avatar motion and station
proximity. Python remains authoritative for scientific state, commands,
simulation time, and telemetry.

## Movement configuration

Movement values are exported on the controller and set in the player scene:

| Export | Default | Purpose |
|---|---:|---|
| `walk_speed` | 145 px/s | Normal movement. |
| `sprint_speed` | 235 px/s | Movement while Shift is held. |
| `crouch_speed` | 78 px/s | Reduced movement while Ctrl is held. |
| `jump_duration` | 0.36 s | Duration of the visual jump. |
| `jump_visual_height` | 18 px | Maximum visual offset of the placeholder. |

`InputManager.get_movement_vector()` uses `Input.get_vector()` for the four
movement actions and normalizes any vector whose magnitude exceeds 1. Movement
sets `velocity` from that direction and the selected speed, then calls
`move_and_slide()` in `_physics_process()`. The physics body therefore keeps
the same floor-plane collision during a jump.

Priority is explicit: crouch selects crouch speed and suppresses jump; when
crouch is not held, sprint selects sprint speed; otherwise walk speed applies.
Jump can combine with walking or sprinting and selects the jump animation for
the visual layer. Its remaining duration is clamped to zero. It has no physical
height, collider change, or collision bypass.

## Collision, camera, and stations

The player is on collision layer 1 and masks layer 1. Room walls are layer 1;
station `StaticBody2D` nodes include layer 1 and are solid to the player. The
interaction `Area2D` masks layer 2, which is included on station bodies. The
area selects the nearest body in group `interactable` and emits a prompt change
when that selection changes. E emits an interaction only for that nearest
body. The world coordinator checks proximity again before opening a panel.

The room is bounded at x=16–944 and y=16–624; the player camera clamps to
0–960 by 0–640 and uses position smoothing. The initial spawn is (480, 420).
Stations are centered at (260, 230) and (700, 230), with a 42 px radius
interaction area.

## Animation placeholder

The provisional drawing exposes idle, walk, run, crouch, and jump states with
four facing directions. Run, crouch, and jump use distinct colors; two drawing
frames advance at state-specific intervals. The floor shadow remains grounded
while only the drawn body rises. This is temporary original geometric art,
not the approved final Patchesse design.

The current controller approaches the configured target velocity with exported acceleration and deceleration. Focused text fields and station overlays stop the body immediately. The visual jump leaves the collision shape unchanged. See [collision architecture](collision-architecture.md) for the new facility geometry.

## Automated evidence

`tests/movement_smoke_test.gd` drives keyboard events through a live
`CharacterBody2D` and asserts changes in position for WASD and arrows, diagonal
normalization, speed differences, jump return, wall response, proximity
interaction, control recovery, and movement while the Python clock is paused.
The current run used Godot 4.7.2 and passed. The functional UI/API test also
loads `mission_control.tscn` and checks station prompts and panel recovery.
