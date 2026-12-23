import bpy, sys, json
from mathutils import Vector
args=sys.argv[sys.argv.index('--')+1:]
src,out,P=args[0],args[1],json.loads(open(args[2]).read())
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
if arm.animation_data: arm.animation_data.action=None
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
for pb in arm.pose.bones: pb.matrix_basis.identity()
for b in arm.data.bones: b.inherit_scale='NONE'
for b,s in P['scale'].items():
    if b in arm.pose.bones: arm.pose.bones[b].scale=Vector(s)
bpy.context.view_layer.update()
for b,dz in P.get('lift',{}).items():
    pb=arm.pose.bones[b]; M=pb.matrix.copy(); M.translation.z+=dz; pb.matrix=M; bpy.context.view_layer.update()
# record rest rolls/orientation to verify
before={b.name:(b.matrix_local.to_3x3().normalized().to_quaternion()) for b in arm.data.bones}
# bake mesh deformation
for o in bpy.data.objects:
    if o.type=='MESH' and any(m.type=='ARMATURE' for m in o.modifiers):
        bpy.context.view_layer.objects.active=o
        for m in o.modifiers:
            if m.type=='ARMATURE':
                name=m.name; obj=m.object
                bpy.ops.object.modifier_copy(modifier=name)
                bpy.ops.object.modifier_apply(modifier=name)
# apply pose as rest
bpy.context.view_layer.objects.active=arm; arm.select_set(True)
bpy.ops.object.mode_set(mode='POSE'); bpy.ops.pose.select_all(action='SELECT'); bpy.ops.pose.armature_apply(selected=False); bpy.ops.object.mode_set(mode='OBJECT')
for b in arm.data.bones: b.inherit_scale='FULL'
after={b.name:(b.matrix_local.to_3x3().normalized().to_quaternion()) for b in arm.data.bones}
import math
mx=max(2*math.acos(min(1,abs(before[k].dot(after[k])))) for k in before)
print('MAX_REST_ROT_CHANGE_DEG', mx*57.2958, 'bones', len(arm.data.bones))
print('ORDER', [b.name for b in arm.data.bones][:6])
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animations=False, export_skins=True, export_image_format='AUTO')
print('EXPORTED', out)
