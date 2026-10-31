"""Write Godot .import files for PBR textures so they import as VRAM-compressed with mipmaps.
Run from the project root: python3 -I tools/write_texture_imports.py
Existing .import files are left alone unless --force is given."""
import os, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
FORCE = "--force" in sys.argv

TEMPLATE = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{rel}"

[params]

compress/mode=2
compress/high_quality={hq}
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map={normal}
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""

count = 0
for base in ("assets/textures", "assets/generated"):
    tex_root = os.path.join(ROOT, base)
    if not os.path.isdir(tex_root):
        continue
    for dirpath, _, files in os.walk(tex_root):
        for f in files:
            if not f.lower().endswith((".jpg", ".png")):
                continue
            path = os.path.join(dirpath, f)
            imp = path + ".import"
            if os.path.exists(imp) and not FORCE:
                continue
            rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
            is_normal = "normal" in f.lower()
            with open(imp, "w") as fh:
                fh.write(TEMPLATE.format(rel=rel, normal=1 if is_normal else 0, hq="false"))
            count += 1
print("wrote", count, "import files")
