# ---- Builder: build wheels (with compilers) ----
FROM registry.access.redhat.com/ubi9/python-311 AS builder
USER 0
RUN dnf -y update \
 && dnf -y install --setopt=install_weak_deps=0 gcc make python3-devel libffi-devel openssl-devel \
 && dnf clean all

WORKDIR /app
# Install build helpers
RUN python -m pip install --no-cache-dir --upgrade pip setuptools wheel

# Copy only requirements first for better caching
COPY requirements.txt /app/requirements.txt
# Build wheels for all deps (including gunicorn)
RUN pip wheel --no-cache-dir --wheel-dir /wheels -r /app/requirements.txt

# ---- Runtime: python present, no compilers ----
FROM registry.access.redhat.com/ubi9/python-311

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PORT=8080

WORKDIR /app

# Copy wheels & install without hitting the network
COPY --from=builder /wheels /wheels
COPY requirements.txt /app/requirements.txt
RUN python -m pip install --no-cache-dir --upgrade pip \
 && pip install --no-index --find-links=/wheels -r /app/requirements.txt

# Copy your application code
COPY . /app

# OpenShift: arbitrary UID must be able to write
USER 0
RUN chgrp -R 0 /app \
 && chmod -R g=u /app
USER 1001

EXPOSE 8080

# Healthcheck without curl
HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
  CMD python -c "import os,urllib.request,sys; port=os.environ.get('PORT','8080'); \
s=urllib.request.urlopen(f'http://127.0.0.1:{port}/healthz',timeout=3).status; \
sys.exit(0 if s==200 else 1)" || exit 1

# IMPORTANT: use module form so we don't rely on a shebang path
# Change 'app:app' to your actual WSGI entrypoint if different
CMD ["python", "-m", "gunicorn", "-b", "0.0.0.0:8080", "--access-logfile", "-", "--error-logfile", "-", "app:app"]
