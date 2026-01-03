import 'package:flutter/material.dart';

class AirQualityData {
  final int pollutionLevel; // Percentage (0-100)
  final int rawSensorValue; // Raw analog reading (0-4095 for ESP32, 0-1023 for ESP8266)
  final String status;
  final DateTime timestamp;

  // ADC max values for different microcontrollers
  static const int esp32AdcMax = 4095;  // 12-bit ADC
  static const int esp8266AdcMax = 1023; // 10-bit ADC

  AirQualityData({
    required this.pollutionLevel,
    required this.status,
    required this.timestamp,
    int? rawSensorValue,
  }) : rawSensorValue = rawSensorValue ?? 
       (pollutionLevel * esp32AdcMax ~/ 100); // Compute raw value from percentage if not provided

  factory AirQualityData.fromMessage(String message, {int adcMax = esp32AdcMax}) {
    // Parse "AIR POLLUTION LEVEL: XX% (Status)"
    final RegExp regex = RegExp(r'AIR POLLUTION LEVEL: (\d+)% \((\w+)\)');
    final match = regex.firstMatch(message);
    
    if (match != null) {
      final percentage = int.parse(match.group(1)!);
      return AirQualityData(
        pollutionLevel: percentage,
        status: match.group(2)!,
        timestamp: DateTime.now(),
        rawSensorValue: percentage * adcMax ~/ 100, // Compute raw value from percentage
      );
    }
    
    return AirQualityData(
      pollutionLevel: 0,
      status: 'Unknown',
      timestamp: DateTime.now(),
      rawSensorValue: 0,
    );
  }

  /// Creates data with explicit raw sensor value
  factory AirQualityData.withRawValue({
    required int rawValue,
    required int adcMax,
    required DateTime timestamp,
  }) {
    final percentage = (rawValue * 100 / adcMax).round().clamp(0, 100);
    String status;
    if (percentage <= 50) {
      status = 'Normal';
    } else if (percentage <= 80) {
      status = 'Moderate';
    } else {
      status = 'Abnormal';
    }
    
    return AirQualityData(
      pollutionLevel: percentage,
      status: status,
      timestamp: timestamp,
      rawSensorValue: rawValue,
    );
  }

  Color getStatusColor() {
    switch (status.toLowerCase()) {
      case 'normal':
        return Colors.green;
      case 'moderate':
        return Colors.orange;
      case 'abnormal':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  /// Get formatted raw value string
  String get rawValueDisplay => '$rawSensorValue / ${esp32AdcMax}';
}
