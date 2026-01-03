import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/air_quality_data.dart';
import '../services/mqtt_service.dart';
import '../services/fake_mqtt_service.dart';
import '../services/bluetooth_service.dart' show BleService;

/// Connection mode for the air quality provider
enum ConnectionMode {
  mqtt,      // WiFi + MQTT (ESP8266/ESP32)
  bluetooth, // Bluetooth Low Energy (ESP32)
  test,      // Fake data for testing
}

/// Unified provider that supports MQTT, Bluetooth, and test mode.
/// Toggle between modes using [setConnectionMode].
class AirQualityProvider with ChangeNotifier {
  MQTTService? _mqttService;
  FakeMQTTService? _fakeMqttService;
  BleService? _bluetoothService;
  
  AirQualityData? _currentData;
  final List<AirQualityData> _historicalData = [];
  bool _isMaskOnline = false;
  DateTime? _lastSeenTime;
  ConnectionMode _connectionMode = ConnectionMode.mqtt;
  bool _isInitialized = false;
  String _statusMessage = '';
  
  StreamSubscription? _dataSubscription;
  StreamSubscription? _onlineSubscription;
  StreamSubscription? _statusSubscription;

  // Getters
  AirQualityData? get currentData => _currentData;
  List<AirQualityData> get historicalData => _historicalData;
  bool get isMaskOnline => _isMaskOnline;
  DateTime? get lastSeenTime => _lastSeenTime;
  ConnectionMode get connectionMode => _connectionMode;
  bool get isTestMode => _connectionMode == ConnectionMode.test;
  bool get isBluetoothMode => _connectionMode == ConnectionMode.bluetooth;
  bool get isMqttMode => _connectionMode == ConnectionMode.mqtt;
  bool get isInitialized => _isInitialized;
  String get statusMessage => _statusMessage;

  /// Initialize the provider - loads saved mode preference
  Future<void> initialize() async {
    // Load saved mode preference
    try {
      final prefs = await SharedPreferences.getInstance();
      final modeString = prefs.getString('connection_mode') ?? 'mqtt';
      _connectionMode = ConnectionMode.values.firstWhere(
        (m) => m.name == modeString,
        orElse: () => ConnectionMode.mqtt,
      );
    } catch (e) {
      _connectionMode = ConnectionMode.mqtt;
    }
    
    await _connectToService();
    _isInitialized = true;
    notifyListeners();
  }

  /// Set the connection mode
  Future<void> setConnectionMode(ConnectionMode mode) async {
    if (_connectionMode == mode) return;
    
    _connectionMode = mode;
    
    // Save preference
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('connection_mode', mode.name);
    } catch (e) {
      debugPrint('Could not save connection mode preference: $e');
    }
    
    // Disconnect current service
    await _disconnectCurrentService();
    
    // Clear current data
    _currentData = null;
    _historicalData.clear();
    _isMaskOnline = false;
    _lastSeenTime = null;
    _statusMessage = '';
    
    notifyListeners();
    
    // Connect to new service
    await _connectToService();
  }

  /// Legacy method for backward compatibility
  Future<void> setTestMode(bool enabled) async {
    await setConnectionMode(enabled ? ConnectionMode.test : ConnectionMode.mqtt);
  }

  /// Connect to the appropriate service based on mode
  Future<void> _connectToService() async {
    switch (_connectionMode) {
      case ConnectionMode.mqtt:
        await _connectToMqttService();
        break;
      case ConnectionMode.bluetooth:
        await _connectToBluetoothService();
        break;
      case ConnectionMode.test:
        await _connectToFakeService();
        break;
    }
  }

  /// Connect to real MQTT service
  Future<void> _connectToMqttService() async {
    _statusMessage = 'Connecting to MQTT broker...';
    notifyListeners();
    
    _mqttService = MQTTService();
    await _mqttService!.connect();
    
    _dataSubscription = _mqttService!.dataStream.listen((data) {
      _updateData(data);
    });
    
    _onlineSubscription = _mqttService!.onlineStream.listen((isOnline) {
      _isMaskOnline = isOnline;
      if (isOnline) {
        _lastSeenTime = DateTime.now();
        _statusMessage = 'Connected to MQTT - Receiving data';
      } else {
        _statusMessage = 'MQTT - Waiting for device data...';
      }
      notifyListeners();
    });
    
    _statusMessage = 'MQTT connected - Waiting for device data...';
    notifyListeners();
  }

  /// Connect to Bluetooth service
  Future<void> _connectToBluetoothService() async {
    _statusMessage = 'Initializing Bluetooth...';
    notifyListeners();
    
    try {
      _bluetoothService = BleService();
      await _bluetoothService!.initialize();
      
      // Listen to status messages
      _statusSubscription = _bluetoothService!.statusStream.listen((status) {
        _statusMessage = status;
        notifyListeners();
      });
      
      _dataSubscription = _bluetoothService!.dataStream.listen((data) {
        _updateData(data);
      });
      
      _onlineSubscription = _bluetoothService!.onlineStream.listen((isOnline) {
        _isMaskOnline = isOnline;
        if (isOnline) {
          _lastSeenTime = DateTime.now();
        }
        notifyListeners();
      });
      
      // Start connection
      await _bluetoothService!.connect();
    } catch (e) {
      _statusMessage = 'Bluetooth error: $e';
      notifyListeners();
      debugPrint('Bluetooth connection error: $e');
    }
  }

  /// Connect to fake MQTT service for testing
  Future<void> _connectToFakeService() async {
    _statusMessage = 'Starting test mode...';
    notifyListeners();
    
    _fakeMqttService = FakeMQTTService();
    
    // Pre-load some historical data for better testing experience
    final historyData = _fakeMqttService!.generateHistoryData(count: 24);
    _historicalData.addAll(historyData);
    if (historyData.isNotEmpty) {
      _currentData = historyData.last;
    }
    
    await _fakeMqttService!.connect();
    
    _dataSubscription = _fakeMqttService!.dataStream.listen((data) {
      _updateData(data);
    });
    
    _onlineSubscription = _fakeMqttService!.onlineStream.listen((isOnline) {
      _isMaskOnline = isOnline;
      if (isOnline) {
        _lastSeenTime = DateTime.now();
      }
      notifyListeners();
    });
    
    _statusMessage = 'Test mode active - Generating fake data';
    notifyListeners();
  }

  /// Disconnect current service
  Future<void> _disconnectCurrentService() async {
    await _dataSubscription?.cancel();
    await _onlineSubscription?.cancel();
    await _statusSubscription?.cancel();
    _dataSubscription = null;
    _onlineSubscription = null;
    _statusSubscription = null;
    
    if (_mqttService != null) {
      _mqttService!.disconnect();
      _mqttService = null;
    }
    
    if (_fakeMqttService != null) {
      _fakeMqttService!.disconnect();
      _fakeMqttService = null;
    }
    
    if (_bluetoothService != null) {
      await _bluetoothService!.disconnect();
      _bluetoothService!.dispose();
      _bluetoothService = null;
    }
  }

  /// Reconnect to the current service
  Future<void> reconnect() async {
    await _disconnectCurrentService();
    _statusMessage = 'Reconnecting...';
    notifyListeners();
    await _connectToService();
  }

  void _updateData(AirQualityData data) {
    _currentData = data;
    _historicalData.add(_currentData!);
    if (_historicalData.length > 100) {
      _historicalData.removeAt(0);
    }
    notifyListeners();
  }

  // ===== Test Mode Specific Methods =====

  /// Run a specific test scenario (only works in test mode)
  Future<void> runTestScenario(TestScenario scenario) async {
    if (_connectionMode != ConnectionMode.test || _fakeMqttService == null) {
      debugPrint('Cannot run test scenario: not in test mode');
      return;
    }
    await _fakeMqttService!.generateTestScenario(scenario);
  }

  /// Get the raw MQTT message format (for debugging)
  String? getRawMessage() {
    if (_connectionMode != ConnectionMode.test || _fakeMqttService == null) return null;
    return _fakeMqttService!.getRawMessage();
  }

  /// Available test scenarios
  List<TestScenario> get availableScenarios => TestScenario.values;

  @override
  void dispose() {
    _disconnectCurrentService();
    super.dispose();
  }
}
