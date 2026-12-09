"""Run INSIDE Blender with Cat_Base.blend open:  Scripting tab > Text > Open (this file) > Run Script.

The cat was resized to 17%, but the animations' bone LOCATION keyframes kept the old distances, so every
bone that moves travels about 6x too far. This multiplies those keyframes by 0.17 in every action.
Rotations, scales and shape keys are left alone.

Safe to run twice: actions that have already been fixed are skipped.
"""
import bpy

FACTOR = 0.17  # new size / old size (the same on every bone)


def fcurves_of(action):
    # Blender 5 keeps curves in layers > strips > channel bags
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                yield from bag.fcurves


report = []
for action in bpy.data.actions:
    if action.get("resized_to"):
        report.append(f"{action.name}: already fixed, skipped")
        continue
    curves = 0
    for fcurve in fcurves_of(action):
        if fcurve.data_path.startswith("pose.bones[") and fcurve.data_path.endswith(".location"):
            for key in fcurve.keyframe_points:
                key.co.y *= FACTOR
                key.handle_left.y *= FACTOR
                key.handle_right.y *= FACTOR
            fcurve.update()
            curves += 1
    action["resized_to"] = FACTOR  # remembered in the .blend so it can't be applied twice
    report.append(f"{action.name}: {curves} location curves resized")

scene = bpy.context.scene
scene.frame_set(scene.frame_current)  # refresh the pose in the viewport

print("\n".join(report))
if not bpy.app.background:
    def draw(menu, _context):
        for line in report:
            menu.layout.label(text=line)

    bpy.context.window_manager.popup_menu(draw, title="Cat animations resized", icon="INFO")
