# syntax=docker/dockerfile:1.10
# sketchill/halo-stack-blender: official Blender Linux build (ships gfx1151 HIP + HIP-RT kernels)
# on halo-stack-rocm.
ARG BLENDER_SERIES=5.3
ARG BLENDER_VERSION=5.3.0
ARG BLENDER_SHA256=dacb8264197a3f7fda6001285a5a506fc97ee943881261c2c3bd63c882f22e05

FROM scratch AS tarball
ARG BLENDER_SERIES
ARG BLENDER_VERSION
ARG BLENDER_SHA256
ADD --checksum=sha256:${BLENDER_SHA256} \
    https://download.blender.org/release/Blender${BLENDER_SERIES}/blender-${BLENDER_VERSION}-linux-x64.tar.xz /blender.tar.xz

FROM base
RUN apt-get update && apt-get install -y --no-install-recommends xz-utils libx11-6 libxi6 libxxf86vm1 libxfixes3 \
      libxrender1 libxkbcommon0 libsm6 libice6 libegl1 libwayland-client0 libxext6 libxcursor1 libxinerama1 libxrandr2 \
 && rm -rf /var/lib/apt/lists/*
RUN --mount=type=bind,from=tarball,source=/blender.tar.xz,target=/tmp/blender.tar.xz \
    mkdir -p /opt/blender && tar -xJf /tmp/blender.tar.xz -C /opt/blender --strip-components=1 \
 && ln -s /opt/blender/blender /usr/local/bin/blender && blender -b --version | head -2
CMD ["/bin/bash"]
