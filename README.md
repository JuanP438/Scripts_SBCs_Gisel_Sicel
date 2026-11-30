# SBC receiver - simple circuit test

Reads the circuit IED over IEC 61850 (MMS) and publishes the measurements to
HiveMQ with `paho-mqtt`.

## Install

```bash
python3 -m pip install -r requirements.txt
```

## Run

Set the PC address (IEC 61850 server) and, if needed, the HiveMQ cluster:

```bash
IEC_HOST=192.168.1.50 python3 sbc_receiver.py
```

Defaults:

- IEC 61850: `IEC_HOST` (default `127.0.0.1`) port `102`
- MQTT: `broker.hivemq.com` port `8883`, TLS, no auth
- Topic: `sicel/circuit/test/measurements`
- Period: 1 s

For a private HiveMQ:

```bash
export MQTT_HOST=your-cluster.s1.eu.hivemq.cloud
cp credentials.example.py credentials.py
# edit credentials.py
```

`credentials.py` is gitignored.

## Change Vdc from the SBC

One-shot:

```bash
python3 sbc_command.py --vdc 20
```

Interactive:

```bash
python3 sbc_command.py
```

The command goes to `sicel/circuit/test/command/vdc`; the PC setpoint script
writes `Vdc_cmd` in Simulink.
