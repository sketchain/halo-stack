# halo-stack

Docker images for **AMD Strix Halo** (Ryzen AI Max, `gfx1151`) on **ROCm 10.2**, built from
[TheRock](https://github.com/ROCm/TheRock) packages. The stack is split so that the ROCm used by
PyTorch and the ROCm used by everything else can be updated independently.

[简体中文](README.zh-CN.md)

| Image | Tag | What's inside |
|---|---|---|
| [`sketchain/halo-stack-comfyui`](https://hub.docker.com/r/sketchain/halo-stack-comfyui) | `v0.46.3-torch2.15.0-rocm10.2.0`, `latest` | ComfyUI v0.46.3, TheRock torch 2.15.0 + ROCm 10.2.0 wheels, a few pinned custom nodes |
| [`sketchain/halo-stack-rocm`](https://hub.docker.com/r/sketchain/halo-stack-rocm) | `10.2.0`, `latest` | TheRock ROCm 10.2.0 (gfx1151) in `/opt/rocm`, Python 3.13 venv, gcc. Base for your own HIP builds |
| [`sketchain/halo-stack-llama`](https://hub.docker.com/r/sketchain/halo-stack-llama) | `v1.1.0-rocm10.2.0`, `latest` | llama.cpp v1.1.0 (b12774), HIP backend for gfx1151: `llama-server`, `llama-cli`, `llama-bench` |
| [`sketchain/halo-stack-blender`](https://hub.docker.com/r/sketchain/halo-stack-blender) | `5.3.0-rocm10.2.0`, `latest` | Official Blender 5.3.0 Linux build (Cycles HIP and HIP-RT kernels for gfx1151) |

All images are `linux/amd64` and contain GPU code for **gfx1151 only**; they will not run on other GPUs.

```
python:3.13-slim-bookworm
 └─ os-base              (internal: Python 3.13 venv + toolchain, no ROCm)
     ├─ torch            (internal: torch 2.15.0 + its own rocm-sdk 10.2.0 wheels)
     │   └─ comfyui      -> halo-stack-comfyui
     └─ rocm             -> halo-stack-rocm   (system ROCm 10.2.0 in /opt/rocm)
         ├─ llama        -> halo-stack-llama
         └─ blender      -> halo-stack-blender
```

TheRock's torch wheels only load the `rocm-sdk` wheels they pin, so the ComfyUI image carries no
system ROCm, and the llama.cpp / Blender images carry no torch. Both branches use ROCm 10.2.0.

## Host requirements

- Linux with the in-kernel `amdgpu` driver and access to `/dev/kfd` and `/dev/dri`. No ROCm
  installation is needed on the host.
- The GPU shares system memory. How much of it the GPU may use is set by the BIOS (UMA size) and
  the kernel parameter `ttm.pages_limit` (in 4 KiB pages, e.g. `ttm.pages_limit=26214400` for
  100 GiB; `amdgpu.gttsize` is deprecated). Large models need this raised; reboot after changing it.
- Inside the containers the processes run as root, so passing the devices is enough. If you run
  with `--user`, also add the host's `video` and `render` groups by number, e.g.
  `--group-add "$(getent group render | cut -d: -f3)"`.

The flags every example below uses:

```bash
GPU="--device /dev/kfd --device /dev/dri --security-opt seccomp=unconfined"
```

## ComfyUI

```bash
docker run -d --name comfyui $GPU --shm-size 8g -p 8188:8188 \
  -v "$PWD/models:/opt/ComfyUI/models" \
  -v "$PWD/output:/opt/ComfyUI/output" \
  -v "$PWD/input:/opt/ComfyUI/input" \
  -v "$PWD/user:/opt/ComfyUI/user" \
  sketchain/halo-stack-comfyui:v0.46.3-torch2.15.0-rocm10.2.0 \
  python main.py --listen 0.0.0.0 --port 8188 --gpu-only --bf16-vae
```

Then open `http://<host>:8188`. A compose file with the same settings is in
[`examples/compose.yaml`](examples/compose.yaml).

- The default command is `python main.py --listen 0.0.0.0 --port 8188`. On Strix Halo, where "GPU
  memory" is system memory anyway, the images were validated with `--gpu-only --bf16-vae`.
- Baked-in custom nodes: [ComfyUI-GGUF (kyuz0 H3 fork)](https://github.com/kyuz0/ComfyUI-GGUF-H3),
  [ComfyUI-MiniMax-H3-Turbo](https://github.com/Larryvrh/ComfyUI-MiniMax-H3-Turbo),
  [ComfyUI_essentials](https://github.com/cubiq/ComfyUI_essentials),
  [ComfyUI-AMDGPUMonitor](https://github.com/kyuz0/ComfyUI-AMDGPUMonitor).
  Mount any other node into `/opt/ComfyUI/custom_nodes/<name>`. Nodes that `pip install` extra
  packages at runtime can change the pinned environment; prefer building a derived image.
- Environment set in the image: `TORCH_BLAS_PREFER_HIPBLASLT=1`,
  `TORCH_ROCM_AOTRITON_ENABLE_EXPERIMENTAL=1`, `GPU_PINNED_MIN_XFER_SIZE=65536`.

Quick GPU check:

```bash
docker run --rm $GPU sketchain/halo-stack-comfyui:latest \
  python -c "import torch; print(torch.__version__, torch.version.hip, torch.cuda.get_device_name(0))"
```

## llama.cpp

```bash
docker run -d --name llama $GPU -p 8080:8080 -v "$PWD/gguf:/models:ro" \
  sketchain/halo-stack-llama:v1.1.0-rocm10.2.0 \
  llama-server -m /models/Qwen3-8B-Q4_K_M.gguf -ngl 99 -fa 1 --host 0.0.0.0 --port 8080
```

Benchmark: `docker run --rm $GPU -v "$PWD/gguf:/models:ro" sketchain/halo-stack-llama:latest llama-bench -m /models/<file>.gguf -ngl 99 -fa 1`.

## Blender

```bash
docker run --rm $GPU -v "$PWD:/work" -w /work sketchain/halo-stack-blender:5.3.0-rocm10.2.0 \
  blender -b scene.blend -E CYCLES -o /work/out/frame_#### -f 1 -- --cycles-device HIP
```

To use HIP-RT (hardware ray tracing), enable it in a startup script:

```python
# hiprt.py — blender -b scene.blend -P hiprt.py -f 1
import bpy
prefs = bpy.context.preferences.addons["cycles"].preferences
prefs.compute_device_type = "HIP"
prefs.use_hiprt = True
prefs.get_devices()
for d in prefs.devices:
    d.use = d.type == "HIP"
bpy.context.scene.cycles.device = "GPU"
```

Blender prints `CUEW initialization failed` at startup (it looks for CUDA); this is harmless.

## ROCm base image

```dockerfile
FROM sketchain/halo-stack-rocm:10.2.0
# ROCM_PATH=/opt/rocm, hipcc and clang are in /opt/rocm, /opt/rocm/lib is in ld.so.conf
RUN hipcc --offload-arch=gfx1151 -o /usr/local/bin/myapp myapp.hip
```

## What was validated

On a Strix Halo machine with about 55 GiB usable as GPU memory, before publishing:

- **ComfyUI:** five workflows (FLUX.2, Qwen-Image AIO, SDXL, SDXL + LoRA, Wan 2.2 5B) all ran;
  run time and peak memory matched the previous ROCm 7.15 nightly stack within noise.
  `scaled_dot_product_attention` with head_dim 512 returns correct results (it did not on the
  older stack).
- **Blender 5.3.0** Cycles, 1920×1080, 256 spp, procedural scene: HIP 32.8 s, HIP-RT 31.9 s.
- **llama.cpp** (`-ngl 99 -fa 1`): Qwen3-0.6B Q8_0 pp512 11 921 t/s, tg128 216.5 t/s;
  Qwen3-8B Q4_K_M pp512 1 227 t/s, tg128 42.9 t/s.

## Known issues

- **SDPA, head_dim 512:** torch 2.15.0 + ROCm 10.2.0 has no flash / memory-efficient kernel for
  head_dim 512 on gfx1151, so PyTorch falls back to the math backend (correct, slower).
- **SDPA micro-benchmarks** at head_dim 64/128 are about 1.7× slower than on the ROCm 7.15 nightly
  stack (AOTriton regression, [TheRock#10098](https://github.com/ROCm/TheRock/issues/10098)). The
  real ComfyUI workflows above showed no slowdown.
- **flash-attn** from PyPI (Triton AMD backend) installs but fails to import with Triton 3.9, so
  ComfyUI's `--use-flash-attention` is not usable. The default PyTorch attention works.
- Only ROCm 10.2 is published. ROCm 10.3 nightlies (torch 2.16) drop `torch.jit.script`, which breaks
  kornia and with it several core ComfyUI nodes; they will be considered once that is resolved.

## Reproducibility and provenance

- Every download is pinned: the Python base image by digest; every Python package (TheRock wheels,
  PyPI packages) by version **and sha256** (`docker/*/requirements.lock`, installed with
  `pip --require-hashes`); the ROCm tarball and the Blender archive by sha256 (`ADD --checksum`);
  ComfyUI, its custom nodes and llama.cpp by full git commit id. Each layer checks the installed
  Python packages against `expected-freeze.txt` and fails the build on any difference.
  Debian packages come from the base image's bookworm repositories and are listed in the SBOM.
- Images are built only by GitHub Actions from this repository ([workflow](.github/workflows/images.yml)),
  and the build logs are public. Each image carries a BuildKit SBOM and SLSA provenance, and a
  GitHub artifact attestation:

```bash
docker buildx imagetools inspect sketchain/halo-stack-comfyui:latest --format '{{ json .Provenance }}'
docker buildx imagetools inspect sketchain/halo-stack-comfyui:latest --format '{{ json .SBOM }}'
gh attestation verify oci://index.docker.io/sketchain/halo-stack-comfyui:latest --owner sketchain
```

## Building it yourself

No GPU is needed to build. With Docker Buildx:

```bash
docker buildx bake comfyui        # or: rocm, llama, blender, or no argument for all four
docker buildx bake --print        # show the resolved build graph and tags
```

The ComfyUI image needs roughly 30 GB of free disk space during the build.

## License

The build files in this repository are MIT licensed. The images contain third-party software under
their own licenses, including ROCm, PyTorch, ComfyUI (GPL-3.0), llama.cpp (MIT) and Blender
(GPL-2.0-or-later). This project is not affiliated with AMD, the ComfyUI project, the llama.cpp
project or the Blender Foundation.
