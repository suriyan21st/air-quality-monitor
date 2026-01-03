import 'package:flutter/material.dart';

class AirQualityData {
  final int pollutionLevel;
  final String status;
  final DateTime timestamp;

  AirQualityData({
    required this.pollutionLevel,
    required this.status,
    required this.timestamp,
  });

  factory AirQualityData.fromMessage(String message) {
    // Parse "AIR POLLUTION LEVEL: XX% (Status)"
    final RegExp regex = RegExp(r'AIR POLLUTION LEVEL: (\d+)% \((\w+)\)');
    final match = regex.firstMatch(message);
    
    if (match != null) {
      return AirQualityData(
        pollutionLevel: int.parse(match.group(1)!),
        status: match.group(2)!,
        timestamp: DateTime.now(),
      );
    }
    
    return AirQualityData(
      pollutionLevel: 0,
      status: 'Unknown',
      timestamp: DateTime.now(),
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
}