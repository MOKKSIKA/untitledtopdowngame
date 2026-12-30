# Handoff

Top-down 2D survival game. Godot 4.7.2, GDScript only, mobile renderer. Written on 2026-12-30 for whoever works on this next, person or AI.

**Status:** everything listed under "What works" is in the game. 19 of the 20 test files passed on the current code. The 20th, `settings_test.gd`, was last run in an earlier work session; it needs a real window and goes fullscreen for a moment.

**Backup:** the project is in git, with a public copy at https://github.com/MOKKSIKA/untitledtopdowngame. Push after each work session.

## What works

### World
- Generated from a seed: 2048 x 2048 tiles, about 60% ocean, 8–12 continents. It repeats at the edges, so you can walk around it.
- Each world keeps its seed in its save file.
- Chunks of 32 x 32 tiles, built on worker threads and shown one per frame.
- Dual-grid ground: soils, sands with their wet kinds, grasses, exposed stone, animated see-through water.
- Trees and rocks turn see-through when she walks behind them. Shrubs shake, drop leaves and rustle.
- Small pixel-aligned shadows, warm on warm ground and cold on cold ground.

### Playing
| Action | Control |
|---|---|
| Walk, 8 directions | WASD |
| Hit or break; place a house or crate | left mouse button |
| Pick berries, make a crafting stump, craft, open doors and crates, switch building | right mouse button |
| Eat the selected food | right mouse button |
| Inventory | E |
| Choose a hotbar slot | 1–8, mouse wheel or click |
| Pause | Esc |

- Everything that can be broken has hp. Knives are better on plants and wood, the hammer on stone.
- A broken tree falls and leaves a stump. A stump plus a stone becomes a crafting stump.
- Plants, trees and berries grow back after 600 seconds of play. Stones do not.
- Digging with the shovel gives clay. It uncovers soil, or wet sand under dry sand. Stone cannot be dug.
- Items lie on the ground, slide together into stacks and fly to her when she is close.
- The inventory has 8 slots, which are the hotbar, and a grid with 24 more that are bought 8 at a time. Their locks break open.
- The first tab is the inventory, the second one the map. A map item put into its slot is used up and unlocks it. It shows where she has been, also before that. The other 2 tabs show empty pages, and the gear slots around the character are only a picture so far.
- 9 recipes in 3 tabs: rope, flax paper, blueprint sheet, two knives, hammer, shovel, map, crate.

### Hunger
- A full bar lasts 20 minutes of play. Berries fill 10%, rye 15%.
- At zero she faints and wakes at the world's starting point with half a bar. She keeps her things.

### Houses and crates
- 8 house designs, placed with a blueprint sheet. They cannot be broken; the user wants it that way.
- Right-click the door to go in, walk down to leave. All houses share one interior style, in three widths.
- Crates hold 16 stacks, stand indoors or outdoors, and give everything back when broken.

### Menus, saving and sound
- Main menu, worlds (create, play, delete), settings (volume, fullscreen), pause menu with a Save button.
- Autosave every 30 seconds, plus saving on every normal way out. A message at the top says when it saves or fails.
- Saves go to a second file that then replaces the first, so a crash halfway does not damage the world.
- Sounds for steps on grass, sand, soil and wood, and for hits, falling trees, boulders, digging, leaves and doors.

## What did not work the first time

Worth knowing, so nobody repeats it.

| What happened | What is there now |
|---|---|
| Plain tile edges looked wrong | Dual grid |
| The first pick-up system was disliked | Everything has hp and is broken by hitting |
| Shadows shaped like the whole object were disliked | Simple ovals, and strips under houses |
| The seed changed when the game was stopped from the editor, because that skips saving on exit | The seed is written as soon as it is made, and there is an autosave |
| Item drops looked too aggressive | Slower, lower hop (0.8 s) |
| Footsteps were too loud, twice | -19 dB, with small changes in timing and volume |
| Houses could be broken | Removed |
| Wallpaper and floor were swapped, because the floorboards were mistaken for bricks | Swapped back |
| The pink sand was taken for a new kind | It is wet white sand. The bright red one is wet red sand |
| Renaming a function broke tests that called it | Search `tests/` too before renaming anything |

The last lesson about tests: a script error can stop a test halfway and it still ends with "0 failed". Look for `SCRIPT ERROR` in the output as well.

## Known gaps

**Not checked**
- **Nobody has judged the sound mix as a whole.** Volumes were set from measurements, not by ear.
- Sand and soil steps were filtered to remove hiss. They may sound thin.
- Only tried on this Windows PC. No exported build has been made.

**Limits in the game**
- While a blueprint sheet or crate is selected, you cannot chop, pick berries or craft. With a sheet you also cannot open doors.
- A house put in the wrong place stays there, and the sheet is gone.
- If you quit inside a house, you start in front of its door.
- Dark items and crates are hard to see on the dark indoor floor.
- Walking on stone uses the soil sound. Placing things, crafting, eating and picking up items are silent.
- Every house has the same room, whatever it looks like outside.

**Unfinished**
- The Coop button is disabled; nothing is behind it.
- Rope, clay and the ores have little or no use yet. There is no health, danger or day and night.
- Animals, clothes, hair, beds, workbenches and the male character have folders or art, but are not in the game.
- Temporary pictures: `ropeitem.png`, `flaxpaperitem.png` and `blueprintitem.png` in `assets/sprites/items/materials`. Salt uses the picture of its rock.
- `node_2d.tscn` is an empty scene that nothing uses.

## Where things are

| File | Job |
|---|---|
| `main.gd`, `main.tscn` | Puts everything together, loads and saves |
| `world/world_generator.gd` | Makes the world from the seed |
| `world/ground.gd` | Dual grid, picks the edge tiles |
| `world/world.gd` | Shows chunks; digging, building, regrowing |
| `world/objects.gd` | Trees, rocks and plants of one chunk |
| `world/breaker.gd` | What the mouse points at, hitting and right-clicking; hp and drops of everything |
| `world/builder.gd` | Preview and placing of houses and crates |
| `world/room.gd` | House interiors |
| `world/crate.gd`, `world/crates.gd` | Crates |
| `world/drops.gd` | Items on the ground |
| `player/hunger.gd` | Hunger, food, fainting |
| `inventory/inventory.gd` | Items, recipes, slots |
| `inventory/inventory_screen.gd` | Hotbar, inventory and crate screen |
| `inventory/map_page.gd` | Map tab, and where she has been |
| `inventory/lock.gd` | Lock on a slot and how it opens |
| `menu/` | Menus, settings, world files, saving message |

Numbers worth tuning are constants at the top of each file.

**How a house interior works:** the room is drawn over the world at the door, and she never really leaves. The world is hidden, and she collides with physics layer 2 instead of 1. Crates and dropped items carry a `home`, the tile of their house, so they only show up in the right place.

**Saves** are JSON files in `%APPDATA%/Godot/app_userdata/untitledtopdowngame/worlds/`. Numbers come back as floats, so loading code checks for `float`. Objects from the generator are not saved, only what changed. **Changing the generator therefore changes existing worlds.**

## Tests

Each file in `tests/` starts with the command to run it, for example:

```
godot --headless --path . --script res://tests/crate_test.gd
```

- They use their own folders and never touch real worlds.
- `house_test.gd` is much faster with `--fixed-fps 60`.
- `settings_test.gd` needs a real window, so no `--headless`.
- "Parse JSON failed" in the pause and worlds tests and the `decompress` error in the map test are expected. They load damaged files on purpose.

## Working with the user

- They draw the art and record the sounds. Do not change their files; ask first. Cut or cleaned copies go into new files.
- They drop files into `assets/` and expect them to be used sensibly. When it is unclear what a picture shows, ask. The wallpaper mix-up would have cost one question.
- They judge by looking and playing, so check pictures of the running game, not only tests.
- They like calm, soft effects. Start quieter and slower than you think.
- They often have the Godot editor open. Do not close it, and remind them to choose "Reload from disk".

## Opinions

These are the opinions of Claude, the AI that wrote most of this code. Not facts, and not things the user asked for.

1. **Commit and push often.** The GitHub copy only protects what has been pushed, art included.
2. **The game needs more reasons to do things.** Hunger is the first one. Play with it for a while and tune the numbers before adding another.
3. **After that, use what is already drawn.** Beds that set where you start, clothes and hair for the character, then animals. The character still walks around bald and in underwear, and it is the first thing anyone sees.
4. **Do not start on co-op yet.** The code assumes one player almost everywhere: chunks, fading, the mouse, interiors. If co-op really matters, decide soon, because every new feature makes it more expensive.
5. **Decide on the world generator before players have long saves.** Changes to it reshape existing worlds.
6. **Let a house be undone for a few seconds.** Unbreakable is fine, but one wrong click should not be permanent.
7. **Brighten crates or items a little.** The dark red-brown is pretty but blends into the floor. That is an art decision, so it is the user's.
8. **`world.gd` is getting big** (463 lines). It is still readable. I would split off digging and building the next time either one grows, not before.
9. **What I like most:** the art has one clear style, and falling trees with the matching sound feel great. The dual-grid ground was worth the effort.
