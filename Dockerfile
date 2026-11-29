# Studio Artemis custom ComfyUI image
# Base: Salad official comfyui-api image (same tag as comfyui-gen2 group)
# Adds ONLY: the models/pulid folder (missing in the official image, which made
# the manifest's symlink placement crash the server) and the libGL system
# libraries PuLID's OpenCV needs. No LoRA, no models, no character data baked in.
FROM ghcr.io/saladtechnologies/comfyui-api:comfy0.7.0-api1.16.1-torch2.8.0-cuda12.8-runtime

RUN apt-get update \
 && apt-get install -y --no-install-recommends libgl1 libglib2.0-0 \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir -p /opt/ComfyUI/models/pulid

# Build-time tripwire: fail HERE (free) instead of on a billed Salad machine.
RUN test -d /opt/ComfyUI/models/pulid \
 && ldconfig -p | grep -q "libGL.so.1" \
 && echo "OK: pulid folder exists and libGL is present"
