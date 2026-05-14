import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme/app_theme.dart';

/// Live date + time, refreshed each second. [compact] uses a single line for narrow bars.
class LiveClock extends StatefulWidget {
  const LiveClock({super.key, this.compact = false});

  final bool compact;

  @override
  State<LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<LiveClock> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.compact) {
      final line = DateFormat('MMM d · h:mm a').format(_now);
      return Text(
        line,
        textAlign: TextAlign.end,
        style: const TextStyle(
          color: AppColors.textOnNavy,
          fontWeight: FontWeight.w600,
          fontSize: 11.5,
          height: 1.1,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      );
    }
    final time = DateFormat('h:mm:ss a').format(_now);
    final date = DateFormat('EEE, MMM d, yyyy').format(_now);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          time,
          style: const TextStyle(
            color: AppColors.textOnNavy,
            fontWeight: FontWeight.w600,
            fontSize: 13,
            height: 1.1,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          date,
          style: TextStyle(
            color: AppColors.textOnNavy.withValues(alpha: 0.75),
            fontSize: 11,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}
