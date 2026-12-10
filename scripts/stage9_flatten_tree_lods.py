#!/usr/bin/env python3
"""Stage 9: make the authored tree LODs visible to Godot's glTF importer.

The five Stage 9 tree GLBs keep LOD1..LOD3 behind the `MSFT_lod` extension on the
LOD0 node. Godot 4.7 does not implement `MSFT_lod`, so it only imports LOD0, and the
vegetation distributor then has nothing for the far LODs or the impostor. This
script lists every LOD node in the scene root and drops the extension. Geometry,
materials and textures (the BIN chunk) are left byte-for-byte untouched.

Run from the repository root:  python3 scripts/stage9_flatten_tree_lods.py
"""
import json
import pathlib
import struct

TREE_DIR = pathlib.Path("world/foliage/trees")


def flatten(path: pathlib.Path) -> bool:
    data = path.read_bytes()
    magic, version, _length = struct.unpack("<III", data[:12])
    assert magic == 0x46546C67 and version == 2, f"{path} is not a glTF 2.0 binary"
    json_len, json_type = struct.unpack("<II", data[12:20])
    assert json_type == 0x4E4F534A
    doc = json.loads(data[20:20 + json_len])
    rest = data[20 + json_len:]

    lod_nodes = [i for i, n in enumerate(doc["nodes"]) if "_LOD" in n.get("name", "").upper()]
    changed = False
    for node in doc["nodes"]:
        ext = node.get("extensions", {})
        if "MSFT_lod" in ext:
            del ext["MSFT_lod"]
            if not ext:
                node.pop("extensions")
            changed = True
    scene = doc["scenes"][doc.get("scene", 0)]
    if sorted(scene["nodes"]) != lod_nodes:
        scene["nodes"] = lod_nodes
        changed = True
    for key in ("extensionsUsed", "extensionsRequired"):
        if key in doc and "MSFT_lod" in doc[key]:
            doc[key].remove("MSFT_lod")
            if not doc[key]:
                doc.pop(key)
            changed = True
    if not changed:
        return False

    blob = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    blob += b" " * ((4 - len(blob) % 4) % 4)
    out = struct.pack("<II", len(blob), 0x4E4F534A) + blob + rest
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 12 + len(out)) + out)
    return True


def main() -> None:
    for glb in sorted(TREE_DIR.glob("tree_*.glb")):
        print(("flattened " if flatten(glb) else "unchanged ") + str(glb))


if __name__ == "__main__":
    main()
