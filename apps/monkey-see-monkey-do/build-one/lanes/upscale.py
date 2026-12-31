"""Build One, neural rendering lane (offline experiment): is a small neural upscaler
better than ordinary scaling when Sharpness is 70%?

  python3 upscale.py <frames> <out.json> conventional
  python3 upscale.py <frames> <out.json> net <channels> <layers> <seconds>

Frames come from capture-frames.js. Shots 00-09 train and tune; 10-13 (skins and
moves not trained on) are the only ones scored. Target = the same frame at 100%.
"""
import glob, json, os, sys, time
import numpy as np, torch, torch.nn as nn, torch.nn.functional as F
from PIL import Image

torch.manual_seed(1); np.random.seed(1); torch.set_num_threads(int(os.environ.get("THREADS", "2")))
src, out, mode = sys.argv[1:4]
MAPS = ["jungle", "beach", "disco", "moon"]
load = lambda p: torch.from_numpy(np.asarray(Image.open(p).convert("RGB")).copy()).permute(2, 0, 1)[None].float() / 255
up = lambda x, size, m="bilinear": F.interpolate(x, size=size, mode=m, align_corners=False).clamp(0, 1)
def shots(ids): return [(m, load(f"{src}/{m}-{i:02d}-0.7.png"), load(f"{src}/{m}-{i:02d}-1.png")) for m in MAPS for i in ids]
g = torch.exp(-((torch.arange(11) - 5.0) ** 2) / (2 * 1.5 ** 2)); g = (g / g.sum()); W = (g[:, None] * g[None])[None, None]
luma = lambda x: (x * torch.tensor([0.299, 0.587, 0.114])[None, :, None, None]).sum(1, keepdim=True)
def ssim(a, b):
    a, b = luma(a), luma(b); f = lambda x: F.conv2d(x, W)
    ma, mb = f(a), f(b); va, vb, c = f(a * a) - ma ** 2, f(b * b) - mb ** 2, f(a * b) - ma * mb
    return float((((2 * ma * mb + 1e-4) * (2 * c + 9e-4)) / ((ma ** 2 + mb ** 2 + 1e-4) * (va + vb + 9e-4))).mean())
psnr = lambda a, b: float(-10 * torch.log10(((a - b) ** 2).mean()))
def cas(x, s):
    """Contrast-adaptive sharpening (the idea behind AMD CAS/RCAS), 5 reads a pixel."""
    p = F.pad(x, (1, 1, 1, 1), mode="replicate"); n, d, l, r = p[..., :-2, 1:-1], p[..., 2:, 1:-1], p[..., 1:-1, :-2], p[..., 1:-1, 2:]
    lo = torch.minimum(torch.minimum(torch.minimum(n, d), torch.minimum(l, r)), x); hi = torch.maximum(torch.maximum(torch.maximum(n, d), torch.maximum(l, r)), x)
    w = -s * torch.sqrt((torch.minimum(lo, 1 - hi) / hi.clamp(min=1e-4)).clamp(0, 1))
    return ((x + w * (n + d + l + r)) / (1 + 4 * w)).clamp(0, 1)
def score(fn, data):
    r = {}
    for m, lo, hi in data:
        y = fn(lo, hi.shape[-2:]); r.setdefault(m, []).append((psnr(y, hi), ssim(y, hi)))
    r = {m: [round(float(v), 4) for v in np.mean(x, 0)] for m, x in r.items()}
    r["all"] = [round(float(v), 4) for v in np.mean(list(r.values()), 0)]
    return r

res = {"metric": "[PSNR dB, SSIM] against the 100% frame, unseen skins and moves"}
test = shots(range(10, 14))
if mode == "conventional":
    tune = shots([0, 4, 8])
    for m in ("bilinear", "bicubic"): res[m] = score(lambda x, s, m=m: up(x, s, m), test)
    for m in ("bilinear", "bicubic"):
        best = max(np.arange(0.02, 0.2, 0.02), key=lambda k: score(lambda x, s: cas(up(x, s, m), k), tune)["all"][0])
        res[f"{m} + sharpen {best:.2f}"] = score(lambda x, s: cas(up(x, s, m), best), test)
    r85 = [(m, load(f"{src}/{m}-{i:02d}-0.85.png"), load(f"{src}/{m}-{i:02d}-1.png")) for m in MAPS for i in range(10, 14)]
    res["Sharpness 85%, bilinear"] = score(lambda x, s: up(x, s), r85)
else:
    C, L, secs = int(sys.argv[4]), int(sys.argv[5]), float(sys.argv[6])
    layers = [nn.Conv2d(3, C, 3, padding=1), nn.ReLU()]
    for _ in range(L - 2): layers += [nn.Conv2d(C, C, 3, padding=1), nn.ReLU()]
    net = nn.Sequential(*layers, nn.Conv2d(C, 3, 3, padding=1)); nn.init.zeros_(net[-1].weight); nn.init.zeros_(net[-1].bias)
    fn = lambda x, s: (lambda b: (b + net(b)).clamp(0, 1))(up(x, s))
    train = [(up(lo, hi.shape[-2:])[0], hi[0]) for _, lo, hi in shots(range(10))]
    opt = torch.optim.Adam(net.parameters(), 3e-3); t0 = time.time(); it = 0
    while (el := time.time() - t0) < secs:
        for gr in opt.param_groups: gr["lr"] = 3e-3 * (1 - el / secs) + 2e-5
        xs, ys = [], []
        for _ in range(16):
            a, b = train[np.random.randint(len(train))]; y, x = np.random.randint(a.shape[1] - 72), np.random.randint(a.shape[2] - 72)
            xs.append(a[:, y:y + 72, x:x + 72]); ys.append(b[:, y:y + 72, x:x + 72])
        a, b = torch.stack(xs), torch.stack(ys)
        loss = ((a + net(a) - b)[..., 4:-4, 4:-4] ** 2).mean() ** 0.5
        opt.zero_grad(); loss.backward(); opt.step(); it += 1
    n = sum(p.numel() for p in net.parameters())
    with torch.no_grad():
        res[f"neural {C}ch x {L} layers"] = score(fn, test)
        res["training frames (overfit check)"] = score(fn, shots([0, 5]))
        for m, lo, hi in (test[1], test[9]): Image.fromarray((fn(lo, hi.shape[-2:])[0].permute(1, 2, 0).numpy() * 255 + 0.5).astype("uint8")).save(out.replace(".json", f"-{m}.png"))
    res["net"] = {"parameters": n, "bytesAs16bit": n * 2, "steps": it, "trainSeconds": secs, "readsPerPixel": 9 * (1 * (C // 4) + (L - 2) * (C // 4) ** 2 + C // 4)}
json.dump(res, open(out, "w"), indent=1)
for k, v in res.items(): print(k.ljust(34), json.dumps(v))
