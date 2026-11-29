# Studio Artemis custom ComfyUI image (v2)
# Base: Salad official comfyui-api image (same tag as comfyui-gen2 group)
# Adds ONLY generic runtime pieces the official image lacks:
#   1. models/pulid folder (its absence crashed the manifest symlink step)
#   2. libGL system libraries (PuLID's OpenCV needs them)
#   3. InsightFace antelopev2 models, pre-placed flat at the exact path
#      (the runtime auto-download left FaceAnalysis without a detection model)
# No LoRA, no character data, no generation models baked in.
FROM ghcr.io/saladtechnologies/comfyui-api:comfy0.7.0-api1.16.1-torch2.8.0-cuda12.8-runtime

RUN apt-get update \
 && apt-get install -y --no-install-recommends libgl1 libglib2.0-0 \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir -p /opt/ComfyUI/models/pulid

RUN python3 - <<'PY'
import urllib.request, zipfile, io, os, shutil
url = "https://github.com/deepinsight/insightface/releases/download/v0.7/antelopev2.zip"
data = urllib.request.urlopen(url, timeout=900).read()
print("downloaded", len(data))
dest = "/opt/ComfyUI/models/insightface/models/antelopev2"
os.makedirs(dest, exist_ok=True)
z = zipfile.ZipFile(io.BytesIO(data))
for name in z.namelist():
    if name.endswith(".onnx"):
        target = os.path.join(dest, os.path.basename(name))
        with z.open(name) as src, open(target, "wb") as out:
            shutil.copyfileobj(src, out)
        print("placed", target, os.path.getsize(target))
PY

# Build-time tripwire: fail HERE (free) instead of on a billed Salad machine.
RUN test -d /opt/ComfyUI/models/pulid \
 && ldconfig -p | grep -q "libGL.so.1" \
 && cd /opt/ComfyUI/models/insightface/models/antelopev2 \
 && for f in 1k3d68.onnx 2d106det.onnx genderage.onnx glintr100.onnx scrfd_10g_bnkps.onnx; do \
      test -s "$f" || { echo "MISSING $f"; exit 1; }; \
    done \
 && echo "OK: pulid folder, libGL and antelopev2 models are in place"
