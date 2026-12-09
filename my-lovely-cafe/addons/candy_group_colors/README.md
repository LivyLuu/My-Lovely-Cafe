# 🍬 Candy Group Colors

Color your `@export_group` and `@export_subgroup` sections in the Inspector (and your `#region` blocks in the script editor). The group header gets
the color, and everything inside the group gets a faded version of it with a stripe down the side.

## Use it

Add a comment with a color on the **same line** as the group:

```gdscript
@export_group("Fur") # color: pink
@export var fur_length := 0.04

@export_subgroup("Fluff") # color: #7ec8ff
@export var fluff := 0.2

@export_group("Quest Performance") # colour = lime green
@export var lod := 2.5
```

Save the script and the Inspector updates. Groups without a color comment look normal.

- **Colors:** hex (`#f8a`, `#ff88aa`, `#ff88aa80`) or any Godot color name (`pink`, `hot pink`, `sky blue`, `lime green`...).
- **Spelling:** `color` or `colour`, with `:`, `=` or nothing after it.
- **Works on** node scripts, Resource scripts (like a FurLook preset) and scripts that extend other scripts.
- **Editor only:** nothing runs in your game.


## #region colors

The same comment works on `#region` lines in the script editor:

```gdscript
#region Lighting # color: #cead31
@export var glow := 1.0
#endregion

#region Weather # colour = sky blue
var rain := false
#endregion
```

The `#region` and `#endregion` lines get the color and every line inside gets a faded copy. Regions can sit inside
each other, each with its own color. Only the line backgrounds change, so Godot's normal code colors stay as they are.
How strong the colors are is set at the top of `region_colorizer.gd` (`HEADER_ALPHA`, `CONTENT_ALPHA`).

Godot clears line backgrounds whenever it re-checks a script for errors (when you open it and after you pause
typing), so the plugin checks one colored line each frame and paints them again when that happens.

## Install

Copy `candy_group_colors` into `res://addons/`, then **Project > Project Settings > Plugins** and tick **Candy Group Colors**.

## Tweak

`group_color_marker.gd` has three numbers at the top: `HEADER_ALPHA` (how strong the header is),
`CONTENT_ALPHA` (how faded the inside is) and `STRIPE_WIDTH`.

## How it works

Godot doesn't let plugins recolor Inspector sections directly, so the plugin reads the color comments
from the script, drops an invisible marker into each colored section, and the marker paints the colors
on the area *behind* the section. Godot's own text and value boxes are drawn on top, so nothing is covered.
