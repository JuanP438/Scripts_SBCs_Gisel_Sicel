# SBC receiver - simple circuit test (Docker)

Reads the circuit IED over IEC 61850 (MMS) and publishes to HiveMQ with
`paho-mqtt`. The SBC host only needs Docker; Python, `pyiec61850` and the
native libraries live inside the image.

## Build

```bash
cd ~/Sicel/Simple_Circuit_Test
cp .env.example .env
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

Then build and start:

```bash
docker compose build
docker compose up -d
docker compose logs -f
```

Expected log:

```text
IEC 61850 connected to 192.168.1.50:102
MQTT connected to broker.hivemq.com:8883
{... 'i_r1': ..., 'v_r4': ..., 'relay': ...}
```

The receiver runs forever (`restart: unless-stopped`).

## Change Vdc from the SBC

One-shot:

```bash
docker compose exec sbc python sbc_command.py --vdc 17
```

Interactive:

```bash
docker compose exec sbc python sbc_command.py
```

The command goes to `sicel/circuit/test/command/vdc`; the PC setpoint script
writes `Vdc_cmd` in Simulink.

## Stop

```bash
docker compose down
```

## Notes

- `IEC_HOST` is the PC address; inside the container `127.0.0.1` is the container.
- The image builds `pyiec61850` against `libiec61850 v1.6.1`. This is pinned for
  reproducibility and to avoid the ABI mismatch seen with the latest lib.
- `requirements.txt` is only `paho-mqtt`; `pyiec61850` is built in the image.
- The PC firewall must allow inbound TCP 102.
- Build on the SBC. For cross-building from another machine, use
  `docker buildx build --platform linux/arm/v7` (or `linux/arm64` for 64-bit).
- `.env` and `credentials.py` are gitignored.
