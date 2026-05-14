import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Large ticking clock for kiosk header (updates every second).
class FieldSignInLiveClock extends StatefulWidget {
  const FieldSignInLiveClock({super.key, this.color = Colors.white});

  final Color color;

  @override
  State<FieldSignInLiveClock> createState() => _FieldSignInLiveClockState();
}

class _FieldSignInLiveClockState extends State<FieldSignInLiveClock> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    final timeStr = DateFormat('h:mm:ss a').format(n);
    final tz = n.timeZoneName;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'CURRENT TIME',
          style: TextStyle(
            color: widget.color.withValues(alpha: 0.75),
            fontSize: 10,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          timeStr,
          style: TextStyle(
            color: widget.color,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            height: 1.1,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          tz,
          style: TextStyle(
            color: widget.color.withValues(alpha: 0.82),
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
