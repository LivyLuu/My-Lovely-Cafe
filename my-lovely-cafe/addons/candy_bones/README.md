# 🍬 Candy Bones

**PhysBones-style colliders for Godot's built-in spring bones.**
Let hands (or anything else) push ears, tails, hair and whiskers around, with the shape and layer picked in one little node. It is built on Godot's native `SpringBoneSimulator3D`, so the physics runs in C++, and it is written to be gentle on Meta Quest.

It does not need any other add-on. It works fine with Godot XR Tools hands (that is what it was made for), but any `Node3D` can be a collider.

> **Status: v0.1, brand new.** Built and checked against the Godot 4.6.2 source. `SpringBoneSimulator3D` arrived in Godot 4.4, so 4.4 or newer is required. It has not been tested on 4.4 or 4.5. Please open an issue if something misbehaves.

---

## 📦 What you get

Two nodes. There is **no plugin to enable**.

| Node | Extends | What it is for |
|---|---|---|
| `CandyBoneChain` | `SpringBoneSimulator3D` | Your springy bone chains (ears, tail, hair...). Automatically collides with matching colliders. |
| `CandyBoneCollider` | `Node3D` | A sphere, capsule or plane that chains bounce off. Put it on a hand, a fingertip, the head, a table... |

---

## 🚀 Install

1. Copy the `candy_bones` folder into your project's `addons` folder, so you end up with `res://addons/candy_bones/`. Keep the folder name, the node icons look for that path.
2. Let the editor rescan (or restart it). `CandyBoneChain` and `CandyBoneCollider` now show up in the **Add Node** dialog.

---

## 🐱 Quick start: ears that the player's hand can push

1. **The chain.** Under your `Skeleton3D`, add a `CandyBoneChain` and set it up like a normal `SpringBoneSimulator3D` (Setting Count, Root Bone, End Bone...).
   *Already have a SpringBoneSimulator3D?* Select it, click **Attach Script** and pick `candy_bone_chain.gd`. Your settings stay as they are.
2. **The hand.** Under your hand (an `XRController3D`, the hand model, or a `BoneAttachment3D` on a fingertip) add a `CandyBoneCollider`.
   Shape **Sphere**, Radius `0.04` for a palm or `0.012` for a fingertip. Move it until the cyan outline sits on the hand.
3. **Layers.** Pick a **Collision Layer** on the collider (for example "Player Hands"). On the chain, tick the same layer in **Collision Mask**.
4. **Press play** and poke the ears. While tuning, switch on **Debug Draw In Game** on the collider so you can see the shape in the headset.

The default layer and mask are both layer 1, so a collider and a chain you did not touch already see each other.

### Fingertips

1. Add a `CandyBoneCollider` as a child of the hand's `Skeleton3D` (with Godot XR Tools hands: `LeftHand/Hand_Nails_low_L/Armature/Skeleton3D`, turn on **Editable Children** first).
2. Under **Attach to Bone**, assign the hand's `Skeleton3D` to **Skeleton** first. The **Bone Name** list then appears with that skeleton's bones: pick `Index_Tip_L` (or `Thumb_Tip_L`, `Middle_Tip_L`, `Ring_Tip_L`, `Little_Tip_L`). The collider jumps onto the bone.
3. Shape **Sphere**, Radius about `0.01`. If it sits a little inside the finger, nudge it with **Position Offset** instead of moving the node.
4. Duplicate it (Ctrl+D) for the other fingers and just change Bone Name.

---

## 🧩 The nodes

### CandyBoneCollider

| Property | What it does |
|---|---|
| **Enabled** | Off = no chain reacts to it. It also stops reacting while the node or a parent is hidden. |
| **Shape** | `Sphere`, `Capsule`, `Plane` or `Box`. |
| **Radius** | Sphere size, or capsule thickness (meters). |
| **Height** | Capsule total height including both round ends. The long axis is the node's local **Y** axis. |
| **Size** | Box width, height and depth (meters), along the node's x, y and z. |
| **Position Offset** | Moves the shape away from the node, in the node's own axes (meters). Only the shape moves, never a bone. |
| **Rotation Offset** | Turns the shape relative to the node (capsules and planes; hidden for spheres). |
| **Inside** | Traps bones **inside** the shape instead of pushing them out. Handy for a bounding cage. |
| **Attach to Bone → Skeleton** | The `Skeleton3D` whose bone to follow. Assign it first. Empty = the collider just follows its parent like any Node3D. |
| **Attach to Bone → Bone Name** | Only shown once a Skeleton is assigned: a list of exactly that skeleton's bones. While set, the node's own Transform is driven by the bone, so use the offsets to move the shape. |
| **Collision Layer** | Which physics layers this collider is on. |
| **Debug Draw In Game** | Draws the outline while the game runs. It is always drawn in the editor. Leave it off on Quest builds. |

A **Plane** is an endless flat wall. It faces the node's local **+Y** axis (the green arrow in the editor). It ignores Radius and Height.

A **Box** is good for tables, counters and shelves. Godot's spring bones only have spheres, capsules and planes, so Candy Bones builds the box out of those (the physics stays native C++):

- **Solid box** (Inside off): a row of overlapping capsules along the box's longest side. The top is almost flat, the edges come out slightly rounded, and nothing slips between the capsules. A box uses at most 16 pieces; a very wide, very thin box gets a little thicker to stay within that.
- **Cage** (Inside on): six walls facing inward. This one is exact. Because each wall is an endless plane, a cage affects every chain whose mask includes its layer, **wherever that chain is**, so give cages their own layer and tick it only on the chain that should be caged.

### CandyBoneChain

Everything from `SpringBoneSimulator3D`, plus:

| Property | What it does |
|---|---|
| **Collision Mask** | The layers this chain reacts to. A collider counts when its layer shares a bit with this mask. |
| **Sleep Distance** | The chain sleeps while the camera is farther away than this (meters). `0` = never sleeps. |
| **Wake Margin** | How much closer than Sleep Distance the camera must come before the chain wakes again. |
| **Check Interval** | How often (seconds) the distance is checked. |
| **Fix Scaled Skeleton** | See the section on scaled skeletons below. |

There is also one method: `refresh()`. Call it if you change the bone settings or the skeleton scale while the game is running. Colliders that are added, removed, moved, resized, shown or hidden are noticed automatically.

**One chain per "who reacts to what".** If the ears should react to hands but the whiskers should not, put them in two `CandyBoneChain` nodes with different masks. (That is the same idea as PhysBones having an allowed-colliders list per component.)

---

## 🔁 VRChat PhysBones, in Godot terms

These are *similar*, not identical. Tune by eye.

| PhysBones | Godot / Candy Bones |
|---|---|
| Root Transform | Setting → **Root Bone** |
| Endpoint Position | Setting → **Extend End Bone** + End Bone Length / Direction |
| Multi-Child Type / branching | Godot chains are one straight run of bones. Use one setting per branch. |
| Pull, Stiffness | **Stiffness** (and the Stiffness damping curve to vary it along the chain) |
| Spring / Momentum | **Drag** (lower drag = wigglier) |
| Gravity | **Gravity** + Gravity Direction. Godot's value is a constant speed, not an acceleration. |
| Gravity Falloff | Gravity damping curve |
| Immobile (world movement) | Setting → **Center From** = Node (leave the node empty to use the skeleton). Then moving the whole character does not swing the bones. |
| Collision Radius | Setting → **Radius** (the thickness of the bones themselves) |
| Allow Collision + Colliders list | **Collision Layer** on the collider and **Collision Mask** on the chain |
| PhysBone Collider: Sphere / Capsule / Plane | `CandyBoneCollider` **Shape** (plus **Box**, which PhysBones does not have) |
| Collider Root Transform | **Attach to Bone → Bone Name** (or just parent the node to a hand) |
| Collider Position / Rotation | **Position Offset** / **Rotation Offset** (or the node's own transform when it does not follow a bone) |
| Collider Radius / Height | **Radius** / **Height** |
| Collider Bounds: Inside | **Inside** |
| Hinge limit | Setting → **Rotation Axis** (acts like a hinge) |
| Angle / Polar limits, Stretch and Squish, Grab and Pose | Not available (Godot's spring bones do not have them). |

A bone is pushed away when it is closer than **collider radius + the setting's Radius**.

---

## ⚡ Quest and performance notes

- **The physics is native.** Godot's own C++ `SpringBoneSimulator3D` does all the bone work. GDScript only nudges a few proxy nodes.
- **Only moved colliders cost anything.** Every frame each chain checks its colliders and updates a proxy *only if that collider moved or changed size*.
- **Layers are free at runtime.** Layer and mask are compared when something is added, removed or changed. Never every frame.
- **Keep colliders few.** Each collider is tested against every joint of every chain that uses it. A palm sphere plus a few fingertip spheres per hand is plenty. Spheres are the cheapest shape. A box counts as up to 16 pieces (a cage as 6), so use boxes for props that stand still (a box that never moves costs nothing per frame) and spheres or capsules for hands.
- **Use Sleep Distance** on characters that are often far away (try 6 to 10 meters). A sleeping chain does no simulation at all. When it wakes it restarts from its current pose, so there is no pop. While asleep, the bones stay in their last pose (bones your animations drive are still updated by the animations).
- **Keep Debug Draw In Game off** in builds you ship.

---

## 📏 Scaled skeletons (please read if your model is scaled)

Godot's own docs warn that a scaled `SpringBoneSimulator3D` "will likely not behave as expected", and it is true: the simulator measures bone lengths in the skeleton's *local* units but runs in *world* space, so on a scaled rig the bones behave as if they were far longer than they look, and collisions land in the wrong place.

**Best fix:** apply the scale to the model itself (in your 3D app, or with the glTF import settings) so the skeleton ends up at scale 1.

**If you cannot do that,** leave **Fix Scaled Skeleton** on (the default). While the game runs, and only then, `CandyBoneChain` switches every chain of a *uniformly* scaled skeleton to simulate in the skeleton's own local space, and converts collider sizes to match. It prints one line in the Output panel when it does that. Nothing in your saved scene is changed. Side effects:

- Moving the whole character through the world no longer makes the bones swing (only the character's own animation does).
- Gravity and External Force directions are measured in the skeleton's own axes.
- The setting's **Radius** is measured in skeleton units.
- Chains that use a custom **Center From** node or bone are left alone, and then scaled skeletons are not fixed.
- Non-uniform scale (different on x, y, z) cannot be fixed. The editor shows a warning.

If you change the scale of the skeleton while the game is running, call `refresh()` on the chain.

---

## 🛠 How it works

```
CandyBoneCollider ──(group: candy_bone_colliders)──┐
 (anywhere in your scene, follows its parent)      │
                                                   ▼
                                             CandyBoneChain
                                              ├─ keeps one native SpringBoneCollision3D
                                              │  "proxy" child per matching collider
                                              └─ moves a proxy only when its collider moved
                                                   │
                                                   ▼
                                  Godot's C++ SpringBoneSimulator3D
```

- The two node types never hold references to each other. They find each other through two groups, so you can add and remove either at any time.
- A rebuild is deferred and merged, so loading a scene with many colliders causes one rebuild, not one per collider.
- By default Godot runs skeleton modifiers after every `_process` function has finished, so the proxies are fresh when the simulation steps.
- A collider that follows a bone (Attach to Bone, or under a `BoneAttachment3D`) may be one frame behind, because a skeleton's final pose is only known after `_process`. At 72 to 90 fps that is hard to notice. For the exact palm position, put the collider under the `XRController3D`.
- Following a bone costs one small calculation per skeleton update, and only for colliders that have a Bone Name. There is no extra `_process`.

---

## 🩺 Troubleshooting

- **Nothing happens.** Check that the collider's *Collision Layer* shares a bit with the chain's *Collision Mask*, that the collider is enabled and visible, that the shape is big enough (collider radius **plus** the setting's Radius), and that the chain is not asleep.
- **A setting ignores the colliders.** That setting has *Enable All Child Collisions* switched off, so it only uses its own list. The chain shows a warning for it in the editor.
- **The new nodes are missing from Add Node.** Let the editor finish scanning the project, or restart it.
- **The bones look far too stretchy or the ears move wildly.** Your skeleton is probably scaled. See the section above.
- **The collider seems a frame late.** It follows a bone (see How it works). Use the `XRController3D` or the hand model's root instead if that matters.
- **I can't move a collider that follows a bone.** That is on purpose: the bone drives its Transform. Use **Position Offset** / **Rotation Offset**, or clear Bone Name.
- **There is no Bone Name field.** Assign a `Skeleton3D` to **Attach to Bone → Skeleton** first; Bone Name appears right after.
- **Bones move strangely toward somewhere far away.** A Plane or a cage Box on a layer the chain sees is in the scene. Planes are endless: move it to its own layer.

---

## 💡 Ideas for later

Grab and pose (like PhysBones), per-setting layer masks, a small demo scene.

---

## 📄 License

MIT. See `LICENSE`. Made by candiecake.

"PhysBones" is a feature of VRChat. This project is not affiliated with VRChat Inc.; the name is used only to describe the style of collider setup.
