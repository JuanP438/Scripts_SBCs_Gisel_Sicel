# SBC receiver - simple circuit test (Docker)

Reads the circuit IED over IEC 61850 (MMS) and publishes to HiveMQ with
`paho-mqtt`.

The image uses the same `pyiec61850` build as the working IEC example:
Python 3.11-slim, `keyvdir/pyiec61850`, and libiec61850.

## Build and run

```bash
cd ~/Sicel/Simple_Circuit_Test
cp -n .env.example .env
nano .env
```

Set at least:

```text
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

- `IEC_HOST` is the PC address; inside the container `127.0.0.1` is the container.
- `requirements.txt` is only `paho-mqtt`; `pyiec61850` is built in the image.
- The container is client-only; no ports are published.
- The PC firewall must allow inbound TCP 102.
- `.env` and `credentials.py` are gitignored.
