// Required Libraries
#include <ESP8266WiFi.h>
#include <PubSubClient.h>

// --- Configuration Constants (Modify these values) ---

// WiFi Credentials
const char* WIFI_SSID = "project";
const char* WIFI_PASSWORD = "12345678";

// MQTT Broker Settings
const char* MQTT_SERVER = "broker.hivemq.com";
const int MQTT_PORT = 1883;
const char* MQTT_TOPIC = "AIR_SENSOR_DATA_SURIYAN";
const char* MQTT_CLIENT_ID = "NodeMCU_AirSensor_Client"; // Unique client ID

// Hardware Pin Definitions
#define GAS_SENSOR_PIN A0
#define BUZZER_PIN D1
#define LED_PIN LED_BUILTIN // Onboard LED (D4, GPIO2)

// Logic Thresholds & Timings
#define BAUD_RATE 115200
#define SENSOR_READ_INTERVAL 1000 // Time between sensor readings in ms
#define REPORTING_THRESHOLD 1     // Publish data if percentage changes by this amount
#define NORMAL_THRESHOLD 50       // Below this value is "Normal"
#define MODERATE_THRESHOLD 80     // Below this value is "Moderate"
#define PAYLOAD_BUFFER_SIZE 100   // Max size of the MQTT message

// --- Global Variables ---
WiFiClient espClient;
PubSubClient client(espClient);
int lastPercentage = -1; // Stores the last sent percentage to avoid redundant messages

// --- Function Declarations ---
void blinkLEDWhileConnecting();
void setup_wifi();
void reconnect_mqtt();

// --- Setup Function ---
void setup() {
  // Initialize Serial Monitor for debugging
  Serial.begin(BAUD_RATE);
  Serial.println("\nBooting...");

  // Initialize Pins
  pinMode(BUZZER_PIN, OUTPUT);
  digitalWrite(BUZZER_PIN, LOW); // Buzzer off initially

  pinMode(LED_PIN, OUTPUT);
  digitalWrite(LED_PIN, HIGH); // LED off initially (active LOW)

  // Connect to WiFi and MQTT
  setup_wifi();
  client.setServer(MQTT_SERVER, MQTT_PORT);
  
  // Once WiFi & MQTT are connected, keep the LED ON as a status indicator
  digitalWrite(LED_PIN, LOW); 
  Serial.println("Setup complete. Awaiting sensor data...");
}

// --- Main Loop ---
void loop() {
  // Ensure MQTT client is connected
  if (!client.connected()) {
    reconnect_mqtt();
  }
  client.loop(); // Handles MQTT communication

  // Read sensor data and convert to percentage
  int sensorValue = analogRead(GAS_SENSOR_PIN); // Raw value from 0-1023
  int percentage = map(sensorValue, 0, 1023, 0, 100);

  // --- Print sensor values to the console (as requested) ---
  Serial.print("Raw Sensor Value: ");
  Serial.print(sensorValue);
  Serial.print(" | Air Quality Percentage: ");
  Serial.print(percentage);
  Serial.println("%");

  // Only publish data if the percentage has changed by the defined threshold
  if (abs(percentage - lastPercentage) >= REPORTING_THRESHOLD) {
    const char* statusTag;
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

    // Create the payload using a memory-efficient method
    char payload[PAYLOAD_BUFFER_SIZE];
    snprintf(payload, PAYLOAD_BUFFER_SIZE, "AIR POLLUTION LEVEL: %d%% (%s)", percentage, statusTag);

    // Publish the payload to the MQTT topic
    Serial.print("Publishing to MQTT: ");
    Serial.println(payload);
    client.publish(MQTT_TOPIC, payload);

    // Update the last sent value
    lastPercentage = percentage;
  }

  // Wait before the next reading
  delay(SENSOR_READ_INTERVAL);
}

// --- Helper Functions ---

/**
 * @brief Blinks the onboard LED to indicate a connection attempt.
 */
void blinkLEDWhileConnecting() {
  digitalWrite(LED_PIN, LOW);  // ON
  delay(150);
  digitalWrite(LED_PIN, HIGH); // OFF
  delay(150);
}

/**
 * @brief Connects the device to the configured WiFi network.
 */
void setup_wifi() {
  Serial.print("Connecting to WiFi: ");
  Serial.println(WIFI_SSID);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  while (WiFi.status() != WL_CONNECTED) {
    blinkLEDWhileConnecting();
    Serial.print(".");
  }
  Serial.println("\nWiFi connected!");
  Serial.print("IP Address: ");
  Serial.println(WiFi.localIP());
}

/**
 * @brief Reconnects to the MQTT broker if the connection is lost.
 */
void reconnect_mqtt() {
  while (!client.connected()) {
    Serial.print("Attempting MQTT connection...");
    digitalWrite(LED_PIN, HIGH); // Turn LED off during reconnect attempt

    // Attempt to connect
    if (client.connect(MQTT_CLIENT_ID)) {
      Serial.println("connected!");
      digitalWrite(LED_PIN, LOW); // Turn LED back on when connected
    } else {
      Serial.print("failed, rc=");
      Serial.print(client.state());
      Serial.println(" | Retrying in 5 seconds...");
      // Blink LED rapidly to indicate connection failure
      for(int i=0; i<5; i++) blinkLEDWhileConnecting();
      delay(4250); // Wait 5 seconds before retrying (5*150ms is already spent in blinking)
    }
  }
}