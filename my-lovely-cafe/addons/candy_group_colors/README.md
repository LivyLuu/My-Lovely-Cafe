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

The same comment colors `#region` blocks in the script editor. Put it on the `#endregion` line
(or on the `#region` line; if both have one, the `#endregion` one wins):

```gdscript
#region Lighting
@export var glow := 1.0
#endregion # color: #cead31

#region Weather # colour = sky blue
var rain := false
#endregion
```

- The `#region` and `#endregion` lines get the color as their **text** and background; every line inside gets a
  faded background. Code inside keeps Godot's normal syntax colors.
- Regions can sit inside each other, each with its own color.
- Lines Godot marks itself (errors, warnings) keep Godot's mark.
- Strength is set at the top of `region_colorizer.gd`: `HEADER_ALPHA`, `CONTENT_ALPHA`, `TEXT_LIGHTEN`.

How it works: Godot has no per-line text color, so the plugin puts a thin highlighter in front of Godot's own
GDScript highlighter that recolors only the colored region lines and passes every other line through unchanged.
Godot also clears line backgrounds whenever it re-checks a script for errors, so the plugin checks one colored
line each frame and paints again when that happens. Turning the plugin off puts Godot's highlighter back.

## Install

Copy `candy_group_colors` into `res://addons/`, then **Project > Project Settings > Plugins** and tick **Candy Group Colors**.

## Tweak

`group_color_marker.gd` has three numbers at the top: `HEADER_ALPHA` (how strong the header is),
`CONTENT_ALPHA` (how faded the inside is) and `STRIPE_WIDTH`.

## How it works

Godot doesn't let plugins recolor Inspector sections directly, so the plugin reads the color comments
from the script, drops an invisible marker into each colored section, and the marker paints the colors
on the area *behind* the section. Godot's own text and value boxes are drawn on top, so nothing is covered.
