/*
 * ═══════════════════════════════════════════════════════════════════════════════
 * ESP32 Air Quality Monitor with Bluetooth Low Energy (BLE)
 * ═══════════════════════════════════════════════════════════════════════════════
 *
 * This sketch reads air quality sensor data and transmits it to a Flutter app
 * via Bluetooth Low Energy (BLE). Compatible with ESP32 DevKit boards.
 *
 * Hardware Connections:
 *   - Gas Sensor (MQ-2/MQ-135): Analog pin GPIO 34 (ADC1_CH6)
 *   - Buzzer: GPIO 25
 *   - LED: Built-in LED (GPIO 2)
 *
 * BLE Service: Air Quality Service
 *   - UUID: 4fafc201-1fb5-459e-8fcc-c5c9c331914b
 *   - Characteristic: Air Quality Data
 *     - UUID: beb5483e-36e1-4688-b7f5-ea07361b26a8
 *     - Properties: Read, Notify
 *
 * Author: Modified for ESP32 BLE
 * Date: 2026
 * ═══════════════════════════════════════════════════════════════════════════════
 */

#include <BLE2902.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>


// ═══════════════════════════════════════════════════════════════════════════════
// Configuration Constants
// ═══════════════════════════════════════════════════════════════════════════════

// BLE Configuration
#define BLE_DEVICE_NAME "ESP32_AirQuality"
#define SERVICE_UUID "4fafc201-1fb5-459e-8fcc-c5c9c331914b"
#define CHARACTERISTIC_UUID "beb5483e-36e1-4688-b7f5-ea07361b26a8"

// Hardware Pin Definitions (ESP32 compatible)
#define GAS_SENSOR_PIN                                                         \
  34                  // ADC1_CH6 - Use ADC1 pins (GPIO 32-39) for analog read
#define BUZZER_PIN 25 // GPIO25 for buzzer
#define LED_PIN 2     // Built-in LED on most ESP32 DevKit boards

// Logic Thresholds & Timings
#define BAUD_RATE 115200
#define SENSOR_READ_INTERVAL 1000 // Time between sensor readings in ms
#define REPORTING_THRESHOLD                                                    \
  1                         // Publish data if percentage changes by this amount
#define NORMAL_THRESHOLD 50 // Below this value is "Normal"
#define MODERATE_THRESHOLD 80   // Below this value is "Moderate"
#define PAYLOAD_BUFFER_SIZE 100 // Max size of the BLE message

// ESP32 ADC Configuration
#define ADC_MAX_VALUE 4095 // ESP32 has 12-bit ADC (0-4095)

// ═══════════════════════════════════════════════════════════════════════════════
// Global Variables
// ═══════════════════════════════════════════════════════════════════════════════

BLEServer *pServer = nullptr;
BLECharacteristic *pCharacteristic = nullptr;
bool deviceConnected = false;
bool oldDeviceConnected = false;
int lastPercentage = -1;

// ═══════════════════════════════════════════════════════════════════════════════
// BLE Server Callbacks
// ═══════════════════════════════════════════════════════════════════════════════

class MyServerCallbacks : public BLEServerCallbacks {
  void onConnect(BLEServer *pServer) {
    deviceConnected = true;
    Serial.println("📱 Client connected!");
    digitalWrite(LED_PIN, HIGH); // LED ON when connected
  }

  void onDisconnect(BLEServer *pServer) {
    deviceConnected = false;
    Serial.println("📴 Client disconnected!");
    digitalWrite(LED_PIN, LOW); // LED OFF when disconnected
  }
};

// ═══════════════════════════════════════════════════════════════════════════════
// Setup Function
// ═══════════════════════════════════════════════════════════════════════════════

void setup() {
  // Initialize Serial Monitor for debugging
  Serial.begin(BAUD_RATE);
  Serial.println("\n═══════════════════════════════════════════════════");
  Serial.println("    ESP32 Air Quality Monitor - BLE Edition");
  Serial.println("═══════════════════════════════════════════════════\n");

  // Initialize Pins
  pinMode(BUZZER_PIN, OUTPUT);
  digitalWrite(BUZZER_PIN, LOW); // Buzzer off initially

  pinMode(LED_PIN, OUTPUT);
  digitalWrite(LED_PIN, LOW); // LED off initially

  // Configure ADC for gas sensor
  analogReadResolution(12);       // 12-bit resolution (0-4095)
  analogSetAttenuation(ADC_11db); // Full range: 0-3.3V

  // Initialize BLE
  Serial.println("🔵 Initializing BLE...");
  BLEDevice::init(BLE_DEVICE_NAME);

  // Create BLE Server
  pServer = BLEDevice::createServer();
  pServer->setCallbacks(new MyServerCallbacks());

  // Create BLE Service
  BLEService *pService = pServer->createService(SERVICE_UUID);

  // Create BLE Characteristic
  pCharacteristic = pService->createCharacteristic(
      CHARACTERISTIC_UUID, BLECharacteristic::PROPERTY_READ |
                               BLECharacteristic::PROPERTY_NOTIFY |
                               BLECharacteristic::PROPERTY_INDICATE);

  // Add Client Characteristic Configuration Descriptor (for notifications)
  pCharacteristic->addDescriptor(new BLE2902());

  // Start the service
  pService->start();

  // Start advertising
  BLEAdvertising *pAdvertising = BLEDevice::getAdvertising();
  pAdvertising->addServiceUUID(SERVICE_UUID);
  pAdvertising->setScanResponse(true);
  pAdvertising->setMinPreferred(0x06); // Helps with iPhone connections
  pAdvertising->setMinPreferred(0x12);
  BLEDevice::startAdvertising();

  Serial.println("✅ BLE Server started!");
  Serial.print("📡 Device Name: ");
  Serial.println(BLE_DEVICE_NAME);
  Serial.println("⏳ Waiting for client connection...\n");

  // Blink LED 3 times to indicate ready
  for (int i = 0; i < 3; i++) {
    digitalWrite(LED_PIN, HIGH);
    delay(200);
    digitalWrite(LED_PIN, LOW);
    delay(200);
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Main Loop
// ═══════════════════════════════════════════════════════════════════════════════

void loop() {
  // Read sensor data and convert to percentage
  int sensorValue =
      analogRead(GAS_SENSOR_PIN); // Raw value from 0-4095 (ESP32 12-bit ADC)
  int percentage = map(sensorValue, 0, ADC_MAX_VALUE, 0, 100);

  // Clamp percentage to valid range
  percentage = constrain(percentage, 0, 100);

  // Print sensor values to console
  Serial.print("📊 Raw: ");
  Serial.print(sensorValue);
  Serial.print(" | Air Quality: ");
  Serial.print(percentage);
  Serial.print("% | Connected: ");
  Serial.println(deviceConnected ? "Yes" : "No");

  // Only publish data if device is connected AND percentage has changed
  if (deviceConnected &&
      abs(percentage - lastPercentage) >= REPORTING_THRESHOLD) {
    const char *statusTag;
    bool isAbnormal = false;

    // Determine air quality status
    if (percentage <= NORMAL_THRESHOLD) {
      statusTag = "Normal";
    } else if (percentage <= MODERATE_THRESHOLD) {
      statusTag = "Moderate";
    } else {
      statusTag = "Abnormal";
      isAbnormal = true;
    }

    // Control the buzzer based on status
    digitalWrite(BUZZER_PIN, isAbnormal ? HIGH : LOW);

    // Create the payload (same format as MQTT version for compatibility)
    char payload[PAYLOAD_BUFFER_SIZE];
    snprintf(payload, PAYLOAD_BUFFER_SIZE, "AIR POLLUTION LEVEL: %d%% (%s)",
             percentage, statusTag);

    // Send data via BLE notification
    Serial.print("📤 Sending via BLE: ");
    Serial.println(payload);

    pCharacteristic->setValue(payload);
    pCharacteristic->notify();

    // Update the last sent value
    lastPercentage = percentage;
  }

  // Handle disconnection - restart advertising
  if (!deviceConnected && oldDeviceConnected) {
    delay(500); // Give the BLE stack time to get ready
    pServer->startAdvertising();
    Serial.println("🔄 Restarting advertising...");
    oldDeviceConnected = deviceConnected;
  }

  // Handle new connection
  if (deviceConnected && !oldDeviceConnected) {
    oldDeviceConnected = deviceConnected;
  }

  // Wait before the next reading
  delay(SENSOR_READ_INTERVAL);
}
