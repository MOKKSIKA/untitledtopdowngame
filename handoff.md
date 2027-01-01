# Handoff

Top-down 2D survival game. Godot 4.7.2, GDScript only, mobile renderer. Last updated on 2027-01-01 for whoever works on this next, person or AI.

**Status:** everything listed under "What works" is in the game. 29 of the 30 test files passed on the current code. The other one, `settings_test.gd`, was not run; it needs a real window and goes fullscreen for a moment.

**Backup:** the project is in git, with a public copy at https://github.com/MOKKSIKA/untitledtopdowngame. Commit and push only when the user asks. The repository is public. Nobody has confirmed where the animal recordings come from or that they may be shared. `assets/world - Shortcut.lnk` is a Windows shortcut of the user with local paths; leave it out.

## What works

### World
- Generated from a seed: 2048 x 2048 tiles, about 60% ocean, 3–6 big continents and a few islands. The sea gets deeper evenly from the coast on. It repeats at the edges, so you can walk around it.
- About 60 rivers run from inland to the sea, flow together and get wider (`_make_rivers` in `world/world_generator.gd`). Land animals do not cross them by themselves.
- Each world keeps its seed and its `shape` in its save file. Worlds without a shape were made before the rivers: they keep their 8–12 smaller continents and have no rivers. Shape 3 has larger biomes, regions of stone and patches of exposed stone than shape 2. Malachite is twice as common on limestone and sandstone in every shape. When the land changes again, add a new shape instead of changing one.
- Chunks of 32 x 32 tiles, built on worker threads and shown one per frame.
- Dual-grid ground: soils, sands with their wet kinds, grasses, exposed stone, animated see-through water.
- Trees and rocks turn see-through when she walks behind them. Shrubs shake, drop leaves and rustle.
- Small pixel-aligned shadows, warm on warm ground and cold on cold ground.

### Playing
| Action | Control |
|---|---|
| Walk, 8 directions | WASD |
| Hit or break, hunt; place a house, crate or workbench | left mouse button |
| Pick berries, make a crafting stump, craft, use workbenches, shear sheep, open doors and crates, choose what to build with a blueprint | right mouse button |
| Eat the selected food | right mouse button |
| Inventory | E |
| Choose a hotbar slot | 1–8, mouse wheel or click |
| Pause | Esc |

- Everything that can be broken has hp. The obsidian knife (1 wood, 2 obsidian, 1 rope) is between the flint and the copper knife. Knives are better on plants and animals, the hatchet on wood, the pickaxe on stone, and the stone hammer on both wood and stone. The wrong tool does nothing to hard things and says what is needed: boulders and all ores need the hammer or a pickaxe, cassiterite (tin) only breaks with the copper or bronze pickaxe (`TOUGH` and `TOUGHEST`). The bronze knife, hatchet and pickaxe are the best ones (6, 8 and 7 damage instead of 4, 5 and 5 for copper); costs and numbers are guesses. Their pictures `inventory/bronze_*.png` are stand-ins made from the copper ones, until the user draws them: then change the three paths in `ITEMS`. No bronze shovel or hoe, because one hit with the copper ones is already enough. Loose stones, flint, plants, and everything she put down herself break by hand. The numbers are at the top of `world/breaker.gd`.
- `placabilityui.png` (by the user, 3x3 tiles, green above red) lies on the tiles that whatever she is about to place needs. `builder.gd` cuts it into quarters of tiles, so it fits every size.
- Fences (2 wood) and gates (4 wood) are built with the blue blueprint, one tile each, only outdoors. `world/fence.gd` picks the picture from `fenceandgate.png` by what is next to it; a gate turns the way its fence runs and opens with a right click. They are kept with the crates. Animals cannot pass, a closed gate stops her too.
- The user moved the house pictures to `assets/sprites/world/buildings/houses`. Trees and bushes are in `resources/plants/trees` and `bush` now. When files are moved outside of Godot, the paths in `world/object_tiles.tres` have to follow, or no world loads.
- The blue blueprint also moves houses, workbenches and crates for free: right-click to pick one up, click to put it down, right-click to cancel. It keeps standing until it is put down. What is inside a house is stored in world positions near its door, so `move_building` shifts it along.
- How many tiles a crate or workbench takes is `tiles` (wide, deep) in `KINDS` in `crate.gd`, as the user wants: 2x2 for everything that is 32 pixels wide, 2x1 for the mold, 1x1 for the crate, fence and gate. Nothing shares a tile. What she bumps into (`solid`) is smaller and separate. Things 2 tiles wide stand between two tiles; world files without `grid` are from before that, and theirs move half a tile to the right on loading.
- Boulders, limestone and salt of the world (`BIG` in `world_generator.gd`) also take 2x2: their own tile, the one to the right and the two behind. Nothing else is generated there; a big rock that would touch a tree or another big one is left out. This applies to all worlds, and no tree is lost by it. A rock that is untied goes onto the closest free 2x2 tiles (`closest_free` in `crates.gd`).
- Of things drawn over each other she uses the front one, but what she stands behind is skipped when something else is behind it (`is_picked` in `objects.gd`, `_is_reached_behind` in `breaker.gd`).
- Crates and workbenches can be put down up to 96 pixels away, also right above, below and beside each other.
- Trees cannot be broken by hand, only with a stone, flint, knife, hatchet, hammer or pickaxe in hand. Flint and small stones lie on all grass.
- A broken tree falls and leaves a stump. A stump plus a stone becomes a crafting stump.
- Day and night: 20 minutes of play, about 11 of them day and a bit over 4 dark night (`DAY` and `COLORS` in `world/day.gd`). It follows the clock saved with the world. Menus and bars stay bright. A burning campfire, crucible or kiln lights up what is around it (`GLOWS` in `bench.gd`). Animals do the same as by day.
- The deer fur bed takes 2x3 tiles, as the user wants, and is built with both blueprints under Furniture for 10 wood and 3 hide (a guess). A right click on it at night makes her sleep: the screen goes dark and the clock jumps to the next morning, so fires, crafting, plants and trees go on as if the time had passed. It heals her and makes her half as hungry as being awake (`sleep` in `player/hunger.gd`). After fainting she wakes next to the bed she slept in last, as the user wants, also inside a house; without one at her last house, as before (`return_home` in `main.gd`).
- Plants and berries grow back after 600 seconds of play. Stones do not.
- The pictures in a tree sheet are growth stages, from the seed to the full tree (`GROWTH` in `world_generator.gd`). After 600 seconds a felled tree starts again from its seed, and takes `GROW_TIME` (600 seconds) to be full-grown. Trees the world began with keep the age they have. Younger trees give less wood.
- Felled trees drop 1 or 2 of their seeds, and a right click shakes a tree, which drops one 10% of the time (`SHAKEN_SEEDS` in `breaker.gd`). A right click with a seed plants it on grass. Saplings break by hand, give the seed back and do not return. The seed items are cut out of the tree sheets (`inventory/acorn.tres` and so on).
- Digging with the shovel gives clay. It uncovers a darker, slightly redder version of the same soil (a tint in `ground_tiles.tres`, "Dug soil"), clay soil under grass, or wet sand under dry sand. Stone cannot be dug.
- Channels: water flows into dug tiles that touch a river, the sea or another channel, one tile every 0.15 seconds (`FLOW_TIME` in `world.gd`), with no limit to the length. It is shallow water like any other: buckets and cans fill there, land animals stay out, nothing can be built on it. Right-click with clay fills a hole with 1 clay, and what is cut off from the water runs dry. Of a channel only `dug` is saved; `flooded` is worked out again on loading (`find_channels`), so old holes next to water fill up too. A water bucket fills one dry hole by right click. That water does not flow on and is gone after 300 seconds (`PUDDLE_TIME`); a bucket takes all of it out again, a watering can a third. A hole without water closes by itself after 600 seconds (`CLOSE_TIME`) and the old ground comes back. Both times are guesses. Wet sand can be dug only right next to water. Farmland within 5 tiles of any water, also of a bucket in a hole, stays wet by itself (`SOAK_REACH`; the user wants 5). Each field is looked at every 5 seconds. Channels are not on the map.
- Items lie on the ground, slide together into stacks and fly to her when she is close.
- The inventory has 8 slots, which are the hotbar, and a grid with 24 more. The first 8 come with a sack (1 rope, 3 linen) dragged into the backpack slot under the character (the left one), where it stays for good. The other 16 are still bought with the button, 8 at a time. Their locks break open.
- The first tab is the inventory, the second one the map. A map item put into its slot is used up and unlocks it. It shows where she has been, also before that, 64 tiles around her. Wheel or buttons zoom, dragging looks around, and houses appear when zoomed in.
- The map has one pixel for each tile, with patches of soil and stone, but without dug tiles. Tiles are looked up on another thread, and `map.gdshader` gives them their colors. Older maps are kept and get their tiles in the background.
- Right-clicking the map sets a waypoint with the chosen icon, or removes one. The flags in `assets/sprites/ui/map/waypoints.png` are stand-ins that the user will draw over: 16x16 each, side by side, a wider picture gives more. Waypoints have no names and do not show outside the map.
- The bronze lantern (2 bronze ingots and 1 rope at the anvil, a guess) goes in the slot at the bottom middle. L lights it, which takes a lighter, or puts it out; it needs no fuel. It lights up the night around her. It hangs on her hip at half size, which the user wants (`HIP` in `player.gd` has the place for each direction). The user's picture has it dark and lit.
- The slot at the lower right of the character holds the lighter (flint and pyrite, `LIGHTERS` in `inventory.gd`). Fires can be lit from there, so it takes no room. The slots for the rest of the clothes are only pictures so far. The panel is `inventory/character.png`, made from the user's `inventory.png` with the lower slots moved and one added; if they redraw that panel, it has to be made again.
- The slot with the shirt (top left of the character) takes clothes: drag them in and out. The deer hoodie is the only piece so far, 3 hide and 1 rope at the loom (a guess), and only changes how she looks; the user wants that. What she wears is `worn` in `inventory.gd`. A new piece needs a line in `ITEMS`, `CLOTHES`, `RECIPES`, `LOOM_RECIPES`, `LOOM_ONLY` and the group "Clothes", and a sheet with the same layout as `femalewalk.png`.
- The other 2 tabs show empty pages, and the other gear slots around the character are only a picture so far.
- Rope is 3 flax. At the stump she also needs a stone, which she keeps (`STUMP_TOOLS` in `inventory.gd`); the user wants that only there.
- Recipes are in 3 tabs. A list too long for the screen scrolls (`TALLEST` in `crafting_screen.gd`). The stump has the basic ones, the crafting table all but copper and bronze tools (anvil), cloth and clothes (loom), flour (mill) and jugs (pottery table). Crafting takes 2 to 4 seconds (`CRAFT_TIMES` in `inventory.gd`, a guess) with a bar; clicking again orders more. It is paid when ordered and goes on while she is away, also after leaving the world. Within 60 pixels it goes into her bag, otherwise it lies next to the workbench. Breaking the bench gives back what is not made yet. Several benches can work at once.

### Blueprints
- Everything built with one is paid with materials when it is placed. Right-click with it in hand opens the choice, a row of pictures at the bottom.
- The primitive one (2 linen, each 6 flax) builds the 8 workbenches and the two huts and is used up. The blue one is never used up, builds the houses too, and has its groups as tabs on the right. It takes cloth, rope, a primitive one and a copper ingot.
- Without enough materials a click puts down a see-through plan (`world/plans.gd`). It blocks nothing and is saved. Right-click builds it once she has everything, left-click without a blueprint in hand removes it. A primitive blueprint is used by the plan and comes back when that is removed.
- What can be built and what it costs is at the top of `world/builder.gd`. The costs are guesses.

### Animals
- 19 kinds that live in fitting biomes, always at the same places of a world. Their behaviour is a table at the top of `world/animal.gd`: shy ones run, hunters chase others, curious ones come to look at her. Wolves, bears, crocodiles and boars can hurt her, see "Hunger and health"; animals do not hurt each other.
- Every animal has a goal and finds a way there around things (`find_way` in `world/animals.gd`, A* over at most 220 tiles, one search every 2 frames for all animals together). On a leash it follows her into any water; let go there, it returns to the last land it stood on. A pulled rock follows the tracks of its animal and needs a way 3 tiles wide, so it does not fit through a gate.
- 15 kinds can be hunted and leave steaks, more for larger ones. Deer, wolf, pig and boar also leave 1 hide, cow, ox and crocodile 2, bears 3. Another animal is at that place after 1200 seconds. Raccoon, fox, frog and squirrel cannot be hunted.
- `world/ropes.gd`: a leash (2 rope) makes any animal follow her, a right click takes it off again, and it slips off beyond 160 pixels. A rope goes from a boulder or limestone to a cow or ox, which then pulls it; a right click on the rock cancels or unties. Ropes and leashes are given back.
- A rock with a rope on it is taken out of the world and becomes a loose one in `crate.gd` ("boulder 1" and so on), saved with the crates. Animals she put a leash on are saved under "kept" and stay where she leaves them.
- A stone chisel (stone, flint, wood) carves a boulder into a stone anvil and is not used up. All copper and bronze tools are made only at the anvil. Copper shears give 4-5 wool instead of 2-3.
- The copper hoe turns grass or soil into farmland by left click (not sand, stone or holes), and the copper watering can, filled at any water, wets a 3x3 patch by right click. It dries after 600 seconds (`WET_TIME` in `world.gd`). Flax seeds (from ripe farmed flax 1 or 2, from wild flax sometimes one) are planted on it by right click. Flax grows only while the ground is wet, 4 stages of 120 seconds (`STAGE_TIME`), then it is ordinary flax to break; the farmland stays. Broken too early it gives the seed back. A shovel or a house removes farmland. Both tools are made at the anvil, their costs are guesses. `inventory/full_watering_can.png` is a copy of the user's can with some blue pixels, a stand-in.
- Farmland is a ground type like the others (codes 96 dry and 97 wet), so it has rounded edges and grass grows over it. The user's `farmland.png` has only the two full tiles, so `world/farmland_edges.png` was made from it by Claude with the edge shapes of the soil. The game uses only that one: a changed `farmland.png` needs a new one, or the user can draw in it.
- The copper bucket fills at any water, or with milk from a cow (every 300 seconds), by right click. Milk can be drunk (15 hunger) and leaves the bucket. Water goes into a jug or is poured out.
- `stonechisel.png` is a temporary picture.
- They have one picture each and bounce a little. The user will draw animations; only the duck has them. Wolf, bears, cow, sheep, duck, peacock, boar and pig have sounds (`SOUNDS` in `animal.gd`): now and then, at most one in 8 seconds, when hit, and wolves and bears when they notice her. The clips in `sound effects/animals` are cut from the user's recordings one folder up, evened out in volume. The other animals are silent.
- A knife shears a sheep: 2 or 3 wool, back after 600 seconds. Cloth takes 2 wool.

### Workbenches
- Crafting table, campfire, crucible, mold, loom, mill, pottery table and kiln. Each needs a blueprint (the user wants that; only the crafting stump does not). They give everything back when broken.
- A right click opens the screen of any of them. Campfire, crucible, mold and kiln (`inventory/bench_page.gd`) have slots, bars and a button to light or melt, in the place of a crate; things are dragged or right-clicked in and out. The lighter and the charcoal only have to be in the inventory.
- Loom: cloth is only made there, also leashes, rope and linen. It costs 10 wood and 1 rope (a guess). Its wheel turns while she works.
- Mill: 2 rye make 1 flour. It costs 10 stone and 2 wood (guesses).
- Pottery table (10 wood, 4 stone): 6 clay make an unfired jug, 1 clay an unfired brick. Its picture `pottey table.png` has room for a second frame that is still empty; once the wheel turns there, animate it like the loom in `bench.gd`.
- Kiln (10 brick, 2 bronze; the user wants bronze in it, the amounts are guesses): up to 5 unfired jugs, one charcoal from her bag fires them all in 30 seconds. Its door is closed meanwhile.
- Jug: a container for water, not a workbench (the user corrected that). Only a fired one holds water, and it is filled only with a water bucket; the user decided both, and the numbers: it holds 10, a bucket is 3, the copper watering can takes 1. It is put down like a crate. A right click pours a water bucket in (what is above 10 is lost), or takes water out for what she holds: an empty bucket, an empty watering can, or flour, which becomes dough at once for 1 water (`DIPS` in `bench.gd`; taking it out with a bucket and the dough are guesses by Claude). Broken, it stays full or half full and spills what is between (`JUGS`); moved with the blueprint it keeps all. The water is saved in the place of `cooking`.
- Pointing at a container, also one out of her reach, shows what is in it on a tab at the top of the screen: crate, jug (its water), campfire, crucible, mold and kiln (`is_container` in `crate.gd` and `bench.gd`, `show_contents` in `inventory_screen.gd`).
- A workbench that makes nothing else needs a line in `ONLY_AT` in `inventory.gd`.
- Campfire: up to 10 wood, lit with flint and pyrite, 15 seconds per wood, makes charcoal. The grey pile is the ash with the charcoal. Up to 5 steaks or doughs cook on it, 10 seconds each, one kind at a time. Dough becomes rye bread.
- Bricks are fired in the crucible, as the user wants: up to 5 at a time, one charcoal, 20 seconds, no mold needed, and not together with metal.
- Crucible: malachite makes copper, cassiterite tin, both together bronze (ingots work too, for bronze). It holds up to 5 of each metal, and one charcoal melts all of it in 20 seconds. Bronze takes as much copper as tin, the rest stays in. It pours by itself into an empty mold on the tile right below it, and waits when there is none.
- Mold: fills and cools in about 12 seconds, then gives up to 5 ingots. It has to be emptied before the next pour.
- They keep working while she is away, but not while the game is closed.

### Hunger and health
- The tall bars at the edges of the screen are energy and mana on the left, health and hunger on the right. `inventory_screen.gd` builds them from `assets/sprites/ui/bars.png` by the user, which has a cap, a middle to stretch and a cap for each, with empty rows between them. Hunger and health work, energy and mana are always full because nothing is behind them yet.
- A full bar lasts 20 minutes of play. Berries and raw steak fill 5%, milk 15%, cooked steak 25%, rye bread 40% (the user wanted food weaker, the numbers are guesses). Rye and dough cannot be eaten; the user wants that for rye.
- Food that fills more than the bar holds becomes saturation, a yellow layer over the hunger bar (`_draw_saturation_bar` in `inventory_screen.gd` recolors the user's picture). It is used up before hunger, is saved, and she cannot eat until it is gone. The user wants it this way.
- At zero hunger or health she faints and wakes with at least half of both, in front of the house she was in last, otherwise at the world's starting point. She keeps her things; the user wants that.
- Health comes back in 300 seconds while hunger is above 25, and food heals half of what it fills.
- When she is hurt the screen turns red for a moment (`hurt` in `player/hunger.gd`), and nothing else can hurt her for 0.6 seconds. The house she was in last is saved as "home" (`room.last`), her health as "health".
- All these numbers were tested by scripts only. Nobody has played against the animals yet. Standing still she lasts about 15 seconds against 3 wolves and 13 against a bear.
- Wolves attack (`bite` in `KINDS`, state `ATTACK` in `animal.gd`): they notice her within 90 pixels, howl, wait, and run after her a little slower than she walks. They draw back before each bite, give up after 8 seconds without one, and stay away from a burning campfire. None live within 40 tiles of the starting point. Bears growl first and stand still for 3 seconds (`patience`, state `THREAT`); stepping back is enough, staying, coming within 40 pixels or hitting them is not. They take 20 health and are slower than wolves. Fire and the peace around the start count for them too. The crocodile stays in the water (`ambush`), notices her within 70 pixels, and comes out for one bite of 25 health without a warning sound, faster than she walks. It gives up after 2 seconds and crawls back slowly; walking away at once is enough. They all bite only to the side, within 20 pixels above or below. A boar only attacks when it is hit (`charge`), alone: it trembles, then charges in a straight line for 12 health, and calms down after about 8 seconds. As it starts nothing, it also lives near the starting point. There is no sound for bites or for being hurt.

### Houses and crates
- 8 house designs, built with the blue blueprint, and a yurt and a mud hut (group "Huts"), which the primitive one builds too. The huts are 3 tiles wide with a room of 5x4. Yurt: 8 hide, 10 wood, 2 rope. Mud hut: 20 clay, 10 wood (guesses). They cannot be broken; the user wants it that way.
- Right-click the door to go in, walk down to leave. All houses share one interior style, in four widths.
- Crates hold 16 stacks, stand indoors or outdoors, and give everything back when broken.

### Menus, saving and sound
- Two fonts by the user in `assets/fonts`, set in `menu/menu_theme.tres`: Pixeled for all normal text, Pixelta only for titles. `text_font.tres` and `small_font.tres` are Pixeled with less space between the lines. It is only sharp in sizes that are a multiple of 5; at 20 its pixels are as big as those of the art. Accented letters are missing in both, those come from a system font. Pixeled has a non-commercial license (FontStruct), and Pixelta names none in the file.
- The main menu is `assets/sprites/ui/mainmenuscreen.png` by the user. The panels are part of that picture, and `menu/main_menu.tscn` lays invisible buttons and the text over them, so moving a panel means moving its button.
- Main menu, worlds (create, play, delete), settings (volume, fullscreen), pause menu with a Save button, where Quit goes to the worlds.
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
- **Nobody has judged the sound mix as a whole.** Volumes were set from measurements, not by ear, those of the animals too (`CALL_VOLUME` in `animal.gd`).
- Sand and soil steps were filtered to remove hiss. They may sound thin.
- Only tried on this Windows PC. No exported build has been made.

**Limits in the game**
- While a blueprint, crate or workbench is selected, you cannot chop, pick berries or craft. With a blueprint you also cannot open doors.
- A house put in the wrong place stays there, and the materials are gone.
- If you quit inside a house, you start in front of its door.
- An animal in front of a door is pointed at instead of the door.
- Dark items and crates are hard to see on the dark indoor floor.
- Walking on stone uses the soil sound. Placing things, crafting, eating, picking up items, the campfire and the crucible are silent.
- Every house has the same room, whatever it looks like outside.

**Unfinished**
- The Coop button is disabled; nothing is behind it.
- Brick is only used for the kiln. No use yet for quartz, sulfur, salt and limestone. There is no armor or weapon made for fighting.
- Animals have no pictures for attacking, only a small lunge. The crocodile is fully visible in the water; a picture with only its eyes and back would suit it.
- Missing sounds: bites, her being hurt, and the crocodile and the other silent animals.
- Ideas talked about but not decided: farmed flax giving more than wild flax, pyrite near malachite, a use for bones, cost of the second bag upgrade (10 flax, 3 flint).
- Other clothes, hair, beds and the male character have folders or art, but are not in the game.
- Temporary pictures: `ropeitem.png` and `blueprintitem.png` in `assets/sprites/items/materials`, and the waypoint flags. Salt uses the picture of its rock, and the deer hoodie a piece of its walking sheet (`inventory/deer_hoodie.tres`).
- Flax paper was taken out and flax cloth is now linen, as the user asked; its picture is still `materials/flaxcloth.png`, and `flaxpaperitem.png` is unused. `RENAMED` in `inventory.gd` turns both into linen in older worlds. Add to it when an item gets another name, or it is lost from saves.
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
| `world/builder.gd` | Preview and placing of houses, crates and workbenches |
| `world/plans.gd` | See-through plans of what cannot be paid yet |
| `world/animals.gd`, `world/animal.gd` | Which animals live where, wool; what each one does |
| `inventory/build_menu.gd` | Choice of what to build |
| `world/room.gd` | House interiors |
| `world/crate.gd`, `world/crates.gd` | Crates and workbenches: sizes, placing, saving |
| `world/bench.gd` | What the workbenches do |
| `inventory/bench_page.gd`, `inventory/crafting_screen.gd` | Screens of the workbenches |
| `world/drops.gd` | Items on the ground |
| `player/hunger.gd` | Hunger, health, food, fainting |
| `inventory/inventory.gd` | Items, recipes, slots |
| `inventory/inventory_screen.gd` | Hotbar, inventory and crate screen |
| `inventory/map_page.gd` | Map tab, waypoints, and where she has been |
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
2. **The game needs more reasons to do things.** Hunger, farming and dangerous animals are there now. Play with them for a while and tune the numbers before adding more.
3. **After that, use what is already drawn.** Beds that set where you start, more clothes and hair for the character. She has a hoodie now but is still bald and without trousers, and she is the first thing anyone sees.
4. **Do not start on co-op yet.** The code assumes one player almost everywhere: chunks, fading, the mouse, interiors. If co-op really matters, decide soon, because every new feature makes it more expensive.
5. **Decide on the world generator before players have long saves.** Changes to it reshape existing worlds.
6. **Let a house be undone for a few seconds.** Unbreakable is fine, but one wrong click should not be permanent.
7. **Brighten crates or items a little.** The dark red-brown is pretty but blends into the floor. That is an art decision, so it is the user's.
8. **`world.gd` is getting big** (593 lines). It is still readable. I would split off digging and building the next time either one grows, not before.
9. **What I like most:** the art has one clear style, and falling trees with the matching sound feel great. The dual-grid ground was worth the effort.
