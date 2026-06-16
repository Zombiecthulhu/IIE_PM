import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout_breakpoints.dart';
import '../../core/theme/app_theme.dart';
import '../../models/equipment.dart';
import '../../models/fuel_card.dart';
import '../../models/truck.dart';
import '../../state/cross_project_providers.dart';
import '../project/widgets/data_card.dart';
import '../project/widgets/empty_state.dart';

enum _FleetTab { trucks, equipment, fuelCards }

class FleetPage extends ConsumerStatefulWidget {
  const FleetPage({super.key});

  @override
  ConsumerState<FleetPage> createState() => _FleetPageState();
}

class _FleetPageState extends ConsumerState<FleetPage> {
  _FleetTab _tab = _FleetTab.trucks;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final phone = AppBreakpoints.isPhone(c.maxWidth);
            final pad = AppBreakpoints.pageHorizontalPadding(c.maxWidth);
            final segments = SegmentedButton<_FleetTab>(
              segments: const [
                ButtonSegment(
                  value: _FleetTab.trucks,
                  icon: Icon(Icons.local_shipping_outlined, size: 14),
                  label: Text('Trucks', style: TextStyle(fontSize: 11.5)),
                ),
                ButtonSegment(
                  value: _FleetTab.equipment,
                  icon: Icon(Icons.handyman_outlined, size: 14),
                  label: Text('Equipment', style: TextStyle(fontSize: 11.5)),
                ),
                ButtonSegment(
                  value: _FleetTab.fuelCards,
                  icon: Icon(Icons.credit_card, size: 14),
                  label: Text('Fuel Cards', style: TextStyle(fontSize: 11.5)),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            );
            return Padding(
              padding: EdgeInsets.fromLTRB(pad, 16, pad, 8),
              child: phone
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.local_shipping_outlined,
                                size: 16, color: AppColors.navy),
                            SizedBox(width: 8),
                            Text('Fleet',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: AppColors.textPrimary,
                                )),
                          ],
                        ),
                        const SizedBox(height: 8),
                        segments,
                      ],
                    )
                  : Row(
                      children: [
                        const Icon(Icons.local_shipping_outlined,
                            size: 16, color: AppColors.navy),
                        const SizedBox(width: 8),
                        const Text('Fleet',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            )),
                        const Spacer(),
                        segments,
                      ],
                    ),
            );
          },
        ),
        Expanded(
          child: switch (_tab) {
            _FleetTab.trucks => const _TrucksList(),
            _FleetTab.equipment => const _EquipmentList(),
            _FleetTab.fuelCards => const _FuelCardsList(),
          },
        ),
      ],
    );
  }
}

class _TrucksList extends ConsumerWidget {
  const _TrucksList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(allTrucksProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () => ref.invalidate(allTrucksProvider),
      ),
      data: (trucks) {
        if (trucks.isEmpty) {
          return const EmptyState(
            icon: Icons.local_shipping_outlined,
            title: 'No trucks in the fleet',
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Card(
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: _TruckHeader(),
                ),
                const Divider(height: 1),
                for (var i = 0; i < trucks.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _TruckRow(truck: trucks[i]),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TruckHeader extends StatelessWidget {
  const _TruckHeader();
  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 10.5,
      color: AppColors.textSecondary,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: const [
          SizedBox(width: 80, child: Text('TRUCK #', style: style)),
          Expanded(flex: 4, child: Text('YEAR / MAKE / MODEL', style: style)),
          Expanded(flex: 2, child: Text('DRIVER', style: style)),
          Expanded(flex: 2, child: Text('TAG', style: style)),
          SizedBox(width: 100, child: Text('STATUS', style: style)),
        ],
      ),
    );
  }
}

class _TruckRow extends StatelessWidget {
  const _TruckRow({required this.truck});
  final Truck truck;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.navy.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                truck.truckNumber.isEmpty ? '—' : truck.truckNumber,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  color: AppColors.navy,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 4,
            child: Text(
              truck.yearMakeModel.isEmpty ? '—' : truck.yearMakeModel,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              truck.driver.isEmpty ? '—' : truck.driver,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              truck.tag.isEmpty ? '—' : truck.tag,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
          SizedBox(
            width: 100,
            child: TagChip(
              text: truck.active ? 'Active' : 'Inactive',
              color: truck.active
                  ? AppColors.statusActive
                  : AppColors.statusInactive,
            ),
          ),
        ],
      ),
    );
  }
}

class _EquipmentList extends ConsumerWidget {
  const _EquipmentList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(allEquipmentProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () => ref.invalidate(allEquipmentProvider),
      ),
      data: (rows) {
        if (rows.isEmpty) {
          return const EmptyState(
            icon: Icons.handyman_outlined,
            title: 'No equipment recorded',
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Card(
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _EquipmentRow(equipment: rows[i]),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EquipmentRow extends StatelessWidget {
  const _EquipmentRow({required this.equipment});
  final Equipment equipment;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: _color(equipment.color).withValues(alpha: 0.18),
              border: Border.all(
                  color: _color(equipment.color).withValues(alpha: 0.5)),
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Icon(Icons.handyman_outlined,
                size: 14, color: AppColors.navy),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  equipment.displayName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13),
                ),
                if (equipment.vin.isNotEmpty)
                  Text('VIN ${equipment.vin}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textSecondary)),
              ],
            ),
          ),
          if (equipment.truckNumber.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(left: 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.navy.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text('Truck ${equipment.truckNumber}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  )),
            ),
          const SizedBox(width: 8),
          if (equipment.color.isNotEmpty)
            TagChip(text: equipment.color, color: _color(equipment.color)),
        ],
      ),
    );
  }

  static Color _color(String c) {
    switch (c.toLowerCase()) {
      case 'white':
        return AppColors.textSecondary;
      case 'black':
        return Colors.black87;
      case 'blue':
        return AppColors.navy;
      case 'yellow':
        return Colors.amber.shade700;
      case 'green':
        return AppColors.statusActive;
      case 'red':
        return Colors.red.shade700;
      case 'gray':
        return AppColors.statusInactive;
      default:
        return AppColors.textSecondary;
    }
  }
}

class _FuelCardsList extends ConsumerWidget {
  const _FuelCardsList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(allFuelCardsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorCard(
        error: e,
        onRetry: () => ref.invalidate(allFuelCardsProvider),
      ),
      data: (rows) {
        if (rows.isEmpty) {
          return const EmptyState(
            icon: Icons.credit_card,
            title: 'No fuel cards recorded',
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Card(
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _FuelCardRow(card: rows[i]),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FuelCardRow extends StatelessWidget {
  const _FuelCardRow({required this.card});
  final FuelCard card;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.credit_card,
              size: 16, color: AppColors.navy),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              card.label.isEmpty ? '(unlabeled)' : card.label,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
          ),
          if (card.shellCard.isNotEmpty) ...[
            const TagChip(text: 'Shell', color: AppColors.statusActive),
            const SizedBox(width: 4),
            Text(card.shellCard,
                style: const TextStyle(
                    fontSize: 11.5,
                    fontFeatures: [FontFeature.tabularFigures()])),
            const SizedBox(width: 12),
          ],
          if (card.visaCard.isNotEmpty) ...[
            const TagChip(text: 'Visa', color: AppColors.navy),
            const SizedBox(width: 4),
            Text(card.visaCard,
                style: const TextStyle(
                    fontSize: 11.5,
                    fontFeatures: [FontFeature.tabularFigures()])),
          ],
        ],
      ),
    );
  }
}
