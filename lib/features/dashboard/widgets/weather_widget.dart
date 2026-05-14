import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/weather.dart';
import '../../../state/weather_providers.dart';
import '../../../state/weather_settings_provider.dart';
import 'weather_settings_dialog.dart';

/// Dashboard weather card. Shows three cities side-by-side with current
/// conditions; a gear button opens a settings dialog for picking the cities.
class WeatherWidget extends ConsumerWidget {
  const WeatherWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cities = ref.watch(weatherCitiesProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.wb_sunny_outlined,
                    size: 16, color: AppColors.navy),
                const SizedBox(width: 8),
                const Text(
                  'Weather',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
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
                  onPressed: () =>
                      WeatherSettingsDialog.show(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, c) {
                final stack = c.maxWidth < 560;
                if (stack) {
                  return Column(
                    children: [
                      for (var i = 0; i < 3; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        _CitySlot(index: i, city: cities[i]),
                      ],
                    ],
                  );
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                          child: _CitySlot(index: 0, city: cities[0])),
                      const _SlotDivider(),
                      Expanded(
                          child: _CitySlot(index: 1, city: cities[1])),
                      const _SlotDivider(),
                      Expanded(
                          child: _CitySlot(index: 2, city: cities[2])),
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
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.add_location_alt_outlined,
                  size: 22, color: AppColors.textSecondary),
              const SizedBox(height: 4),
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
          error: e,
          onRetry: () =>
              ref.invalidate(weatherForLocationProvider(loc)),
        ),
        data: (w) => _LoadedSlot(loc: loc, w: w),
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
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(loc.name,
            style: const TextStyle(
                fontWeight: FontWeight.w700, fontSize: 13)),
        Text(loc.admin1.isNotEmpty ? loc.admin1 : loc.country,
            style: const TextStyle(
                fontSize: 10.5, color: AppColors.textSecondary)),
        const SizedBox(height: 6),
        const SizedBox(
          height: 14,
          width: 14,
          child: CircularProgressIndicator(strokeWidth: 1.6),
        ),
      ],
    );
  }
}

class _ErrorSlot extends StatelessWidget {
  const _ErrorSlot({
    required this.loc,
    required this.error,
    required this.onRetry,
  });
  final WeatherLocation loc;
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(loc.name,
            style: const TextStyle(
                fontWeight: FontWeight.w700, fontSize: 13)),
        Text(loc.admin1.isNotEmpty ? loc.admin1 : loc.country,
            style: const TextStyle(
                fontSize: 10.5, color: AppColors.textSecondary)),
        const SizedBox(height: 4),
        const Row(
          children: [
            Icon(Icons.cloud_off_outlined,
                size: 12, color: AppColors.statusInactive),
            SizedBox(width: 4),
            Text('Forecast unavailable',
                style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.statusInactive,
                    fontWeight: FontWeight.w600)),
          ],
        ),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh, size: 12),
          label: const Text('Retry', style: TextStyle(fontSize: 11)),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            minimumSize: const Size(0, 24),
          ),
        ),
      ],
    );
  }
}

class _LoadedSlot extends StatelessWidget {
  const _LoadedSlot({required this.loc, required this.w});
  final WeatherLocation loc;
  final WeatherCurrent w;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          loc.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: AppColors.textPrimary),
        ),
        Text(
          loc.admin1.isNotEmpty ? loc.admin1 : loc.country,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
              fontSize: 10.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(w.icon,
                size: 28,
                color: w.isDay ? Colors.amber.shade700 : AppColors.navy),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${w.temperatureF.round()}°F',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                      height: 1.0,
                    ),
                  ),
                  Text(
                    w.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 2,
          children: [
            _Mini(
                icon: Icons.thermostat,
                text:
                    'Hi ${w.todayHighF.round()}° · Lo ${w.todayLowF.round()}°'),
            _Mini(
                icon: Icons.air,
                text: '${w.windMph.round()} mph'),
            _Mini(
                icon: Icons.water_drop_outlined,
                text: '${w.humidity.round()}%'),
          ],
        ),
      ],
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
        Icon(icon, size: 11, color: AppColors.textSecondary),
        const SizedBox(width: 3),
        Text(text,
            style: const TextStyle(
                fontSize: 10.5, color: AppColors.textPrimary)),
      ],
    );
  }
}
