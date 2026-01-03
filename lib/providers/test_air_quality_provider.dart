import 'package:flutter/foundation.dart';
import '../models/air_quality_data.dart';
import '../services/fake_mqtt_service.dart';

/// A provider for testing the air quality monitor without real hardware.
/// This provider uses FakeMQTTService to generate simulated sensor data.
class TestAirQualityProvider with ChangeNotifier {
  final FakeMQTTService _fakeMqttService = FakeMQTTService();
  AirQualityData? _currentData;
  final List<AirQualityData> _historicalData = [];
  bool _isMaskOnline = false;
  DateTime? _lastSeenTime;

  AirQualityData? get currentData => _currentData;
  List<AirQualityData> get historicalData => _historicalData;
  bool get isMaskOnline => _isMaskOnline;
  DateTime? get lastSeenTime => _lastSeenTime;
  FakeMQTTService get fakeMqttService => _fakeMqttService;

  /// Initializes the provider with fake MQTT connection
  Future<void> initialize() async {
    await _fakeMqttService.connect();
    
    _fakeMqttService.dataStream.listen((data) {
      _updateData(data);
    });
    
    _fakeMqttService.onlineStream.listen((isOnline) {
      _isMaskOnline = isOnline;
      if (isOnline) {
        _lastSeenTime = DateTime.now();
      }
      notifyListeners();
    });
  }

  /// Initializes with preloaded historical data for immediate testing
  Future<void> initializeWithHistory({int hoursOfHistory = 24}) async {
    // Generate historical data first
    final historyData = _fakeMqttService.generateHistoryData(count: hoursOfHistory);
    _historicalData.addAll(historyData);
    _currentData = historyData.isNotEmpty ? historyData.last : null;
    
    // Then connect for live updates
    await initialize();
  }

  void _updateData(AirQualityData data) {
    _currentData = data;
    _historicalData.add(_currentData!);
    
    // Keep last 100 data points
    if (_historicalData.length > 100) {
      _historicalData.removeAt(0);
    }
    notifyListeners();
  }

  /// Trigger a specific test scenario
  Future<void> runTestScenario(TestScenario scenario) async {
    await _fakeMqttService.generateTestScenario(scenario);
  }

  /// Get the current raw MQTT message format (for debugging)
  String getCurrentRawMessage() {
    return _fakeMqttService.getRawMessage();
  }

  @override
  void dispose() {
    _fakeMqttService.disconnect();
    super.dispose();
  }
}
