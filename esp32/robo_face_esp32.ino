#include <Arduino.h>
#include <ArduinoJson.h>
#include <ESP32Servo.h>
#include <IRremote.hpp>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>

// Robo-Face BLE GATT profile (must match lib/services/ble_robot_service.dart)
static const char* BLE_DEVICE_NAME = "ROBO-FACE-ESP32";
static const char* SERVICE_UUID = "7b6e0001-7a5b-4d3c-9e21-6a8f0b120001";
static const char* COMMAND_UUID = "7b6e0002-7a5b-4d3c-9e21-6a8f0b120001";

static const int PAN_PIN = 18;
static const int TILT_PIN = 19;
static const int IR_PIN = 27;
static const int PAN_MIN = 25, PAN_MAX = 155;
static const int TILT_MIN = 35, TILT_MAX = 145;

Servo panServo, tiltServo;
float panNow = 90, tiltNow = 90, panTarget = 90, tiltTarget = 90;
unsigned long lastMotionMs = 0;
BLECharacteristic* commandCharacteristic = nullptr;
bool bleConnected = false;

void emitEvent(JsonDocument& doc) {
  serializeJson(doc, Serial);
  Serial.println();
  if (commandCharacteristic && bleConnected) {
    String payload;
    serializeJson(doc, payload);
    commandCharacteristic->setValue(payload.c_str());
    commandCharacteristic->notify();
  }
}

void emitIrEvent(const char* key) {
  StaticJsonDocument<128> doc;
  doc["event"] = "ir";
  doc["key"] = key;
  emitEvent(doc);
}

void handleIrCommand(uint32_t code) {
  // Sample NEC codes only. Replace with the raw codes from YOUR remote.
  switch (code) {
    case 0x00FF629D: emitIrEvent("up"); break;
    case 0x00FFA857: emitIrEvent("down"); break;
    case 0x00FF22DD: emitIrEvent("left"); break;
    case 0x00FFC23D: emitIrEvent("right"); break;
    case 0x00FF02FD: emitIrEvent("ok"); break;
    case 0x00FF6897: emitIrEvent("1"); break;
    case 0x00FF9867: emitIrEvent("2"); break;
    case 0x00FFB04F: emitIrEvent("3"); break;
    case 0x00FF30CF: emitIrEvent("4"); break;
    case 0x00FF906F: emitIrEvent("mute"); break;
    default: {
      StaticJsonDocument<128> doc;
      doc["event"] = "ir_raw";
      doc["value"] = code;
      emitEvent(doc);
    } break;
  }
}

void handleCommand(JsonDocument& doc) {
  const char* cmd = doc["cmd"] | "";
  if (!strcmp(cmd, "pan")) {
    panTarget = constrain((float)(doc["angle"] | 90), PAN_MIN, PAN_MAX);
  } else if (!strcmp(cmd, "tilt")) {
    tiltTarget = constrain((float)(doc["angle"] | 90), TILT_MIN, TILT_MAX);
  } else if (!strcmp(cmd, "home")) {
    panTarget = 90; tiltTarget = 90;
  } else if (!strcmp(cmd, "sweep")) {
    panTarget = (panTarget < 90) ? PAN_MAX : PAN_MIN;
  }
}

void processJson(const String& input) {
  StaticJsonDocument<256> doc;
  if (deserializeJson(doc, input) == DeserializationError::Ok) handleCommand(doc);
}

class CommandCallbacks : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic* characteristic) override {
    std::string value = characteristic->getValue();
    if (!value.empty()) processJson(String(value.c_str()));
  }
};

class ServerCallbacks : public BLEServerCallbacks {
  void onConnect(BLEServer*) override { bleConnected = true; }
  void onDisconnect(BLEServer* server) override {
    bleConnected = false;
    BLEDevice::startAdvertising();
  }
};

void setupBle() {
  BLEDevice::init(BLE_DEVICE_NAME);
  BLEServer* server = BLEDevice::createServer();
  server->setCallbacks(new ServerCallbacks());
  BLEService* service = server->createService(SERVICE_UUID);
  commandCharacteristic = service->createCharacteristic(
    COMMAND_UUID,
    BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR | BLECharacteristic::PROPERTY_NOTIFY
  );
  commandCharacteristic->setCallbacks(new CommandCallbacks());
  commandCharacteristic->addDescriptor(new BLE2902());
  service->start();
  BLEAdvertising* advertising = BLEDevice::getAdvertising();
  advertising->addServiceUUID(SERVICE_UUID);
  advertising->setScanResponse(true);
  BLEDevice::startAdvertising();
}

void readSerialJson() {
  static String line;
  while (Serial.available()) {
    char c = (char)Serial.read();
    if (c == '\n') { processJson(line); line = ""; }
    else if (c != '\r' && line.length() < 240) line += c;
  }
}

void smoothServos() {
  const float easing = 0.08f;
  panNow += (panTarget - panNow) * easing;
  tiltNow += (tiltTarget - tiltNow) * easing;
  if (millis() - lastMotionMs > 15) {
    panServo.write((int)round(panNow));
    tiltServo.write((int)round(tiltNow));
    lastMotionMs = millis();
  }
}

void setup() {
  Serial.begin(115200);
  panServo.setPeriodHertz(50); tiltServo.setPeriodHertz(50);
  panServo.attach(PAN_PIN, 500, 2400); tiltServo.attach(TILT_PIN, 500, 2400);
  panServo.write(90); tiltServo.write(90);
  IrReceiver.begin(IR_PIN, ENABLE_LED_FEEDBACK);
  setupBle();
  Serial.println("Robo-Face BLE ready; advertise as ROBO-FACE-ESP32");
}

void loop() {
  readSerialJson();
  smoothServos();
  if (IrReceiver.decode()) {
    if (IrReceiver.decodedIRData.protocol != UNKNOWN)
      handleIrCommand(IrReceiver.decodedIRData.decodedRawData);
    else {
      StaticJsonDocument<128> doc;
      doc["event"] = "ir_unknown";
      doc["value"] = IrReceiver.decodedIRData.decodedRawData;
      emitEvent(doc);
    }
    IrReceiver.resume();
  }
}
