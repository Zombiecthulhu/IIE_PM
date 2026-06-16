import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/project.dart';
import '../../../models/project_hours.dart';
import '../../../models/quote.dart';
import '../../../state/project_data_providers.dart';
import '../widgets/data_card.dart';
import '../widgets/empty_state.dart';

class FinancialTab extends ConsumerWidget {
  const FinancialTab({super.key, required this.project});
  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(quotesByProjectProvider(project.id));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ContractSummary(project: project),
          const SizedBox(height: 12),
          async.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => ErrorCard(
              error: e,
              onRetry: () =>
                  ref.invalidate(quotesByProjectProvider(project.id)),
            ),
            data: (quotes) => _QuotesSection(quotes: quotes),
          ),
        ],
      ),
    );
  }
}

class _ContractSummary extends ConsumerWidget {
  const _ContractSummary({required this.project});
  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hoursAsync = ref.watch(timeByProjectProvider(project.id));

    return hoursAsync.when(
      loading: () => _build(context, loggedLabel: '…', hours: null),
      error: (_, __) => _build(context, loggedLabel: '—', hours: null),
      data: (lines) {
        final hours = projectHoursSummary(
          budgetedHours: project.budgetedHours,
          lines: lines,
        );
        return _build(
          context,
          loggedLabel: formatProjectHours(hours.loggedHours),
          hours: hours,
        );
      },
    );
  }

  Widget _build(
    BuildContext context, {
    required String loggedLabel,
    required ProjectHoursSummary? hours,
  }) {
    final budgetVsActual = hours?.budgetUsedClamped ?? 0.0;
    final isOver = hours?.isOverBudget ?? false;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.attach_money, size: 16, color: AppColors.navy),
                SizedBox(width: 8),
                Text('Contract Summary',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: AppColors.textPrimary)),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 12),
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth >= 720 ? 4 : 2;
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: cols,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: cols == 4 ? 2.6 : 2.4,
                children: [
                  KpiTile(
                    label: 'Contract Type',
                    value: project.contractType.isEmpty
                        ? '—'
                        : project.contractType,
                    icon: Icons.assignment_outlined,
                    color: AppColors.navy,
                  ),
                  KpiTile(
                    label: 'Contract Amount',
                    value: project.contractAmount.isEmpty
                        ? '—'
                        : '\$${project.contractAmount}',
                    icon: Icons.payments_outlined,
                    color: AppColors.statusActive,
                  ),
                  KpiTile(
                    label: 'Budget Hours',
                    value: '${project.budgetedHours}',
                    icon: Icons.timelapse_outlined,
                  ),
                  KpiTile(
                    label: 'Logged Hours',
                    value: loggedLabel,
                    icon: Icons.check_circle_outline,
                    color: isOver ? Colors.red.shade700 : AppColors.navy,
                  ),
                ],
              );
            }),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: budgetVsActual,
                      minHeight: 8,
                      backgroundColor: AppColors.background,
                      valueColor: AlwaysStoppedAnimation(
                        budgetVsActual >= 1
                            ? Colors.red.shade700
                            : AppColors.navy,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  hours == null
                      ? '—'
                      : '${(budgetVsActual * 100).toStringAsFixed(0)}% of budget',
                  style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                _inlineField('Material', project.hasMaterial ? 'Yes' : 'No'),
                _inlineField('PO #', project.purchaseOrder),
                _inlineField('WO #', project.workOrder),
                _inlineField('Payscale', project.payscale),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _inlineField(String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$label: ',
            style: const TextStyle(
                fontSize: 11.5, color: AppColors.textSecondary)),
        Text(value.isEmpty ? '—' : value,
            style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary)),
      ],
    );
  }
}

class _QuotesSection extends StatelessWidget {
  const _QuotesSection({required this.quotes});
  final List<Quote> quotes;

  @override
  Widget build(BuildContext context) {
    if (quotes.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: const [
              Icon(Icons.request_quote_outlined,
                  size: 16, color: AppColors.navy),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Quotes & Bids',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppColors.textPrimary),
                ),
              ),
              Text('No quotes linked to this project.',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
        ),
      );
    }

    final awarded = quotes.where((q) => q.awarded).toList();
    final awardedTotal =
        awarded.fold<num>(0, (a, q) => a + q.quoteTotal);

    return DataCard(
      title: 'Quotes & Bids',
      icon: Icons.request_quote_outlined,
      trailing: Text(
        '${quotes.length}  ·  ${awarded.length} awarded  ·  \$${_fmtMoney(awardedTotal)} awarded total',
        style: const TextStyle(
          fontSize: 11,
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: _Header(),
          ),
          const Divider(height: 1),
          for (var i = 0; i < quotes.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _QuoteRow(quote: quotes[i]),
          ],
        ],
      ),
    );
  }

  static String _fmtMoney(num n) {
    final s = n.toStringAsFixed(2);
    final parts = s.split('.');
    final intPart = parts[0]
        .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
    return '$intPart.${parts[1]}';
  }
}

class _Header extends StatelessWidget {
  const _Header();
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
          Expanded(flex: 2, child: Text('QUOTE #', style: style)),
          Expanded(flex: 4, child: Text('DESCRIPTION', style: style)),
          Expanded(flex: 2, child: Text('TYPE', style: style)),
          Expanded(flex: 2, child: Text('STATUS', style: style)),
          Expanded(flex: 2, child: Text('C/O', style: style)),
          SizedBox(
              width: 100,
              child: Text('TOTAL', textAlign: TextAlign.right, style: style)),
        ],
      ),
    );
  }
}

class _QuoteRow extends StatelessWidget {
  const _QuoteRow({required this.quote});
  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final statusColor = quote.awarded
        ? AppColors.statusActive
        : (quote.status == 'Submitted'
            ? AppColors.statusComplete
            : AppColors.statusPending);
    final statusText =
        quote.awarded ? 'Awarded' : (quote.status.isEmpty ? '—' : quote.status);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              quote.quoteNumber.isEmpty ? '—' : quote.quoteNumber,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
          ),
          Expanded(
            flex: 4,
            child: Text(
              quote.description.isEmpty ? '—' : quote.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              quote.quoteTypes.isEmpty ? '—' : quote.quoteTypes.join(', '),
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
          Expanded(
            flex: 2,
            child: TagChip(text: statusText, color: statusColor),
          ),
          Expanded(
            flex: 2,
            child: Wrap(
              spacing: 3,
              runSpacing: 3,
              children: [
                for (final co in quote.changeOrders)
                  TagChip(
                    text: co.replaceAll('C/O #', '#'),
                    color: AppColors.accent,
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 100,
            child: Text(
              quote.quoteTotal == 0
                  ? '—'
                  : '\$${_fmtMoney(quote.quoteTotal)}',
              textAlign: TextAlign.right,
              style: const TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  static String _fmtMoney(num n) {
    final s = n.toStringAsFixed(2);
    final parts = s.split('.');
    final intPart = parts[0]
        .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
    return '$intPart.${parts[1]}';
  }
}
