"""Post-pass on the skin albedo: weather-beaten, tanned hands and forearms matching the face tone
(the generator leaves the hand UV islands too pale next to the tanned face).
Usage: python tan_hands.py skin_albedo.jpg"""
import sys
import numpy as np
from PIL import Image, ImageFilter
p = sys.argv[1]
im = np.asarray(Image.open(p).convert('RGB'), np.float32) / 255.0
H, W, _ = im.shape
bg = np.median(im[5:40, 5:40].reshape(-1, 3), 0)
diff = np.abs(im - bg).sum(-1)
yy, xx = np.mgrid[0:H, 0:W]
# every island except the head (right side) and the ears (UV layout of the MakeHuman base mesh):
# hands, forearms and neck get the same weathered tone so no seam shows at the cuffs
region = (xx < 0.63 * W) & ~((xx < 0.07 * W) & (yy < 0.24 * H))
hands = (yy > 0.78 * H) & (xx > 0.34 * W) & (xx < 0.77 * W)
mask = (region & (diff > 0.06)).astype(np.float32)
mask = np.asarray(Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(6)), np.float32) / 255.0
face = (yy > 0.42 * H) & (yy < 0.58 * H) & (xx > 0.79 * W) & (xx < 0.86 * W)
ft = np.median(im[face], 0); ht = np.median(im[hands & (diff > 0.06)], 0)
gain = np.clip(ft / np.maximum(ht, 1e-3), 0.5, 1.2) * np.array([1.0, 0.97, 0.95])
out = im * (1 - mask[..., None]) + np.clip(im * gain, 0, 1) * mask[..., None]
print('face', ft, 'hands', ht, 'gain', gain)
Image.fromarray((out * 255 + 0.5).astype(np.uint8)).save(p, quality=92)
