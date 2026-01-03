# ESP32 Air Quality Monitor - Bluetooth Edition

This project has been updated to support **Bluetooth Low Energy (BLE)** communication between ESP32 hardware and a Flutter mobile app.

## 📁 Project Structure

```
hardware/
├── 16_AIR_POLLUTION_LEVEL_IOT_MASK_BLUETOOTH.ino  # Original ESP8266 WiFi/MQTT version
└── 16_AIR_POLLUTION_LEVEL_IOT_MASK_ESP32_BLE.ino  # NEW: ESP32 Bluetooth version

lib/
├── services/
│   ├── mqtt_service.dart           # WiFi/MQTT connection (original)
│   ├── bluetooth_service.dart      # NEW: BLE connection service
│   └── fake_mqtt_service.dart      # Test mode service
├── providers/
│   └── air_quality_provider.dart   # Unified provider (MQTT, Bluetooth, Test)
└── screens/
    └── dashboard_screen.dart       # Updated UI with mode selector
```

## 🔧 ESP32 Hardware Setup

### Required Components
- ESP32 DevKit board (any variant with BLE support)
- MQ-2 or MQ-135 Gas Sensor
- Buzzer (optional)
- LED (uses built-in LED GPIO2)

### Wiring Diagram
| Component | ESP32 Pin |
|-----------|-----------|
| Gas Sensor (Analog Out) | GPIO 34 |
| Buzzer (+) | GPIO 25 |
| LED | GPIO 2 (Built-in) |

### Upload Instructions
1. Install **Arduino IDE** and add ESP32 board support
2. Open `hardware/16_AIR_POLLUTION_LEVEL_IOT_MASK_ESP32_BLE.ino`
3. Select your ESP32 board (e.g., "ESP32 Dev Module")
4. Select the correct COM port
5. Click Upload

### BLE Configuration
The ESP32 advertises with the following BLE settings:
- **Device Name**: `ESP32_AirQuality`
- **Service UUID**: `4fafc201-1fb5-459e-8fcc-c5c9c331914b`
- **Characteristic UUID**: `beb5483e-36e1-4688-b7f5-ea07361b26a8`

## 📱 Flutter App Setup

### Install Dependencies
```bash
flutter pub get
```

### Platform Configuration

#### Android
Bluetooth permissions have been added to `AndroidManifest.xml`. For Android 12+, the app will request Bluetooth permissions at runtime.

⚠️ **Note**: Enable Developer Mode on Windows for symlink support:
```
start ms-settings:developers
```

#### iOS
Add to `Info.plist`:
```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>This app needs Bluetooth to connect to the Air Quality Sensor</string>
<key>NSBluetoothPeripheralUsageDescription</key>
<string>This app needs Bluetooth to connect to the Air Quality Sensor</string>
```

### Run the App
```bash
flutter run
```

## 🎮 Connection Modes

The app supports three connection modes, selectable from the app bar:

| Mode | Icon | Description |
|------|------|-------------|
| **MQTT** | 📶 WiFi | Connect to ESP8266/ESP32 via WiFi and HiveMQ broker |
| **Bluetooth** | 🔵 BLE | Connect directly to ESP32 via Bluetooth Low Energy |
| **Test** | 🧪 Science | Generate fake data for testing without hardware |

## 📡 Data Format

Both MQTT and BLE versions transmit data in the same format for compatibility:
```
AIR POLLUTION LEVEL: XX% (Status)
```

Where:
- `XX%` is the pollution level (0-100)
- `Status` is one of: `Normal`, `Moderate`, or `Abnormal`

### Thresholds
| Level | Range | Buzzer |
|-------|-------|--------|
| Normal | 0-50% | Off |
| Moderate | 51-80% | Off |
| Abnormal | 81-100% | On |

## 🔧 Troubleshooting

### BLE Connection Issues
1. **Device not found**: Ensure ESP32 is powered on and broadcasting
2. **Connection fails**: Try power cycling the ESP32
3. **No data received**: Verify the characteristic UUID matches

### MQTT Connection Issues
1. **Cannot connect**: Check WiFi credentials in the ESP8266 sketch
2. **No data**: Verify the MQTT topic matches

### Android Permission Issues
On Android 12+, the app requires location permission for Bluetooth scanning:
- Go to Settings > Apps > Air Quality Monitor > Permissions
- Enable Location permission

## 📄 License

MIT License - Feel free to modify and distribute.
