import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/weather.dart';

/// Compact alert strip for dashboard slots and detail sheets.
class WeatherAlertsBanner extends StatelessWidget {
  const WeatherAlertsBanner({
    super.key,
    required this.alerts,
    this.compact = false,
    this.onTap,
  });

  final List<WeatherAlert> alerts;
  final bool compact;
  final VoidCallback? onTap;

  static final _timeFmt = DateFormat.jm();

  @override
  Widget build(BuildContext context) {
    if (alerts.isEmpty) return const SizedBox.shrink();

    if (compact) {
      final top = alerts.first;
      return _AlertTile(
        alert: top,
        compact: true,
        onTap: onTap,
        trailing: alerts.length > 1
            ? Text(
                '+${alerts.length - 1}',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: top.severityColor(context),
                ),
              )
            : null,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < alerts.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _AlertTile(alert: alerts[i], onTap: onTap),
        ],
      ],
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({
    required this.alert,
    this.compact = false,
    this.onTap,
    this.trailing,
  });

  final WeatherAlert alert;
  final bool compact;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final color = alert.severityColor(context);
    final content = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 6 : 10,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(compact ? 8 : 10),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(alert.icon, size: compact ? 16 : 20, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert.event,
                  maxLines: compact ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 10.5 : 12.5,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                if (!compact && alert.headline.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    alert.headline,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (!compact &&
                    (alert.onset != null || alert.expires != null)) ...[
                  const SizedBox(height: 4),
                  Text(
                    _windowLabel(alert),
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(compact ? 8 : 10),
        child: content,
      ),
    );
  }

  String _windowLabel(WeatherAlert alert) {
    final onset = alert.onset;
    final expires = alert.expires;
    if (onset != null && expires != null) {
      return '${WeatherAlertsBanner._timeFmt.format(onset)} – ${WeatherAlertsBanner._timeFmt.format(expires)}';
    }
    if (onset != null) {
      return 'From ${WeatherAlertsBanner._timeFmt.format(onset)}';
    }
    if (expires != null) {
      return 'Until ${WeatherAlertsBanner._timeFmt.format(expires)}';
    }
    return '';
  }
}
