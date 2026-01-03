import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../providers/air_quality_provider.dart';
import '../models/air_quality_data.dart';
import '../services/fake_mqtt_service.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  String _formatLastSeen(DateTime lastSeen) {
    final now = DateTime.now();
    final difference = now.difference(lastSeen);

    if (difference.inSeconds < 60) {
      return 'just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }

  IconData _getModeIcon(ConnectionMode mode) {
    switch (mode) {
      case ConnectionMode.mqtt:
        return Icons.wifi;
      case ConnectionMode.bluetooth:
        return Icons.bluetooth;
      case ConnectionMode.test:
        return Icons.science;
    }
  }

  Color _getModeColor(ConnectionMode mode) {
    switch (mode) {
      case ConnectionMode.mqtt:
        return Colors.blue;
      case ConnectionMode.bluetooth:
        return Colors.indigo;
      case ConnectionMode.test:
        return Colors.orange;
    }
  }

  String _getModeName(ConnectionMode mode) {
    switch (mode) {
      case ConnectionMode.mqtt:
        return 'MQTT';
      case ConnectionMode.bluetooth:
        return 'BLE';
      case ConnectionMode.test:
        return 'TEST';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Consumer<AirQualityProvider>(
          builder: (context, provider, _) {
            return Row(
              children: [
                const Text('Air Quality'),
                SizedBox(width: 8.w),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                  decoration: BoxDecoration(
                    color: _getModeColor(provider.connectionMode),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Text(
                    _getModeName(provider.connectionMode),
                    style: TextStyle(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          // Status message indicator
          Consumer<AirQualityProvider>(
            builder: (context, provider, _) {
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: 8.w),
                child: Center(
                  child: Container(
                    constraints: BoxConstraints(maxWidth: 120.w),
                    child: Text(
                      provider.statusMessage,
                      style: TextStyle(
                        fontSize: 9.sp,
                        color: Colors.grey[700],
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              );
            },
          ),
          // Connection Mode Selector
          Consumer<AirQualityProvider>(
            builder: (context, provider, _) {
              return PopupMenuButton<ConnectionMode>(
                icon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _getModeIcon(provider.connectionMode),
                      size: 20.sp,
                      color: _getModeColor(provider.connectionMode),
                    ),
                    SizedBox(width: 4.w),
                    Icon(
                      Icons.arrow_drop_down,
                      size: 16.sp,
                    ),
                  ],
                ),
                tooltip: 'Connection Mode',
                onSelected: (ConnectionMode mode) {
                  provider.setConnectionMode(mode);
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<ConnectionMode>>[
                  PopupMenuItem<ConnectionMode>(
                    value: ConnectionMode.mqtt,
                    child: ListTile(
                      leading: Icon(Icons.wifi, color: Colors.blue),
                      title: const Text('MQTT (WiFi)'),
                      subtitle: const Text('ESP8266/ESP32 via WiFi'),
                      selected: provider.connectionMode == ConnectionMode.mqtt,
                    ),
                  ),
                  PopupMenuItem<ConnectionMode>(
                    value: ConnectionMode.bluetooth,
                    child: ListTile(
                      leading: Icon(Icons.bluetooth, color: Colors.indigo),
                      title: const Text('Bluetooth'),
                      subtitle: const Text('ESP32 via BLE'),
                      selected: provider.connectionMode == ConnectionMode.bluetooth,
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem<ConnectionMode>(
                    value: ConnectionMode.test,
                    child: ListTile(
                      leading: Icon(Icons.science, color: Colors.orange),
                      title: const Text('Test Mode'),
                      subtitle: const Text('Simulated data'),
                      selected: provider.connectionMode == ConnectionMode.test,
                    ),
                  ),
                ],
              );
            },
          ),
          // Reconnect button
          Consumer<AirQualityProvider>(
            builder: (context, provider, _) {
              return IconButton(
                icon: Icon(Icons.refresh, size: 20.sp),
                onPressed: () => provider.reconnect(),
                tooltip: 'Reconnect',
              );
            },
          ),
        ],
      ),
      body: Consumer<AirQualityProvider>(
        builder: (context, provider, child) {
          final currentData = provider.currentData;
          if (currentData == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(),
                  SizedBox(height: 16.h),
                  Text(
                    provider.isTestMode 
                      ? 'Initializing test data...'
                      : 'Waiting for sensor data...',
                    style: TextStyle(fontSize: 14.sp, color: Colors.grey[600]),
                  ),
                ],
              ),
            );
          }

          return SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.all(16.r),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Test mode controls (only shown in test mode)
                  if (provider.isTestMode) ...[
                    _buildTestModeControls(context, provider),
                    SizedBox(height: 16.h),
                  ],
                  
                  // Mask online status
                  Container(
                    padding: EdgeInsets.all(12.r),
                    decoration: BoxDecoration(
                      color: provider.isMaskOnline ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(
                        color: provider.isMaskOnline ? Colors.green : Colors.red,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          provider.isMaskOnline ? Icons.check_circle : Icons.error_outline,
                          color: provider.isMaskOnline ? Colors.green : Colors.red,
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    provider.isMaskOnline 
                                      ? (provider.isTestMode ? 'Simulated Mask Online' : 'Mask Online')
                                      : (provider.isTestMode ? 'Simulated Mask Offline' : 'Mask Offline'),
                                    style: TextStyle(
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.bold,
                                      color: provider.isMaskOnline ? Colors.green : Colors.red,
                                    ),
                                  ),
                                  if (provider.isTestMode) ...[
                                    SizedBox(width: 8.w),
                                    Icon(
                                      Icons.science,
                                      size: 14.sp,
                                      color: Colors.orange,
                                    ),
                                  ],
                                ],
                              ),
                              if (provider.lastSeenTime != null) ...[
                                SizedBox(height: 4.h),
                                Text(
                                  'Last seen: ${_formatLastSeen(provider.lastSeenTime!)}',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),
                  _buildCurrentStatus(currentData),
                  SizedBox(height: 20.h),
                  _buildDetailedReadings(currentData),
                  SizedBox(height: 20.h),
                  _buildHistoricalChart(provider.historicalData),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTestModeControls(BuildContext context, AirQualityProvider provider) {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.orange),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.science, color: Colors.orange, size: 20.sp),
              SizedBox(width: 8.w),
              Text(
                'Test Mode Controls',
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange[800],
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              _buildScenarioChip(context, provider, 'Normal', TestScenario.normalAir, Colors.green),
              _buildScenarioChip(context, provider, 'Moderate', TestScenario.moderatePollution, Colors.orange),
              _buildScenarioChip(context, provider, 'High', TestScenario.highPollution, Colors.red),
              _buildScenarioChip(context, provider, '📈 Rising', TestScenario.risingPollution, Colors.deepOrange),
              _buildScenarioChip(context, provider, '📉 Falling', TestScenario.fallingPollution, Colors.teal),
              _buildScenarioChip(context, provider, '⚡ Spike', TestScenario.spikeEvent, Colors.purple),
            ],
          ),
          if (provider.getRawMessage() != null) ...[
            SizedBox(height: 12.h),
            Container(
              padding: EdgeInsets.all(8.r),
              decoration: BoxDecoration(
                color: Colors.grey[900],
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Row(
                children: [
                  Icon(Icons.terminal, color: Colors.greenAccent, size: 14.sp),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      provider.getRawMessage() ?? '',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10.sp,
                        color: Colors.greenAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildScenarioChip(
    BuildContext context,
    AirQualityProvider provider,
    String label,
    TestScenario scenario,
    Color color,
  ) {
    return ActionChip(
      label: Text(
        label,
        style: TextStyle(fontSize: 11.sp, color: Colors.white),
      ),
      backgroundColor: color,
      onPressed: () => provider.runTestScenario(scenario),
    );
  }


  Widget _buildCurrentStatus(AirQualityData data) {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: data.getStatusColor().withOpacity(0.1),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: data.getStatusColor()),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Current Air Quality',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            data.status,
            style: TextStyle(
              fontSize: 24.sp,
              fontWeight: FontWeight.bold,
              color: data.getStatusColor(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailedReadings(AirQualityData data) {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 5,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildReadingCard('Air Pollution Level', '${data.pollutionLevel}%'),
          SizedBox(height: 16.h),
          _buildReadingCard('Status', data.status),
        ],
      ),
    );
  }

  Widget _buildReadingCard(String title, String value) {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 5,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[600],
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            value,
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoricalChart(List<AirQualityData> historicalData) {
    if (historicalData.isEmpty) {
      return Container(
        height: 200.h,
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12.r),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              spreadRadius: 1,
              blurRadius: 5,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: Text(
            'Waiting for data...',
            style: TextStyle(
              fontSize: 16.sp,
              color: Colors.grey,
            ),
          ),
        ),
      );
    }

    return Container(
      height: 200.h,
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 5,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: LineChart(
        LineChartData(
          gridData: FlGridData(show: true),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: 20,
                getTitlesWidget: (value, meta) {
                  return Text('${value.toInt()}%');
                },
              ),
            ),
            topTitles: AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
          ),
          borderData: FlBorderData(show: true),
          minY: 0,
          maxY: 100,
          lineBarsData: [
            LineChartBarData(
              spots: _getChartData(historicalData),
              isCurved: true,
              color: Colors.blue,
              dotData: FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                color: Colors.blue.withOpacity(0.2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<FlSpot> _getChartData(List<AirQualityData> historicalData) {
    return historicalData.asMap().entries.map((entry) {
      return FlSpot(entry.key.toDouble(), entry.value.pollutionLevel.toDouble());
    }).toList();
  }
}