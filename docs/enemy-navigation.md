# Enemy movement and rescued NPCs

Villagers and fishermen share `Assets/Scripts/ground_pathfinder.gd`. Clear
routes use direct movement. Blocked routes use a local A* search over collision-
sampled ground, checking capsule clearance, slopes, corners, and missing ground.
Searches stop after 192 visited cells and share a 1.5 ms planning budget per
physics frame. A round-robin queue advances searches over multiple frames, with
weak references so deleting an actor also releases its pending work. Valid routes
stay cached until the target moves, the route ends short, or an obstacle blocks
it. Failed routes wait before retrying. Nearby enemies spread apart; attacks
require a clear line through world geometry.

Steering and clearance checks run at roughly 12.5 Hz with enough lookahead for
the movement between checks. Waypoint changes refresh steering immediately.
Physics query objects are reused, and terrain probes remember which ray height
works for the imported collision. The planner finishes its current expansion
before yielding, so a single unusually slow physics query can exceed the budget.

The existing islands do not require navigation-mesh baking. The planner samples
world collision layer 1. Enemy actors stay on layer 2 while hostile. Defeated
actors immediately move to layer 0 with a world-only collision mask, disable
detection areas, and ignore the player in both directions. Their root shape stays
enabled so cleansing and restored walking remain grounded.

Spawn positions and collision dimensions are captured after wave spawners finish
setting world position and scale. Rescued villagers retain the same nonblocking
configuration when loaded as shrine allies.

Imported terrain can miss ground rays that begin inside its collision bounds.
The planner retries a missed ray from above the island, retaining the same slope
and drop limits. Conversion and new shrine targets clear cached combat routes.
Restored walking animations follow actual horizontal movement, with Idle while
blocked and a fresh route for ordinary escape movement.
Ordinary escapes use short grounded destinations to avoid searching across the
ocean for an actor that only remains for three seconds.

Run `tests/enemy_pathfinding_test.gd` for actual movement around obstacles,
obstacle removal, water-gap safety, and collision checks during and after both
NPC transformations.

`tests/converted_villager_movement_test.gd` exercises actual conversions on the
full Island 6 scene, shrine arrivals, a blocked ally, and the normal escape timer.

`tests/pathfinding_budget_test.gd` checks several queued routes, fairness,
cancellation, deleted actors, static-route reuse, and moving targets.
