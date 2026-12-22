import bpy, sys
bpy.ops.wm.read_factory_settings(use_empty=True)
for f in ('/tmp/sty/in/export/hero_m/hero_m_Face.fbx','/tmp/sty/in/export/hero_m/hero_m_Body.fbx'):
    bpy.ops.import_scene.fbx(filepath=f)
for o in bpy.data.objects:
    if o.type=='MESH':
        me=o.data
        import mathutils
        bb=[o.matrix_world@mathutils.Vector(c) for c in o.bound_box]
        mn=[min(v[i] for v in bb) for i in range(3)];mx=[max(v[i] for v in bb) for i in range(3)]
        print('MESH',o.name,len(me.vertices),'mats',[m.name for m in me.materials],'shapekeys',(len(me.shape_keys.key_blocks) if me.shape_keys else 0),'bb',[round(x,3) for x in mn],[round(x,3) for x in mx], 'parent',o.parent.name if o.parent else None)
    elif o.type=='ARMATURE':
        print('ARM',o.name,len(o.data.bones), 'scale',tuple(round(s,3) for s in o.scale))
bpy.ops.wm.save_as_mainfile(filepath='/tmp/sty/hero_m_raw.blend')
