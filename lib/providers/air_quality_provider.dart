import 'package:flutter/foundation.dart';
import '../models/air_quality_data.dart';
import '../services/mqtt_service.dart';

class AirQualityProvider with ChangeNotifier {
  final MQTTService _mqttService = MQTTService();
  AirQualityData? _currentData;
  final List<AirQualityData> _historicalData = [];
  bool _isMaskOnline = false;
  DateTime? _lastSeenTime;

  AirQualityData? get currentData => _currentData;
  List<AirQualityData> get historicalData => _historicalData;
  bool get isMaskOnline => _isMaskOnline;
  DateTime? get lastSeenTime => _lastSeenTime;

  Future<void> initialize() async {
    await _mqttService.connect();
    _mqttService.dataStream.listen((data) {
      _updateData(data);
    });
    _mqttService.onlineStream.listen((isOnline) {
      _isMaskOnline = isOnline;
      if (isOnline) {
        _lastSeenTime = DateTime.now();
      }
      notifyListeners();
    });
  }

  void _updateData(AirQualityData data) {
    _currentData = data;
    _historicalData.add(_currentData!);
    if (_historicalData.length > 100) {
      _historicalData.removeAt(0);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _mqttService.disconnect();
    super.dispose();
  }
}
