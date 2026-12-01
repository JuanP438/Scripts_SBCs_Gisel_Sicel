# sbc_receiver.py - IEC 61850 client -> HiveMQ publisher.
import json
import time
import uuid

import paho.mqtt.client as mqtt
import pyiec61850.pyiec61850 as iec61850

from config import (ASSETS, IEC_HOST, IEC_PORT, MQTT_HOST, MQTT_PASSWORD,
                    MQTT_PORT, MQTT_QOS, MQTT_RETAIN, MQTT_USE_TLS,
                    MQTT_USERNAME, PERIOD_S, TOPIC_MEASUREMENTS)

FC = {"ST": iec61850.IEC61850_FC_ST, "MX": iec61850.IEC61850_FC_MX}

_handle_warned = False


def unwrap(result):
    """pyiec61850-ng returns (value, error); the native libiec61850 bindings
    return [value, error] (a list) or the error code alone."""
    if isinstance(result, (list, tuple)):
        return result[-1]
    return result


def split(result):
    """Return (value, error) for both binding flavours."""
    if isinstance(result, (list, tuple)):
        if len(result) >= 2:
            return result[0], result[1]
        return result[0], iec61850.IED_ERROR_OK
    return None, result


def connect_iec():
    con = iec61850.IedConnection_create()
    error = unwrap(iec61850.IedConnection_connect(con, IEC_HOST, IEC_PORT))
    if error != iec61850.IED_ERROR_OK:
        print(f"IEC connect failed: {error}")
        iec61850.IedConnection_destroy(con)
        return None
    print(f"IEC 61850 connected to {IEC_HOST}:{IEC_PORT}")
    return con


def read_asset(con, asset):
    global _handle_warned
    fc = FC[asset["fc"]]

    # Floats: the typed reader returns a plain float, no MmsValue handle.
    if asset["type"] != "DBPOS":
        value, error = split(
            iec61850.IedConnection_readFloatValue(con, asset["ref"], fc))
        if error != iec61850.IED_ERROR_OK or value is None:
            return None
        return value

    # DBPOS: only the generic reader gives the coded enum.
    value, error = split(
        iec61850.IedConnection_readObject(con, asset["ref"], fc))
    if error != iec61850.IED_ERROR_OK or value is None:
        return None
    try:
        closed = iec61850.Dbpos_fromMmsValue(value) == iec61850.DBPOS_ON
    except TypeError:
        if not _handle_warned:
            _handle_warned = True
            print("IEC DBPOS handle not convertible by this build; "
                  "a BOOL mirror on the server is needed")
        return None
    else:
        return "closed" if closed else "open"
    finally:
        try:
            iec61850.MmsValue_delete(value)
        except TypeError:
            pass



def connect_mqtt():
    client = mqtt.Client(
        mqtt.CallbackAPIVersion.VERSION2,
        client_id=f"sbc-circuit-{uuid.uuid4().hex[:6]}",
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
    con = None
    client = connect_mqtt()
    try:
        while True:
            if con is None:
                con = connect_iec()
                if con is None:
                    time.sleep(2)
                    continue

            values = {asset["id"]: read_asset(con, asset) for asset in ASSETS}
            if any(value is None for value in values.values()):
                print("IEC read failed; reconnecting")
                iec61850.IedConnection_close(con)
                iec61850.IedConnection_destroy(con)
                con = None
                time.sleep(1)
                continue

            payload = {
                "ts": time.strftime("%Y-%m-%dT%H:%M:%S"),
                "i_r1": values["Circuit_I"],
                "v_r4": values["Circuit_V"],
                "relay": values["Circuit_CB"],
            }
            client.publish(TOPIC_MEASUREMENTS, json.dumps(payload),
                           qos=MQTT_QOS, retain=MQTT_RETAIN)
            print(payload)
            time.sleep(PERIOD_S)
    except KeyboardInterrupt:
        print("\nStopping SBC receiver.")
    finally:
        client.loop_stop()
        client.disconnect()
        if con is not None:
            iec61850.IedConnection_close(con)
            iec61850.IedConnection_destroy(con)


if __name__ == "__main__":
    main()
