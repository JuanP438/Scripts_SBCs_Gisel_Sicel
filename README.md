# SBC receiver - simple circuit test (Docker)

Reads the circuit IED over IEC 61850 (MMS) and publishes to HiveMQ with
`paho-mqtt`.

The IEC library is copied from the working example image
(`sim_iec61850-simulator-iec61850:latest`) in a multi-stage build, so the
runtime image gets exactly the same `pyiec61850` and libiec61850 that already
work on the SBC.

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
sudo docker compose up -d --force-recreate
sudo docker compose logs -f
```

Expected log:

```text
IEC 61850 connected to 192.168.1.50:102
MQTT connected to broker.hivemq.com:8883
{... 'i_r1': ..., 'v_r4': ..., 'relay': ...}
```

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

- The source stage is only used to copy `pyiec61850` and `/opt/pyiec61850`.
- The runtime is a clean `python:3.11-slim`; it does not run the simulator.
- `IEC_HOST` is the PC address; inside the container `127.0.0.1` is the container.
- The PC firewall must allow inbound TCP 102.
- `.env` and `credentials.py` are gitignored.
