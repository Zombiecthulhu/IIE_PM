import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/weather.dart';

/// Horizontal hour-by-hour strip for a single forecast day.
class WeatherHourlyTimeline extends StatefulWidget {
  const WeatherHourlyTimeline({
    super.key,
    required this.hours,
    this.highlightFrom,
  });

  final List<WeatherHourForecast> hours;
  final DateTime? highlightFrom;

  @override
  State<WeatherHourlyTimeline> createState() => _WeatherHourlyTimelineState();
}

class _WeatherHourlyTimelineState extends State<WeatherHourlyTimeline> {
  static const _itemWidth = 54.0;
  static const _gap = 6.0;
  static const _itemStride = _itemWidth + _gap;
  static final _timeFmt = DateFormat.jm();

  final _scrollCtrl = ScrollController();
  bool _centered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _centerOnCurrent());
  }

  @override
  void didUpdateWidget(covariant WeatherHourlyTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hours != widget.hours ||
        oldWidget.highlightFrom != widget.highlightFrom) {
      _centered = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _centerOnCurrent());
    }
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  DateTime get _anchor => widget.highlightFrom ?? DateTime.now();

  int _currentIndex() {
    if (widget.hours.isEmpty) return 0;
    for (var i = widget.hours.length - 1; i >= 0; i--) {
      if (!widget.hours[i].time.isAfter(_anchor)) return i;
    }
    return 0;
  }

  void _centerOnCurrent() {
    if (_centered || !_scrollCtrl.hasClients || widget.hours.isEmpty) return;
    final i = _currentIndex();
    final viewport = _scrollCtrl.position.viewportDimension;
    final offset = i * _itemStride - viewport / 2 + _itemWidth / 2;
    _scrollCtrl.jumpTo(
      offset.clamp(0.0, _scrollCtrl.position.maxScrollExtent),
    );
    _centered = true;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.hours.isEmpty) {
      return const Text(
        'Hourly forecast unavailable',
        style: TextStyle(
          fontSize: 11,
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      );
    }

    final current = _currentIndex();

    return SizedBox(
      height: 108,
      child: ListView.separated(
        controller: _scrollCtrl,
        scrollDirection: Axis.horizontal,
        itemCount: widget.hours.length,
        separatorBuilder: (_, _) => const SizedBox(width: _gap),
        itemBuilder: (context, i) {
          final h = widget.hours[i];
          final isCurrent = i == current;
          final past = !h.time.isAfter(_anchor) && !isCurrent;
          final significant = h.isSignificant;
          final borderColor = isCurrent
              ? AppColors.navy
              : significant
                  ? (h.isThunderstorm
                      ? Colors.deepPurple.shade400
                      : Colors.blue.shade400)
                  : AppColors.border;
          final bg = isCurrent
              ? AppColors.navy.withValues(alpha: 0.08)
              : significant
                  ? (h.isThunderstorm
                      ? Colors.deepPurple.withValues(alpha: 0.08)
                      : Colors.blue.withValues(alpha: 0.06))
                  : AppColors.surface;

          return Opacity(
            opacity: past ? 0.45 : 1,
            child: Container(
              width: _itemWidth,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: borderColor,
                  width: isCurrent || significant ? 1.5 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _timeFmt.format(h.time),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: isCurrent
                          ? AppColors.navy
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Icon(
                    h.icon,
                    size: 20,
                    color: significant
                        ? (h.isThunderstorm
                            ? Colors.deepPurple.shade700
                            : AppColors.navy)
                        : AppColors.navy.withValues(alpha: 0.85),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${h.temperatureF.round()}°',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                  if (h.precipProbability > 0 || h.precipInches > 0.01)
                    Text(
                      h.precipProbability > 0
                          ? '${h.precipProbability}%'
                          : '${h.precipInches.toStringAsFixed(2)}″',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: significant
                            ? Colors.blue.shade700
                            : AppColors.textSecondary,
                        height: 1.1,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
