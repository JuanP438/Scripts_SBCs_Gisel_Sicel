# sbc_command.py - publish a Vdc setpoint from the SBC.
import argparse
import json
import time
import uuid

import paho.mqtt.client as mqtt

from config import (MQTT_HOST, MQTT_PASSWORD, MQTT_PORT, MQTT_USE_TLS,
                    MQTT_USERNAME, TOPIC_COMMAND)


def connect():
    client = mqtt.Client(
        mqtt.CallbackAPIVersion.VERSION2,
        client_id=f"sbc-cmd-{uuid.uuid4().hex[:6]}",
    )
    if MQTT_USERNAME:
        client.username_pw_set(MQTT_USERNAME, MQTT_PASSWORD)
    if MQTT_USE_TLS:
        client.tls_set()
    client.connect(MQTT_HOST, MQTT_PORT, keepalive=60)
    client.loop_start()
    return client


def send(client, vdc):
    client.publish(TOPIC_COMMAND, json.dumps({"vdc": vdc}),
                   qos=1, retain=False)
    time.sleep(0.5)
    print(f"sent Vdc={vdc:g}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--vdc", type=float)
    args = parser.parse_args()
    client = connect()
    try:
        if args.vdc is not None:
            if 0 <= args.vdc <= 100:
                send(client, args.vdc)
            else:
                print("Vdc must be between 0 and 100")
        else:
            while True:
                text = input("Vdc [0-100] (q to quit): ").strip()
                if text.lower() in ("q", "quit"):
                    break
                try:
                    vdc = float(text.replace(",", "."))
                except ValueError:
                    print("invalid value")
                    continue
                if 0 <= vdc <= 100:
                    send(client, vdc)
                else:
                    print("Vdc must be between 0 and 100")
    except KeyboardInterrupt:
        pass
    finally:
        client.loop_stop()
        client.disconnect()


if __name__ == "__main__":
    main()
