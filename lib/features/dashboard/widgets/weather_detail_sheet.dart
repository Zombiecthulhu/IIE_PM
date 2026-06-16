import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/layout_breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/weather.dart';
import 'weather_alerts_banner.dart';
import 'weather_hourly_timeline.dart';

/// Expanded forecast for a single day (tap Today or a day chip).
Future<void> showWeatherDayDetail(
  BuildContext context, {
  required WeatherLocation location,
  required WeatherDayForecast day,
  WeatherForecast? live,
  required bool isToday,
  List<WeatherAlert> alerts = const [],
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final bottom = MediaQuery.viewInsetsOf(ctx).bottom;
      final maxH = MediaQuery.sizeOf(ctx).height * 0.88;
      return Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: _WeatherDayDetailSheet(
            location: location,
            day: day,
            live: live,
            isToday: isToday,
            alerts: alertsForDay(day.date, alerts),
          ),
        ),
      );
    },
  );
}

class _WeatherDayDetailSheet extends StatelessWidget {
  const _WeatherDayDetailSheet({
    required this.location,
    required this.day,
    required this.live,
    required this.isToday,
    required this.alerts,
  });

  final WeatherLocation location;
  final WeatherDayForecast day;
  final WeatherForecast? live;
  final bool isToday;
  final List<WeatherAlert> alerts;

  static final _timeFmt = DateFormat.jm();

  String _formatTime(DateTime? dt) {
    if (dt == null) return '—';
    return _timeFmt.format(dt);
  }

  String _uvLabel(double uv) {
    if (uv <= 0) return '—';
    if (uv < 3) return '${uv.round()} · Low';
    if (uv < 6) return '${uv.round()} · Moderate';
    if (uv < 8) return '${uv.round()} · High';
    if (uv < 11) return '${uv.round()} · Very high';
    return '${uv.round()} · Extreme';
  }

  @override
  Widget build(BuildContext context) {
    final pad = AppBreakpoints.pageHorizontalPadding(
      MediaQuery.sizeOf(context).width,
    );
    final icon = day.icon(isToday ? (live?.isDay ?? true) : true);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(pad, 12, pad, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 44, color: AppColors.navy),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        location.displayLabel,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        day.fullDateLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        day.description,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            if (alerts.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'Weather alerts',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 8),
              WeatherAlertsBanner(alerts: alerts),
            ],
            if (isToday && live != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.navy.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Text(
                      '${live!.temperatureF.round()}°',
                      style: const TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Feels like ${live!.apparentF.round()}°F',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Updated ${_timeFmt.format(live!.observedAt)}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Hour by hour',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 8),
            WeatherHourlyTimeline(
              hours: day.hourly,
              highlightFrom: isToday ? live?.observedAt : null,
            ),
            const SizedBox(height: 16),
            const Text(
              'Daily outlook',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 8),
            _DetailGrid(
              items: [
                _DetailItem(
                  icon: Icons.thermostat_outlined,
                  label: 'High / Low',
                  value: '${day.highF.round()}° / ${day.lowF.round()}°F',
                ),
                if (day.apparentHighF != null && day.apparentLowF != null)
                  _DetailItem(
                    icon: Icons.device_thermostat_outlined,
                    label: 'Feels like',
                    value:
                        '${day.apparentHighF!.round()}° / ${day.apparentLowF!.round()}°F',
                  ),
                if (isToday && live != null)
                  _DetailItem(
                    icon: Icons.water_drop_outlined,
                    label: 'Humidity',
                    value: '${live!.humidity.round()}%',
                  ),
                _DetailItem(
                  icon: Icons.umbrella_outlined,
                  label: 'Precip chance',
                  value: day.precipProbabilityMax > 0
                      ? '${day.precipProbabilityMax}%'
                      : 'None expected',
                ),
                _DetailItem(
                  icon: Icons.water_outlined,
                  label: 'Precip amount',
                  value: day.precipInches > 0.01
                      ? '${day.precipInches.toStringAsFixed(2)} in'
                      : '—',
                ),
                _DetailItem(
                  icon: Icons.air,
                  label: isToday && live != null ? 'Wind now' : 'Wind gusts',
                  value: isToday && live != null
                      ? '${live!.windMph.round()} mph (now) · ${day.windMaxMph.round()} mph max'
                      : '${day.windMaxMph.round()} mph max',
                ),
                _DetailItem(
                  icon: Icons.wb_sunny_outlined,
                  label: 'UV index',
                  value: _uvLabel(day.uvIndexMax),
                ),
                _DetailItem(
                  icon: Icons.wb_twilight,
                  label: 'Sunrise',
                  value: _formatTime(day.sunrise),
                ),
                _DetailItem(
                  icon: Icons.nights_stay_outlined,
                  label: 'Sunset',
                  value: _formatTime(day.sunset),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailItem {
  const _DetailItem({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;
}

class _DetailGrid extends StatelessWidget {
  const _DetailGrid({required this.items});
  final List<_DetailItem> items;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.phone;
    if (wide) {
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final item in items)
            SizedBox(
              width: (MediaQuery.sizeOf(context).width - 56) / 2,
              child: _DetailTile(item: item),
            ),
        ],
      );
    }
    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _DetailTile(item: items[i]),
        ],
      ],
    );
  }
}

class _DetailTile extends StatelessWidget {
  const _DetailTile({required this.item});
  final _DetailItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(item.icon, size: 18, color: AppColors.navy),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  item.value,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
