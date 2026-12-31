"""The pictures gif.gd made (already the game's 3x), blown up with square pixels (nearest) into a GIF,
and a few of them stacked as a still.
  python tools/previews/gif.py <folder> <name>.gif [scale=1 (the game is already 3x)] [stills=4,10,14]"""
import glob, sys
from PIL import Image

folder, name = sys.argv[1], sys.argv[2]
k = int(sys.argv[3]) if len(sys.argv) > 3 else 1
picks = [int(x) for x in sys.argv[4].split(',')] if len(sys.argv) > 4 else [4, 10, 14]
fs = [Image.open(f).convert('RGB') for f in sorted(glob.glob(folder + '/[0-9]*.png'))]
fs = [f.resize((f.width * k, f.height * k), Image.NEAREST) for f in fs]
fs[0].save(folder + '/' + name, save_all=True, append_images=fs[1:], duration=35, loop=0)
w = Image.new('RGB', (fs[0].width, fs[0].height * len(picks)))
for j, i in enumerate(picks):
    w.paste(fs[min(i, len(fs) - 1)], (0, j * fs[0].height))
w.save(folder + '/' + name.rsplit('.', 1)[0] + '_frames.png')
