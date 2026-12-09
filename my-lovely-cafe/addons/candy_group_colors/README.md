# 🍬 Candy Group Colors

Color your `@export_group` and `@export_subgroup` sections in the Inspector. The group header gets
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

## Install

Copy `candy_group_colors` into `res://addons/`, then **Project > Project Settings > Plugins** and tick **Candy Group Colors**.

## Tweak

`group_color_marker.gd` has three numbers at the top: `HEADER_ALPHA` (how strong the header is),
`CONTENT_ALPHA` (how faded the inside is) and `STRIPE_WIDTH`.

## How it works

Godot doesn't let plugins recolor Inspector sections directly, so the plugin reads the color comments
from the script, drops an invisible marker into each colored section, and the marker paints the colors
on the area *behind* the section. Godot's own text and value boxes are drawn on top, so nothing is covered.
