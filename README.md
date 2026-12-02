# SBC receiver - simple circuit test (Docker)

Reads the circuit IED over IEC 61850 (MMS) and publishes to HiveMQ with
`paho-mqtt`.

The image builds `pyiec61850` from source inside `python:3.11-slim`, using the
same recipe as the working IEC example:

- `libiec61850` pinned to `664aa00b447292afdf86330745df1b25328aa98f`
  (`LIBIEC61850_REF` in the Dockerfile, also a build arg in compose).
- The R-GOOSE declarations `GoosePublisher_createRemote` and
  `GooseReceiver_createRemote` are stripped from `goose_publisher.h` /
  `goose_receiver.h` before cmake. Without that patch SWIG wraps symbols that
  are not in the built library and the import dies with
  `undefined symbol: GoosePublisher_createRemote`.
- `make`, then copy `build/pyiec61850` into site-packages.
- Finally `paho-mqtt==2.2.0` (see `requirements.txt`).

The IEC simulator image/container is **not** used and does not need to run.

## API note

The two pyiec61850 builds return things differently:

| | `IedConnection_connect` | reads |
|---|---|---|
| `pyiec61850-ng` (PC venv) | tuple `(con, error)` | tuple `(value, error)` |
| native build (SBC image) | plain `int` error | `list [value, error]` with a raw `sMmsValue *` handle |

`sbc_receiver.py` handles both, and reads the two floats with the typed
`IedConnection_readFloatValue` so no `MmsValue` handle is involved. Only the
relay (`DBPOS`) uses `IedConnection_readObject`, because the coded enum has no
typed reader.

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

For the private HiveMQ cluster, `.env` must match the PC `credentials.py` /
`circuit_bridge_test/config.py`:

```text
MQTT_HOST=9bf614e3b94f4f43a4eca86b173abc74.s1.eu.hivemq.cloud
MQTT_PORT=8883
MQTT_USE_TLS=1
MQTT_USERNAME=...
MQTT_PASSWORD=...
```

If the SBC and the PC point to different brokers, commands and measurements
never meet.

Then:

```bash
sudo docker compose build
sudo docker compose up -d --force-recreate
sudo docker compose logs -f
```

Expected log:

```text
MQTT connected to ...:8883
IEC 61850 connected to 192.168.1.50:102
{'ts': ..., 'i_r1': 0.818, 'v_r4': 1.242, 'relay': 'closed'}
```

## Change Vdc from the SBC

```bash
sudo docker compose exec sbc python sbc_command.py --vdc 17
```

Interactive (endless test):

```bash
sudo docker compose exec sbc python sbc_command.py
```

`17` closes the relay, `20` and `19` keep it open, `5` is the start value.

## Modbus mode (parallel to IEC 61850)

The IEC receiver is still the default. To read the PC's Modbus TCP server
instead, add the override file; the same image is used, nothing is rebuilt for
the protocol switch (but the image must be rebuilt once to include
`sbc_receiver_modbus.py` and `pymodbus`):

```bash
sudo docker compose -f docker-compose.yml -f docker-compose.modbus.yml up -d --force-recreate
sudo docker compose logs -f
```

Expected log:

```text
Modbus client for 192.168.1.50:502 (unit 1)
Modbus connected to 192.168.1.50:502
{'ts': ..., 'i_r1': 0.818, 'v_r4': 1.242, 'relay': 'closed'}
```

Back to IEC mode with the plain compose file:

```bash
sudo docker compose up -d --force-recreate
```

Set in `.env`:

```text
MODBUS_HOST=192.168.1.50      # PC LAN address
MODBUS_PORT=502
MODBUS_UNIT=1
```

Register map (must match `circuit_bridge_test/config.py`):

| Address | Area | Content |
|---|---|---|
| 0–1 | holding | current `i_R1`, float32, high word first [A] |
| 2–3 | holding | voltage `v_R4`, float32, high word first [V] |
| 0 | coil | relay, 1 = closed |
| 4 | holding | relay mirror (uint16) |
| 20 | holding | heartbeat (uint16, ++ each PC read) |
| 21 | holding | read errors |
| 22 | holding | map version |

`sbc_command.py` is unchanged: `Vdc` still travels over MQTT in both modes.

## Stop

```bash
sudo docker compose down
```

## Notes

- `sbc_receiver.py` is copied into the image, so any edit needs a rebuild.
- `IEC_HOST` is the PC address; inside the container `127.0.0.1` is the container.
- The container is client-only; no ports are published.
- The PC firewall must allow inbound TCP 102.
- `.env` and `credentials.py` are gitignored.
- The source build takes several minutes on the SBC; later builds are cached.
