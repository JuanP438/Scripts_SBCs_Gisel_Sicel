# Stage 1: take the exact working pyiec61850 from the IEC example image.
FROM sim_iec61850-simulator-iec61850:latest AS iec

# Stage 2: clean runtime; install the same IEC package and library.
FROM python:3.11-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
        libffi-dev \
    && rm -rf /var/lib/apt/lists/*

COPY --from=iec /usr/local/lib/python3.11/site-packages/pyiec61850 \
     /usr/local/lib/python3.11/site-packages/pyiec61850
COPY --from=iec /opt/pyiec61850 /opt/pyiec61850

RUN python -m pip install --no-cache-dir "paho-mqtt==2.2.0" \
    && python -c "import pyiec61850.pyiec61850 as i; print('pyiec61850 OK')"

WORKDIR /app
COPY config.py sbc_receiver.py sbc_command.py ./

CMD ["python", "-u", "sbc_receiver.py"]
