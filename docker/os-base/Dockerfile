# syntax=docker/dockerfile:1.10
# os-base (internal, not published): Debian bookworm + Python 3.13 venv + the toolchain Triton needs
# for JIT. No ROCm here: the torch branch gets ROCm from TheRock's rocm-sdk wheels, the rocm branch
# from TheRock's system tarball.
ARG PYTHON_IMAGE=python:3.13-slim-bookworm@sha256:f0fa218d5b06f9b9235024fa061cde2cb141f726de52134471053d2d9b5324a3
FROM ${PYTHON_IMAGE}

RUN apt-get update && apt-get install -y --no-install-recommends \
      gcc g++ make binutils libc6-dev git curl ca-certificates libdrm2 libdrm-amdgpu1 libnuma1 libelf1 \
      libgl1 libglib2.0-0 procps \
 && rm -rf /var/lib/apt/lists/*

ENV VIRTUAL_ENV=/opt/venv PATH=/opt/venv/bin:$PATH PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1
COPY requirements.lock /opt/halo/os-base.lock
COPY --from=tools check-freeze.py /opt/halo/check-freeze.py
RUN python -m venv /opt/venv \
 && pip install --require-hashes -r /opt/halo/os-base.lock \
 && python -V && pip --version
CMD ["/bin/bash"]
