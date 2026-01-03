import 'dart:async';
import 'dart:math';
import '../models/air_quality_data.dart';

/// A fake MQTT service that simulates hardware connection data for testing.
/// This service generates realistic air quality readings without requiring
/// actual hardware connected via MQTT.
class FakeMQTTService {
  final StreamController<AirQualityData> _dataController =
      StreamController<AirQualityData>.broadcast();
  final StreamController<bool> _onlineController =
      StreamController<bool>.broadcast();

  Timer? _dataGeneratorTimer;
  Timer? _onlineStatusTimer;
  final Random _random = Random();

  bool _isConnected = false;
  int _currentPollutionLevel = 30; // Starting baseline level
  int _trend = 1; // 1 = increasing, -1 = decreasing

  Stream<AirQualityData> get dataStream => _dataController.stream;
  Stream<bool> get onlineStream => _onlineController.stream;
  bool get isOnline => _isConnected;

  /// Configuration for data generation
  static const int minPollutionLevel = 5;
  static const int maxPollutionLevel = 100;
  static const int normalThreshold = 50;
  static const int moderateThreshold = 80;
  static const Duration dataInterval = Duration(seconds: 2);

  /// Simulates connecting to the MQTT broker
  Future<void> connect() async {
    print('FakeMQTTService: Simulating connection...');

    // Simulate connection delay
    await Future.delayed(const Duration(milliseconds: 800));

    _isConnected = true;
    _onlineController.add(true);
    print('FakeMQTTService: Connected (simulated)');

    // Start generating fake data
    _startDataGeneration();

    // Start heartbeat timer (for online status simulation)
    _startOnlineStatusSimulation();
  }

  /// Starts generating fake air quality data at regular intervals
  void _startDataGeneration() {
    _dataGeneratorTimer?.cancel();
    _dataGeneratorTimer = Timer.periodic(dataInterval, (timer) {
      if (_isConnected) {
        final airQualityData = _generateFakeData();
        _dataController.add(airQualityData);
        print(
            'FakeMQTTService: Generated data - Level: ${airQualityData.pollutionLevel}%, Status: ${airQualityData.status}');
      }
    });
  }

  /// Simulates occasional connection drops for realistic testing
  void _startOnlineStatusSimulation() {
    _onlineStatusTimer?.cancel();
    _onlineStatusTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      // 5% chance of simulating a brief connection drop
      if (_random.nextDouble() < 0.05) {
        _simulateConnectionDrop();
      }
    });
  }

  /// Simulates a brief connection drop
  void _simulateConnectionDrop() async {
    print('FakeMQTTService: Simulating connection drop...');
    _isConnected = false;
    _onlineController.add(false);

    // Reconnect after 3-5 seconds
    await Future.delayed(Duration(seconds: 3 + _random.nextInt(3)));

    _isConnected = true;
    _onlineController.add(true);
    print('FakeMQTTService: Reconnected');
  }

  /// Generates realistic fake air quality data with gradual changes
  AirQualityData _generateFakeData() {
    // Add some randomness but maintain realistic gradual changes
    int change = _random.nextInt(8) - 3; // -3 to +4 range

    // Occasionally reverse the trend for more realistic data
    if (_random.nextDouble() < 0.15) {
      _trend *= -1;
    }

    // Apply trend influence
    change += _trend * 2;

    // Update pollution level
    _currentPollutionLevel += change;

    // Clamp to valid range
    _currentPollutionLevel =
        _currentPollutionLevel.clamp(minPollutionLevel, maxPollutionLevel);

    // Determine status based on thresholds (matching hardware logic)
    String status;
    if (_currentPollutionLevel <= normalThreshold) {
      status = 'Normal';
    } else if (_currentPollutionLevel <= moderateThreshold) {
      status = 'Moderate';
    } else {
      status = 'Abnormal';
    }

    return AirQualityData(
      pollutionLevel: _currentPollutionLevel,
      status: status,
      timestamp: DateTime.now(),
    );
  }

  /// Generates a specific scenario for testing purposes
  Future<void> generateTestScenario(TestScenario scenario) async {
    switch (scenario) {
      case TestScenario.normalAir:
        _currentPollutionLevel = 25 + _random.nextInt(20);
        _trend = -1;
        break;
      case TestScenario.moderatePollution:
        _currentPollutionLevel = 55 + _random.nextInt(20);
        _trend = 0;
        break;
      case TestScenario.highPollution:
        _currentPollutionLevel = 85 + _random.nextInt(15);
        _trend = 1;
        break;
      case TestScenario.risingPollution:
        _currentPollutionLevel = 20;
        _trend = 1;
        break;
      case TestScenario.fallingPollution:
        _currentPollutionLevel = 90;
        _trend = -1;
        break;
      case TestScenario.spikeEvent:
        _simulateSpikeEvent();
        return;
    }

    // Generate immediate data point
    final data = _generateFakeData();
    _dataController.add(data);
  }

  /// Simulates a sudden pollution spike (e.g., someone smoking nearby)
  void _simulateSpikeEvent() async {
    print('FakeMQTTService: Simulating pollution spike event...');

    // Rapid increase
    for (int i = 0; i < 5; i++) {
      _currentPollutionLevel =
          (_currentPollutionLevel + 15).clamp(0, maxPollutionLevel);
      _dataController.add(_generateFakeData());
      await Future.delayed(const Duration(milliseconds: 500));
    }

    // Gradual decrease
    _trend = -1;
  }

  /// Gets the raw MQTT-formatted message (for debugging/testing)
  String getRawMessage() {
    String status;
    if (_currentPollutionLevel <= normalThreshold) {
      status = 'Normal';
    } else if (_currentPollutionLevel <= moderateThreshold) {
      status = 'Moderate';
    } else {
      status = 'Abnormal';
    }
    return 'AIR POLLUTION LEVEL: $_currentPollutionLevel% ($status)';
  }

  /// Disconnects the fake MQTT service
  void disconnect() {
    print('FakeMQTTService: Disconnecting...');
    _dataGeneratorTimer?.cancel();
    _onlineStatusTimer?.cancel();
    _isConnected = false;
    _onlineController.add(false);
    _dataController.close();
    _onlineController.close();
  }

  /// Returns a list of sample data points for history testing
  List<AirQualityData> generateHistoryData({int count = 24}) {
    final List<AirQualityData> history = [];
    int level = 30;
    int trend = 1;

    for (int i = 0; i < count; i++) {
      // Simulate hourly data
      final hoursAgo = count - i;
      final timestamp = DateTime.now().subtract(Duration(hours: hoursAgo));

      // Generate realistic variations
      int change = _random.nextInt(10) - 4;
      if (_random.nextDouble() < 0.2) trend *= -1;
      change += trend * 3;
      level = (level + change).clamp(minPollutionLevel, maxPollutionLevel);

      String status;
      if (level <= normalThreshold) {
        status = 'Normal';
      } else if (level <= moderateThreshold) {
        status = 'Moderate';
      } else {
        status = 'Abnormal';
      }

      history.add(AirQualityData(
        pollutionLevel: level,
        status: status,
        timestamp: timestamp,
      ));
    }

    return history;
  }
}

/// Test scenarios for generating specific conditions
enum TestScenario {
  /// Normal air quality (0-50%)
  normalAir,

  /// Moderate pollution (51-80%)
  moderatePollution,

  /// High/abnormal pollution (81-100%)
  highPollution,

  /// Pollution gradually rising from low to high
  risingPollution,

  /// Pollution gradually falling from high to low
  fallingPollution,

  /// Sudden spike in pollution (simulates event)
  spikeEvent,
}
