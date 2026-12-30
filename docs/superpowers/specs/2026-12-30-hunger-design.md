# Hunger

**Why:** a gentle push to go out and gather. Berries and rye get a purpose.

**What it does**
- A slim bar above the hotbar. A full bar lasts 20 minutes of play and stands still while paused.
- Right-click eats one of the selected food: berries 10%, rye 15%. Doors, crates, crafting stumps and full berry bushes under the mouse come first. If the bar has no room for the whole portion, nothing is eaten.
- Messages at 25% and 10%.
- At zero she faints: the screen fades to black and she wakes at the world's starting point, or the nearest free tile if something was built there. *(The user's choice.)*
- Saved with the world. Older worlds start with a full bar.

**Decided by Claude, easy to change:** she keeps everything she carries, wakes with half a bar, and the game stands still during the fade.

**Not included:** health, dying, cooking, an eating sound.

**Approaches**
- When the bar is empty: walking slower (Claude's pick), or fainting (picked by the user, for more tension).
- Where the code goes: its own file, `player/hunger.gd`. The player only handles walking, and crates use the inventory too.
