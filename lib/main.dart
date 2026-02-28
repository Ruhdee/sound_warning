import 'dart:async';
import 'package:flutter/material.dart';
import 'package:noise_meter/noise_meter.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sound Warning',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const SoundWarningScreen(),
    );
  }
}

class SoundWarningScreen extends StatefulWidget {
  const SoundWarningScreen({super.key});

  @override
  State<SoundWarningScreen> createState() => _SoundWarningScreenState();
}

class _SoundWarningScreenState extends State<SoundWarningScreen> {
  // Sound monitoring
  NoiseMeter? _noiseMeter;
  StreamSubscription<NoiseReading>? _noiseSubscription;
  double _currentDecibels = 0.0;
  bool _isMonitoring = false;
  String _statusMessage = 'Initializing...';

  // Threshold configuration
  double _thresholdDecibels = 70.0;

  // Flashing animation
  bool _isFlashing = false;
  bool _isRed = true;
  Timer? _flashTimer;
  Timer? _flashDurationTimer;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    // Enable wake lock to prevent screen sleep
    await WakelockPlus.enable();

    // Load saved threshold from local storage
    await _loadThreshold();

    // Request microphone permission
    await _requestPermission();
  }

  Future<void> _loadThreshold() async {
    final prefs = await SharedPreferences.getInstance();
    final savedThreshold = prefs.getDouble('threshold_decibels');
    if (savedThreshold != null) {
      setState(() {
        _thresholdDecibels = savedThreshold;
      });
    }
  }

  Future<void> _saveThreshold(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('threshold_decibels', value);
  }

  Future<void> _requestPermission() async {
    final status = await Permission.microphone.request();

    if (status.isGranted) {
      setState(() {
        _statusMessage = 'Permission granted. Starting monitoring...';
      });
      _startMonitoring();
    } else if (status.isDenied) {
      setState(() {
        _statusMessage = 'Microphone permission denied. Please grant permission in settings.';
      });
    } else if (status.isPermanentlyDenied) {
      setState(() {
        _statusMessage = 'Microphone permission permanently denied. Please enable in settings.';
      });
      openAppSettings();
    }
  }

  void _startMonitoring() {
    try {
      _noiseMeter = NoiseMeter();
      _noiseSubscription = _noiseMeter!.noise.listen(
        (NoiseReading reading) {
          setState(() {
            _currentDecibels = reading.meanDecibel;
            _isMonitoring = true;
            _statusMessage = 'Monitoring active';
          });

          // Check if sound exceeds threshold
          if (_currentDecibels > _thresholdDecibels && !_isFlashing) {
            _startFlashing();
          }
        },
        onError: (error) {
          setState(() {
            _statusMessage = 'Error: $error';
            _isMonitoring = false;
          });
        },
      );
    } catch (e) {
      setState(() {
        _statusMessage = 'Failed to start monitoring: $e';
      });
    }
  }

  void _startFlashing() {
    setState(() {
      _isFlashing = true;
      _isRed = true;
    });

    // Alternate colors every 250ms (faster blinking)
    _flashTimer = Timer.periodic(const Duration(milliseconds: 250), (timer) {
      setState(() {
        _isRed = !_isRed;
      });
    });

    // Stop flashing after 5 seconds
    _flashDurationTimer = Timer(const Duration(seconds: 5), () {
      _stopFlashing();
    });
  }

  void _stopFlashing() {
    _flashTimer?.cancel();
    _flashDurationTimer?.cancel();
    setState(() {
      _isFlashing = false;
      _isRed = true;
    });
  }

  @override
  void dispose() {
    // Clean up resources
    _noiseSubscription?.cancel();
    _flashTimer?.cancel();
    _flashDurationTimer?.cancel();
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedContainer(
        duration: Duration.zero, // Stark transition, no fade
        color: _isFlashing
            ? (_isRed ? Colors.red : Colors.green)
            : Colors.black,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Title
                Text(
                  'Sound Warning',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 40),

                // Current sound level display
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: _isFlashing
                        ? Colors.white.withOpacity(0.3)
                        : Colors.black,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Current Sound Level',
                        style: TextStyle(
                          fontSize: 18,
                          color:Colors.white ,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${_currentDecibels.toStringAsFixed(1)} dB',
                        style: TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                          color: Colors.white ,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),

                // Threshold slider
                Text(
                  'Threshold: ${_thresholdDecibels.toStringAsFixed(0)} dB',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color:Colors.white ,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                SliderTheme(
                  data: SliderThemeData(
                    activeTrackColor: _isFlashing ? Colors.white : Colors.deepPurple,
                    inactiveTrackColor: _isFlashing
                        ? Colors.white.withOpacity(0.3)
                        : Colors.grey.shade300,
                    thumbColor: _isFlashing ? Colors.white : Colors.deepPurple,
                    overlayColor: _isFlashing
                        ? Colors.white.withOpacity(0.2)
                        : Colors.deepPurple.withOpacity(0.2),
                    valueIndicatorColor: _isFlashing ? Colors.white : Colors.deepPurple,
                    valueIndicatorTextStyle: TextStyle(
                      color: _isFlashing ? Colors.deepPurple : Colors.white,
                    ),
                  ),
                  child: Slider(
                    value: _thresholdDecibels,
                    min: 40,
                    max: 100,
                    divisions: 60,
                    label: _thresholdDecibels.toStringAsFixed(0),
                    onChanged: (value) {
                      setState(() {
                        _thresholdDecibels = value;
                      });
                      _saveThreshold(value); // Save to local storage
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '40 dB',
                      style: TextStyle(
                        color:Colors.white70,
                      ),
                    ),
                    Text(
                      '100 dB',
                      style: TextStyle(
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 40),

                // Status message
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _isFlashing
                        ? Colors.white.withOpacity(0.3)
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _isMonitoring
                            ? Icons.mic
                            : Icons.mic_off,
                        color: _isFlashing
                            ? Colors.white
                            : (_isMonitoring ? Colors.green : Colors.red),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _statusMessage,
                          style: TextStyle(
                            fontSize: 14,
                            color: _isFlashing ? Colors.white : Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
