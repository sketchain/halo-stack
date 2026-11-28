# syntax=docker/dockerfile:1.10
# sketchain/halo-stack-comfyui: ComfyUI + a few pinned custom nodes on the torch layer.
# Every Python package (ComfyUI's and the nodes' requirements) comes from requirements.lock with
# sha256 hashes; git sources are fetched by full commit id and checked after checkout.
FROM base

ARG COMFY_REPO=https://github.com/comfyanonymous/ComfyUI
# v0.46.3
ARG COMFY_COMMIT=cab5f4e13b83c58482cd514afb22ca925e117638
ARG GGUF_REPO=https://github.com/kyuz0/ComfyUI-GGUF-H3
ARG GGUF_COMMIT=6d33de29cdc8bfa3f417dc0d96cbbc3b5412b8ed
ARG H3TURBO_REPO=https://github.com/Larryvrh/ComfyUI-MiniMax-H3-Turbo
ARG H3TURBO_COMMIT=4274783a23afcfdbea3b4876cb79effd6c510785
ARG ESSENTIALS_REPO=https://github.com/cubiq/ComfyUI_essentials
ARG ESSENTIALS_COMMIT=9d9f4bedfc9f0321c19faf71855e228c93bd0dc9
ARG AMDMON_REPO=https://github.com/kyuz0/ComfyUI-AMDGPUMonitor
ARG AMDMON_COMMIT=0c584ed28ed3678d96f631a6eff91be397c0baa4

COPY requirements.lock /opt/halo/comfyui.lock
COPY expected-freeze.txt /opt/halo/comfyui-freeze.txt
RUN pip install --require-hashes --no-deps --no-build-isolation -r /opt/halo/comfyui.lock \
 && python /opt/halo/check-freeze.py /opt/halo/comfyui-freeze.txt \
 && python /opt/halo/check-freeze.py /opt/halo/torch-freeze.txt \
      --subset '^(torch|torchvision|torchaudio|triton|amd-.*|rocm.*)$' \
 && (pip check || true)

RUN set -eu; \
    fetch() { dir=$1; repo=$2; commit=$3; \
      git init -q "$dir"; git -C "$dir" remote add origin "$repo"; \
      git -C "$dir" fetch -q --depth 1 origin "$commit"; git -C "$dir" checkout -q FETCH_HEAD; \
      test "$(git -C "$dir" rev-parse HEAD)" = "$commit"; echo "$dir $commit"; }; \
    fetch /opt/ComfyUI "$COMFY_REPO" "$COMFY_COMMIT"; \
    cd /opt/ComfyUI/custom_nodes; \
    fetch ComfyUI-GGUF "$GGUF_REPO" "$GGUF_COMMIT"; \
    fetch ComfyUI-MiniMax-H3-Turbo "$H3TURBO_REPO" "$H3TURBO_COMMIT"; \
    fetch ComfyUI_essentials "$ESSENTIALS_REPO" "$ESSENTIALS_COMMIT"; \
    fetch ComfyUI-AMDGPUMonitor "$AMDMON_REPO" "$AMDMON_COMMIT"

WORKDIR /opt/ComfyUI
# Same runtime environment the images were validated with.
ENV TORCH_ROCM_AOTRITON_ENABLE_EXPERIMENTAL=1 GPU_PINNED_MIN_XFER_SIZE=65536
EXPOSE 8188
CMD ["python", "main.py", "--listen", "0.0.0.0", "--port", "8188"]
