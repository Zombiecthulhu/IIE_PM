import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout_breakpoints.dart';
import '../../state/dashboard_settings_provider.dart';
import 'widgets/dashboard_data_cards.dart';
import 'widgets/weather_widget.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(dashboardCardsProvider);
    final cards = <Widget>[
      if (enabled.contains(DashboardCardId.monthlyCalendar))
        const MonthlyCalendarWidgetCard(),
      if (enabled.contains(DashboardCardId.upcoming))
        const UpcomingScheduleCard(),
      if (enabled.contains(DashboardCardId.punchlist))
        const PunchlistSummaryCard(),
      if (enabled.contains(DashboardCardId.projects))
        const ActiveProjectsCard(),
      if (enabled.contains(DashboardCardId.reports)) const RecentReportsCard(),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= AppBreakpoints.dashboardThreeCol
            ? 3
            : (c.maxWidth >= AppBreakpoints.dashboardTwoCol ? 2 : 1);
        final pad = AppBreakpoints.pageHorizontalPadding(c.maxWidth);
        final phone = cols == 1;
        final aspect = phone ? 0.72 : 1.55;

        return SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const WeatherWidget(),
              const SizedBox(height: 12),
              Row(
                children: const [
                  Expanded(
                    child: Text(
                      'Dashboard Cards',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DashboardCardsMenuButton(),
                ],
              ),
              const SizedBox(height: 8),
              if (phone)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      SizedBox(
                        height: cards[i] is MonthlyCalendarWidgetCard ? 340 : 220,
                        child: cards[i],
                      ),
                    ],
                  ],
                )
              else
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: cols,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: aspect,
                  children: cards,
                ),
            ],
          ),
        );
      },
    );
  }
}
