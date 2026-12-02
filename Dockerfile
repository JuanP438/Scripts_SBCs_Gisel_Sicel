# =====================================================================
# SBC: réplica EXACTA de la receta del simulador que funciona
# (extraída con `docker history` de sim_iec61850-simulator-iec61850, armhf).
# Única diferencia: libiec61850 fijado al commit que usó el simulador,
# en vez de clonar master (que cambia con el tiempo).
# =====================================================================
FROM python:3.11-slim

WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        cmake \
        swig \
        git \
        wget \
        ca-certificates \
        libffi-dev \
    && rm -rf /var/lib/apt/lists/*

# Commit de libiec61850 que usó el simulador (5 ago 2026)
ARG LIBIEC61850_REF=664aa00b447292afdf86330745df1b25328aa98f

RUN mkdir -p /tmp/libiec61850 && cd /tmp/libiec61850 && \
    git init -q && \
    git remote add origin https://github.com/mz-automation/libiec61850.git && \
    git fetch -q --depth 1 origin "${LIBIEC61850_REF}" && \
    git checkout -q FETCH_HEAD && \
    git log -1 --format='libiec61850 en %H (%cd)'

# Parche clave: quitar las declaraciones R-GOOSE (*_createRemote) de los headers
# para que SWIG no las envuelva -> evita "undefined symbol: GoosePublisher_createRemote".
RUN perl -0777 -pi -e \
        's/[A-Za-z_][A-Za-z0-9_ \n\*]*GoosePublisher_createRemote\s*\([^)]*\)\s*;//gs' \
        /tmp/libiec61850/src/goose/goose_publisher.h && \
    ! grep -q "GoosePublisher_createRemote" /tmp/libiec61850/src/goose/goose_publisher.h

RUN perl -0777 -pi -e \
        's/[A-Za-z_][A-Za-z0-9_ \n\*]*GooseReceiver_createRemote\s*\([^)]*\)\s*;//gs' \
        /tmp/libiec61850/src/goose/goose_receiver.h && \
    ! grep -q "GooseReceiver_createRemote" /tmp/libiec61850/src/goose/goose_receiver.h

WORKDIR /tmp/libiec61850
RUN mkdir build \
    && cd build \
    && cmake .. \
        -DBUILD_PYTHON_BINDINGS=ON \
        -DPYTHON_EXECUTABLE=/usr/local/bin/python \
    && make -j$(nproc)

RUN cp -r /tmp/libiec61850/build/pyiec61850 \
        /usr/local/lib/python3.11/site-packages/ \
    && python -c "import pyiec61850.pyiec61850 as iec61850; print('pyiec61850 OK')"

# Dependencias propias de la SBC
WORKDIR /app
RUN pip install --no-cache-dir "paho-mqtt==2.2.0" "pymodbus==3.6.9"

COPY config.py sbc_receiver.py sbc_receiver_modbus.py sbc_command.py ./

RUN python -c "import pyiec61850.pyiec61850 as iec61850; print('pyiec61850 OK')" \
    && python -c "import pymodbus; print('pymodbus', pymodbus.__version__)"

CMD ["python", "-u", "sbc_receiver.py"]