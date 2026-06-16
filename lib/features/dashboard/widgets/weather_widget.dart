import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/layout_breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/weather.dart';
import '../../../state/weather_providers.dart';
import '../../../state/weather_settings_provider.dart';
import 'weather_alerts_banner.dart';
import 'weather_detail_sheet.dart';
import 'weather_settings_dialog.dart';

/// Dashboard weather — current conditions plus a short daily outlook per city.
class WeatherWidget extends ConsumerWidget {
  const WeatherWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cities = ref.watch(weatherCitiesProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.wb_sunny_outlined,
                    size: 16, color: AppColors.navy),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Weather',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh,
                      size: 16, color: AppColors.textSecondary),
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    for (final c in cities) {
                      if (c != null) {
                        ref.invalidate(weatherForLocationProvider(c));
                      }
                    }
                  },
                ),
                IconButton(
                  tooltip: 'Pick cities',
                  icon: const Icon(Icons.settings_outlined,
                      size: 16, color: AppColors.navy),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => WeatherSettingsDialog.show(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, c) {
                final phone = c.maxWidth < AppBreakpoints.phone;
                if (phone) {
                  return _MobileCityPager(cities: cities);
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _CitySlot(index: 0, city: cities[0])),
                      const _SlotDivider(),
                      Expanded(child: _CitySlot(index: 1, city: cities[1])),
                      const _SlotDivider(),
                      Expanded(child: _CitySlot(index: 2, city: cities[2])),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Phone layout: one city per screen, swipe horizontally between slots 1–3.
class _MobileCityPager extends StatefulWidget {
  const _MobileCityPager({required this.cities});
  final List<WeatherLocation?> cities;

  @override
  State<_MobileCityPager> createState() => _MobileCityPagerState();
}

class _MobileCityPagerState extends State<_MobileCityPager> {
  final _scrollController = ScrollController();
  int _page = 0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _syncPage(double viewportWidth) {
    if (!_scrollController.hasClients || viewportWidth <= 0) return;
    final next =
        (_scrollController.offset / viewportWidth).round().clamp(0, 2);
    if (next != _page) setState(() => _page = next);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final pageWidth = c.maxWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: (_) {
                _syncPage(pageWidth);
                return false;
              },
              child: SingleChildScrollView(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                physics: const PageScrollPhysics(),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < 3; i++)
                      SizedBox(
                        width: pageWidth,
                        child: _CitySlot(index: i, city: widget.cities[i]),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  _PageDot(active: i == _page),
                ],
              ],
            ),
          ],
        );
      },
    );
  }
}

class _PageDot extends StatelessWidget {
  const _PageDot({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: active ? 16 : 6,
      height: 6,
      decoration: BoxDecoration(
        color: active ? AppColors.navy : AppColors.border,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}

class _SlotDivider extends StatelessWidget {
  const _SlotDivider();
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      color: AppColors.border,
    );
  }
}

class _CitySlot extends ConsumerWidget {
  const _CitySlot({required this.index, required this.city});
  final int index;
  final WeatherLocation? city;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (city == null) {
      return InkWell(
        onTap: () => WeatherSettingsDialog.show(context, focusSlot: index),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_location_alt_outlined,
                  size: 24, color: AppColors.navy.withValues(alpha: 0.55)),
              const SizedBox(height: 6),
              const Text(
                'Add city',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
              Text('Slot ${index + 1}',
                  style: const TextStyle(
                      fontSize: 10, color: AppColors.textSecondary)),
            ],
          ),
        ),
      );
    }
    final loc = city!;
    final async = ref.watch(weatherForLocationProvider(loc));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: async.when(
        loading: () => _LoadingSlot(loc: loc),
        error: (e, _) => _ErrorSlot(
          loc: loc,
          onRetry: () => ref.invalidate(weatherForLocationProvider(loc)),
        ),
        data: (forecast) => _LoadedSlot(loc: loc, forecast: forecast),
      ),
    );
  }
}

class _LoadingSlot extends StatelessWidget {
  const _LoadingSlot({required this.loc});
  final WeatherLocation loc;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(loc.name,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        Text(loc.admin1.isNotEmpty ? loc.admin1 : loc.country,
            style: const TextStyle(
                fontSize: 10.5, color: AppColors.textSecondary)),
        const SizedBox(height: 12),
        const Center(
          child: SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ],
    );
  }
}

class _ErrorSlot extends StatelessWidget {
  const _ErrorSlot({required this.loc, required this.onRetry});
  final WeatherLocation loc;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(loc.name,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        const SizedBox(height: 6),
        const Row(
          children: [
            Icon(Icons.cloud_off_outlined,
                size: 14, color: AppColors.statusInactive),
            SizedBox(width: 6),
            Expanded(
              child: Text('Forecast unavailable',
                  style: TextStyle(
                      fontSize: 11,
                      color: AppColors.statusInactive,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh, size: 14),
          label: const Text('Retry', style: TextStyle(fontSize: 11)),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            minimumSize: const Size(0, 28),
          ),
        ),
      ],
    );
  }
}

class _LoadedSlot extends StatelessWidget {
  const _LoadedSlot({required this.loc, required this.forecast});
  final WeatherLocation loc;
  final WeatherForecast forecast;

  @override
  Widget build(BuildContext context) {
    final now = forecast.observedAt;
    final todayDay =
        forecast.daily.isNotEmpty ? forecast.daily.first : null;
    final upcoming = forecast.daily.length > 1
        ? forecast.daily.sublist(1)
        : const <WeatherDayForecast>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          loc.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
            color: AppColors.textPrimary,
          ),
        ),
        Text(
          loc.admin1.isNotEmpty ? loc.admin1 : loc.country,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        if (forecast.alerts.isNotEmpty) ...[
          WeatherAlertsBanner(
            alerts: forecast.alerts,
            compact: true,
            onTap: todayDay == null
                ? null
                : () => showWeatherDayDetail(
                      context,
                      location: loc,
                      day: todayDay,
                      live: forecast,
                      isToday: true,
                      alerts: forecast.alerts,
                    ),
          ),
          const SizedBox(height: 8),
        ],
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: todayDay == null
                ? null
                : () => showWeatherDayDetail(
                      context,
                      location: loc,
                      day: todayDay,
                      live: forecast,
                      isToday: true,
                      alerts: forecast.alerts,
                    ),
            borderRadius: BorderRadius.circular(10),
            child: Ink(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: forecast.isDay
                      ? [
                          Colors.amber.shade50,
                          AppColors.background,
                        ]
                      : [
                          AppColors.navy.withValues(alpha: 0.08),
                          AppColors.background,
                        ],
                ),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Icon(
                    forecast.icon,
                    size: 40,
                    color: forecast.isDay
                        ? Colors.amber.shade700
                        : AppColors.navy.withValues(alpha: 0.85),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Today',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                                letterSpacing: 0.3,
                              ),
                            ),
                            const Spacer(),
                            Icon(Icons.info_outline,
                                size: 14,
                                color: AppColors.textSecondary
                                    .withValues(alpha: 0.8)),
                          ],
                        ),
                        Text(
                          '${forecast.temperatureF.round()}°F',
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            height: 1.05,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          forecast.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (todayDay != null) ...[
                          Builder(builder: (context) {
                            final next =
                                todayDay.nextSignificantHour(forecast.observedAt);
                            if (next == null) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Row(
                                children: [
                                  Icon(
                                    next.isThunderstorm
                                        ? Icons.thunderstorm_outlined
                                        : Icons.umbrella_outlined,
                                    size: 12,
                                    color: next.isThunderstorm
                                        ? Colors.deepPurple.shade700
                                        : Colors.blue.shade700,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      '${next.description} ~${DateFormat.jm().format(next.time)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: next.isThunderstorm
                                            ? Colors.deepPurple.shade700
                                            : Colors.blue.shade700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'H ${forecast.todayHighF.round()}°',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'L ${forecast.todayLowF.round()}°',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (upcoming.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: upcoming.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) => _DayChip(
                day: upcoming[i],
                now: now,
                location: loc,
                alerts: forecast.alerts,
              ),
            ),
          ),
        ],
        const SizedBox(height: 6),
        Wrap(
          spacing: 10,
          runSpacing: 4,
          children: [
            _Mini(icon: Icons.air, text: '${forecast.windMph.round()} mph'),
            _Mini(
                icon: Icons.water_drop_outlined,
                text: '${forecast.humidity.round()}% humidity'),
          ],
        ),
      ],
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.day,
    required this.now,
    required this.location,
    this.alerts = const [],
  });
  final WeatherDayForecast day;
  final DateTime now;
  final WeatherLocation location;
  final List<WeatherAlert> alerts;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => showWeatherDayDetail(
          context,
          location: location,
          day: day,
          isToday: false,
          alerts: alerts,
        ),
        borderRadius: BorderRadius.circular(10),
        child: Ink(
          width: 58,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                day.dayLabel(now),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Icon(
                day.icon(true),
                size: 22,
                color: AppColors.navy.withValues(alpha: 0.85),
              ),
              const SizedBox(height: 4),
              Text(
                '${day.highF.round()}°',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              Text(
                '${day.lowF.round()}°',
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Text(text,
            style: const TextStyle(
                fontSize: 10.5, color: AppColors.textPrimary)),
      ],
    );
  }
}
