import glob,os
T=glob.glob(R+'/Textures/*.tga')
def tex(key):
    TD=os.environ.get('TEXDIR')
    for t in T:
        if key in os.path.basename(t):
            if TD and os.path.exists(TD+'/'+os.path.basename(t)[:-4]+'.png') and key!='opacity_color': return bpy.data.images.load(TD+'/'+os.path.basename(t)[:-4]+'.png')
            if TD and key=='opacity_color' and os.path.exists(TD+'/'+os.path.basename(t)[:-4]+'.png'): t=TD+'/'+os.path.basename(t)[:-4]+'.png'
            if key=='opacity_color':   # 투명한 곳의 흰 바탕이 가장자리로 번져 머리가 쇠처럼 번들거림 → 머리 평균색으로 메움
                from PIL import Image as PI
                import numpy as np
                im=np.array(PI.open(t).convert('RGBA')).astype(np.float32); al=im[...,3:]/255
                mean=(im[...,:3]*al).sum((0,1))/max(al.sum(),1)
                im[...,:3]=im[...,:3]*al+mean*(1-al); fp='/tmp/rb/_op_'+os.path.basename(t)[:-4]+'.png'; PI.fromarray(im.clip(0,255).astype(np.uint8)).save(fp); return bpy.data.images.load(fp)
            return bpy.data.images.load(t)
for m in [m for o in (globals().get('new') or bpy.data.objects) if o.type=='MESH' for m in o.data.materials if m.name!='hair_m1']:
    nm=m.name.lower(); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear()
    o=nt.nodes.new('ShaderNodeOutputMaterial'); b=nt.nodes.new('ShaderNodeBsdfPrincipled'); nt.links.new(b.outputs[0],o.inputs[0])
    part='opacity' if 'opacity' in nm or 'hair' in nm or 'lash' in nm else ('head' if 'head' in nm else 'body')
    ci=tex(part+'_color'); 
    if ci:
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=ci; nt.links.new(t.outputs[0],b.inputs['Base Color'])
        if part=='opacity': nt.links.new(t.outputs[1],b.inputs['Alpha']); m.blend_method='HASHED' if hasattr(m,'blend_method') else None
    ni=tex(part+'_normal')
    if ni:
        ni.colorspace_settings.name='Non-Color'; t2=nt.nodes.new('ShaderNodeTexImage'); t2.image=ni; nm_=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(t2.outputs[0],nm_.inputs[1]); nt.links.new(nm_.outputs[0],b.inputs['Normal'])
    b.inputs['Roughness'].default_value=0.55 if part!='opacity' else 0.72
    if part=='opacity': b.inputs['Specular IOR Level'].default_value=0.2; b.inputs['Coat Weight'].default_value=0.0
    si=tex(part+'_specular')
    if si:
        si.colorspace_settings.name='Non-Color'; t3=nt.nodes.new('ShaderNodeTexImage'); t3.image=si; sep=nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(t3.outputs[0],sep.inputs[0])
        mr=nt.nodes.new('ShaderNodeMapRange'); mr.inputs[3].default_value=0.85; mr.inputs[4].default_value=0.40; nt.links.new(sep.outputs[0],mr.inputs[0]); nt.links.new(mr.outputs[0],b.inputs['Roughness'])
        ms=nt.nodes.new('ShaderNodeMath'); ms.operation='MULTIPLY'; ms.inputs[1].default_value=0.8; nt.links.new(sep.outputs[0],ms.inputs[0]); nt.links.new(ms.outputs[0],b.inputs['Specular IOR Level'])
    if part=='head': b.inputs['Subsurface Weight'].default_value=0.05; b.inputs['Subsurface Radius'].default_value=(1.0,0.35,0.2)
    print('MAT',m.name,part,bool(ci))
