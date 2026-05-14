import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/weather_repository.dart';
import '../../../models/weather.dart';
import '../../../state/weather_settings_provider.dart';

/// Dialog for picking up to 3 cities for the dashboard weather widget.
/// Type-ahead search hits Open-Meteo geocoding; tap a result to assign it
/// to the currently focused slot.
class WeatherSettingsDialog extends ConsumerStatefulWidget {
  const WeatherSettingsDialog({super.key, this.focusSlot = 0});

  final int focusSlot;

  static Future<void> show(BuildContext context, {int focusSlot = 0}) {
    return showDialog(
      context: context,
      builder: (_) => WeatherSettingsDialog(focusSlot: focusSlot),
    );
  }

  @override
  ConsumerState<WeatherSettingsDialog> createState() =>
      _WeatherSettingsDialogState();
}

class _WeatherSettingsDialogState
    extends ConsumerState<WeatherSettingsDialog> {
  late int _slot;
  final _controller = TextEditingController();
  Timer? _debounce;
  bool _searching = false;
  Object? _searchError;
  List<WeatherLocation> _results = const [];

  @override
  void initState() {
    super.initState();
    _slot = widget.focusSlot.clamp(0, 2);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      _runSearch(q);
    });
  }

  Future<void> _runSearch(String q) async {
    setState(() {
      _searching = q.trim().length >= 2;
      _searchError = null;
    });
    if (q.trim().length < 2) {
      setState(() => _results = const []);
      return;
    }
    try {
      final repo = ref.read(weatherRepositoryProvider);
      final res = await repo.searchCities(q);
      if (!mounted) return;
      setState(() {
        _results = res;
        _searching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _searchError = e;
        _searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cities = ref.watch(weatherCitiesProvider);
    final notifier = ref.read(weatherCitiesProvider.notifier);
    final focused = cities[_slot];

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 600),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.wb_sunny_outlined,
                      size: 18, color: AppColors.navy),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Weather cities',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                'Pick up to 3 cities. The dashboard widget shows current conditions for each.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary.withValues(alpha: 0.95),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _SlotChip(
                        index: i,
                        city: cities[i],
                        focused: i == _slot,
                        onSelect: () => setState(() => _slot = i),
                        onClear: () => notifier.clearSlot(i),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                controller: _controller,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Search a city for slot ${_slot + 1}…',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _controller.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _controller.clear();
                            _onQueryChanged('');
                          },
                        ),
                  isDense: true,
                ),
                onChanged: _onQueryChanged,
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: _resultsBody(focused, notifier),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultsBody(
      WeatherLocation? focused, WeatherCitiesNotifier notifier) {
    if (_searching) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_searchError != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: AppColors.accent),
              const SizedBox(height: 6),
              Text(
                'Search failed.\n${_searchError.toString()}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }
    if (_controller.text.trim().length < 2) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.location_searching,
                size: 28, color: AppColors.textSecondary),
            const SizedBox(height: 6),
            const Text(
              'Type a city name to search',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              focused == null
                  ? 'Slot ${_slot + 1} is empty'
                  : 'Currently in slot ${_slot + 1}: ${focused.displayLabel}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }
    if (_results.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: Text('No matches.',
              style: TextStyle(fontSize: 12)),
        ),
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      itemCount: _results.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final r = _results[i];
        return ListTile(
          dense: true,
          leading: const Icon(Icons.place_outlined,
              size: 18, color: AppColors.navy),
          title: Text(r.displayLabel,
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700)),
          subtitle: Text(
            '${r.country}  ·  ${r.latitude.toStringAsFixed(2)}, ${r.longitude.toStringAsFixed(2)}',
            style: const TextStyle(fontSize: 11),
          ),
          trailing: const Icon(Icons.add_circle, color: AppColors.navy),
          onTap: () async {
            await notifier.setSlot(_slot, r);
            if (!mounted) return;
            // Auto-advance to next empty slot, or close if all 3 are full.
            final next = ref.read(weatherCitiesProvider);
            final emptyIdx = next.indexWhere((c) => c == null);
            if (emptyIdx != -1) {
              setState(() {
                _slot = emptyIdx;
                _controller.clear();
                _results = const [];
              });
            } else {
              if (mounted) Navigator.of(context).pop();
            }
          },
        );
      },
    );
  }
}

class _SlotChip extends StatelessWidget {
  const _SlotChip({
    required this.index,
    required this.city,
    required this.focused,
    required this.onSelect,
    required this.onClear,
  });

  final int index;
  final WeatherLocation? city;
  final bool focused;
  final VoidCallback onSelect;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onSelect,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: focused
                ? AppColors.navy.withValues(alpha: 0.08)
                : Colors.white,
            border: Border.all(
              color: focused ? AppColors.navy : AppColors.border,
              width: focused ? 1.4 : 1,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    'Slot ${index + 1}',
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  if (city != null)
                    InkWell(
                      onTap: onClear,
                      child: const Icon(Icons.close,
                          size: 13, color: AppColors.textSecondary),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                city == null ? '— empty —' : city!.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                  color: city == null
                      ? AppColors.textSecondary
                      : AppColors.textPrimary,
                ),
              ),
              if (city != null)
                Text(
                  city!.admin1.isNotEmpty ? city!.admin1 : city!.country,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 10.5, color: AppColors.textSecondary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
