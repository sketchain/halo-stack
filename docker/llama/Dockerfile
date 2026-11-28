# syntax=docker/dockerfile:1.10
# sketchill/halo-stack-llama: llama.cpp (HIP backend, gfx1151) built on halo-stack-rocm.
FROM base
# v1.1.0 (= b12774)
ARG LLAMA_REPO=https://github.com/ggml-org/llama.cpp
ARG LLAMA_COMMIT=171527522610996f5f0acf12334e185156ca8f44
RUN apt-get update && apt-get install -y --no-install-recommends cmake ninja-build \
 && rm -rf /var/lib/apt/lists/*
RUN set -eu; git init -q /opt/llama.cpp; cd /opt/llama.cpp; git remote add origin "$LLAMA_REPO"; \
    git fetch -q --depth 1 origin "$LLAMA_COMMIT"; git checkout -q FETCH_HEAD; \
    test "$(git rev-parse HEAD)" = "$LLAMA_COMMIT"; \
    HIPCXX=$(ls /opt/rocm/lib/llvm/bin/clang 2>/dev/null || ls /opt/rocm/llvm/bin/clang); echo "HIPCXX=$HIPCXX"; \
    HIPCXX=$HIPCXX cmake -S . -B build -G Ninja -DGGML_HIP=ON -DGPU_TARGETS=gfx1151 -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_HIP_COMPILER_ROCM_ROOT=/opt/rocm -DLLAMA_CURL=OFF; \
    cmake --build build -j"$(nproc)" --target llama-cli llama-bench llama-server; \
    cp build/bin/llama-* /usr/local/bin/; cp build/bin/*.so* /usr/local/lib/ 2>/dev/null || true; ldconfig; \
    rm -rf /opt/llama.cpp/build; llama-cli --version || true
CMD ["/bin/bash"]
