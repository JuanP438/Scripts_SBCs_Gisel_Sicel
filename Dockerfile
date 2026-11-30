FROM python:3.11-slim

WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    cmake \
    swig \
    git \
    wget \
    && rm -rf /var/lib/apt/lists/*

# Obtener pyiec61850 y su libiec61850
RUN git clone --depth 1 https://github.com/keyvdir/pyiec61850.git /opt/pyiec61850

RUN git clone --depth 1 https://github.com/mz-automation/libiec61850.git \
    /opt/pyiec61850/libiec61850

# Construir los Python bindings
RUN cd /opt/pyiec61850/libiec61850 && \
    cmake -DBUILD_PYTHON_BINDINGS=ON \
          -DPYTHON_EXECUTABLE=/usr/local/bin/python3 . && \
    make

# Copiar el módulo Python al entorno de Python
RUN cp -r /opt/pyiec61850/libiec61850/pyiec61850 \
    /usr/local/lib/python3.11/site-packages/

COPY requirements.txt .

# Instalar las demás dependencias, pero NO pyiec61850
RUN sed -i '/^pyiec61850$/d' requirements.txt && \
    pip install --no-cache-dir -r requirements.txt

# Código propio del SBC
COPY config.py sbc_receiver.py sbc_command.py .

CMD ["python", "-u", "sbc_receiver.py"]
