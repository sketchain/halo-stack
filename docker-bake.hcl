# Build graph for halo-stack. Intermediate layers (os-base, torch) are bake targets wired in through
# named contexts, so they are built in the same BuildKit graph and never published on their own.
#
#   os-base ─┬─ torch ── comfyui   -> sketchain/halo-stack-comfyui
#            └─ rocm ─┬─ llama     -> sketchain/halo-stack-llama
#                     └─ blender   -> sketchain/halo-stack-blender
#              (rocm               -> sketchain/halo-stack-rocm)
#
# Local build (no push):  docker buildx bake comfyui
# CI sets ROCM_IMAGE to the just-pushed halo-stack-rocm digest so llama/blender share its layers.

variable "REGISTRY" { default = "docker.io" }
variable "NAMESPACE" { default = "sketchain" }
variable "ROCM_IMAGE" { default = "" }
variable "GIT_SHA" { default = "" }
variable "TAG_LATEST" { default = true }

# Versions (single source of truth for image tags; the Dockerfiles pin the matching files by hash).
variable "COMFYUI_VERSION" { default = "v0.46.3" }
variable "TORCH_VERSION" { default = "2.15.0" }
variable "ROCM_VERSION" { default = "10.2.0" }
variable "LLAMA_VERSION" { default = "v1.1.0" }
variable "BLENDER_VERSION" { default = "5.3.0" }

function "repo" {
  params = [name]
  result = "${REGISTRY}/${NAMESPACE}/halo-stack-${name}"
}

function "tags" {
  params = [name, version]
  result = concat(["${repo(name)}:${version}"], TAG_LATEST ? ["${repo(name)}:latest"] : [])
}

target "_labels" {
  labels = {
    "org.opencontainers.image.source"   = "https://github.com/sketchain/halo-stack"
    "org.opencontainers.image.revision" = GIT_SHA
    "org.opencontainers.image.vendor"   = "halo-stack"
  }
}

group "default" {
  targets = ["comfyui", "rocm", "llama", "blender"]
}

target "os-base" {
  context  = "docker/os-base"
  contexts = { tools = "docker/tools" }
}

target "torch" {
  context  = "docker/torch"
  contexts = { base = "target:os-base" }
}

target "comfyui" {
  inherits = ["_labels"]
  context  = "docker/comfyui"
  contexts = { base = "target:torch" }
  tags     = tags("comfyui", "${COMFYUI_VERSION}-torch${TORCH_VERSION}-rocm${ROCM_VERSION}")
  labels = {
    "org.opencontainers.image.title"       = "halo-stack-comfyui"
    "org.opencontainers.image.description" = "ComfyUI ${COMFYUI_VERSION} on TheRock torch ${TORCH_VERSION} + ROCm ${ROCM_VERSION} for gfx1151 (Strix Halo)"
    "org.opencontainers.image.version"     = "${COMFYUI_VERSION}-torch${TORCH_VERSION}-rocm${ROCM_VERSION}"
  }
}

target "rocm" {
  inherits = ["_labels"]
  context  = "docker/rocm"
  contexts = { base = "target:os-base" }
  args     = { ROCM_VERSION = ROCM_VERSION }
  tags     = tags("rocm", ROCM_VERSION)
  labels = {
    "org.opencontainers.image.title"       = "halo-stack-rocm"
    "org.opencontainers.image.description" = "TheRock ROCm ${ROCM_VERSION} (gfx1151) in /opt/rocm for HIP applications"
    "org.opencontainers.image.version"     = ROCM_VERSION
  }
}

target "llama" {
  inherits = ["_labels"]
  context  = "docker/llama"
  contexts = { base = ROCM_IMAGE != "" ? "docker-image://${ROCM_IMAGE}" : "target:rocm" }
  tags     = tags("llama", "${LLAMA_VERSION}-rocm${ROCM_VERSION}")
  labels = {
    "org.opencontainers.image.title"       = "halo-stack-llama"
    "org.opencontainers.image.description" = "llama.cpp ${LLAMA_VERSION} (HIP, gfx1151) on ROCm ${ROCM_VERSION}"
    "org.opencontainers.image.version"     = "${LLAMA_VERSION}-rocm${ROCM_VERSION}"
  }
}

target "blender" {
  inherits = ["_labels"]
  context  = "docker/blender"
  contexts = { base = ROCM_IMAGE != "" ? "docker-image://${ROCM_IMAGE}" : "target:rocm" }
  args     = { BLENDER_VERSION = BLENDER_VERSION }
  tags     = tags("blender", "${BLENDER_VERSION}-rocm${ROCM_VERSION}")
  labels = {
    "org.opencontainers.image.title"       = "halo-stack-blender"
    "org.opencontainers.image.description" = "Blender ${BLENDER_VERSION} (Cycles HIP / HIP-RT, gfx1151) on ROCm ${ROCM_VERSION}"
    "org.opencontainers.image.version"     = "${BLENDER_VERSION}-rocm${ROCM_VERSION}"
  }
}
