"""Decode the bundled .dat files back into the DLLs VODKA needs."""
import sys, pathlib

KEY = b"vodkaframewarp"
HERE = pathlib.Path(__file__).resolve().parent.parent / "dlls"

FILES = {
    "nvngx_latewarp.dat": "nvngx_latewarp.dll",
    "sl.latewarp.dat":    "sl.latewarp.dll",
}

def xor_bytes(data: bytes, key: bytes) -> bytes:
    out = bytearray(len(data))
    klen = len(key)
    for i, b in enumerate(data):
        out[i] = b ^ key[i % klen]
    return bytes(out)

def main():
    out_dir = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path.cwd()
    out_dir.mkdir(parents=True, exist_ok=True)
    for dat_name, dll_name in FILES.items():
        src = HERE / dat_name
        if not src.exists():
            print(f"[!] {src} not found, skipping")
            continue
        raw = xor_bytes(src.read_bytes(), KEY)
        dst = out_dir / dll_name
        dst.write_bytes(raw)
        print(f"{dll_name} -> {dst}")

if __name__ == "__main__":
    main()
