import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/air_quality_data.dart';
import '../services/mqtt_service.dart';
import '../services/fake_mqtt_service.dart';

/// Unified provider that supports both real hardware and test mode.
/// Toggle between modes using [setTestMode].
class AirQualityProvider with ChangeNotifier {
  MQTTService? _mqttService;
  FakeMQTTService? _fakeMqttService;
  
  AirQualityData? _currentData;
  final List<AirQualityData> _historicalData = [];
  bool _isMaskOnline = false;
  DateTime? _lastSeenTime;
  bool _isTestMode = false;
  bool _isInitialized = false;
  
  StreamSubscription? _dataSubscription;
  StreamSubscription? _onlineSubscription;

  // Getters
  AirQualityData? get currentData => _currentData;
  List<AirQualityData> get historicalData => _historicalData;
  bool get isMaskOnline => _isMaskOnline;
  DateTime? get lastSeenTime => _lastSeenTime;
  bool get isTestMode => _isTestMode;
  bool get isInitialized => _isInitialized;

  /// Initialize the provider - loads saved mode preference
  Future<void> initialize() async {
    // Load saved mode preference
    try {
      final prefs = await SharedPreferences.getInstance();
      _isTestMode = prefs.getBool('test_mode_enabled') ?? false;
    } catch (e) {
      _isTestMode = false;
    }
    
    await _connectToService();
    _isInitialized = true;
    notifyListeners();
  }

  /// Toggle between test mode and real mode
  Future<void> setTestMode(bool enabled) async {
    if (_isTestMode == enabled) return;
    
    _isTestMode = enabled;
    
    // Save preference
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('test_mode_enabled', enabled);
    } catch (e) {
      debugPrint('Could not save test mode preference: $e');
    }
    
    // Disconnect current service
    await _disconnectCurrentService();
    
    // Clear current data
    _currentData = null;
    _historicalData.clear();
    _isMaskOnline = false;
    _lastSeenTime = null;
    
    notifyListeners();
    
    // Connect to new service
    await _connectToService();
  }

  /// Connect to the appropriate service based on mode
  Future<void> _connectToService() async {
    if (_isTestMode) {
      await _connectToFakeService();
    } else {
      await _connectToRealService();
    }
  }

  /// Connect to real MQTT service
  Future<void> _connectToRealService() async {
    _mqttService = MQTTService();
    await _mqttService!.connect();
    
    _dataSubscription = _mqttService!.dataStream.listen((data) {
      _updateData(data);
    });
    
    _onlineSubscription = _mqttService!.onlineStream.listen((isOnline) {
      _isMaskOnline = isOnline;
      if (isOnline) {
        _lastSeenTime = DateTime.now();
      }
      notifyListeners();
    });
  }

  /// Connect to fake MQTT service for testing
  Future<void> _connectToFakeService() async {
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
  }

  /// Disconnect current service
  Future<void> _disconnectCurrentService() async {
    await _dataSubscription?.cancel();
    await _onlineSubscription?.cancel();
    _dataSubscription = null;
    _onlineSubscription = null;
    
    if (_mqttService != null) {
      _mqttService!.disconnect();
      _mqttService = null;
    }
    
    if (_fakeMqttService != null) {
      _fakeMqttService!.disconnect();
      _fakeMqttService = null;
    }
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
    if (!_isTestMode || _fakeMqttService == null) {
      debugPrint('Cannot run test scenario: not in test mode');
      return;
    }
    await _fakeMqttService!.generateTestScenario(scenario);
  }

  /// Get the raw MQTT message format (for debugging)
  String? getRawMessage() {
    if (!_isTestMode || _fakeMqttService == null) return null;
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
