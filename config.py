# config.py - SBC-side settings for the simple circuit test.
import os

try:
    from credentials import MQTT_USERNAME as _FILE_USER
    from credentials import MQTT_PASSWORD as _FILE_PASSWORD
except ImportError:
    _FILE_USER = _FILE_PASSWORD = ""

# HiveMQ: public broker for the local test; set MQTT_HOST for the private cluster.
MQTT_HOST = os.getenv("MQTT_HOST", "9bf614e3b94f4f43a4eca86b173abc74.s1.eu.hivemq.cloud")
MQTT_PORT = int(os.getenv("MQTT_PORT", "8883"))
MQTT_USE_TLS = os.getenv("MQTT_USE_TLS", "1") == "1"
MQTT_USERNAME = _FILE_USER or os.getenv("MQTT_USERNAME", "")
MQTT_PASSWORD = _FILE_PASSWORD or os.getenv("MQTT_PASSWORD", "")
MQTT_QOS = int(os.getenv("MQTT_QOS", "0"))
MQTT_RETAIN = True

# On the real SBC set IEC_HOST to the PC's LAN address.
IEC_HOST = os.getenv("IEC_HOST", "100.86.152.65")
IEC_PORT = int(os.getenv("IEC_PORT", "102"))
PREFIX = os.getenv("CIRCUIT_PREFIX", "sicel/circuit/test")
TOPIC_MEASUREMENTS = f"{PREFIX}/measurements"
TOPIC_COMMAND = f"{PREFIX}/command/vdc"
PERIOD_S = float(os.getenv("CIRCUIT_PERIOD", "1.0"))

ASSETS = [
    {"id": "Circuit_I", "ref": "CircuitIEDCI/MMXU1.A.mag",
     "type": "FLOAT32", "fc": "MX"},
    {"id": "Circuit_V", "ref": "CircuitIEDCV/MMXU1.PhV.mag",
     "type": "FLOAT32", "fc": "MX"},
    {"id": "Circuit_CB", "ref": "CircuitIEDCB/XCBR1.Pos.stVal",
     "type": "DBPOS", "fc": "ST"},
]

# --- Modbus TCP client (parallel to the IEC 61850 client) ---------------
# MODBUS_HOST is the PC LAN address, like IEC_HOST.
MODBUS_HOST = os.getenv("MODBUS_HOST", "")
MODBUS_PORT = int(os.getenv("MODBUS_PORT", "502"))
MODBUS_UNIT = int(os.getenv("MODBUS_UNIT", "1"))
MODBUS_TIMEOUT = float(os.getenv("MODBUS_TIMEOUT", "3.0"))
MODBUS_RECONNECT_S = float(os.getenv("MODBUS_RECONNECT_S", "2.0"))

# Register map; must match circuit_bridge_test/config.py
MODBUS_MAP_VERSION = 1
MODBUS_ADDR_I = 0           # holding 0-1, float32, high word first [A]
MODBUS_ADDR_V = 2           # holding 2-3, float32, high word first [V]
MODBUS_ADDR_CB = 0          # coil 0: 1 = closed, 0 = open
MODBUS_ADDR_HEARTBEAT = 20  # holding 20, uint16
MODBUS_ADDR_READ_ERRORS = 21
MODBUS_ADDR_MAP_VERSION = 22
