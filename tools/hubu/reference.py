"""Render the original Blender scene at original cameras for comparison."""
import sys
import json
from pathlib import Path
import bpy

out = Path('build/fieldwork/reference').resolve()
out.mkdir(exist_ok=True, parents=True)
scene = bpy.context.scene
render = scene.render
args = sys.argv[sys.argv.index('--')+1:]
height = int(args[0])
ratio = render.resolution_x/render.resolution_y
render.resolution_x = round(height*ratio)
render.resolution_y = height
render.resolution_percentage = 100
render.image_settings.file_format = 'PNG'
render.image_settings.color_mode = 'RGB'
render.use_file_extension = True
render.use_stamp = False
render.use_sequencer = False
if render.engine == 'CYCLES':
    prefs=bpy.context.preferences.addons['cycles'].preferences
    prefs.compute_device_type = 'OPTIX'
    prefs.refresh_devices()
    for d in prefs.devices:
        d.use = d.type == 'OPTIX'
    if any(d.use for d in prefs.devices):
        scene.cycles.device = 'GPU'
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    render.use_persistent_data = True
elif hasattr(scene, 'eevee') and hasattr(scene.eevee, 'taa_render_samples'):
    scene.eevee.taa_render_samples = 16
inventory = json.loads((out.parent/'inventory.json').read_text(encoding='utf8'))
for code in args[1:]:
    index = int(code)
    cam = inventory['cameras'][index]['name']
    scene.camera = bpy.data.objects[cam]
    render.filepath = str(out/f"cam{index:02d}.png")
    print('Reference:', cam, render.filepath, flush=True)
    bpy.ops.render.render(write_still=True)

