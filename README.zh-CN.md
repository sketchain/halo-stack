# halo-stack

给 **AMD Strix Halo**（Ryzen AI Max，`gfx1151`）用的 Docker 镜像，基于 **ROCm 10.2**，用
[TheRock](https://github.com/ROCm/TheRock) 的包构建。PyTorch 用的 ROCm 和其他程序用的 ROCm 分开打包，
可以各自升级。

[English](README.md)

| 镜像 | tag | 内容 |
|---|---|---|
| [`sketchain/halo-stack-comfyui`](https://hub.docker.com/r/sketchain/halo-stack-comfyui) | `v0.46.3-torch2.15.0-rocm10.2.0`、`latest` | ComfyUI v0.46.3 + TheRock torch 2.15.0 / ROCm 10.2.0 wheel + 几个固定版本的自定义节点 |
| [`sketchain/halo-stack-rocm`](https://hub.docker.com/r/sketchain/halo-stack-rocm) | `10.2.0`、`latest` | TheRock ROCm 10.2.0（gfx1151）装在 `/opt/rocm`，带 Python 3.13 venv 和 gcc，可以当自己编 HIP 程序的底座 |
| [`sketchain/halo-stack-llama`](https://hub.docker.com/r/sketchain/halo-stack-llama) | `v1.1.0-rocm10.2.0`、`latest` | llama.cpp v1.1.0（b12774），HIP 后端，带 `llama-server`、`llama-cli`、`llama-bench` |
| [`sketchain/halo-stack-blender`](https://hub.docker.com/r/sketchain/halo-stack-blender) | `5.3.0-rocm10.2.0`、`latest` | Blender 5.3.0 官方 Linux 包（自带 gfx1151 的 Cycles HIP / HIP-RT 内核） |

所有镜像都是 `linux/amd64`，GPU 代码**只编了 gfx1151**，别的显卡跑不了。

```
python:3.13-slim-bookworm
 └─ os-base              （内部层：Python 3.13 venv + 编译工具链，不含 ROCm）
     ├─ torch            （内部层：torch 2.15.0 + 它自己锁定的 rocm-sdk 10.2.0 wheel）
     │   └─ comfyui      -> halo-stack-comfyui
     └─ rocm             -> halo-stack-rocm   （系统 ROCm 10.2.0，在 /opt/rocm）
         ├─ llama        -> halo-stack-llama
         └─ blender      -> halo-stack-blender
```

TheRock 的 torch wheel 只认它锁定的那几个 `rocm-sdk` wheel，所以 ComfyUI 镜像里没有系统 ROCm，
llama.cpp / Blender 镜像里也没有 torch。两条线用的都是 ROCm 10.2.0。

## 宿主机要求

- Linux，内核自带的 `amdgpu` 驱动，能访问 `/dev/kfd` 和 `/dev/dri`。宿主机不用装 ROCm。
- 核显和系统共用内存。GPU 最多能用多少由 BIOS 里的 UMA 大小和内核参数 `ttm.pages_limit` 决定
  （单位是 4 KiB 的页，比如 100 GiB 写 `ttm.pages_limit=26214400`；`amdgpu.gttsize` 已经弃用）。
  跑大模型要调大，改完要重启。
- 容器里默认是 root，把设备传进去就够了。如果用 `--user` 换成普通用户，还要按编号加宿主机的
  `video` 和 `render` 组，比如 `--group-add "$(getent group render | cut -d: -f3)"`。

下面每个例子都用这组参数：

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

然后打开 `http://<主机>:8188`。同样配置的 compose 文件在 [`examples/compose.yaml`](examples/compose.yaml)。

- 镜像默认命令是 `python main.py --listen 0.0.0.0 --port 8188`。Strix Halo 的"显存"本来就是系统内存，
  测试时用的是 `--gpu-only --bf16-vae`。
- 镜像里自带的节点：[ComfyUI-GGUF（kyuz0 H3 fork）](https://github.com/kyuz0/ComfyUI-GGUF-H3)、
  [ComfyUI-MiniMax-H3-Turbo](https://github.com/Larryvrh/ComfyUI-MiniMax-H3-Turbo)、
  [ComfyUI_essentials](https://github.com/cubiq/ComfyUI_essentials)、
  [ComfyUI-AMDGPUMonitor](https://github.com/kyuz0/ComfyUI-AMDGPUMonitor)。
  其他节点挂载到 `/opt/ComfyUI/custom_nodes/<名字>` 就行。运行时会自己 `pip install` 的节点可能改动锁好的环境，
  这种建议自己 `FROM` 这个镜像再打一层。
- 镜像里设置的环境变量：`TORCH_BLAS_PREFER_HIPBLASLT=1`、`TORCH_ROCM_AOTRITON_ENABLE_EXPERIMENTAL=1`、
  `GPU_PINNED_MIN_XFER_SIZE=65536`。

快速确认 GPU 能用：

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

跑分：`docker run --rm $GPU -v "$PWD/gguf:/models:ro" sketchain/halo-stack-llama:latest llama-bench -m /models/<文件>.gguf -ngl 99 -fa 1`。

## Blender

```bash
docker run --rm $GPU -v "$PWD:/work" -w /work sketchain/halo-stack-blender:5.3.0-rocm10.2.0 \
  blender -b scene.blend -E CYCLES -o /work/out/frame_#### -f 1 -- --cycles-device HIP
```

要用 HIP-RT（硬件光追），用启动脚本打开：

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

Blender 启动时会打印 `CUEW initialization failed`（它在找 CUDA），不影响使用。

## ROCm 底座镜像

```dockerfile
FROM sketchain/halo-stack-rocm:10.2.0
# ROCM_PATH=/opt/rocm，hipcc 和 clang 都在 /opt/rocm 下，/opt/rocm/lib 已加进 ld.so.conf
RUN hipcc --offload-arch=gfx1151 -o /usr/local/bin/myapp myapp.hip
```

## 发布前测过什么

在一台 Strix Halo（GPU 可用约 55 GiB）上：

- **ComfyUI：** 5 个工作流（FLUX.2、Qwen-Image AIO、SDXL、SDXL + LoRA、Wan 2.2 5B）全部跑通，
  耗时和峰值内存与之前的 ROCm 7.15 nightly 底座一致。head_dim 512 的
  `scaled_dot_product_attention` 结果正确（旧底座上是错的）。
- **Blender 5.3.0** Cycles，1920×1080，256 spp，程序化场景：HIP 32.8 秒，HIP-RT 31.9 秒。
- **llama.cpp**（`-ngl 99 -fa 1`）：Qwen3-0.6B Q8_0 pp512 11921 t/s、tg128 216.5 t/s；
  Qwen3-8B Q4_K_M pp512 1227 t/s、tg128 42.9 t/s。

## 已知问题

- **SDPA head_dim 512：** torch 2.15.0 + ROCm 10.2.0 在 gfx1151 上没有 head_dim 512 的 flash / 省内存内核，
  会回落到 math 后端（结果对，慢一些）。
- **SDPA 微基准**里 head_dim 64/128 比 ROCm 7.15 nightly 慢约 1.7 倍（AOTriton 回归，
  [TheRock#10098](https://github.com/ROCm/TheRock/issues/10098)）。上面那些真实 ComfyUI 工作流没变慢。
- PyPI 上的 **flash-attn**（Triton AMD 后端）能装但和 Triton 3.9 不兼容，import 报错，所以 ComfyUI 的
  `--use-flash-attention` 用不了。默认的 PyTorch attention 正常。
- 只发 ROCm 10.2。ROCm 10.3 nightly（torch 2.16）去掉了 `torch.jit.script`，kornia 和依赖它的几个 ComfyUI
  核心节点会加载失败，等这个问题解决再考虑。

## 可复现与来源证明

- 所有下载都写死了：Python 基础镜像按 digest；所有 Python 包（TheRock wheel 和 PyPI 包）按版本**加 sha256**
  （`docker/*/requirements.lock`，用 `pip --require-hashes` 安装）；ROCm tarball 和 Blender 压缩包按 sha256
  （`ADD --checksum`）；ComfyUI、自定义节点和 llama.cpp 按完整 git commit id。每一层装完都会把装上的 Python 包
  和 `expected-freeze.txt` 逐个对比，有任何不同就让构建失败。Debian 包来自基础镜像的 bookworm 源，列在 SBOM 里。
- 镜像只由本仓库的 GitHub Actions 构建（[workflow](.github/workflows/images.yml)），构建日志公开。
  每个镜像都带 BuildKit 生成的 SBOM 和 SLSA provenance，另有 GitHub 的 artifact attestation：

```bash
docker buildx imagetools inspect sketchain/halo-stack-comfyui:latest --format '{{ json .Provenance }}'
docker buildx imagetools inspect sketchain/halo-stack-comfyui:latest --format '{{ json .SBOM }}'
gh attestation verify oci://index.docker.io/sketchain/halo-stack-comfyui:latest --owner sketchain
```

## 自己构建

构建不需要 GPU。装好 Docker Buildx 后：

```bash
docker buildx bake comfyui        # 或者 rocm、llama、blender；不带参数就四个都建
docker buildx bake --print        # 看解析后的构建图和 tag
```

ComfyUI 镜像构建时大约要 30 GB 空闲硬盘。

## 发布流程（维护者）

1. Docker Hub 上建一个 Personal Access Token（Account settings → Personal access tokens，权限选 Read & Write）。
2. GitHub 仓库 Settings → Secrets and variables → Actions，新建两个 secret：
   `DOCKERHUB_USERNAME`（Docker Hub 用户名）和 `DOCKERHUB_TOKEN`（上一步的 token）。
   镜像推到别的命名空间时，再加一个 variable `DOCKERHUB_NAMESPACE`。
3. 推一个 `v` 开头的 tag（比如 `v2026.11.28`），或者在 Actions 页手动运行 `images` 并勾上 `push`。
   第一次推送时 Docker Hub 会自动建这 4 个仓库（可见性按账号默认设置，一般是公开）。
4. 往 main 提 PR 改到 `docker/`、`docker-bake.hcl` 或 workflow 时，会自动只构建不推送，用来确认能编过。

## 许可

本仓库里的构建文件是 MIT 许可。镜像里包含的第三方软件各有各的许可，包括 ROCm、PyTorch、ComfyUI（GPL-3.0）、
llama.cpp（MIT）和 Blender（GPL-2.0-or-later）。本项目与 AMD、ComfyUI、llama.cpp 项目和 Blender 基金会没有关系。
