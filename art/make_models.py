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


def mail_badge(y, z, face=1):
    box(0, y, z, .36, .224, .036, cream, .015)
    for s in [-1, 1]:
        box(.082*s, y+.044, z+face*.022, .203, .023, .014, rust, roll=32*s)


def running_gear(mirror_z):
    box(0, .51, 0, 1.44, .28, 3.03, ink, .07)
    for s in [-1, 1]:
        box(s*.91, .477, 0, .20, .098, 1.05, bumper, .024)
        box(s*.95, 1.414, mirror_z, .23, .062, .077, bumper, .012)
        box(s*1.052, 1.487, mirror_z, .114, .23, .123, ink, .025)
        box(s*1.052, 1.487, mirror_z+.062, .085, .167, .018, sky)
        box(0, .548, 1.738*s, .423, .122, .026, "FFD675", .012)


def pickup():
    gold, ochre, chrome = "F5AD36", "C47825", "9CAEB9"
    running_gear(-.49)
    # Deep open bed, black rail caps and a squared, raised hood.
    box(0, .826, 0, 1.79, .605, 3.29, gold, .061)
    box(0, 1.178, -.655, 1.78, .25, 1.98, gold, .057)
    box(0, 1.306, -1.13, 1.03, .108, .95, gold, .045)
    box(0, 1.152, .97, 1.59, .046, 1.20, ink)
    box(0, 1.198, 1.576, 1.74, .321, .142, gold, .024)
    box(0, 1.35, 1.58, 1.78, .053, .15, ink, .012)
    box(0, 1.223, 1.654, .32, .061, .03, ink, .01)
    box(0, .963, 1.649, 1.36, .155, .018, cream)
    mail_badge(.96, 1.68)
    # The windshield slopes back between the lower cowl and roof.
    def cab(y, nose):
        return [(x, y, z) for x, z in [(-.826,nose),(.826,nose),(.826,.35),(-.826,.35)]]
    loft([cab(1.245,-.667),cab(1.88,-.437)], [[glass]])
    box(0, 1.829, -.466, 1.47, .046, .017, sky, pitch=20)
    box(0, 1.88, -.053, 1.738, .075, .932, ink, .022)
    box(0, 1.964, -.058, 1.82, .156, 1.014, gold, .06)
    for x in [-.66, -.33, 0, .33, .66]:
        box(x, 2.061, -.417, .124, .071, .21, ink, .017)
        box(x, 2.076, -.505, .101, .061, .073, "FFBD48", .014)
    # Tubular headache rack and diagonal braces sit outside the cargo slots.
    bough((-.784,1.864,.46),(.784,1.864,.46),.063,.063,ink,8)
    for s in [-1, 1]:
        bough((s*.784,1.3,.46),(s*.784,1.865,.46),.063,.063,ink,8)
        bough((s*.784,1.788,.46),(s*.784,1.37,1.004),.053,.053,bumper,8)
        box(s*.802,1.566,-.55,.114,.708,.094,gold,.014,pitch=20)
        box(s*.802,1.57,.297,.119,.644,.165,gold,.018)
        box(s*.837,1.56,-.291,.029,.589,.049,ink)
        box(s*.896,1.195,.151,.034,.055,.21,ink,.01)
        box(s*.821,1.225,.951,.143,.296,1.31,gold,.023)
        box(s*.821,1.365,.968,.154,.055,1.36,ink,.012)
        box(s*.897,1.026,0,.018,.087,3.125,cream)
        box(s*.899,.953,0,.02,.044,3.125,ochre)
        for z in [-1.017, 1.017]:
            box(.898*s,.886,z,.273,.156,1.028,ink,.039)
            for end in [-1,1]:
                box(.898*s,.691,z+end*.457,.265,.414,.143,ink,.03,pitch=-end*20)
        box(s*.756,1.042,1.652,.19,.484,.067,ink,.026)
        for y, col in [(1.154,"FF4935"),(1.006,"FFB347"),(.895,cream)]:
            box(s*.756,y,1.695,.135,.171 if y>1.1 else .083,.037,col,.009)
    # Wide horizontal grille with inset headlights and a steel tow bumper.
    box(0,.946,-1.648,1.743,.511,.112,ink,.045)
    for y in [.795,.892,.989,1.086]:
        box(0,y,-1.712,1.003,.044,.033,chrome,.01)
    box(0,.937,-1.733,.30,.173,.042,ink,.014)
    box(0,.937,-1.76,.193,.091,.023,gold,.008)
    for s in [-1,1]:
        box(s*.676,1.003,-1.71,.318,.214,.064,chrome,.019)
        box(s*.676,1.003,-1.744,.265,.162,.033,"FFFBE1",.014)
        box(s*.676,.815,-1.716,.265,.083,.041,"FFAE34",.012)
        box(0,.56,1.627*s,1.94,.234,.212,bumper,.04)
        box(s*.53,.559,-1.738,.254,.157,.081,ink,.014)
        box(s*.53,.519,-1.791,.163,.116,.064,rust,.018)
    save("Pickup", (-1.6, 0, 0))


def van():
    teal, deep = "26B4AF", "17696D"
    running_gear(-1.292)
    # A curved beltline drops to a V under the split windshield. Each ring
    # has the same corners so the two paint colors share a clean seam.
    def ring(y, inset=0, sweep=False):
        edge = [(0,.712),(.106,.752),(.211,.84),(.327,1.013),(.475,1.171),(.64,1.238)]
        corners = [(.755,-1.62),(.84,-1.54),(.878,-1.413),
                   (.878,1.414),(.84,1.54),(.755,1.62),(.64,1.647)]
        half = [(x, h if sweep else y, -1.647) for x,h in edge]
        half += [(x,y,z) for x,z in corners]
        outline = half + [(-x,h,z) for x,h,z in half[:0:-1]]
        return [(x*(1-inset/.878),h,z*(1-inset/1.647)) for x,h,z in outline]
    loft([ring(.525,.065),ring(.602),ring(1.238,sweep=True),ring(1.907),ring(1.979,.048)],
         [[deep],[teal],[cream],[cream]])
    # Rolled rain gutter, domed cap and a short wooden luggage rack.
    loft([ring(1.944),ring(1.967,-.035),ring(2.012,-.035),ring(2.099,.043),ring(2.148,.155)],
         [[deep],[cream],[cream],[cream]])
    for z in [.317,1.279]:
        box(0,2.174,z,1.58,.072,.083,bumper,.014)
        box(0,2.308,z,1.566,.056,.053,ink,.012)
    for i in range(-4,5):
        box(i*.16,2.227,.798,.138,.055,1.055,"BA7348",.009)
    for s in [-1,1]:
        box(s*.752,2.316,.798,.062,.064,1.084,ink,.014)
        for z in [.317,1.279]:
            box(s*.752,2.205,z,.065,.256,.066,ink,.013)
        # Windows have separate gaskets, painted pillars and thin skylight reflections.
        for z, width in [(-.917,.905),(-.12,.525),(.506,.525),(1.132,.525)]:
            box(s*.872,1.593,z,.061,.562,width,ink,.029)
            box(s*.899,1.593,z,.035,.506,width-.052,glass,.017)
            box(s*.919,1.791,z,.011,.035,width-.124,sky)
        box(s*.918,1.59,-.92,.016,.528,.039,cream)
        box(s*.88,1.238,0,.053,.059,2.879,cream,.014)
        box(s*.883,1.122,-.576,.042,.049,.181,ink,.012)
        box(s*.887,1.122,-.221,.042,.049,.151,ink,.012)
        for i in range(5):
            box(s*.881,1.013+i*.043,1.186,.026,.023,.335,deep,.006)
        # Rounded wheel eyebrows in body color.
        for z in [-1.017,1.017]:
            for k in range(7):
                a = (k-3)*pi/7
                box(s*.907,.416+.483*cos(a),z+.483*sin(a),.203,.103,.264,teal,.022,pitch=a*180/pi)
        for z in [-1.649,1.649]:
            box(s*.331,1.597,z, .616,.555,.067,ink,.032)
            box(s*.331,1.597,z*1.018, .56,.499,.042,glass,.021)
            box(s*.331,1.784,z*1.033, .498,.039,.014,sky)
        # Round lamps, amber turn signals and upright rear lights.
        for r,z,col in [(.179,-1.659,ink),(.158,-1.694,cream),(.124,-1.724,"FFFBE1")]:
            cone(s*.538,.868,z,r,r,.049,col,16,"z")
        cone(s*.577,1.28,-1.672,.069,.069,.051,"FFA432",12,"z",.009)
        box(s*.625,.883,1.646,.161,.357,.074,cream,.036)
        box(s*.625,.924,1.69,.121,.192,.053,"FF4935",.023)
        box(s*.625,.774,1.69,.121,.074,.051,"FFB347",.018)
        box(0,.55,1.631*s,1.901,.166,.198,cream,.063)
        box(0,.544,1.637*s,1.92,.052,.203,bumper,.022)
    for i in range(4):
        box(0,.753+i*.053,1.65,.718,.026,.026,deep,.006)
    box(0,1.117,1.667,.253,.064,.049,ink,.015)
    cone(0,1.167,-1.67,.236,.236,.072,deep,20,"z",.012)
    mail_badge(1.167,-1.723,-1)
    mail_badge(1.586,1.731)
    save("Van", (1.6, 0, 0))


def lettering(label, x, y, z, size, color):
    bpy.ops.object.text_add(location=(x, -z, y), rotation=(pi/2,0,0))
    text = bpy.context.object.data
    text.body = label
    text.size = size
    text.align_x = text.align_y = "CENTER"
    text.resolution_u = 3
    bpy.ops.object.convert(target="MESH")
    finish(color)


def steering_wheel(accent, rim, spoke):
    # The local Z axis is the steering column. Keep this pivot when exporting.
    bpy.ops.mesh.primitive_torus_add(major_radius=.164, minor_radius=.018,
                                    major_segments=40, minor_segments=10, rotation=(pi/2,0,0))
    wheel = finish(rim)
    stripe = [int(accent[i:i+2],16)/255 for i in (0,2,4)] + [1.0]
    for face in wheel.data.polygons:
        if face.center.y>0 and abs(face.center.x)<.016:
            for index in face.loop_indices:
                wheel.data.color_attributes.active_color.data[index].color_srgb = stripe
    for i in range(20):
        a = i*pi/10
        box(.156*sin(a), .156*cos(a), -.009, .024,.018,.022,rim,.008,roll=-i*18)
    for angle in [0,180,270]:
        a = radians(angle)
        x,y = .103*cos(a),.103*sin(a)
        box(x,y,0,.124,.042,.023,rim,.008,roll=angle)
        box(x,y,.011,.111,.027,.009,spoke,.004,roll=angle)
        for r in [.083,.105,.127]:
            cone(r*cos(a),r*sin(a),.016,.006,.006,.002,ink,10,"z")
    for r,z,col in [(.058,.01,rim),(.049,.026,spoke),(.043,.032,accent)]:
        cone(0,0,z,r,r,.018,col,24,"z",.004)
    box(0,0,.043,.056,.035,.006,cream,.003)
    for s in [-1,1]:
        box(.013*s,.006,.047,.033,.004,.002,rust,roll=s*32)


def instruments(bezel, face):
    marks = "FFF5D4" if face!=cream else "223B43"
    for x,r in [(0,.089),(-.144,.049),(.144,.049)]:
        y = -.024 if x else 0
        for radius,z,col in [(r+.009,0,ink),(r,.009,bezel),(r-.006,.013,tire),(r-.009,.016,face)]:
            cone(x,y,z,radius,radius,.012,col,32,"z",.002)
    for i in range(26):
        deg = 105-i*8.4
        a = radians(deg)
        major = i%5==0
        r = .070 if major else .073
        box(-r*sin(a),r*cos(a),.023,.004 if major else .002,.014 if major else .008,
            .001,"ED5835" if i>20 else marks,roll=deg)
        if major:
            lettering(str(i*2),-.049*sin(a),.049*cos(a),.023,.019,marks)
    lettering("km/h",0,-.027,.023,.015,marks)
    # Fixed marks around the bank indicator and transmission selector.
    for s in [-1,1]:
        for deg in [-30,0,30]:
            a = radians(deg)
            box(-.144+s*.031*cos(a),-.024+s*.031*sin(a),.023,.011,.002,.001,marks,roll=deg)
    for i,c in enumerate("RDL"):
        a = radians(65-i*65)
        lettering(c,.144-.028*sin(a),-.024+.028*cos(a),.023,.015,marks)


def interior(name, accent, eye_y, eye_z):
    # Work in metres from eye height and the driver's longitudinal station.
    # All exported meshes share the body origin, including the Eye marker.
    pickup, van = name=="Pickup", name=="Van"
    post = accent if pickup else cream
    soft, dark, chrome = "374758", "182935", "C3D1CE"
    rim = "593B31" if van else "222E38"
    bezel = cream if van else chrome
    fascia = "267E7D" if van else ("34404D" if pickup else "934E32")
    seat = "BB7144" if van else ("48515B" if pickup else "326469")
    driver = -.32
    nodes = []

    def part(key, x=0, y=0, z=0, pitch=0):
        ob = save(key,(x,eye_y+y,eye_z+z),export=False)
        ob.rotation_euler.x = radians(pitch)
        nodes.append(ob)
        return ob

    # Outer cowl, parked wipers and windshield surround. The van has no hood.
    if not van:
        box(0,-.478,-1.13,1.68,.166,.98 if pickup else .82,accent,.055,pitch=-6)
        if pickup:
            box(0,-.413,-1.32,1.025,.103,.955,accent,.041,pitch=-6)
        else:
            for s in [-1,1]:
                box(s*.676,-.395,-1.14,.024,.013,.68,rust,.006,pitch=-6)
    slope = 18 if pickup else (3 if van else 7)
    top = -.82+.54*sin(radians(slope))
    box(0,.271,top,1.72,.104,.124,post,.025)
    box(0,.235,top+.015,1.61,.049,.061,dark,.012)
    box(0,.294,0,1.72,.09,1.72,soft,.03)
    box(0,-.382,-.814,1.71,.115,.122,accent,.026)
    if van:
        box(0,-.06,-.808,.051,.67,.046,dark,.01,pitch=slope)
        box(0,-.06,-.782,.03,.67,.023,post,.006,pitch=slope)
    for s in [-1,1]:
        box(s*.794,-.064,(top-.82)/2,.101,.658,.122,post,.021,pitch=slope)
        box(s*.743,-.064,(top-.82)/2,.037,.607,.077,dark,.01,pitch=slope)
        box(s*.8,-.064,(top-.82)/2+.06,.065,.658,.031,soft,.012,pitch=slope)
        box(s*.805,.234,-.16,.088,.102,1.22,dark,.02)
        box(s*.41,.25,top+.087,.547,.096,.038,soft,.012,pitch=-12)
        box(s*.41,.254,top+.109,.418,.044,.009,"455568",.004,pitch=-12)
        box(s*.36,-.3,-.846,.542,.014,.017,dark,.005,roll=3)
        box(s*.36,-.288,-.848,.38,.008,.012,bumper,.003,roll=3)
        bough((s*.36+.2,-.353,-.841),(s*.36-.025,-.295,-.841),.009,.006,ink,8)
        # Door card, pull, seals and exterior mirror.
        box(s*.814,-.684,-.166,.094,.726,1.31,fascia,.023)
        box(s*.81,-.348,-.166,.126,.066,1.265,dark,.015)
        box(s*.754,-.401,-.166,.031,.067,1.231,accent,.009)
        box(s*.756,-.618,-.16,.039,.327,.857,seat,.019)
        box(s*.71,-.524,-.16,.097,.06,.391,soft,.018)
        box(s*.724,-.476,-.398,.082,.031,.108,chrome,.011)
        box(s*.79,-.104,.36,.141,.771,.136,post,.02)
        bough((s*.812,-.288,-.622),(s*1.02,-.214,-.679),.021,.018,ink,8)
        box(s*1.02,-.141,-.695,.158,.206,.06,dark,.022)
        box(s*1.02,-.141,-.664,.138,.183,.012,bumper,.006)
        # Upholstery, bolsters, headrest, sliding seat base.
        x = s*.36
        box(x,-.78,-.08,.579,.321,.522,dark,.041)
        box(x,-.61,-.07,.599,.132,.572,seat,.046)
        box(x,-.355,.195,.574,.547,.132,seat,.05,pitch=9)
        for i in range(-2,3):
            box(x+i*.075,-.346,.121,.068,.409,.034,seat,.015,pitch=9)
        for a in [-1,1]:
            box(x+.09*a,-.056,.238,.019,.126,.019,chrome)
        box(x,.045,.242,.339,.174,.107,seat,.042)
    box(0,-.947,0,1.64,.13,1.71,tire)
    box(0,-.318,.42,1.64,1.17,.071,fascia,.023)
    box(0,-.635,-.786,1.647,.596,.047,dark,.018)
    # Dash pad and lower fascia, enamel trim and glove box.
    box(0,-.528,-.727,1.611,.352,.27,fascia,.033)
    box(0,-.35,-.71,1.62,.077,.247,accent if van else soft,.024)
    for x in [-.51,.36]:
        for i in range(3):
            box(x,-.311,-.773+.017*i,.32,.005,.009,dark,.002)
    box(0,-.392,-.59,1.582,.049,.041,accent,.009)
    box(0,-.423,-.588,1.56,.009,.017,bezel,.003)
    box(.483,-.531,-.588,.464,.17,.036,dark,.016)
    box(.483,-.531,-.566,.451,.155,.026,fascia,.009)
    box(.483,-.48,-.542,.144,.022,.029,bezel,.006)
    # Louvred vents and radio with a lit tuning scale and preset keys.
    for x in [-.653,.085,.652]:
        if van:
            cone(x,-.37,-.562,.066,.066,.043,cream,24,"z",.006)
            cone(x,-.37,-.544,.054,.054,.012,dark,24,"z")
        else:
            box(x,-.37,-.566,.146,.097,.042,accent if pickup else chrome,.012)
            box(x,-.37,-.553,.136,.087,.029,dark,.01)
        for i in range(-2,3):
            box(x,-.37+i*.013,-.535,.088 if van else .115,.006,.013,bumper,.002)
    box(.085,-.504,-.568,.284,.155,.081,tire,.016)
    box(.085,-.496,-.522,.256,.117,.018,bezel,.006)
    box(.085,-.496,-.51,.241,.105,.011,ink,.005)
    box(.085,-.477,-.502,.157,.034,.006,"77C8BE",.003)
    for i in range(17):
        box(.013+.009*i,-.471,-.498,.002,.016 if i%4==0 else .009,.003,dark)
    box(.105,-.477,-.496,.004,.031,.004,rust)
    for i in range(5):
        box(.021+i*.032,-.521,-.497,.026,.017,.021,cream,.004)
    for x in [-.013,.183]:
        cone(x,-.493,-.49,.019,.019,.043,tire,14,"z",.004)
        cone(x,-.493,-.467,.014,.014,.005,bezel,14,"z")
    box(.012,-.78,-.147,.154,.235,.51,soft,.026)
    bough((.012,-.696,-.258),(.012,-.451,-.209),.012,.012,chrome,10)
    cone(.012,-.45,-.209,.031,.027,.059,rim,12,"y",.009)
    # Recessed cluster, stalk and column.
    box(driver,-.341,-.667,.449,.239,.179,dark,.038,pitch=-20)
    box(driver,-.339,-.646,.429,.216,.185,fascia if van else soft,.027,pitch=-20)
    if pickup:
        for s in [-1,1]:
            bough((driver+s*.19,-.34,-.535),(driver+s*.19,-.222,-.571),.011,.011,accent,8)
            for y,z in [(-.335,-.534),(-.239,-.564)]:
                cone(driver+s*.19,y,z,.009,.009,.026,chrome,8,"z")
    bough((driver,-.436,-.611),(driver,-.316,-.36),.056,.041,dark,16)
    bough((driver-.025,-.374,-.493),(driver-.213,-.32,-.487),.012,.01,bumper,10)
    box(driver-.215,-.32,-.487,.086,.033,.04,dark,.012,roll=-13)
    # Rear-view mirror frame. Its screen is a separate mesh with a live feed.
    box(0,.186,-.551,.029,.149,.029,dark,.006,pitch=-25)
    box(0,.118,-.525,.237,.081,.036,dark,.016)
    box(0,.074,-.521,.052,.013,.017,soft,.004)
    part("Cabin")
    for key,x,y,z,w,h in [("Mirror",0,.118,-.505,.213,.058),
                          ("Left",-1.02,-.141,-.656,.102,.156),
                          ("Right",1.02,-.141,-.656,.102,.156)]:
        bpy.ops.mesh.primitive_plane_add(size=1,rotation=(pi/2,0,0))
        bpy.context.object.scale = (w,h,1)
        finish(sky)
        part(key,x,y,z)
    steering_wheel(accent,rim,bezel)
    part("Steering",driver,-.311,-.366,-21)
    instruments(bezel,cream if van else tire)
    panel = part("Dials",driver,-.318,-.557,-20)
    panel.scale *= .91
    for key,x in [("Speed",0),("Bank",-.144),("Gear",.144)]:
        if key=="Bank":
            box(0,0,0,.053,.006,.004,"EB582D",.002)
        else:
            length = .065 if key=="Speed" else .02
            box(0,length*.38,0,.005,length*1.24,.004,"FF592E",.001)
        cone(0,0,.003,.008,.008,.005,bezel,16,"z",.001)
        ob = part(key)
        ob.parent = panel
        ob.location = (x,-.029,-.024 if x else 0)
    eye = bpy.data.objects.new("Eye",None)
    eye.location = (driver,-eye_z,eye_y)
    eye.empty_display_size = .06
    bpy.context.collection.objects.link(eye)
    nodes.append(eye)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in nodes:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name+"Cab.glb")),use_selection=True,
                              export_format="GLB",export_materials="NONE",export_vertex_color="ACTIVE",
                              export_all_vertex_colors=True,export_active_vertex_color_when_no_material=True)
    for ob in nodes:
        ob.name = name+ob.name
        if not ob.parent:
            ob.location.x += {"Truck":-2.55,"Pickup":0,"Van":2.55}[name]


if "--cabins" in sys.argv:
    interior("Truck",paint,1.586,-.04)
    interior("Pickup","F5AD36",1.65,.147)
    interior("Van","26B4AF",1.64,-.825)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.shading.color_type = "VERTEX"
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art" / "Cabins.blend"))
    sys.exit(0)


def assembled_vehicle(name):
    """Make a standalone Blender view using the game's shared wheels and deliveries."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for library, objects in [("Fleet",[name]), ("AlpinePost",["Wheel"]),
                             ("Woodland",["KraftParcel","MailCase"])]:
        with bpy.data.libraries.load(str(ROOT / "art" / (library + ".blend"))) as (_, data):
            data.objects = objects
        for ob in data.objects:
            bpy.context.collection.objects.link(ob)
            groups[ob.name] = ob
    groups[name].location = (0,0,.18)
    groups["Wheel"].location = (-.886,1.017,.435)
    for x,z in [(.886,-1.017),(-.886,1.017),(.886,1.017)]:
        copy("Wheel",x,.435,z)
    y,z = (2.255,.798) if name=="Van" else (1.175,1)
    for x,key in [(-.36,"KraftParcel"),(.36,"MailCase")]:
        groups[key].location = (x,-z,y+.18)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                view = area.spaces.active
                view.shading.color_type = "VERTEX"
                view.overlay.show_overlays = False
                view.region_3d.view_location = (0,0,1.45 if name=="Van" else 1.13)
                view.region_3d.view_distance = 6.25
                view.region_3d.view_rotation = Vector((-4,-5,-1.9)).to_track_quat("-Z","Y")
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art" / (name + ".blend")))


if "--fleet" in sys.argv or "--assemble" in sys.argv:
    if "--fleet" in sys.argv:
        pickup()
        van()
        for screen in bpy.data.screens:
            for area in screen.areas:
                if area.type == "VIEW_3D":
                    area.spaces.active.shading.color_type = "VERTEX"
        bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art" / "Fleet.blend"))
    for name in ["Pickup","Van"]:
        assembled_vehicle(name)
    sys.exit(0)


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
