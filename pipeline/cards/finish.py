"""[FICTIONAL] Shared surface finish for game models in offline pose studies."""
from pathlib import Path
import bpy
ROOT=Path(__file__).resolve().parents[2]


def surface(path,roughness,*,textile=False):
    material=bpy.data.materials.new('Livery')
    material.use_nodes=True
    nt=material.node_tree
    shader=nt.nodes['Principled BSDF']
    shader.inputs['Roughness'].default_value=roughness
    col=nt.nodes.new('ShaderNodeVertexColor')
    col.layer_name='Tint'
    result=col.outputs[0]
    if path.startswith('@'):
        name=path[1:]
        tex=nt.nodes.new('ShaderNodeTexImage')
        tex.image=bpy.data.images.load(str(ROOT/'assets/units/column'/(name+'.png')),check_existing=True)
        tex.image.colorspace_settings.name='Non-Color'
        tex.image.alpha_mode='CHANNEL_PACKED'
        split=nt.nodes.new('ShaderNodeSeparateRGB')
        nt.links.new(split.inputs[0],tex.outputs[0])
        bump=nt.nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value=.37
        bump.inputs['Distance'].default_value=.0026
        nt.links.new(bump.inputs['Height'],split.outputs[2])
        nt.links.new(shader.inputs['Normal'],bump.outputs[0])
        shade=nt.nodes.new('ShaderNodeMath')
        shade.operation='MULTIPLY_ADD'
        nt.links.new(shade.inputs[0],split.outputs[2])
        shade.inputs[1].default_value=.77
        shade.inputs[2].default_value=.58
        mult=nt.nodes.new('ShaderNodeMixRGB')
        mult.blend_type='MULTIPLY'
        mult.inputs[0].default_value=1.
        nt.links.new(mult.inputs[1],result)
        nt.links.new(mult.inputs[2],shade.outputs[0])
        result=mult.outputs[0]
    elif path and (ROOT/path).exists():
        tex=nt.nodes.new('ShaderNodeTexImage')
        tex.image=bpy.data.images.load(str(ROOT/path),check_existing=True)
        tex.image.alpha_mode='CHANNEL_PACKED'
        mult=nt.nodes.new('ShaderNodeMixRGB')
        mult.blend_type='MULTIPLY'
        mult.inputs[0].default_value=1.
        nt.links.new(mult.inputs[1],result)
        nt.links.new(mult.inputs[2],tex.outputs[0])
        result=mult.outputs[0]
    if textile and path.startswith('assets/units/people/cloth_'):
        def detail(name):
            node=nt.nodes.new('ShaderNodeTexImage')
            node.image=bpy.data.images.load(str(ROOT/'assets/units/people'/(name+'.png')),check_existing=True)
            node.image.colorspace_settings.name='Non-Color'
            return node.outputs[0]
        nm=nt.nodes.new('ShaderNodeNormalMap')
        nm.inputs['Strength'].default_value=.72
        nt.links.new(detail('fibre'),nm.inputs['Color'])
        nt.links.new(nm.outputs[0],shader.inputs['Normal'])
        nt.links.new(detail('finish'),shader.inputs['Roughness'])
    nt.links.new(shader.inputs['Base Color'],result)
    return material
