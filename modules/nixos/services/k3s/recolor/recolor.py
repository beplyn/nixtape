# Recolor photos, GIFs and SVGs onto a palette, like lutgen. POST a file and palette to /
import email.parser
import email.policy
import io
import json
import re
from html import escape
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from os import environ
from pathlib import PurePosixPath

import numpy as np
from PIL import Image, ImageFilter, ImageSequence

PORT = int(environ.get("RECOLOR_PORT", "8080"))
# from lib/themes.nix: {"default": host theme, "presets": {name: [16 hex colors]}}
with open(environ.get("RECOLOR_PRESETS", "/app/presets.json")) as f:
    _presets = json.load(f)
DEFAULT_PRESET = _presets["default"]
PRESETS = _presets["presets"]
MAX_BYTES = 100 * 1024 * 1024
LUT_SIZE = 33  # grid points per channel, lutgen's HALD-style lookup
OUT_FORMATS = ("PNG", "JPEG", "WEBP", "GIF", "BMP", "TIFF")

# sRGB <-> CIELAB (D65), so distances match perception
WHITE = np.array([0.95047, 1.0, 1.08883])
RGB_TO_XYZ = np.array([
    [0.4124, 0.3576, 0.1805],
    [0.2126, 0.7152, 0.0722],
    [0.0193, 0.1192, 0.9505],
])
XYZ_TO_RGB = np.linalg.inv(RGB_TO_XYZ)


def srgb_to_lab(rgb):
    lin = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    t = (lin @ RGB_TO_XYZ.T) / WHITE
    f = np.where(t > 0.008856, np.cbrt(t), 7.787 * t + 16 / 116)
    return np.stack([
        116 * f[..., 1] - 16,
        500 * (f[..., 0] - f[..., 1]),
        200 * (f[..., 1] - f[..., 2]),
    ], axis=-1)


def lab_to_srgb(lab):
    fy = (lab[..., 0] + 16) / 116
    f = np.stack([fy + lab[..., 1] / 500, fy, fy - lab[..., 2] / 200], axis=-1)
    t = np.where(f > 0.206897, f ** 3, (f - 16 / 116) / 7.787)
    lin = np.clip((t * WHITE) @ XYZ_TO_RGB.T, 0, 1)
    srgb = np.where(lin <= 0.0031308, 12.92 * lin, 1.055 * lin ** (1 / 2.4) - 0.055)
    return np.clip(srgb, 0, 1)


def map_lab(lab, palette_lab, mode):
    # nearest: closest palette colour; blend: inverse-distance mix of all
    d = np.linalg.norm(lab[:, None, :] - palette_lab[None, :, :], axis=2)
    if mode == "nearest":
        return palette_lab[np.argmin(d, axis=1)]
    w = 1.0 / np.maximum(d, 1e-6) ** 2
    w /= w.sum(axis=1, keepdims=True)
    return w @ palette_lab


def recolor_rgb(rgb, palette_lab, mode):
    # rgb: (N, 3) floats in 0..1
    return lab_to_srgb(map_lab(srgb_to_lab(rgb), palette_lab, mode))


def build_lut(palette_lab, mode):
    steps = np.linspace(0, 1, LUT_SIZE)
    grid = np.stack(np.meshgrid(steps, steps, steps, indexing="ij"), axis=-1)
    mapped = recolor_rgb(grid.reshape(-1, 3), palette_lab, mode)
    mapped = mapped.reshape(LUT_SIZE, LUT_SIZE, LUT_SIZE, 3)
    # Pillow wants red to vary fastest
    return ImageFilter.Color3DLUT(LUT_SIZE, mapped.transpose(2, 1, 0, 3).reshape(-1).tolist())


def recolor_image(img, lut, has_alpha):
    rgba = img.convert("RGBA")
    out = rgba.convert("RGB").filter(lut)
    if has_alpha:
        out.putalpha(rgba.getchannel("A"))
    return out


def recolor_raster(data, lut):
    src = Image.open(io.BytesIO(data))
    fmt = src.format
    if fmt not in OUT_FORMATS:
        raise ValueError(f"unsupported image format: {fmt}")
    has_alpha = src.mode in ("RGBA", "LA", "PA") or "transparency" in src.info

    frames, durations = [], []
    for frame in ImageSequence.Iterator(src):
        durations.append(frame.info.get("duration", 100))
        frames.append(recolor_image(frame, lut, has_alpha))

    options = {}
    if fmt == "JPEG":
        frames[0] = frames[0].convert("RGB")
        options["quality"] = 95
    if len(frames) > 1:
        options |= {
            "save_all": True,
            "append_images": frames[1:],
            "duration": durations,
            "loop": src.info.get("loop", 0),
        }
    out = io.BytesIO()
    frames[0].save(out, format=fmt, **options)
    return out.getvalue(), Image.MIME.get(fmt, "application/octet-stream")


HEX_RE = re.compile(r"""(?<!href=")(?<!href=')(?<!url\()#([0-9a-fA-F]{6}|[0-9a-fA-F]{3})(?![0-9A-Za-z_-])""")
FUNC_RE = re.compile(r"rgba?\(\s*([\d.]+%?)\s*,\s*([\d.]+%?)\s*,\s*([\d.]+%?)\s*(?:,\s*([\d.]+%?)\s*)?\)")


def channel(text):
    value = float(text[:-1]) * 2.55 if text.endswith("%") else float(text)
    return min(max(value, 0), 255)


def recolor_svg(data, palette_lab, mode):
    text = data.decode("utf-8")

    def map_color(rgb255):
        rgb = np.clip(np.array(rgb255, dtype=float) / 255, 0, 1)
        out = recolor_rgb(rgb[None], palette_lab, mode)[0]
        return [round(c * 255) for c in out]

    def hex_sub(m):
        h = m.group(1)
        if len(h) == 3:
            h = "".join(c * 2 for c in h)
        rgb = map_color([int(h[i:i + 2], 16) for i in (0, 2, 4)])
        return "#" + "".join(f"{c:02x}" for c in rgb)

    def func_sub(m):
        r, g, b = map_color([channel(m.group(i)) for i in (1, 2, 3)])
        alpha = m.group(4)
        if alpha is None:
            return f"rgb({r}, {g}, {b})"
        return f"rgba({r}, {g}, {b}, {alpha})"

    text = HEX_RE.sub(hex_sub, text)
    text = FUNC_RE.sub(func_sub, text)
    return text.encode(), "image/svg+xml"


def parse_palette(text):
    colors = []
    for token in re.split(r"[\s,]+", text.strip()):
        if not token:
            continue
        m = re.fullmatch(r"#?([0-9a-fA-F]{6}|[0-9a-fA-F]{3})", token)
        if m is None:
            raise ValueError(f"not a hex color: {token}")
        h = m.group(1)
        if len(h) == 3:
            h = "".join(c * 2 for c in h)
        colors.append([int(h[i:i + 2], 16) for i in (0, 2, 4)])
    if not colors:
        raise ValueError("the palette needs at least one hex color")
    if len(colors) > 64:
        raise ValueError("the palette takes at most 64 colors")
    return srgb_to_lab(np.array(colors, dtype=float) / 255)


def parse_form(content_type, body):
    if not content_type or not content_type.startswith("multipart/form-data"):
        raise ValueError("send a multipart form")
    raw = b"Content-Type: " + content_type.encode("latin-1") + b"\r\n\r\n" + body
    msg = email.parser.BytesParser(policy=email.policy.default).parsebytes(raw)
    fields = {}
    for part in msg.iter_parts():
        name = part.get_param("name", header="content-disposition")
        if name is None:
            continue
        payload = part.get_payload(decode=True) or b""
        if part.get_filename() is not None:
            fields[name] = (part.get_filename(), payload)
        else:
            fields[name] = payload.decode("utf-8", "replace")
    return fields


PAGE = """<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>recolor</title>
<style>
  body { font: 16px/1.5 system-ui, sans-serif; max-width: 40rem; margin: 2rem auto; padding: 0 1rem; }
  label { display: block; margin: 1rem 0 0.25rem; font-weight: 600; }
  textarea, input, select, button { font: inherit; width: 100%; box-sizing: border-box; }
  textarea { font-family: monospace; }
  button { margin-top: 1.5rem; padding: 0.6rem; cursor: pointer; }
  p { color: #666; }
</style>
<h1>recolor</h1>
<p>Photos, GIFs and SVGs mapped onto a color scheme. Pick a preset, or paste your own hex colors (one per line).</p>
<form method="post" action="/" enctype="multipart/form-data">
  <label for="file">Image</label>
  <input id="file" name="file" type="file" accept="image/*,.svg" required>
  <label for="preset">Preset</label>
  <select id="preset" name="preset">__PRESETS__</select>
  <label for="palette">Your own palette (overrides the preset)</label>
  <textarea id="palette" name="palette" rows="6" placeholder="#1e1e2e&#10;#cdd6f4&#10;#f38ba8&#10;#a6e3a1"></textarea>
  <label for="mode">Mode</label>
  <select id="mode" name="mode">
    <option value="blend" selected>blend: smooth mix of the palette (lutgen-like)</option>
    <option value="nearest">nearest: closest palette color only</option>
  </select>
  <button type="submit">Recolor</button>
</form>
"""


def render_page():
    options = []
    for name in PRESETS:
        selected = " selected" if name == DEFAULT_PRESET else ""
        options.append(f'<option value="{escape(name)}"{selected}>{escape(name)}</option>')
    return PAGE.replace("__PRESETS__", "".join(options)).encode()


class Handler(BaseHTTPRequestHandler):
    server_version = "recolor"
    sys_version = ""

    def do_GET(self):
        if self.path not in ("/", "/index.html"):
            return self.reply(404, "text/plain; charset=utf-8", b"not found")
        self.reply(200, "text/html; charset=utf-8", render_page())

    def do_POST(self):
        if self.path != "/":
            return self.reply(404, "text/plain; charset=utf-8", b"not found")
        length = int(self.headers.get("Content-Length", "0") or 0)
        if length <= 0:
            return self.fail(400, "empty request")
        if length > MAX_BYTES:
            return self.fail(413, "file is over 100 MB")
        try:
            fields = parse_form(self.headers.get("Content-Type"), self.rfile.read(length))
            upload = fields.get("file")
            if not upload or not upload[1]:
                raise ValueError("no image uploaded")
            mode = fields.get("mode", "blend")
            if mode not in ("blend", "nearest"):
                raise ValueError("mode must be blend or nearest")
            typed = str(fields.get("palette", "")).strip()
            if typed:
                palette_lab = parse_palette(typed)
            else:
                preset_name = str(fields.get("preset", DEFAULT_PRESET))
                if preset_name not in PRESETS:
                    raise ValueError(f"unknown preset: {preset_name}")
                palette_lab = parse_palette(" ".join(PRESETS[preset_name]))
            filename, data = upload
            name = PurePosixPath(filename).name
            stem, ext = PurePosixPath(name).stem, PurePosixPath(name).suffix.lower()
            if ext == ".svg":
                out, mime = recolor_svg(data, palette_lab, mode)
            else:
                out, mime = recolor_raster(data, build_lut(palette_lab, mode))
        except (ValueError, OSError) as e:
            return self.fail(400, str(e))
        except Exception:
            self.log_error("recolor failed", exc_info=True)
            return self.fail(500, "recolor failed, see the pod log")

        safe = re.sub(r"[^\w.-]", "_", stem)[:80] or "image"
        self.reply(200, mime, out, [("Content-Disposition", f'attachment; filename="recolored-{safe}{ext}"')])

    def fail(self, code, message):
        self.reply(code, "text/plain; charset=utf-8", (message + "\n").encode())

    def reply(self, code, ctype, body, headers=()):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("X-Content-Type-Options", "nosniff")
        for key, value in headers:
            self.send_header(key, value)
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
