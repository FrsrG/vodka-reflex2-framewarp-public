"""Decode the bundled .dat files back into the DLLs and patched exe VODKA needs."""
import sys, pathlib

KEY = b"vodkaframewarp"
ROOT = pathlib.Path(__file__).resolve().parent.parent

DLL_DIR = ROOT / "dlls"
DLL_FILES = {
    "nvngx_latewarp.dat": "nvngx_latewarp.dll",
    "sl.latewarp.dat":    "sl.latewarp.dll",
}

BUILD_FILES = {
    "vodka-fw.dat": "vodka-fw.exe",
}

def xor_bytes(data: bytes, key: bytes) -> bytes:
    out = bytearray(len(data))
    klen = len(key)
    for i, b in enumerate(data):
        out[i] = b ^ key[i % klen]
    return bytes(out)

def unpack_dir(src_dir: pathlib.Path, file_map: dict, out_dir: pathlib.Path):
    for dat_name, out_name in file_map.items():
        src = src_dir / dat_name
        if not src.exists():
            print(f"[!] {src} not found, skipping")
            continue
        raw = xor_bytes(src.read_bytes(), KEY)
        dst = out_dir / out_name
        dst.write_bytes(raw)
        print(f"{out_name} -> {dst}")

def main():
    out_dir = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path.cwd()
    out_dir.mkdir(parents=True, exist_ok=True)

    # DLLs
    unpack_dir(DLL_DIR, DLL_FILES, out_dir)

    # Patched builds — unpack all versions found
    builds_dir = ROOT / "builds"
    if builds_dir.exists():
        for ver_dir in sorted(builds_dir.iterdir()):
            if ver_dir.is_dir():
                print(f"\n[{ver_dir.name}]")
                ver_out = out_dir / ver_dir.name
                ver_out.mkdir(parents=True, exist_ok=True)
                unpack_dir(ver_dir, BUILD_FILES, ver_out)
                # Copy non-encoded files (patches, checksums)
                for f in ver_dir.iterdir():
                    if f.suffix != ".dat" and f.is_file():
                        dst = ver_out / f.name
                        dst.write_bytes(f.read_bytes())
                        print(f"{f.name} -> {dst}")

if __name__ == "__main__":
    main()
