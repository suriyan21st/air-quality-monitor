import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../models/air_quality_data.dart';

/// Bluetooth Low Energy service for ESP32 Air Quality Monitor
/// Connects to ESP32 BLE device and receives air quality data notifications
class BleService {
  // BLE UUIDs - must match ESP32 configuration
  static const String SERVICE_UUID = "4fafc201-1fb5-459e-8fcc-c5c9c331914b";
  static const String CHARACTERISTIC_UUID = "beb5483e-36e1-4688-b7f5-ea07361b26a8";
  static const String DEVICE_NAME = "ESP32_AirQuality";

  BluetoothDevice? _device;
  BluetoothCharacteristic? _characteristic;
  StreamSubscription? _scanSubscription;
  StreamSubscription? _connectionSubscription;
  StreamSubscription? _characteristicSubscription;
  Timer? _heartbeatTimer;
  DateTime? _lastMessageTime;

  final StreamController<AirQualityData> _dataController =
      StreamController<AirQualityData>.broadcast();
  final StreamController<bool> _onlineController =
      StreamController<bool>.broadcast();
  final StreamController<BluetoothConnectionState> _connectionStateController =
      StreamController<BluetoothConnectionState>.broadcast();
  final StreamController<String> _statusController =
      StreamController<String>.broadcast();

  // Consider device offline if no message received in 10 seconds
  static const Duration offlineThreshold = Duration(seconds: 10);

  // Public streams
  Stream<AirQualityData> get dataStream => _dataController.stream;
  Stream<bool> get onlineStream => _onlineController.stream;
  Stream<BluetoothConnectionState> get connectionStateStream =>
      _connectionStateController.stream;
  Stream<String> get statusStream => _statusController.stream;

  bool get isOnline =>
      _lastMessageTime != null &&
      DateTime.now().difference(_lastMessageTime!) < offlineThreshold;

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  /// Initialize the Bluetooth service
  Future<void> initialize() async {
    _statusController.add("Initializing Bluetooth...");

    // Check if Bluetooth is available
    if (!await FlutterBluePlus.isSupported) {
      _statusController.add("Bluetooth not supported on this device");
      throw Exception("Bluetooth not supported");
    }

    // Listen to Bluetooth adapter state
    FlutterBluePlus.adapterState.listen((BluetoothAdapterState state) {
      debugPrint("Bluetooth adapter state: $state");
      if (state == BluetoothAdapterState.off) {
        _statusController.add("Bluetooth is turned off");
        _onlineController.add(false);
      }
    });
  }

  /// Start scanning for ESP32 device and connect
  Future<void> connect() async {
    try {
      _statusController.add("Scanning for $DEVICE_NAME...");

      // Check if Bluetooth is on
      final adapterState = await FlutterBluePlus.adapterState.first;
      if (adapterState != BluetoothAdapterState.on) {
        _statusController.add("Please turn on Bluetooth");
        throw Exception("Bluetooth is off");
      }

      // Start scanning
      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 10),
        withServices: [Guid(SERVICE_UUID)],
      );

      _scanSubscription = FlutterBluePlus.scanResults.listen((results) async {
        for (ScanResult result in results) {
          if (result.device.platformName == DEVICE_NAME ||
              result.advertisementData.advName == DEVICE_NAME) {
            debugPrint("Found device: ${result.device.platformName}");
            _statusController.add("Found $DEVICE_NAME, connecting...");

            await FlutterBluePlus.stopScan();
            await _connectToDevice(result.device);
            break;
          }
        }
      });

      // Handle scan timeout
      Future.delayed(const Duration(seconds: 10), () {
        if (!_isConnected) {
          _statusController.add("Device not found. Make sure ESP32 is powered on.");
        }
      });
    } catch (e) {
      debugPrint("Error during scan: $e");
      _statusController.add("Error: $e");
      rethrow;
    }
  }

  /// Connect to a specific BLE device
  Future<void> _connectToDevice(BluetoothDevice device) async {
    try {
      _device = device;

      // Listen to connection state changes
      _connectionSubscription = device.connectionState.listen((state) {
        debugPrint("Connection state: $state");
        _connectionStateController.add(state);

        if (state == BluetoothConnectionState.connected) {
          _isConnected = true;
          _onlineController.add(true);
          _statusController.add("Connected to $DEVICE_NAME");
          _startHeartbeatTimer();
        } else if (state == BluetoothConnectionState.disconnected) {
          _isConnected = false;
          _onlineController.add(false);
          _statusController.add("Disconnected from device");
          _heartbeatTimer?.cancel();
        }
      });

      // Connect to device
      await device.connect(
        autoConnect: false,
        timeout: const Duration(seconds: 15),
      );

      // Discover services
      _statusController.add("Discovering services...");
      List<BluetoothService> services = await device.discoverServices();

      // Find our service and characteristic
      for (var service in services) {
        if (service.uuid.toString().toLowerCase() == SERVICE_UUID.toLowerCase()) {
          debugPrint("Found Air Quality Service");

          for (var characteristic in service.characteristics) {
            if (characteristic.uuid.toString().toLowerCase() ==
                CHARACTERISTIC_UUID.toLowerCase()) {
              debugPrint("Found Air Quality Characteristic");
              _characteristic = characteristic;

              // Enable notifications
              await characteristic.setNotifyValue(true);

              // Listen to notifications
              _characteristicSubscription =
                  characteristic.lastValueStream.listen((value) {
                _handleNotification(value);
              });

              _statusController.add("Ready - Receiving data");
              return;
            }
          }
        }
      }

      _statusController.add("Air Quality service not found on device");
    } catch (e) {
      debugPrint("Error connecting to device: $e");
      _statusController.add("Connection error: $e");
      _isConnected = false;
      _onlineController.add(false);
      rethrow;
    }
  }

  /// Handle incoming BLE notifications
  void _handleNotification(List<int> value) {
    try {
      String message = String.fromCharCodes(value);
      debugPrint("Received BLE data: $message");

      final airQualityData = AirQualityData.fromMessage(message);
      _dataController.add(airQualityData);

      // Update last message time and online status
      _lastMessageTime = DateTime.now();
      _onlineController.add(true);
    } catch (e) {
      debugPrint("Error parsing BLE data: $e");
    }
  }

  /// Start heartbeat timer to check connection status
  void _startHeartbeatTimer() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      final bool currentlyOnline = isOnline;
      _onlineController.add(currentlyOnline);
    });
  }

  /// Disconnect from the device
  Future<void> disconnect() async {
    try {
      _statusController.add("Disconnecting...");

      await _scanSubscription?.cancel();
      await _connectionSubscription?.cancel();
      await _characteristicSubscription?.cancel();
      _heartbeatTimer?.cancel();

      if (_device != null) {
        await _device!.disconnect();
      }

      _isConnected = false;
      _onlineController.add(false);
      _statusController.add("Disconnected");
    } catch (e) {
      debugPrint("Error disconnecting: $e");
    }
  }

  /// Scan for available devices
  Future<List<ScanResult>> scanForDevices() async {
    List<ScanResult> foundDevices = [];

    try {
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 5));

      await for (final results in FlutterBluePlus.scanResults) {
        foundDevices = results;
      }
    } catch (e) {
      debugPrint("Error scanning: $e");
    }

    return foundDevices;
  }

  /// Clean up resources
  void dispose() {
    _scanSubscription?.cancel();
    _connectionSubscription?.cancel();
    _characteristicSubscription?.cancel();
    _heartbeatTimer?.cancel();
    _dataController.close();
    _onlineController.close();
    _connectionStateController.close();
    _statusController.close();
    _device?.disconnect();
  }
}

