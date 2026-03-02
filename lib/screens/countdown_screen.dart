import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CountdownScreen extends StatefulWidget {
  final DateTime arrivalTime;
  final String routeLetter;
  final String stationName;

  const CountdownScreen({
    super.key,
    required this.arrivalTime,
    required this.routeLetter,
    required this.stationName,
  });

  @override
  State<CountdownScreen> createState() => _CountdownScreenState();
}

class _CountdownScreenState extends State<CountdownScreen>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  Duration _remaining = Duration.zero;
  bool _hapticAt2min = false;
  bool _hapticAt1min = false;
  late AnimationController _pulseController;
  late Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _pulse = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final remaining = widget.arrivalTime.difference(DateTime.now());
    final secs = remaining.inSeconds;

    if (secs <= 120 && !_hapticAt2min) {
      _hapticAt2min = true;
      HapticFeedback.heavyImpact();
    }
    if (secs <= 60 && !_hapticAt1min) {
      _hapticAt1min = true;
      HapticFeedback.heavyImpact();
    }

    setState(() {
      _remaining = remaining.isNegative ? Duration.zero : remaining;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final secs = _remaining.inSeconds;
    final isUrgent = secs <= 60;
    final isArrived = secs <= 0;

    final bgColor = isUrgent
        ? const Color(0xFF3A0000)
        : const Color(0xFF1C1C1E);
    final accentColor = isUrgent ? Colors.red : const Color(0xFFFCCC0A);

    final minutes = _remaining.inMinutes;
    final seconds = _remaining.inSeconds % 60;
    final display = isArrived
        ? 'Arriving Now'
        : '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(LucideIcons.arrowLeft, color: accentColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          '${widget.routeLetter} Train',
          style: TextStyle(
              color: accentColor, fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Route badge
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                  color: accentColor, shape: BoxShape.circle),
              child: Center(
                child: Text(
                  widget.routeLetter,
                  style: TextStyle(
                      color: isUrgent ? Colors.white : Colors.black,
                      fontSize: 40,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Countdown display
            ScaleTransition(
              scale: isUrgent ? _pulse : const AlwaysStoppedAnimation(1.0),
              child: Text(
                display,
                style: TextStyle(
                  color: accentColor,
                  fontSize: isArrived ? 40 : 72,
                  fontWeight: FontWeight.bold,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 16),

            Text(
              widget.stationName,
              style: const TextStyle(color: Colors.grey, fontSize: 16),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isArrived
                  ? 'Board now!'
                  : isUrgent
                      ? 'Hurry!'
                      : 'until arrival',
              style: TextStyle(
                color: isUrgent ? Colors.red.shade300 : Colors.grey,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
