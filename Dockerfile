# =====================================================================
# Stage 1 (builder): compila libiec61850 + bindings Python (SWIG)
# replicando EXACTAMENTE la configuración del simulador que funciona
# (tomada de su /tmp/libiec61850/build/CMakeCache.txt):
#   - commit 664aa00b (5 ago 2026, lib 1.6.2)
#   - build out-of-source en /tmp/libiec61850/build
#   - R-GOOSE y R-SMV activados, sin mbedtls externo
# =====================================================================
FROM python:3.11-slim AS builder

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        cmake \
        swig \
        git \
        ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Commit fijado de libiec61850 (sobrescribible desde compose/.env)
ARG LIBIEC61850_REF=664aa00b447292afdf86330745df1b25328aa98f

RUN mkdir -p /tmp/libiec61850 && cd /tmp/libiec61850 && \
    git init -q && \
    git remote add origin https://github.com/mz-automation/libiec61850.git && \
    git fetch -q --depth 1 origin "${LIBIEC61850_REF}" && \
    git checkout -q FETCH_HEAD && \
    git log -1 --format='libiec61850 en %H (%cd)'

# Configuración explícita = la del CMakeCache del simulador.
# Ejemplos y tests desactivados: no afectan la librería ni los bindings
# y reducen bastante el tiempo de compilación en las SBC.
RUN mkdir -p /tmp/libiec61850/build && cd /tmp/libiec61850/build && \
    cmake .. \
        -DBUILD_PYTHON_BINDINGS=ON \
        -DPYTHON_EXECUTABLE=/usr/local/bin/python3 \
        -DBUILD_EXAMPLES=OFF \
        -DBUILD_TESTS=OFF \
        -DCONFIG_INCLUDE_GOOSE_SUPPORT=ON \
        -DCONFIG_IEC61850_L2_GOOSE=ON \
        -DCONFIG_IEC61850_L2_SMV=ON \
        -DCONFIG_IEC61850_R_GOOSE=ON \
        -DCONFIG_IEC61850_R_SMV=ON \
        -DCONFIG_USE_EXTERNAL_MBEDTLS_DYNLIB=OFF && \
    make -j"$(nproc)"

# Falla temprano y con mensaje claro si la librería no exporta R-GOOSE
RUN nm -D /tmp/libiec61850/build/src/libiec61850.so | grep -q " T GoosePublisher_createRemote" \
    || (echo "ERROR: libiec61850.so no exporta GoosePublisher_createRemote (R-GOOSE no compilado)"; exit 1)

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
COPY --from=builder /tmp/libiec61850/build/src /tmp/libiec61850/build/src

RUN python -m pip install --no-cache-dir "paho-mqtt==2.2.0" \
    && python -c "import pyiec61850.pyiec61850 as i; print('pyiec61850 OK')"

WORKDIR /app
COPY config.py sbc_receiver.py sbc_command.py ./

CMD ["python", "-u", "sbc_receiver.py"]