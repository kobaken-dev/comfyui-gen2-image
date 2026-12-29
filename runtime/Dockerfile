# Slim ComfyUI runtime for Salad baked-model images (video/image).
# Same torch 2.8.0 / CUDA 12.8 combination proven in the H3 and Krea2 runs,
# without the full pytorch image overhead so model layers fit Salad's
# 35GB compressed image limit.
FROM python:3.12-slim-bookworm

RUN apt-get update \
 && apt-get install -y --no-install-recommends git ffmpeg libgl1 libglib2.0-0 gcc g++ curl ca-certificates \
 && rm -rf /var/lib/apt/lists/*

RUN pip install --no-cache-dir torch==2.8.0 torchvision==0.23.0 torchaudio==2.8.0 \
 && pip install --no-cache-dir boto3 hf_transfer huggingface_hub

RUN git clone https://github.com/comfyanonymous/ComfyUI /opt/ComfyUI \
 && cd /opt/ComfyUI \
 && git checkout cf82f2ac9899a04303c1b7cdbbfb17e5c74d0733 \
 && grep -v -E '^(torch|torchvision|torchaudio)([[:space:]]|$)' requirements.txt > /tmp/comfy_req.txt \
 && pip install --no-cache-dir -r /tmp/comfy_req.txt \
 && mkdir -p /opt/ComfyUI/models/diffusion_models /opt/ComfyUI/models/text_encoders \
      /opt/ComfyUI/models/vae /opt/ComfyUI/models/loras /opt/ComfyUI/input /opt/model-chunks \
 && python3 -c "import torch; print('TORCH', torch.__version__)" \
 && ffmpeg -version | head -1 && cc --version | head -1
