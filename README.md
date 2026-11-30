# SBC receiver - simple circuit test (Docker)

Reads the circuit IED over IEC 61850 (MMS) and publishes to HiveMQ with
`paho-mqtt`.

The image is based on the **working IEC example image**, so it reuses the exact
`pyiec61850` build that already works on the SBC.

## Find the base image

```bash
sudo docker images
```

Use the gateway image from the working IEC example, for example
`proyecto-gateway-opcua` or whatever `docker images` shows. Put that name in
`.env` as `BASE_IMAGE`.

## Build

```bash
cd ~/Sicel/Simple_Circuit_Test
cp -n .env.example .env
nano .env
```

Set at least:

```text
BASE_IMAGE=<working gateway image>
IEC_HOST=192.168.1.50      # PC LAN IP, not 127.0.0.1
MQTT_HOST=broker.hivemq.com
MQTT_PORT=8883
MQTT_USE_TLS=1
```

For a private HiveMQ cluster, also set `MQTT_USERNAME` and `MQTT_PASSWORD`.

Then:

```bash
sudo docker compose build
sudo docker compose up -d
sudo docker compose logs -f
```

Expected log:

```text
IEC 61850 connected to 192.168.1.50:102
MQTT connected to broker.hivemq.com:8883
{... 'i_r1': ..., 'v_r4': ..., 'relay': ...}
```

The receiver runs forever (`restart: unless-stopped`).

## Change Vdc from the SBC

```bash
sudo docker compose exec sbc python sbc_command.py --vdc 17
```

Interactive:

```bash
sudo docker compose exec sbc python sbc_command.py
```

## Stop

```bash
sudo docker compose down
```

## Notes

- `BASE_IMAGE` must be an image that already imports `pyiec61850`; the working
  IEC gateway image satisfies this.
- `IEC_HOST` is the PC address; inside the container `127.0.0.1` is the container.
- The container is client-only; no ports are published.
- The PC firewall must allow inbound TCP 102.
- `.env` and `credentials.py` are gitignored.
