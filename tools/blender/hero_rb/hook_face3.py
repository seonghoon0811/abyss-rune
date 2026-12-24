# 잘게 나눔 → geo11 → sculpt → 머리카락
_SUB=int(os.environ.get('SUB','2'))
for _o in [o for o in (globals().get('new') or bpy.data.objects) if o.type=='MESH']:
    _md=_o.modifiers.new('sub','SUBSURF'); _md.levels=_SUB; _md.render_levels=_SUB; _md.uv_smooth='PRESERVE_CORNERS'
    for _m in list(_o.modifiers):
        if _m.type=='ARMATURE': _o.modifiers.remove(_m)
    _o.modifiers.move(len(_o.modifiers)-1,0) if False else None
    bpy.context.view_layer.objects.active=_o
    with bpy.context.temp_override(object=_o,active_object=_o): bpy.ops.object.modifier_apply(modifier='sub')
exec(open('/tmp/rb/geo11.py').read())
exec(open('/tmp/rb/sculpt.py').read())
if os.environ.get('HAIR') is not None: exec(open('/tmp/rb/hair_m1.py').read())
