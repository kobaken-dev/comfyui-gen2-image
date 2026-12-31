#!/usr/bin/env python3
"""Download model files from HF, split into <8GB chunks, append each chunk
as a layer to a GHCR image with crane. Keeps runner disk bounded by
processing one file/chunk at a time and deleting as it goes.

Usage: bake.py <base_image> <target_image> <spec.json>
spec: [{"repo": "...", "file": "path/name.safetensors", "size": 123}, ...]
Chunks land in the image at /opt/model-chunks/<basename>.partNN
Reassemble at runtime: cat /opt/model-chunks/<basename>.part* > <dest>
"""
import json, os, shutil, subprocess, sys, tarfile

CHUNK = 7_500_000_000

def run(*args):
    print("+", " ".join(args), flush=True)
    subprocess.run(args, check=True)

def main():
    base, target, spec_path = sys.argv[1], sys.argv[2], sys.argv[3]
    spec = json.load(open(spec_path))
    # PinkCherry finetune spec bakes to its own image, never overwriting minimax-h3
    if any("PinkCherry" in i["file"] for i in spec):
        target = target.replace("/minimax-h3:", "/minimax-h3-pinkcherry:")
    # Unique intermediate tag per CI run: appending directly to :latest
    # races when two workflow runs overlap and bloats the image.
    intermediate = target.rsplit(":", 1)[0] + ":build-" + os.environ.get("GITHUB_RUN_ID", "local")
    from huggingface_hub import hf_hub_download
    cur_base = base
    for item in spec:
        repo, f, size = item["repo"], item["file"], item["size"]
        name = os.path.basename(f)
        print(f"== {repo} {f} {size}", flush=True)
        path = hf_hub_download(repo, f, local_dir="/tmp/dl")
        got = os.path.getsize(path)
        assert got == size, (f, got, size)
        # split streaming
        parts = []
        with open(path, "rb") as fh:
            i = 0
            while True:
                chunk_path = f"/tmp/{name}.part{i:02d}"
                written = 0
                with open(chunk_path, "wb") as out:
                    while written < CHUNK:
                        buf = fh.read(min(64 * 1024 * 1024, CHUNK - written))
                        if not buf:
                            break
                        out.write(buf)
                        written += len(buf)
                if written == 0:
                    os.remove(chunk_path)
                    break
                parts.append(chunk_path)
                print("chunk", chunk_path, written, flush=True)
                i += 1
        os.remove(path)
        shutil.rmtree("/tmp/dl", ignore_errors=True)
        for chunk_path in parts:
            tar_path = chunk_path + ".tar.gz"
            with tarfile.open(tar_path, "w:gz", compresslevel=6) as tf:
                tf.add(chunk_path, arcname=f"opt/model-chunks/{os.path.basename(chunk_path)}")
            os.remove(chunk_path)
            print("layer", tar_path, os.path.getsize(tar_path), flush=True)
            run("crane", "append", "-b", cur_base, "-f", tar_path, "-t", intermediate)
            os.remove(tar_path)
            cur_base = intermediate
    run("crane", "copy", intermediate, target)
    print("BAKE DONE", target)

if __name__ == "__main__":
    main()
