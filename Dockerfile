# Dockerfile - SBC IEC 61850 client, same pyiec61850 build as the working
# IEC example (Simulacion_IEC61850), with paho-mqtt instead of OPC UA.
FROM python:3.11-slim

ARG BUILD_JOBS=2

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        cmake \
        swig \
        git \
        libffi-dev \
    && rm -rf /var/lib/apt/lists/*

RUN git clone --depth 1 https://github.com/keyvdir/pyiec61850.git /opt/pyiec61850 \
    && git clone --depth 1 https://github.com/mz-automation/libiec61850.git \
        /opt/pyiec61850/libiec61850

RUN cd /opt/pyiec61850/libiec61850 \
    && cmake -DBUILD_PYTHON_BINDINGS=ON \
             -DPYTHON_EXECUTABLE=/usr/local/bin/python3 . \
    && make -j${BUILD_JOBS}

RUN cp -r /opt/pyiec61850/libiec61850/pyiec61850 \
        /usr/local/lib/python3.11/site-packages/ \
    && python -c "import pyiec61850.pyiec61850 as i; print('pyiec61850 OK')"

COPY requirements.txt ./
RUN python -m pip install --no-cache-dir -r requirements.txt

WORKDIR /app
COPY config.py sbc_receiver.py sbc_command.py ./

CMD ["python", "-u", "sbc_receiver.py"]
