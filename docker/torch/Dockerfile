# syntax=docker/dockerfile:1.10
# torch (internal, not published): TheRock torch 2.15.0 + ROCm 10.2.0 for gfx1151 on os-base.
# torch only talks to the rocm-sdk wheels it pins (torch/_rocm_init.py), so no system ROCm here.
FROM base
COPY requirements.lock /opt/halo/torch.lock
COPY expected-freeze.txt /opt/halo/torch-freeze.txt
RUN pip install --require-hashes --no-deps --no-build-isolation -r /opt/halo/torch.lock \
 && python /opt/halo/check-freeze.py /opt/halo/torch-freeze.txt \
 && python -c "import torch, torchvision, torchaudio; print(torch.__version__, torch.version.hip, torchvision.__version__, torchaudio.__version__)"
ENV TORCH_BLAS_PREFER_HIPBLASLT=1
CMD ["/bin/bash"]
