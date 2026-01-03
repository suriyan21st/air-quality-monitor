import 'package:flutter/material.dart';
import '../providers/test_air_quality_provider.dart';
import '../services/fake_mqtt_service.dart';

/// A demo screen for testing the fake hardware connection.
/// Use this screen during development to test the app without physical hardware.
class FakeDataTestScreen extends StatefulWidget {
  const FakeDataTestScreen({super.key});

  @override
  State<FakeDataTestScreen> createState() => _FakeDataTestScreenState();
}

class _FakeDataTestScreenState extends State<FakeDataTestScreen> {
  late TestAirQualityProvider _testProvider;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _initializeProvider();
  }

  Future<void> _initializeProvider() async {
    _testProvider = TestAirQualityProvider();
    _testProvider.addListener(_onDataChanged);
    await _testProvider.initializeWithHistory(hoursOfHistory: 24);
    setState(() => _isInitialized = true);
  }

  void _onDataChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _testProvider.removeListener(_onDataChanged);
    _testProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Fake Data Test'),
          backgroundColor: Colors.deepPurple,
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Initializing fake hardware connection...'),
            ],
          ),
        ),
      );
    }

    final currentData = _testProvider.currentData;
    final isOnline = _testProvider.isMaskOnline;

    return Scaffold(
      appBar: AppBar(
        title: const Text('🧪 Fake Data Test'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                Icon(
                  isOnline ? Icons.wifi : Icons.wifi_off,
                  color: isOnline ? Colors.greenAccent : Colors.red,
                ),
                const SizedBox(width: 4),
                Text(
                  isOnline ? 'Online' : 'Offline',
                  style: TextStyle(
                    color: isOnline ? Colors.greenAccent : Colors.red,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Current Reading Card
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text(
                      'Current Reading',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '${currentData?.pollutionLevel ?? 0}%',
                      style: TextStyle(
                        fontSize: 64,
                        fontWeight: FontWeight.bold,
                        color: currentData?.getStatusColor() ?? Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: currentData?.getStatusColor().withValues(alpha: 0.2) ??
                            Colors.grey.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        currentData?.status ?? 'Unknown',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: currentData?.getStatusColor() ?? Colors.grey,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Last update: ${_formatTime(currentData?.timestamp)}',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Raw Message Display
            Card(
              color: Colors.grey[900],
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '📡 Raw MQTT Message:',
                      style: TextStyle(
                        color: Colors.greenAccent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _testProvider.getCurrentRawMessage(),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        color: Colors.white,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Test Scenarios
            const Text(
              'Test Scenarios',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildScenarioButton(
                  'Normal Air',
                  TestScenario.normalAir,
                  Colors.green,
                ),
                _buildScenarioButton(
                  'Moderate',
                  TestScenario.moderatePollution,
                  Colors.orange,
                ),
                _buildScenarioButton(
                  'High Pollution',
                  TestScenario.highPollution,
                  Colors.red,
                ),
                _buildScenarioButton(
                  'Rising',
                  TestScenario.risingPollution,
                  Colors.deepOrange,
                ),
                _buildScenarioButton(
                  'Falling',
                  TestScenario.fallingPollution,
                  Colors.teal,
                ),
                _buildScenarioButton(
                  '⚡ Spike Event',
                  TestScenario.spikeEvent,
                  Colors.purple,
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Historical Data
            const Text(
              'Recent History',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Container(
                height: 200,
                padding: const EdgeInsets.all(8),
                child: _buildHistoryList(),
              ),
            ),

            const SizedBox(height: 24),

            // Stats
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '📊 Session Statistics',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildStatRow('Data points collected',
                        '${_testProvider.historicalData.length}'),
                    _buildStatRow('Connection status',
                        _testProvider.isMaskOnline ? 'Connected' : 'Disconnected'),
                    _buildStatRow('Last seen',
                        _formatTime(_testProvider.lastSeenTime)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScenarioButton(
    String label,
    TestScenario scenario,
    Color color,
  ) {
    return ElevatedButton(
      onPressed: () => _testProvider.runTestScenario(scenario),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
      ),
      child: Text(label),
    );
  }

  Widget _buildHistoryList() {
    final history = _testProvider.historicalData.reversed.take(20).toList();
    
    if (history.isEmpty) {
      return const Center(
        child: Text('No data yet...'),
      );
    }

    return ListView.builder(
      itemCount: history.length,
      itemBuilder: (context, index) {
        final data = history[index];
        return ListTile(
          dense: true,
          leading: CircleAvatar(
            radius: 12,
            backgroundColor: data.getStatusColor(),
            child: Text(
              '${data.pollutionLevel}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Text(
            '${data.pollutionLevel}% - ${data.status}',
            style: const TextStyle(fontSize: 14),
          ),
          trailing: Text(
            _formatTime(data.timestamp),
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 12,
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime? time) {
    if (time == null) return 'N/A';
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:${time.second.toString().padLeft(2, '0')}';
  }
}
