# syntax=docker/dockerfile:1.10
# sketchain/halo-stack-rocm: system ROCm (TheRock gfx1151 dist tarball) in /opt/rocm on os-base,
# for HIP applications that are not torch (llama.cpp, Blender Cycles HIP, your own builds).
ARG ROCM_VERSION=10.2.0
ARG ROCM_SHA256=3bc04f04dd07a1efe06ede8f52432000f3558b02f5195d980392d2c44bfc8572

FROM scratch AS tarball
ARG ROCM_VERSION
ARG ROCM_SHA256
ADD --checksum=sha256:${ROCM_SHA256} \
    https://stable.repo.amd.com/rocm/core/tarball/therock-dist-linux-gfx1151-${ROCM_VERSION}.tar.gz /rocm.tar.gz

FROM base
RUN --mount=type=bind,from=tarball,source=/rocm.tar.gz,target=/tmp/rocm.tar.gz \
    mkdir -p /opt/rocm && tar -xzf /tmp/rocm.tar.gz -C /opt/rocm \
 && ls /opt/rocm/lib | grep -E '^libamdhip64' | head -3
ENV ROCM_PATH=/opt/rocm HIP_PATH=/opt/rocm PATH=/opt/rocm/bin:$PATH LD_LIBRARY_PATH=/opt/rocm/lib
RUN echo /opt/rocm/lib > /etc/ld.so.conf.d/rocm.conf && ldconfig && (hipconfig --version || true)
CMD ["/bin/bash"]
