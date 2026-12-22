# Alpine Post — Frostline Pass

A winter delivery drive through snow, ice, and a narrow ridge. Double-click **Alpine Post.app** in this folder to play. This build adds textured truck paint, reflective glass and detailed tire and rim shading to the woodland scenery, visible coilovers and updated driving sounds. The local Apple silicon build runs independently of Blender and Godot. It is ad-hoc signed for local use, not notarized for distribution.

## Share with friends

Friends need a Mac with Apple silicon (M1 or later) running macOS 13 or newer.

1. Send them the GitHub Release download for this version, or AirDrop **Alpine Post.app**.
2. They unzip the download if needed, then drag **Alpine Post.app** into Applications or leave it on the Desktop.
3. The first launch is blocked because the app is not notarized. They should **right-click the app and choose Open**, then confirm Open. If macOS still blocks it, open **System Settings → Privacy & Security** and choose **Open Anyway**.

A GitHub source checkout is for editing the game. Playing only needs the `.app`.

## Drive

Click **Start route** or press Return. Thread the truck between 13 pairs of orange flags in order. Four gates lead to Creek Cabin, three more to Ridge Lookout, and the last six back to the depot. Stop inside each orange ring until you hear the chime.

The red-tied parcel goes to Creek Cabin. The teal mail case stays aboard until Ridge Lookout.

The top strip shows speed in km/h and elapsed drive time on the left, and the current objective and distance on the right. Steer to line up the gold diamond with the center notch on the compass. An arrow at either end means turn that way to bring the target into view. The compass follows the truck, not the camera. It points straight at the objective except on approach to the gorge, where it guides you to the near end of the bridge.

This is one fixed course. Cross the timber trestle, coast over Mirror Lake, then climb from the timber camp to the summit via the lift or the steep chute. Use small steering inputs and brake early on ice. The narrow ridge drops away on the outside; keep the truck level and reduce speed before turning. Fresh powder slows the truck. Each loaded wheel cuts a groove and pushes up a bank of snow. Retracing your tracks meets less resistance. Tracks persist through recovery and clear on restart.

Watch the gap between the tires and fenders. In a tight turn or on a side slope, the cab leans and the springs on the high side stretch before the tires lift. Ease off the throttle and straighten the steering when you see that gap open or the strip warns of tip risk. With all four tires airborne, the truck coasts. Land on your wheels and keep driving. If you get blocked, the strip names the obstacle and suggests which way to move.

Tire noise fades in the air and swells on landing. The sound changes between powder, ice and timber. Impacts come from actual body strikes, not spring compression. A scrape follows the cab as it slides, and the cargo rustles when it leaves the bed.

Only an actual flip requires **R** to return to the last checkpoint. Your remaining parcels stay out on the trail. Follow the cargo marker and slow almost to a stop beside each box. Until every box is recovered you cannot advance the route. Delivered parcels stay delivered. If you land upright in the gorge, a tow returns you automatically with your cargo. A fast collision, rollover or manual recovery costs the next clean point; a wheels-first landing does not. There is no time limit.

- **W / Up:** accelerate. **A / D** or **Left / Right:** steer.
- **Hold Space while driving:** low gear for precise crawling, extra climbing torque and less sideways slip.
- **Hold E facing uphill:** plant a ground anchor and reel in without applying throttle. Release to detach. After the truck reaches the end of the pull, release and aim again. The anchor needs higher ground within 9 m, not ice or the bridge. It cannot pull through solid obstacles, and you can still roll over.
- **S / Down:** brake, then reverse. At a delivery stop, release and press again to reverse.
- **Hold Tab:** pull back the camera to scout upcoming terrain or see past a tree.
- **R:** return to the latest checkpoint. Does not recover spilled cargo.
- **Esc / P:** pause or resume. **M:** toggle sound. **Command-Q:** quit.

## Project

- `art/AlpinePost.blend` contains the editable truck, wheels, original cargo and buildings. `art/Frostline.blend` contains the winter firs, birch, roofs, crags, ice, timber stacks, brush, stumps, lift and gondola. `art/Woodland.blend` contains the blue spruce, lodgepole, shore pine, rowan and both delivery models. Use Solid shading with Color set to **Vertex**.
- `game/vehicle.gdshader` uses the truck and wheel meshes' vertex colors to distinguish enamel, glass, rubber and steel. `game/paint.gdshader` handles the cargo, suspension and route markers. The landscape shares a warm-sun, cool-shadow palette in `game/winter_light.gdshaderinc`; `trail.gdshader`, `creek.gdshader` and `scenery.gdshader` apply it to the ground, water and props. `alpine_backdrop.gd` meshes the distant peaks separately from the playable terrain.
- `game/project.godot` is the Godot 4.8 project. `valley.gd` builds the course, flags and prop batches. `terrain.gd` supplies the same triangulated heights to the mesh and tires. `suspension.gd` simulates four damped springs, chassis pitch, roll and vertical travel. `main.gd` handles driving, wheel lift and the route. `tumble.gd` takes over with a rigid body and nearby collision geometry when the truck tips or leaves the bridge. `hud.gd` and `sounds.gd` provide the UI and synthesized audio.
- `game/models` contains the exported glTF meshes. For manual updates, preserve the pivot and scale, export one mesh at a time with vertex colors, and use the existing `.glb` name. `art/make_models.py` regenerates the libraries using Blender 5.3.1. Pass `-- --winter` or `-- --woodland` after the script name to select Frostline or Woodland; the default is AlpinePost. **It overwrites the chosen `.blend` and its exported meshes**, so save custom work separately first.
- `.tools` holds the local Godot 4.8 editor and the extracted Mac export template. Neither is required to play.

From this folder, launch the editor, test both routes, or rebuild the app:

```sh
cd game
GODOT=../.tools/Godot.app/Contents/MacOS/Godot
"$GODOT" --editor
"$GODOT" --headless --fixed-fps 60 --script res://tests/route.gd
"$GODOT" --disable-vsync --fixed-fps 60 --script res://tests/vehicle.gd
"$GODOT" --headless --export-release macOS "../Alpine Post.app"
"$GODOT" --headless --main-pack "../Alpine Post.app/Contents/Resources/Alpine Post.pck" --script "$PWD/tests/pack.gd"
```

On a fresh checkout, restore Godot 4.8 for Apple silicon and the matching `macos.zip` in `.tools`, then run `"$GODOT" --headless --import` from `game` before testing.

## Checks

The automated driving test uses the same vehicle update as the keyboard controls. Both branches completed in low gear with 13 clean gates, including parcel unloading and replay. The test also checks a stalled uphill winch start, snow cuts across tile boundaries, track persistence, independent wheel travel, settling after a drop, a side-slope rollover, a missed bridge crossing, driving back to recover both parcels, gate order, brake hold and reverse.

To watch the ridge rollover test from the project root, run `"./Alpine Post.app/Contents/MacOS/Alpine Post" -- --roll-test`. It drives off the edge and checks for inversion and a single spilled parcel. Use `-- --drive-test` instead to benchmark 300 frames of the first bend, or `-- --tour` for a sequence of visual checks. The latter two modes and the vehicle close-up test write screenshots under `~/Library/Application Support/Godot/app_userdata/Alpine Post/` and then exit.
