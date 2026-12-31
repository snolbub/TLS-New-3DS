#!/usr/bin/env python3
"""Install code/config only into an existing local game folder."""
import argparse
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]
EXTS = {".png",".jpg",".jpeg",".bmp",".gif",".webp",
        ".ogg",".oga",".wav",".mp3",".mid",".midi",".flac",".opus"}

def install(dest: Path):
    dest = dest.resolve(strict=True)
    if not dest.is_dir() or not (dest / "Game.ini").is_file():
        raise ValueError("destination must be an existing game directory with Game.ini")
    for p in sorted((ROOT / "compat/v10").iterdir()):
        if p.suffix not in {".rb",".json"} or p.is_symlink():
            continue
        target = dest / p.name
        if target.is_symlink():
            raise ValueError(f"unsafe symbolic link: {target}")
        shutil.copyfile(p, target)
    paths = []
    for folder in ("Graphics", "Audio"):
        base = dest / folder
        if not base.is_dir() or base.is_symlink():
            continue
        for p in base.rglob("*"):
            if p.is_file() and not p.is_symlink() and p.suffix.lower() in EXTS:
                if not p.resolve().is_relative_to(dest):
                    continue
                paths.append(p.relative_to(dest).as_posix())
    inv = dest / "3ds_asset_inventory.txt"
    if inv.is_symlink():
        raise ValueError("inventory is a symlink")
    inv.write_text("".join(s+"\n" for s in sorted(paths)), encoding="utf-8")
    return len(paths)

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("game_dir", type=Path)
    args = parser.parse_args()
    print(f"Installed compatibility code; indexed {install(args.game_dir)} local asset paths.")
