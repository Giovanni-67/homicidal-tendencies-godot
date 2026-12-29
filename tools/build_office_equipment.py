"""Original generic office equipment (no trademark/external geometry).
Run Blender -b --python tools/build_office_equipment.py -- <repo-root>.
Dimensions are meters; +Z becomes up in Blender, -Y is printer front.
"""
import bpy, math, sys, json, hashlib
from pathlib import Path
from mathutils import Vector

root=Path(sys.argv[sys.argv.index("--")+1]).resolve()
low=root/"assets/props/office_equipment"
high=root/"art-source/high_detail/metro"
low.mkdir(parents=True,exist_ok=True); high.mkdir(parents=True,exist_ok=True)

def mat(name,col,rough=.68):
    m=bpy.data.materials.new(name); m.diffuse_color=(*col,1)
    m.use_nodes=True; p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*col,1)
    p.inputs["Roughness"].default_value=rough
    return m

def box(name,p,s,m,r=0,segments=2):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p)
    o=bpy.context.object; o.name=name; o.dimensions=s
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.data.materials.append(m)
    if r:
        bevel=o.modifiers.new("Molded edge","BEVEL"); bevel.width=r; bevel.segments=segments
        bpy.ops.object.modifier_apply(modifier=bevel.name)
        normals=o.modifiers.new("Weighted normals","WEIGHTED_NORMAL"); bpy.ops.object.modifier_apply(modifier=normals.name)
    return o

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def merge_export(path):
    # One static mesh with material-separated surfaces. No hierarchy, animation,
    # lights, cameras, external references, logos or interaction surfaces.
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active=next(o for o in bpy.context.scene.objects if o.type=="MESH")
    bpy.ops.object.join()
    o=bpy.context.object; o.name=path.stem
    bpy.context.scene.cursor.location=(0,0,0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",use_selection=True,
                             export_animations=False,export_cameras=False,export_lights=False,
                             export_skins=False,export_normals=True,
                             export_texcoords=True,export_yup=True)

def printer(path,detail):
    reset()
    plastic=mat("Warm matte polymer",(.58,.59,.54))
    trim=mat("Dark smoked polymer",(.075,.085,.083),.76)
    mid=mat("Graphite inset polymer",(.17,.18,.17),.8)
    paper=mat("Ivory copy paper",(.85,.85,.77),.95)
    key=mat("Muted sage status key",(.23,.36,.29),.65)
    blue=mat("Very dark blue display",(.035,.13,.17),.40)
    r=.007 if detail else 0
    # Mechanical opening: lower chassis, side columns and top cap, not a
    # dark decal occupying the same plane as a solid box.
    box("Bottom footprint",(0,0,.032),(.46,.38,.064),trim,r)
    box("Paper cassette",(0,.025,.087),(.435,.33,.088),plastic,r)
    # Side faces terminate exactly at shared construction planes.
    # Overlapping equal-X sides previously created a visible T-shaped
    # z-fighting seam in an oblique render.
    box("Printer rear spine",(0,.115,.155),(.46,.15,.15),plastic,r)
    for x in (-.185,.185):
        box("Molded sidewall",(x,-.045,.173),(.09,.17,.114),plastic,r)
    box("Recessed output bay floor",(0,-.05,.126),(.286,.27,.012),trim,r/3)
    box("Upper scanner housing",(0,.001,.265),(.46,.378,.07),plastic,r)
    box("Scanner lid inset",(-.037,.035,.306),(.33,.26,.012),mid,r/2)
    box("Scanner lift lip",(-.037,-.099,.306),(.18,.018,.014),trim,r/2)
    box("Output flap",(0,-.151,.138),(.276,.079,.012),mid,r/2)
    box("Cassette grip",(0,-.144,.083),(.17,.013,.018),trim,r/3)
    # Fresh sheets emerging onto the output tray.
    box("Output sheet",(0,-.075,.147),(.215,.208,.003),paper)
    box("Control island",(.174,-.074,.306),(.08,.113,.012),trim,r/2)
    box("Control display",(.174,-.036,.313),(.063,.029,.003),blue,r/3)
    box("Power and status",(.174,-.090,.315),(.027,.023,.006),key,r/3)
    if detail:
        # Tight grouped slits, paper-cassette seams, physical control keys,
        # scanner lid hinge, and very thin output-sheet printing.
        for x in (-.188,.188):
            for i in range(8):
                box("Vent slot",(x,-.048+i*.020,.225),(.062,.006,.002),trim,.0008)
        for i in range(3):
            box("Control navigation",(.149+i*.024,-.066,.315),(.014,.013,.004),mid,.001)
        for y in (-.12,.12):
            box("Cassette seam",(0,y,.095),(.36,.006,.002),mid)
        for i in range(4):
            box("Printed output line",(0,-.012+i*.013,.149),(.15-(i==3)*.055,.0017,.001),mid)
        box("Scanner hinge seam",(-.037,.165,.308),(.27,.005,.005),trim,.001)
    merge_export(path)

def notes(path,detail):
    reset()
    paper=mat("Ivory writing paper",(.89,.87,.78),.95)
    edge=mat("Warm cut-page edges",(.72,.69,.58),.97)
    cover=mat("Faded green card",(.19,.32,.27),.88)
    yellow=mat("Memo note paper",(.75,.60,.31),.94)
    ink=mat("Desaturated blue ruled line",(.20,.30,.32),.91)
    dark=mat("Dark binding wire",(.11,.14,.14),.66)
    box("Pad backing",(-.105,0,.003),(.19,.264,.006),cover,.001 if detail else 0)
    box("Layered writing block",(-.105,0,.014),(.183,.250,.018),edge,.001 if detail else 0)
    box("Blank top page",(-.105,0,.0235),(.182,.249,.001),paper)
    box("Small memo stack",(.133,.046,.010),(.128,.127,.020),yellow,.001 if detail else 0)
    box("Index card pile",(.135,-.070,.005),(.127,.094,.010),paper,.001 if detail else 0)
    # The sparse base linework is an office prop, not a case clue.
    for i in range(5 if detail else 3):
        box("Rule",(-.105,-.069+i*.032,.0244),(.15,.0012,.00065),ink)
    if not detail:
        box("Spine binding",(-.105,-.119,.0278),(.153,.015,.0092),dark)
    if detail:
        for i in range(11):
            # bound but simplified elliptical spiral rings in the pad spine
            bpy.ops.mesh.primitive_torus_add(major_segments=8,minor_segments=4,
                location=(-.181+i*.015,-.119,.023),rotation=(0,math.pi/2,0),
                major_radius=.008,minor_radius=.0014)
            bpy.context.object.data.materials.append(dark)
        for i in range(3):
            box("Page edge",( -.105,.125,.006+i*.004),(.172,.001,.0006),paper)
        for i in range(3):
            box("Memo ruling",(.135,-.100+i*.018,.0105),(.105,.001,.0006),ink)
    merge_export(path)

for generator,name in ((printer,"officePrinter"),(notes,"officeNotepads")):
    generator(low/(name+".glb"),False)
    generator(high/(name+".glb"),True)
