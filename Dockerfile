# =====================================================================
# Stage 1 (builder): compila libiec61850 + bindings Python (SWIG)
# con el MISMO procedimiento del simulador que sí funcionó.
# =====================================================================
FROM python:3.11-slim AS builder

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        cmake \
        swig \
        git \
        wget \
        ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Versión de libiec61850 FIJADA (la pasa el compose desde .env).
# El master actual declara símbolos R-GOOSE (GoosePublisher_createRemote)
# que no se compilan por defecto -> "undefined symbol" al importar.
ARG LIBIEC61850_REF=v1.5.3

# Obtener pyiec61850 y su libiec61850 (mismas rutas que el ejemplo)
RUN git clone --depth 1 https://github.com/keyvdir/pyiec61850.git /opt/pyiec61850
RUN mkdir -p /opt/pyiec61850/libiec61850 && cd /opt/pyiec61850/libiec61850 && \
    git init -q && \
    git remote add origin https://github.com/mz-automation/libiec61850.git && \
    git fetch -q --depth 1 origin "${LIBIEC61850_REF}" && \
    git checkout -q FETCH_HEAD && \
    git log -1 --format='libiec61850 en %H (%cd)'

# Construir los Python bindings (in-source, igual que el ejemplo)
RUN cd /opt/pyiec61850/libiec61850 && \
    cmake -DBUILD_PYTHON_BINDINGS=ON \
          -DPYTHON_EXECUTABLE=/usr/local/bin/python3 . && \
    make

# Instalar el módulo en site-packages y verificar que importa YA en el builder
RUN cp -r /opt/pyiec61850/libiec61850/pyiec61850 \
        /usr/local/lib/python3.11/site-packages/ \
    && python -c "import pyiec61850.pyiec61850 as i; print('pyiec61850 OK (builder)')"


# =====================================================================
# Stage 2 (runtime): imagen limpia, sin compiladores.
# Se copia el árbol de build en la MISMA ruta para que las rutas
# absolutas hacia libiec61850 sigan resolviendo.
# =====================================================================
FROM python:3.11-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
        libffi-dev \
    && rm -rf /var/lib/apt/lists/*

COPY --from=builder /usr/local/lib/python3.11/site-packages/pyiec61850 \
     /usr/local/lib/python3.11/site-packages/pyiec61850
COPY --from=builder /opt/pyiec61850 /opt/pyiec61850

RUN python -m pip install --no-cache-dir "paho-mqtt==2.2.0" \
    && python -c "import pyiec61850.pyiec61850 as i; print('pyiec61850 OK')"

WORKDIR /app
COPY config.py sbc_receiver.py sbc_command.py ./

CMD ["python", "-u", "sbc_receiver.py"]