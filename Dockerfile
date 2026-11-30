# Dockerfile - SBC IEC 61850 client for the simple circuit test.
FROM python:3.11-slim

ARG LIBIEC61850_VERSION=v1.6.1
ARG BUILD_JOBS=2

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    LD_LIBRARY_PATH=/usr/local/lib/python3.11/site-packages/pyiec61850

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        cmake \
        swig \
        git \
        patchelf \
    && rm -rf /var/lib/apt/lists/*

# Pinned libiec61850; latest can break the old pyiec61850 wrapper ABI.
RUN git clone --depth 1 https://github.com/keyvdir/pyiec61850.git /opt/pyiec61850 \
    && git clone --depth 1 --branch ${LIBIEC61850_VERSION} \
        https://github.com/mz-automation/libiec61850.git /opt/pyiec61850/libiec61850

RUN cd /opt/pyiec61850/libiec61850 \
    && cmake -DBUILD_PYTHON_BINDINGS=ON \
             -DPYTHON_EXECUTABLE=/usr/local/bin/python3 . \
    && make -j${BUILD_JOBS}

# Install the Python package and force it to use the library just built.
RUN set -eux; \
    SITE=/usr/local/lib/python3.11/site-packages; \
    cp -r /opt/pyiec61850/libiec61850/pyiec61850 "$SITE/"; \
    find /opt/pyiec61850/libiec61850 -name "libiec61850.so*" \
        -exec cp -a {} "$SITE/pyiec61850/" \;; \
    LIB=$(find /opt/pyiec61850/libiec61850 -name "libiec61850.so.*.*" -type f | head -n 1); \
    if [ -n "$LIB" ]; then \
        ln -sf "$(basename "$LIB")" "$SITE/pyiec61850/libiec61850.so.1"; \
        ln -sf "$(basename "$LIB")" "$SITE/pyiec61850/libiec61850.so"; \
    fi; \
    patchelf --set-rpath '$ORIGIN' "$SITE/pyiec61850/_pyiec61850.so"; \
    python -c "import pyiec61850.pyiec61850 as i; print('pyiec61850 OK')"

RUN python -m pip install --no-cache-dir "paho-mqtt==2.2.0"

WORKDIR /app
COPY config.py sbc_receiver.py sbc_command.py ./

CMD ["python", "-u", "sbc_receiver.py"]
