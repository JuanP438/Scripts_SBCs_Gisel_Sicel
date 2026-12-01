# =====================================================================
# Stage 1 (builder): compila libiec61850 + bindings Python (SWIG)
# replicando la imagen del simulador que funciona:
#   - fuente en /tmp/libiec61850
#   - build out-of-source en /tmp/libiec61850/build
#   - versión fijada al commit del simulador (1.6.2)
# =====================================================================
FROM python:3.11-slim AS builder

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        cmake \
        swig \
        git \
        ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Commit de libiec61850 (lo pasa el compose desde .env).
# Obtenerlo con:
#   docker run --rm sim_iec61850-simulator-iec61850:latest git -C /tmp/libiec61850 log -1 --format='%H %cd'
ARG LIBIEC61850_REF=v1.6.2

RUN mkdir -p /tmp/libiec61850 && cd /tmp/libiec61850 && \
    git init -q && \
    git remote add origin https://github.com/mz-automation/libiec61850.git && \
    git fetch -q --depth 1 origin "${LIBIEC61850_REF}" && \
    git checkout -q FETCH_HEAD && \
    git log -1 --format='libiec61850 en %H (%cd)'

# Build out-of-source, igual que el simulador
RUN mkdir -p /tmp/libiec61850/build && cd /tmp/libiec61850/build && \
    cmake -DBUILD_PYTHON_BINDINGS=ON \
          -DPYTHON_EXECUTABLE=/usr/local/bin/python3 .. && \
    make

# Instalar el módulo en site-packages y verificar que importa YA en el builder
RUN cp -r /tmp/libiec61850/build/pyiec61850 \
        /usr/local/lib/python3.11/site-packages/ \
    && python -c "import pyiec61850.pyiec61850 as i; print('pyiec61850 OK (builder)')"


# =====================================================================
# Stage 2 (runtime): imagen limpia, sin compiladores.
# Se copia el build en la MISMA ruta para que el RPATH del módulo
# hacia /tmp/libiec61850/build/src/libiec61850.so siga resolviendo.
# =====================================================================
FROM python:3.11-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
        libffi-dev \
    && rm -rf /var/lib/apt/lists/*

COPY --from=builder /usr/local/lib/python3.11/site-packages/pyiec61850 \
     /usr/local/lib/python3.11/site-packages/pyiec61850
COPY --from=builder /tmp/libiec61850/build /tmp/libiec61850/build

RUN python -m pip install --no-cache-dir "paho-mqtt==2.2.0" \
    && python -c "import pyiec61850.pyiec61850 as i; print('pyiec61850 OK')"

WORKDIR /app
COPY config.py sbc_receiver.py sbc_command.py ./

CMD ["python", "-u", "sbc_receiver.py"]