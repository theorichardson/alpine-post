# Alpine Post

A winter delivery drive through snow, ice and narrow ridges. Drive Frostline Pass or generate a new route through one of five regions. Choose the Scout, Pickup or Van before you set out.

## Share with friends

[Download Alpine Post for macOS (Apple silicon)](https://github.com/theorichardson/alpine-post/releases/latest/download/Alpine-Post-macOS-arm64.zip) for Macs running macOS 13 or newer.

1. Unzip the download and move **Alpine Post.app** to Applications or the Desktop.
2. The build is ad-hoc signed. If macOS blocks the first launch, open **System Settings → Privacy & Security** and choose **Open Anyway**.

A GitHub source checkout is for editing the game. Playing only needs the `.app`.

## Drive

Click a vehicle on the title screen or press **1**, **2** or **3** to preview it. The speed shown is the top speed on level, packed ground. Restarting a route or changing maps keeps your vehicle. Each launch starts with the Scout.

| Key | Vehicle | Top speed | Handling |
| --- | --- | --- | --- |
| 1 | Scout | 33 km/h | The original orange model turns tightest and brakes fastest. |
| 2 | Pickup | 29 km/h | Strongest acceleration and climbing power. It loses less speed in powder, resists tipping and needs more room to turn. |
| 3 | Van | 40 km/h | Fastest on packed roads. It slows more in powder and carries the parcels on the roof. Brake early and take corners gently to avoid tipping. |

Choose **Frostline Pass** (the original) or **Random map** with the mouse or arrow keys. On a random map, the preview names the region and shows the main loop, the dashed shortcut, the lake if present, short stretches of road ice in cyan, both stops in gold, and the starting depot in green. Distance and climbing are for the long route. Click **Shuffle map** or press **N** for another region and layout. Click **Start route** or press Return to drive.

Random maps are not reshuffled copies of Frostline. Spruce Hollow is a close forest, Granite Range a high rocky pass, Glacier Basin a frozen lake run, Birch Valley a low timber circuit, and White Divide a foggy snowfield. The depot can sit at any of the three settlements, and the loop may run either way. A trestle, a lake, both, or neither may appear, and they can fall on any delivery. Some maps make the mountain pass mandatory and put the shortcut in the valley. The short line is either a rock chute or deep powder. Gate count, climbing and weather also change.

Expect a challenge within the first 45 m of a random map. Watch for dark bands of rock that lift alternating wheels. Cross them slowly and straighten the steering before the next step. In a stand of trees, follow the packed snow between the staggered trunks and watch for raised roots. Brake before the blue patches of frozen runoff, even on a map without a lake. Where the trail tilts toward a dark crevice, keep both tires on the high side of the lip.

Thread the truck between the orange flags in order. Four gates lead to Creek Cabin, three more to Ridge Lookout, then six on Frostline or the remaining random-map gates lead back to the depot. Stop inside each orange ring until you hear the chime. Restarting or driving again keeps the same map. **Map & vehicle** or **C** from pause or the finish screen ends the run and returns to the title screen.

The red-tied parcel goes to Creek Cabin. The teal mail case stays aboard until Ridge Lookout.

The top strip shows speed in km/h and elapsed drive time on the left, and the current objective and distance on the right. Steer to line up the gold diamond with the center notch on the compass. An arrow at either end means turn that way to bring the target into view. The compass follows the truck, not the camera. It points straight at the objective except on approach to a gorge, where it guides you to the near end of the bridge.

On Frostline, cross the timber trestle, coast over Mirror Lake, then climb from the timber camp to the summit via the longer lift trail or the steep chute. On random maps, read the preview first: not every run has those crossings. Look for a faint blue packed line in the snow, especially around blind turns, and expect the packed line to fade in fresh powder. Use small steering inputs and brake early on ice. The narrow ridge drops away on the outside; keep the truck level and reduce speed before turning. Fresh powder slows the truck. Each loaded wheel cuts a groove and pushes up a bank of snow. Retracing your tracks meets less resistance. Tracks persist through recovery and clear on restart.

Watch the gap between the tires and fenders. In a tight turn or on a side slope, the cab leans and the springs on the high side stretch before the tires lift. Ease off the throttle and straighten the steering when you see that gap open or the strip warns of tip risk. With all four tires airborne, the truck coasts. Land on your wheels and keep driving. If you get blocked, the strip names the obstacle and suggests which way to move.

Tire noise fades in the air and swells on landing. The sound changes between powder, ice and timber. Impacts come from actual body strikes, not spring compression. A scrape follows the cab as it slides, and the cargo rustles when it leaves the bed.

During a flip, tap the accelerator for a short burst of revs or hold it to build toward full revs. Release it and the engine winds down while the wheels keep spinning. Braking slows the wheels in the air. Complete the rotation and land on your tires to keep driving with your cargo. If the truck comes to rest upside down or tipped past its side, press **R** to return to the last checkpoint. Your remaining parcels stay out on the trail. Follow the cargo marker and slow almost to a stop beside each box. Until every box is recovered you cannot advance the route. Delivered parcels stay delivered. If you land upright in the gorge, a tow returns you automatically with your cargo. A fast collision, spilled load or manual recovery costs the next clean point. A wheels-first landing keeps it. There is no time limit.

- **W / Up:** accelerate. **A / D** or **Left / Right:** steer.
- **Hold Space while driving:** low gear for precise crawling, extra climbing torque and less sideways slip.
- **Hold E facing uphill:** plant a ground anchor and reel in without applying throttle. Release to detach. After the truck reaches the end of the pull, release and aim again. The anchor needs higher ground within 9 m, not ice or the bridge. It cannot pull through solid obstacles, and you can still roll over.
- **S / Down:** brake, then reverse. At a delivery stop, release and press again to reverse.
- Press **V** or click **View** on the title screen to choose Chase or First person. Press **V** while driving to switch. Chase is the launch default.
- **Right-drag** in first person to look around the cab. Release to face forward. The mirrors show the road behind you. The small dials show body lean and reverse, drive or low gear.
- **Hold Tab** to scout upcoming terrain or see past a tree. The camera also moves outside during a rollover. Your chosen view returns when you release Tab, land upright or recover.
- **R:** return to the latest checkpoint. Does not recover spilled cargo.
- **Esc / P:** pause or resume. **M:** toggle sound. **Command-Q:** quit.

## Project

- `art/Cabins.blend` contains the three interiors. Run `art/make_models.py` in Blender with `-- --cabins` to regenerate this file and the three `*Cab.glb` scenes. Preserve the named meshes, pivots and Eye marker for `game/cabin.gd`, which drives the steering wheel, instruments and shared rear camera.
- `art/Pickup.blend` and `art/Van.blend` show each vehicle with its wheels and both deliveries. `art/Fleet.blend` contains the two body meshes at their export scale. The game loads each body separately and attaches the moving wheels and cargo. `game/fleet.gd` defines the handling, mass, center of gravity and cargo placement for each vehicle.
- `art/AlpinePost.blend` contains the editable truck, wheels, original cargo and buildings. `art/Frostline.blend` contains the winter firs, birch, roofs, crags, ice, timber stacks, brush, stumps, lift and gondola. `art/Woodland.blend` contains the blue spruce, lodgepole, shore pine, rowan and both delivery models. Use Solid shading with Color set to **Vertex**.
- `game/vehicle.gdshader` uses the truck and wheel meshes' vertex colors to distinguish enamel, glass, rubber and steel. `game/paint.gdshader` handles the cargo, suspension and route markers. The landscape shares a warm-sun, cool-shadow palette in `game/winter_light.gdshaderinc`; `trail.gdshader`, `creek.gdshader` and `scenery.gdshader` apply it to the ground, water and props. `alpine_backdrop.gd` meshes the distant peaks separately from the playable terrain.
- `game/project.godot` is the Godot 4.8 project. `course.gd` holds the sampled survey used for preview and driving. `routes.gd` generates seeded surveys and rejects excessive gradients, tight folds, crowded stops and out-of-bounds bends. `valley.gd` holds the original Frostline survey and builds flags and prop batches. `terrain.gd` supplies the same triangulated heights to the mesh and tires. `suspension.gd` simulates four damped springs, chassis pitch, roll and vertical travel. `main.gd` handles driving, wheel lift and the route. `tumble.gd` takes over with a rigid body and nearby collision geometry when the truck tips or leaves the bridge. `hud.gd` and `sounds.gd` provide the UI and synthesized audio.
- `game/models` contains the exported glTF meshes. For manual updates, preserve the pivot and scale, export one mesh at a time with vertex colors, and use the existing `.glb` name. `art/make_models.py` regenerates the libraries using Blender 5.3.1. The default is AlpinePost. Pass `-- --winter` or `-- --woodland` to select Frostline or Woodland. Use `-- --fleet` to rebuild the Pickup and Van bodies and assembled files, or `-- --assemble` to refresh just the assembled files from Fleet, AlpinePost and Woodland. **It overwrites the chosen `.blend` and its exported meshes**, so save custom work separately first.
- `.tools` holds the local Godot 4.8 editor and the extracted Mac export template. Neither is required to play.

From this folder, launch the editor, test both routes, or rebuild the app:

```sh
cd game
GODOT=../.tools/Godot.app/Contents/MacOS/Godot
"$GODOT" --editor
"$GODOT" --headless --fixed-fps 60 --script res://tests/fleet.gd
"$GODOT" --headless --fixed-fps 60 --script res://tests/cabin.gd
for vehicle in Truck Pickup Van; do
    "$GODOT" --headless --fixed-fps 60 --script res://tests/route.gd -- "$vehicle"
done
"$GODOT" --headless --script res://tests/surveys.gd
"$GODOT" --headless --fixed-fps 60 --script res://tests/generated.gd
"$GODOT" --disable-vsync --fixed-fps 60 --script res://tests/map_menu.gd
"$GODOT" --disable-vsync --fixed-fps 60 --script res://tests/vehicle.gd
"$GODOT" --headless --export-release macOS "../Alpine Post.app"
"$GODOT" --headless --main-pack "../Alpine Post.app/Contents/Resources/Alpine Post.pck" --script "$PWD/tests/pack.gd"
```

On a fresh checkout, restore Godot 4.8 for Apple silicon and the matching `macos.zip` in `.tools`, then run `"$GODOT" --headless --import` from `game` before testing.

## Checks

`fleet.gd` compares acceleration, steering, braking, tip risk and speed on the same flat bridge. The original Scout uses the mesh name `Truck`.

`surveys.gd` checks 500 layouts without rendering, including the first 45 m on both branches and variation in openings, crossings, forks, lake legs and gate counts. `generated.gd` checks the baked ledges, groves, ice and crevices, drives both branches on a smaller set and switches back to Frostline. Append `-- 15 322771` to test specific route numbers, or `-- Van 15 322771` to drive them in the van. `map_menu.gd` exercises the title controls and captures the picker, start and pause screens.

The automated driving test uses the same vehicle update as the keyboard controls. Both branches completed in low gear with 13 clean gates, including parcel unloading and replay. The test also checks a stalled uphill winch start, snow cuts across tile boundaries, track persistence, independent wheel travel, settling after a drop, a full flip onto the tires, a roof landing, a side-slope rollover, a missed bridge crossing, driving back to recover both parcels, gate order, brake hold and reverse.

To watch the ridge rollover test from the project root, run `"./Alpine Post.app/Contents/MacOS/Alpine Post" -- --roll-test`. It drives off the edge and checks that the truck rotates past upside down and spills its remaining parcel only if it comes to rest overturned. Use `-- --drive-test` to benchmark 300 frames of the first bend, or `-- --tour` for a sequence of visual checks. The benchmark, tour and vehicle close-up test write screenshots under `~/Library/Application Support/Godot/app_userdata/Alpine Post/` and then exit.
