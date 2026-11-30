# Dockerfile - SBC IEC 61850 client.
# BASE_IMAGE must be the image from the working IEC example
# (the gateway container image already contains a compatible pyiec61850).
ARG BASE_IMAGE
FROM ${BASE_IMAGE}

RUN python -m pip install --no-cache-dir "paho-mqtt==2.2.0" \
    && python -c "import pyiec61850.pyiec61850 as i; print('pyiec61850 OK')"

WORKDIR /app
COPY config.py sbc_receiver.py sbc_command.py ./

ENTRYPOINT ["python", "-u", "sbc_receiver.py"]
