# sbc_receiver_modbus.py - Modbus TCP client -> HiveMQ publisher.
"""Modbus counterpart of sbc_receiver.py.

Publishes exactly the same payload as the IEC 61850 receiver, so the PC side
(run_test.py, monitor.py, test_dashboard.py) works unchanged:

    {"ts": ..., "i_r1": ..., "v_r4": ..., "relay": "closed"|"open"}

Enable it on the SBC with:
    sudo docker compose -f docker-compose.yml -f docker-compose.modbus.yml up -d
"""
import json
import struct
import time
import uuid

import paho.mqtt.client as mqtt
from pymodbus.client import ModbusTcpClient

from config import (MODBUS_ADDR_CB, MODBUS_ADDR_HEARTBEAT, MODBUS_ADDR_I,
                    MODBUS_ADDR_MAP_VERSION, MODBUS_ADDR_READ_ERRORS,
                    MODBUS_ADDR_V, MODBUS_HOST, MODBUS_MAP_VERSION,
                    MODBUS_PORT, MODBUS_RECONNECT_S, MODBUS_TIMEOUT,
                    MODBUS_UNIT, MQTT_HOST, MQTT_PASSWORD, MQTT_PORT,
                    MQTT_QOS, MQTT_RETAIN, MQTT_USE_TLS, MQTT_USERNAME,
                    PERIOD_S, TOPIC_MEASUREMENTS)


def decode_f32(high, low):
    """[high_word, low_word] -> float (IEEE-754, high word first)."""
    return struct.unpack(">f", struct.pack(">HH", int(high), int(low)))[0]


def connect_modbus():
    client = ModbusTcpClient(MODBUS_HOST, port=MODBUS_PORT,
                             timeout=MODBUS_TIMEOUT)
    if not client.connect():
        client.close()
        return None
    return client


def read_values(client):
    holding = client.read_holding_registers(MODBUS_ADDR_I, count=4,
                                            slave=MODBUS_UNIT)
    if holding.isError():
        raise RuntimeError(f"holding read: {holding}")

    coil = client.read_coils(MODBUS_ADDR_CB, count=1, slave=MODBUS_UNIT)
    if coil.isError():
        raise RuntimeError(f"coil read: {coil}")

    status = client.read_holding_registers(MODBUS_ADDR_HEARTBEAT, count=3,
                                           slave=MODBUS_UNIT)
    if status.isError():
        raise RuntimeError(f"status read: {status}")

    regs = holding.registers
    heartbeat, errors, version = status.registers
    return {
        "i": decode_f32(regs[0], regs[1]),
        "v": decode_f32(regs[2], regs[3]),
        "relay": "closed" if coil.bits[0] else "open",
        "heartbeat": int(heartbeat),
        "errors": int(errors),
        "version": int(version),
    }


def connect_mqtt():
    client = mqtt.Client(
        mqtt.CallbackAPIVersion.VERSION2,
        client_id=f"sbc-modbus-{uuid.uuid4().hex[:6]}",
    )
    if MQTT_USERNAME:
        client.username_pw_set(MQTT_USERNAME, MQTT_PASSWORD)
    if MQTT_USE_TLS:
        client.tls_set()
    client.connect(MQTT_HOST, MQTT_PORT, keepalive=60)
    client.loop_start()
    print(f"MQTT connected to {MQTT_HOST}:{MQTT_PORT}")
    return client


def main():
    if not MODBUS_HOST:
        print("MODBUS_HOST is empty; set the PC address in .env")
        return 1

    print(f"Modbus client for {MODBUS_HOST}:{MODBUS_PORT} (unit {MODBUS_UNIT})")
    con = None
    mqtt_client = connect_mqtt()
    last_beat = None
    stall = 0
    version_warned = False
    try:
        while True:
            if con is None:
                con = connect_modbus()
                if con is None:
                    print(f"Modbus connect failed to {MODBUS_HOST}:{MODBUS_PORT}; retrying")
                    time.sleep(MODBUS_RECONNECT_S)
                    continue
                print(f"Modbus connected to {MODBUS_HOST}:{MODBUS_PORT}")
                last_beat = None
                stall = 0

            try:
                values = read_values(con)
            except Exception as err:  # noqa: BLE001
                print(f"Modbus read failed: {err}; reconnecting")
                con.close()
                con = None
                time.sleep(MODBUS_RECONNECT_S)
                continue

            if values["version"] != MODBUS_MAP_VERSION and not version_warned:
                version_warned = True
                print(f"warning: server map v{values['version']} != "
                      f"client map v{MODBUS_MAP_VERSION}")

            if last_beat is not None and values["heartbeat"] == last_beat:
                stall += 1
                if stall == 3:
                    print("warning: heartbeat stalled; bridge alive but "
                          "values are frozen")
            else:
                stall = 0
            last_beat = values["heartbeat"]

            payload = {
                "ts": time.strftime("%Y-%m-%dT%H:%M:%S"),
                "i_r1": values["i"],
                "v_r4": values["v"],
                "relay": values["relay"],
            }
            mqtt_client.publish(TOPIC_MEASUREMENTS, json.dumps(payload),
                                qos=MQTT_QOS, retain=MQTT_RETAIN)
            print(payload)
            time.sleep(PERIOD_S)
    except KeyboardInterrupt:
        print("\nStopping SBC receiver.")
    finally:
        mqtt_client.loop_stop()
        mqtt_client.disconnect()
        if con is not None:
            con.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
