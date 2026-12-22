"""Rebuild Alpine Post's editable prop library and the game's packed glTF assets.
Run from the project root with Blender --background --factory-startup --python art/make_models.py.
Coordinates in this file use game axes: +Y is up and the truck faces -Z.
"""
from pathlib import Path
from math import cos, sin, pi, radians
from random import Random
import bpy
import sys
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "game" / "models"
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

ink, tire, bumper = "263541", "212C37", "465566"
cream, paint, rust = "FFF0CA", "F37938", "C54827"
glass, sky, wood, trim = "325063", "719AA9", "925036", "623935"
parts = []
groups = {}


def finish(color, bevel=0):
    ob = bpy.context.object
    if bevel:
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        mod = ob.modifiers.new("Edge", "BEVEL")
        mod.width = bevel
        mod.segments = 1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    att = ob.data.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    rgb = [int(color[i:i+2], 16) / 255 for i in (0, 2, 4)] + [1.0]
    for c in att.data:
        c.color_srgb = rgb
    parts.append(ob)
    return ob


def box(x, y, z, w, h, d, color, bevel=0, roll=0, pitch=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -z, y))
    ob = bpy.context.object
    ob.dimensions = (w, d, h)
    ob.rotation_euler = (radians(pitch), -radians(roll), 0)
    return finish(color, bevel)


def cone(x, y, z, r, top, height, color, n=8, axis="y", bevel=0):
    rot = {"x": (0, pi/2, 0), "y": (0, 0, 0), "z": (pi/2, 0, 0)}[axis]
    bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=top, depth=height,
                                    location=(x, -z, y), rotation=rot)
    return finish(color, bevel)


def save(name, location, export=True):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in parts:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    ob = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    ob.name = ob.data.name = name
    if export:
        bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), use_selection=True,
                                  export_format="GLB", export_materials="NONE",
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=True,
                                  export_active_vertex_color_when_no_material=True)
    ob.location = (location[0], -location[2], location[1])
    groups[name] = ob
    parts.clear()
    return ob


def copy(name, x, y, z):
    ob = groups[name].copy()
    ob.location = (x, -z, y)
    bpy.context.collection.objects.link(ob)


def loft(rings, colors):
    """A low-poly surface whose bands can carry snow, bark or mineral colors."""
    sides = len(rings[0])
    vertices = [(x, -z, y) for ring in rings for x, y, z in ring]
    faces = [tuple(range(sides))]
    pigments = [colors[0][0]]
    for band in range(len(rings)-1):
        for i in range(sides):
            a, b = band*sides+i, band*sides+(i+1)%sides
            faces.append((a, a+sides, b+sides, b))
            pigments.append(colors[band][i % len(colors[band])])
    faces.append(tuple(reversed(range(len(vertices)-sides, len(vertices)))))
    pigments.append(colors[-1][0])
    mesh = bpy.data.meshes.new("Facets")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    ob = bpy.data.objects.new("Facets", mesh)
    bpy.context.collection.objects.link(ob)
    attr = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    for face, color in zip(mesh.polygons, pigments):
        rgb = [int(color[i:i+2], 16)/255 for i in (0, 2, 4)] + [1.0]
        for loop in face.loop_indices:
            attr.data[loop].color_srgb = rgb
    parts.append(ob)


def bough(a, b, r0, r1, color, sides=5):
    p, q = (Vector((x, -z, y)) for x, y, z in (a, b))
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=r0, radius2=r1,
                                    depth=(q-p).length, location=(p+q)*.5)
    bpy.context.object.rotation_euler = (q-p).to_track_quat("Z", "Y").to_euler()
    finish(color)


def spruce(variant):
    rng = Random(299 + variant)
    width = [1.52, 1.16][variant]
    cone(0, 1.51, 0, .185, .091, 3.35, "614841", 7)
    for tier in range(5):
        y = 1.04 + (.83 if variant else .87)*tier
        rise = [1.75, 1.51][variant] - .07*tier
        radius = width*(1-.155*tier)*rng.uniform(.86,1.08)
        spin = rng.uniform(-pi, pi)
        spokes = [
            (i*pi/5+spin+rng.uniform(-.08,.08),
             rng.uniform(.90,1.12) if i%2==0 else rng.uniform(.48,.73),
             rng.uniform(-.28,.21))
            for i in range(10)
        ]
        cx, cz = sin(tier*.82)*.19, cos(tier*.7)*.18-.17
        profile = [(.13,-.09),(.86,-.025),(1.0,.07),(.68,.28),(.06,1.0)]
        rings = [
            [(cx+cos(a)*r*radius*scale, y+rise*h+tip*scale, cz+sin(a)*r*radius*scale)
             for a,r,tip in spokes]
            for scale,h in profile
        ]
        greens = ["2C514C","426B5C","284D4A","3D635D","355750"]
        rim = ["B6C7CC","4D746E","D2DBD8","587971","D2DBDB"]
        top = ["E6E9E9","D3DEDF","E9E9E4","79978E" if tier<3 else "C6D7DD","DCE6E8"]
        loft(rings, [greens,greens,rim,top])


def stone(cx, cy, cz, width, height, depth, seed, surface="rock"):
    rng = Random(seed)
    spokes = [(i*2*pi/7+rng.uniform(-.15,.15),rng.uniform(.77,1.23)) for i in range(7)]
    profile = [(.80,-.13), (1.0,.39), (.69,.78), (.35,1.0)]
    rings = [
        [(cx+cos(a)*r*w*width-shift*width*h, cy+height*h*(1+.11*sin(a*2+seed)), cz+sin(a)*r*w*depth)
         for a,r in spokes]
        for shift,(w,h) in zip([0,.17,.36,.41],profile)
    ]
    rock = ["535B68","70747B","7F8188","646776","526579","737E87","606D7A"]
    frost = ["E6EBEC","B7CBD5","CCD9DF","7F8F9F","DFE6E9","A7BAC8","D7E4E6"]
    ice = ["6A9EAC","8BBBC7","AFD3DB","6B9EAE","BFDDE1","7BAEBC","90BEC9"]
    middle = {"rock": rock, "ice": ice, "snow": frost}[surface]
    loft(rings, [middle,middle,frost])


def snow_pad(x, y, z, width, depth, rise, angle, needles, lean=0):
    """A clipped square of foliage with a stepped, overhanging cap of snow."""
    corners = [(-.6,-1),(.63,-1),(1,-.62),(1,.57),(.65,1),(-.71,1),(-1,.68),(-1,-.63)]
    profile = [(.76,-.14),(1,.25),(.9,.46),(.56,.89)]
    rings = []
    for scale,h in profile:
        ring = []
        for u,v in corners:
            dx, dz = u*width*scale, v*depth*scale
            ring.append((x+dx*cos(angle)-dz*sin(angle)+lean*h,
                         y+(h+.08*u*scale)*rise, z+dz*cos(angle)+dx*sin(angle)))
        rings.append(ring)
    loft(rings, [needles,["AEC9D9"],["E5F0F5","F0F7F9"]])


def woodland():
    blue = ["28555B","357B7F","2C656D","498682"]
    pine = ["1D403D","3F7255","2A5949","366A54"]
    bark = "704638"
    # Four broad, blunt branch tips per tier, with a pointed snowy leader.
    cone(0,1.89,0,.21,.08,4.24,bark,6)
    for i,r in enumerate([1.4,1.18,.99,.75,.5]):
        y = .89+i*.84
        spokes = [(i*.53+j*pi/6, .56 if j%3==0 else 1) for j in range(12)]
        profile = [(.48,-.11),(1,.08),(.86,.36),(.06,1.56)]
        rings = [[(cos(a)*w*s*r,y+h+(.99-w)*s*.29,sin(a)*w*s*r)
                  for a,w in spokes] for s,h in profile]
        loft(rings,[blue,blue[1:]+blue[:1],["BED8E4","EFF8FF","D8EAF1"]])
    save("BlueSpruce",(0,0,0))

    # A high open crown, with broken branch stubs below the live limbs.
    cone(0,3.23,0,.19,.072,6.9,"90523B",7)
    for i in range(10):
        a = i*2.4
        y = 1.42+i*.48
        r = .32 if i<4 else .8-.045*(i-4)
        x,z = r*cos(a),r*sin(a)
        bough((0,y,0),(x,y+.32,z),.092,.048,bark)
        if i>=4:
            snow_pad(x,y+.32,z,.73,.55,.79,a,pine)
    snow_pad(0,6.31,0,.66,.62,1.17,.3,pine)
    save("Lodgepole",(4,0,0))

    # Snow load bends this little shore pine downwind.
    bough((0,-.25,0),(-.22,1.24,0),.18,.15,bark,6)
    bough((-.22,1.16,0),(.55,2.92,0),.16,.07,bark,6)
    for i,(x,y,z,r) in enumerate([(-.84,1.44,.07,.59),(.72,1.53,.29,.74),
                                   (.11,1.93,-.62,.63),(.28,2.26,.49,.64),
                                   (1.03,2.52,-.11,.57),(.59,2.92,0,.69)]):
        bough((-.22+.42*(y-1.44),y-.32,0),(x,y+.16,z),.096,.04,bark)
        snow_pad(x,y,z,r,r*.86,.81,i*1.7,pine,.22)
    save("ShorePine",(8,0,0))

    # Broad, bare forks punctuated by winter berry clusters.
    bough((0,-.18,0),(.07,1.62,0),.15,.114,"674349",6)
    for i in range(5):
        a = i*2.4
        dx,dz = cos(a),sin(a)
        start = (.06,1.12+i*.11,0)
        elbow = (.58*dx,1.84+i*.29,.58*dz)
        tip = (1.06*dx,2.55+i*.35,1.06*dz)
        bough(start,elbow,.097,.062,"69434A")
        bough(elbow,tip,.068,.023,"854E41")
        bough(elbow,(tip[0]*.72-.4*dz,tip[1]+.26,tip[2]*.72+.4*dx),.051,.015,"845548")
        bough((elbow[0],elbow[1]+.065,elbow[2]),(tip[0],tip[1]+.03,tip[2]),.049,.018,"EDF6FF",4)
        x,y,z = tip
        box(x,y,z,.29,.2,.27,"D84429",.04)
        box(x+.12,y-.09,z+.08,.17,.17,.16,"A92F2D",.024)
        box(x,y+.11,z,.30,.077,.26,"F3FBFF",.027)
    save("Rowan",(12,0,0))

    # Each parcel sits on its bottom pivot and fits one 72 cm bed slot.
    red = "BC3036"
    box(0,.23,0,.65,.46,.74,"E9AB61",.022)
    box(0,.42,0,.668,.096,.756,"F4BF76",.013)
    box(-.065,.235,0,.072,.478,.764,red)
    box(0,.235,.056,.677,.48,.067,red)
    for side in [-1,1]:
        box(-.065+side*.072,.521,.056,.14,.069,.086,red,.012,roll=side*24)
    box(-.065,.523,.056,.076,.083,.092,"EF5350",.013)
    box(.152,.478,-.157,.212,.017,.199,cream,.006)
    box(.21,.49,-.19,.062,.01,.064,red)
    box(.17,.26,.375,.18,.124,.018,cream)
    save("KraftParcel",(0,0,3))

    brass = "FFBB43"
    box(0,.311,0,.615,.622,.65,"167A78",.026)
    box(0,.546,0,.642,.046,.68,ink,.006)
    box(0,.62,0,.663,.118,.704,"3CB2A7",.017)
    for side in [-1,1]:
        box(.222*side,.341,0,.076,.682,.721,"184957",.009)
        box(0,.45,.361*side,.105,.19,.031,brass,.01)
        box(.222*side,.038,0,.09,.076,.738,brass,.008)
    box(0,.688,0,.303,.018,.212,cream,.007)
    for side in [-1,1]:
        box(.065*side,.701,0,.168,.012,.026,"14645F").rotation_euler.z = side*.57
    save("MailCase",(1,0,3))


if "--woodland" in sys.argv:
    woodland()
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.shading.color_type = "VERTEX"
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art" / "Woodland.blend"))
    sys.exit(0)


if "--winter" in sys.argv:
    snow, slate = "F1FAFF", "4A6277"
    for j in range(2):
        spruce(j)
        save("Fir"+str(j), (4*j,0,0))
    bough((0,-.11,0),(.06,1.64,.015),.15,.114,"C9C2B3",7)
    bough((.06,1.64,.015),(-.18,3.29,.17),.114,.062,"E4DFD3",7)
    bough((-.18,3.29,.17),(-.34,4.73,.27),.062,.018,"D4CBC1",6)
    bough((.06,1.42,.015),(.47,2.8,-.25),.09,.046,"DCD5C6",6)
    bough((.47,2.8,-.25),(.74,4.19,-.37),.046,.009,"988983")
    rng = Random(42)
    for i in range(9):
        a = i*2.39
        y = 1.32+i*.289
        extent = rng.uniform(.45,.87)*(1.12-.032*i)
        x = -.12 if i>5 else .02
        a0 = (x,y,.10)
        elbow = (x+cos(a)*extent*.63,y+.47,.10+sin(a)*extent*.63)
        tip = (x+cos(a)*extent,y+1.02,.10+sin(a)*extent)
        bough(a0,elbow,.045,.026,"736463")
        bough(elbow,tip,.026,.008,"917F79")
        bough(elbow,(tip[0]-.25*sin(a),tip[1]-.14,tip[2]+.32*cos(a)),.021,.006,"74696A")
        if i%2==0:
            bough((elbow[0],elbow[1]+.025,elbow[2]),(tip[0],tip[1]+.035,tip[2]),.043,.013,"D9E5E8")
    for i in range(9):
        a = i*1.67
        y = .22+i*.30
        shift = min(.06,y*.036)-max(0,y-1.64)*.145
        r = .15-y*.025
        scar = box(shift+cos(a)*r,y,.04+sin(a)*r,.025,.042+i%3*.009,.091,"50494A")
        scar.rotation_euler.z = -a
    save("Birch",(8,0,0))
    for i in range(3):
        for j in range(4-i):
            x = .51*(j-1.5+i*.5)
            y = .26+i*.442
            length = 3.26+.2*sin(i*3+j*2)
            cone(x,y,0,.26,.26,length,"68504B" if (i+j)%3 else "7F5948",9,"z")
            for s in [-1,1]:
                for k, (r,col) in enumerate([(.217,"D3A06D"),(.152,"A77555"),(.129,"E0B381"),(.062,"B1805C")]):
                    cone(x,y,s*(length*.5+.009+k*.012),r,r,.016,col,9,"z")
    stone(0,1.32,0,.53,.2,1.59,7,"snow")
    save("Timber",(11,0,0))
    stone(.2,-.25,.12,1.43,3.28,1.44,23)
    stone(-.76,-.22,.36,1.02,1.7,.96,31)
    stone(.93,-.33,-.66,.81,2.05,1.10,57)
    save("Crag",(16,0,0))
    stone(.15,-.12,-.28,1.53,2.6,.98,19)
    stone(-.19,-.30,.60,1.75,1.47,.76,36)
    save("CragRib",(20,0,0))
    for s in [-1,1]:
        box(s*1.76,4.246,0,4.34,.23,5.65,snow,.062,roll=-s*31)
    box(1.99,5.36,-.942,.86,.086,.86,snow,.018)
    save("Roof",(2,0,8))
    for i in range(3):
        box(0,1.25+i*2.5,0,.52-.07*i,2.5,.52-.07*i,slate,.04)
        box(0,i*2.5+.1,0,.81,.21,.81,ink,.02)
    box(0,7.5,0,3.94,.27,.48,ink,.04)
    for s in [-1,1]:
        box(1.52*s,7.76,0,.42,.28,.42,paint)
        box(.78*s,6.78,0,.2,2,.22,slate,roll=-s*45)
    save("Lift",(9,0,8))
    box(0,-.48,0,.104,.97,.104,ink)
    box(0,-1.84,0,1.46,1.88,1.62,"DB4238",.18)
    box(0,-1.62,0,1.51,.93,1.67,glass,.12)
    box(0,-1.29,0,1.52,.102,1.68,sky,.02)
    box(0,-.935,0,1.62,.192,1.83,snow,.07)
    save("Gondola",(14,5,8))
    stone(-.27,-.11,.03,.40,.68,.38,93,"ice")
    stone(.23,-.16,-.16,.41,1.14,.36,51,"ice")
    stone(.39,-.07,.28,.31,.52,.33,34,"ice")
    save("Ice",(19,0,8))
    rng = Random(96)
    for i in range(11):
        a = i*2.39
        x, z = cos(a)*rng.uniform(.04,.31), sin(a)*rng.uniform(.04,.31)
        h = rng.uniform(.21,.57)
        bough((x,-.03,z),(x+cos(a)*.12,h*.58,z+sin(a)*.16),.024,.016,
              "936642" if i%3 else "696458",4)
        bough((x+cos(a)*.12,h*.58,z+sin(a)*.16),
              (x+cos(a)*.15,h,z+sin(a)*.25),.017,.006,
              "BE976A" if i%3 else "9B8C6D",4)
    save("Brush",(0,0,12))
    cone(0,.17,0,.41,.26,.58,"685148",8)
    cone(0,.466,0,.233,.226,.025,"C6966B",8)
    cone(0,.483,0,.142,.135,.012,"A87352",8)
    cone(0,.495,0,.112,.105,.014,"D6AB80",8)
    for i in range(4):
        a = i*pi/2
        bough((0,.24,0),(.52*cos(a),-.08,.49*sin(a)),.135,.038,"775B50")
    save("Stump",(4,0,12))
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.shading.color_type = "VERTEX"
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art" / "Frostline.blend"))
    sys.exit(0)


# Two-tone postal pickup. The tiny highlights and trim read from chase distance.
box(0, .51, 0, 1.44, .28, 3.03, ink, .07)
box(0, .85, 0, 1.72, .57, 3.10, paint, .075)
box(0, 1.145, -1.065, 1.65, .18, .96, paint, .065)
box(0, 1.43, -.17, 1.61, .82, 1.28, cream, .075)
box(0, 1.50, -.19, 1.662, .56, 1.347, glass, .06)
box(0, 1.78, -.18, 1.69, .06, 1.39, ink, .016)
box(0, 1.865, -.18, 1.83, .17, 1.50, cream, .06)
box(0, 1.29, .49, 1.62, .21, .065, paint, .018)
box(0, 1.70, .494, 1.47, .045, .014, sky)
box(0, 1.705, -.872, 1.48, .052, .015, sky)
box(0, 1.14, 1.01, 1.57, .07, .99, trim)
box(0, 1.20, 1.495, 1.69, .24, .12, paint, .024)
box(0, 1.32, 1.496, 1.68, .048, .13, rust, .012)
box(0, 1.195, 1.564, .29, .06, .026, ink, .01)
box(0, .89, 1.561, 1.3, .095, .025, cream)
box(0, .91, -1.553, 1.56, .381, .054, ink, .045)
for i in range(-2, 3):
    box(i*.14, .906, -1.589, .058, .23, .022, bumper, .01)
for side in [-1, 1]:
    box(.80*side, 1.18, 1.015, .133, .255, .983, paint, .024)
    box(.80*side, 1.32, 1.015, .14, .048, 1.01, rust, .01)
    for z in (-.807, .429):
        box(.783*side, 1.5, z, .127, .61, .147, cream, .02)
    box(.837*side, 1.50, .144, .023, .56, .058, ink)
    box(.853*side, 1.14, .29, .032, .066, .193, ink, .013)
    box(.944*side, 1.357, -.659, .22, .074, .09, bumper)
    box(1.038*side, 1.425, -.663, .137, .218, .113, ink, .026)
    box(1.038*side, 1.425, -.60, .099, .162, .018, sky)
    box(.86*side, .88, 0, .014, .101, 2.92, cream)
    box(.907*side, .487, 0, .18, .101, 1.05, bumper, .025)
    for z in (-1.017, 1.017):
        box(.854*side, .87, z, .302, .164, 1.02, ink, .065)
        for s in [-1, 1]:
            box(.854*side, .68, z+s*.437, .296, .40, .156, ink, .038, pitch=-s*21)
    for r, z, col in [(.20, -1.588, bumper), (.161, -1.627, cream), (.111, -1.641, "FFFBE1")]:
        cone(.574*side, .924, z, r, r, .04, col, 12, "z")
    box(.706*side, .946, 1.565, .19, .359, .063, ink, .024)
    box(.706*side, 1.006, 1.61, .135, .149, .038, "FF4935", .01)
    box(.706*side, .863, 1.61, .135, .08, .038, "FFB347", .01)
    box(0, .564, side*1.553, 1.832, .21, .174, bumper, .04)
    box(0, .561, side*1.653, .45, .136, .022, "FFD675", .012)
# Small mail badge on tailgate.
box(0, .939, 1.594, .37, .24, .04, cream, .016)
for s in [-1, 1]:
    box(.083*s, .986, 1.62, .204, .022, .012, rust, roll=32*s)
save("Truck", (0, 0, 0))

cone(0, 0, 0, .409, .409, .343, tire, 16, "x", .04)
for k in range(16):
    a = k*pi/8
    box(0, .405*cos(a), .405*sin(a), .353, .06, .107, ink, .013, pitch=k*22.5)
for s in [-1, 1]:
    for r, x, col in [(.254, .171, bumper), (.20, .181, cream), (.114, .199, rust), (.071, .211, ink)]:
        cone(s*x, 0, 0, r, r, .03, col, 12, "x")
save("Wheel", (-.886, .435, -1.017))
for x, z in [(.886, -1.017), (-.886, 1.017), (.886, 1.017)]:
    copy("Wheel", x, .435, z)

box(0, .245, 0, .659, .49, .687, "DB9E62", .022)
box(0, .245, 0, .115, .502, .698, cream)
box(0, .246, 0, .667, .505, .08, cream)
box(.206, .497, .157, .165, .014, .139, "FEF7DE")
box(.214, .288, .35, .088, .097, .01, rust)
save("Parcel", (-.36, 1.175, 1))
copy("Parcel", .36, 1.175, 1)

for j, palette in enumerate([["225348","32705A","498761"], ["274D4C","32675D","478275"],
                             ["697738","A99A35","E3AF3E"]]):
    cone(0, .88, 0, .23, .14, 2.1, trim)
    for i, col in enumerate(palette):
        cone(0, 1.93+i*1.03, 0, 1.56-i*.27, .23 if i < 2 else .036, 2.27, col, 7)
    save("Pine"+str(j), (5+j*4, 0, 0))

for i, col in enumerate(["778887", "9DA49A", "798D88"]):
    cone(i*.51-.52, .19, i*.113, .65-i*.097, .424-i*.087, .91-i*.20, col, 6)
save("Rock", (5, 0, 4))
for i in range(5):
    box(.164*i, .16, sin(i*2)*.18, .113, .38+(i%3)*.089, .097, "91B450", roll=22-i*10)
    if i % 2:
        box(.164*i, .406, sin(i*2)*.18, .19, .135, .20, "FFF0A4", .035)
save("Flowers", (3, 0, 3))
for i in range(3):
    cone(i*.59, .34, sin(i)*.42, .74, .44, .78+.23*i, ["719844","527C3D","86A846"][i], 7)
save("Bush", (6, 0, 6))
for x in [-1.86, 1.86]:
    box(x, .56, 0, .185, 1.42, .184, wood, .02)
for y in [.41, .97]:
    box(0, y, 0, 4.07, .15, .141, "B97546", .018)
save("Fence", (2, 0, 7))

for j, wall in enumerate(["B54D37","A66A40","427066"]):
    box(0, .31, 0, 6.36, .68, 4.79, bumper, .074)
    box(0, 1.88, 0, 6, 2.97, 4.46, wall, .037)
    for i in range(6):
        box(0, 3.47+i*.29, 0, 6-i*.956, .297, 4.45, wall)
    for s in [-1, 1]:
        box(s*1.697, 4.063, 0, 4.22, .265, 5.59, ink, .04, roll=-s*31)
        box(s*1.697, 4.063, 2.797, 4.22, .208, .12, cream, roll=-s*31)
        box(s*2.916, 1.893, 2.24, .175, 2.99, .14, cream)
        for x, z, w, d in [(1.88*s, 2.25, 1.282, .09), (3.01*s, 0, .10, 1.71)]:
            box(x, 1.936, z, w+.10, 1.486, d+.10, cream)
            box(x, 1.936, z, w, 1.296, d+.235 if z else d, "FFC869") if z else box(x, 1.936, z, w+.212, 1.296, d, "FFC869")
            box(x, 1.936, z, w+.24, .096, d+.25, wood)
            box(x, 1.936, z, .095 if z else w+.239, 1.398, d+.24 if z else .085, wood)
    box(0, 1.531, 2.293, 1.45, 2.36, .183, cream)
    box(0, 1.5, 2.383, 1.213, 2.237, .151, trim)
    box(0, 1.93, 2.478, .8, .681, .032, "FFD378")
    for i in range(3):
        box(0, .069+i*.166, 3.17-i*.33, 2.85, .19, .54, wood)
    box(1.99, 4.22, -.942, .617, 1.963, .664, trim)
    box(1.99, 5.23, -.942, .817, .192, .823, bumper)
    save(["Depot", "Cabin", "Lookout"][j], (j*9, 0, -8))

for ob in bpy.context.scene.objects:
    ob.select_set(False)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.shading.color_type = "VERTEX"
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art" / "AlpinePost.blend"))
