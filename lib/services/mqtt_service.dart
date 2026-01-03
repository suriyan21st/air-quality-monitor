import 'dart:async';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/air_quality_data.dart';

class MQTTService {
  MqttServerClient? _client;
  final String _host = 'broker.hivemq.com';  // HiveMQ MQTT broker
  final String _topic = 'AIR_SENSOR_DATA_SURIYAN';
  late String _identifier; // Will be set to unique device ID
  final StreamController<AirQualityData> _dataController = StreamController<AirQualityData>.broadcast();
  final StreamController<bool> _onlineController = StreamController<bool>.broadcast();
  DateTime? _lastMessageTime;
  Timer? _heartbeatTimer;
  
  // Consider device offline if no message received in 30 seconds
  static const Duration offlineThreshold = Duration(seconds: 30);

  Stream<AirQualityData> get dataStream => _dataController.stream;
  Stream<bool> get onlineStream => _onlineController.stream;
  bool get isOnline => _lastMessageTime != null && 
      DateTime.now().difference(_lastMessageTime!) < offlineThreshold;

  void _startHeartbeatTimer() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      final bool currentlyOnline = isOnline;
      _onlineController.add(currentlyOnline);
    });
  }

  Future<void> connect() async {
    // Generate or retrieve a unique client ID
    try {
      final prefs = await SharedPreferences.getInstance();
      String? savedId = prefs.getString('mqtt_client_id');
      if (savedId == null) {
        // Generate new unique ID combining UUID and timestamp
        final uuid = Uuid();
        savedId = 'flutter_air_monitor_${uuid.v4()}_${DateTime.now().millisecondsSinceEpoch}';
        await prefs.setString('mqtt_client_id', savedId);
      }
      _identifier = savedId;
    } catch (e) {
      // Fallback: generate a temporary unique ID
      _identifier = 'flutter_air_monitor_${DateTime.now().millisecondsSinceEpoch}';
    }
    
    print('MQTT Client ID: $_identifier');
    _client = MqttServerClient(_host, _identifier);
    _client!.logging(on: true);
    _client!.keepAlivePeriod = 60;
    _client!.onConnected = _onConnected;
    _client!.onDisconnected = _onDisconnected;
    _client!.onSubscribed = _onSubscribed;

    try {
      await _client!.connect();
    } catch (e) {
      print('Exception: $e');
      _client!.disconnect();
      return;
    }

    _client!.updates!.listen((List<MqttReceivedMessage<MqttMessage>> c) {
      final MqttPublishMessage message = c[0].payload as MqttPublishMessage;
      final String payload = MqttPublishPayload.bytesToStringAsString(message.payload.message);
      
      try {
        final airQualityData = AirQualityData.fromMessage(payload);
        _dataController.add(airQualityData);
        
        // Update last message time and online status
        _lastMessageTime = DateTime.now();
        _onlineController.add(true);
      } catch (e) {
        print('Error parsing payload: $e');
      }
    });

    // Subscribe to the ESP8266 topic
    _client!.subscribe(_topic, MqttQos.atMostOnce);
  }

  void _onConnected() {
    print('Connected to MQTT Broker at $_host');
    _startHeartbeatTimer();
  }

  void _onDisconnected() {
    print('Disconnected from MQTT Broker');
    _heartbeatTimer?.cancel();
    _onlineController.add(false);
  }

  void _onSubscribed(String topic) {
    print('Subscribed to topic: $topic');
  }

  void disconnect() {
    _heartbeatTimer?.cancel();
    _onlineController.add(false);
    _client?.disconnect();
    _dataController.close();
    _onlineController.close();
  }
}