# 얼굴은 지금 게임 얼굴 그대로 두고, 몸에 6·7판 장비(쇠 어깨받이·붉은 자락·옆 가죽 자락·옷 어둡게)만 붙여 glb로 내보냄
#   bpy -- 몸.glb 출력.glb  (환경: TW 앞 자락 너비, CX 깃 자르기, SKIN 얼굴·손 살 밝기 배율)
import bpy, os, sys, numpy as np
a=sys.argv[sys.argv.index('--')+1:]; src,dst=a[0],a[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]; body=[o for o in bpy.data.objects if o.type=='MESH' and o.parent==arm][0]
for o in [o for o in bpy.data.objects if o.name.startswith('Icosphere')]: bpy.data.objects.remove(o)
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'gear_game.py')).read())
k=float(os.environ.get('SKIN','0.84')); m_=bpy.data.materials.get('hero_mh_skin')
if m_ and k!=1.0:
    nt=m_.node_tree; b=nt.nodes.get('Principled BSDF'); lk=[l for l in nt.links if l.to_socket==b.inputs['Base Color']]
    if lk:
        fs=lk[0].from_socket; mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs['Factor'].default_value=1.0
        nt.links.new(fs,mx.inputs[6]); mx.inputs[7].default_value=(k,k,k,1); nt.links.new(mx.outputs[2],b.inputs['Base Color'])
    else: c=b.inputs['Base Color'].default_value; b.inputs['Base Color'].default_value=(c[0]*k,c[1]*k,c[2]*k,1)
for o in bpy.context.selected_objects: o.select_set(False)
bpy.ops.export_scene.gltf(filepath=dst,export_format='GLB',export_animations=False,export_yup=True,export_image_format='JPEG')
print('GEAR_ONLY OK')
