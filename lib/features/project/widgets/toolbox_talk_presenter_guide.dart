import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/toolbox_talk_topic.dart';
import '../../../models/toolbox_talk_topic_content.dart';

/// On-screen script for the person giving the toolbox talk.
class ToolboxTalkPresenterGuide extends StatefulWidget {
  const ToolboxTalkPresenterGuide({
    super.key,
    required this.topic,
    this.compact = false,
    this.interactive = true,
  });

  final ToolboxTalkTopic topic;
  final bool compact;
  final bool interactive;

  @override
  State<ToolboxTalkPresenterGuide> createState() =>
      _ToolboxTalkPresenterGuideState();
}

class _ToolboxTalkPresenterGuideState extends State<ToolboxTalkPresenterGuide> {
  final _covered = <int>{};

  @override
  void didUpdateWidget(covariant ToolboxTalkPresenterGuide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.topic.id != widget.topic.id) {
      _covered.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final topic = widget.topic;
    final overview = topic.presenterOverview;
    final points = topic.presenterKeyPoints;
    final questions = topic.presenterDiscussionQuestions;
    final pad = widget.compact ? 10.0 : 14.0;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.04),
        border: Border.all(color: AppColors.navy.withValues(alpha: 0.12)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(pad, pad, pad, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.menu_book_outlined,
                  size: widget.compact ? 18 : 20,
                  color: AppColors.navy,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Presenter guide',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: widget.compact ? 12 : 13,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Cover each point with the crew before signing attendance.',
                        style: TextStyle(
                          fontSize: widget.compact ? 10.5 : 11.5,
                          color: AppColors.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                if (topic.category.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      topic.category,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (overview.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.fromLTRB(pad, 0, pad, 8),
              child: _Section(
                title: 'Overview',
                child: Text(
                  overview,
                  style: TextStyle(
                    fontSize: widget.compact ? 12 : 13,
                    height: 1.45,
                  ),
                ),
              ),
            ),
          ],
          if (points.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.fromLTRB(pad, 0, pad, 8),
              child: _Section(
                title: 'Key points',
                subtitle: points.length > 1 && widget.interactive
                    ? '${_covered.length} of ${points.length} covered'
                    : null,
                child: Column(
                  children: [
                    for (var i = 0; i < points.length; i++)
                      widget.interactive
                          ? _PointTile(
                              index: i,
                              text: points[i],
                              covered: _covered.contains(i),
                              onToggle: () => setState(() {
                                if (_covered.contains(i)) {
                                  _covered.remove(i);
                                } else {
                                  _covered.add(i);
                                }
                              }),
                            )
                          : _PointLine(index: i + 1, text: points[i]),
                  ],
                ),
              ),
            ),
          ] else if (overview.isEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(pad, 0, pad, 8),
              child: Text(
                'Add talking points in Baserow (table 789): use the Key Points '
                'field or bullet lines in Description.',
                style: TextStyle(
                  fontSize: widget.compact ? 11 : 12,
                  color: AppColors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          if (questions.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(pad, 0, pad, pad),
              child: _Section(
                title: 'Ask the crew',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final q in questions)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '?',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                                color: AppColors.accent,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                q,
                                style: TextStyle(
                                  fontSize: widget.compact ? 12 : 12.5,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            )
          else
            SizedBox(height: pad),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              title.toUpperCase(),
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: AppColors.textSecondary,
                letterSpacing: 0.45,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(width: 8),
              Text(
                subtitle!,
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

class _PointTile extends StatelessWidget {
  const _PointTile({
    required this.index,
    required this.text,
    required this.covered,
    required this.onToggle,
  });

  final int index;
  final String text;
  final bool covered;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: covered
          ? AppColors.statusActive.withValues(alpha: 0.08)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                covered
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked,
                size: 18,
                color: covered ? AppColors.statusActive : AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    fontWeight: covered ? FontWeight.w600 : FontWeight.w500,
                    color: covered
                        ? AppColors.textPrimary
                        : AppColors.textPrimary,
                    decoration:
                        covered ? TextDecoration.lineThrough : null,
                    decorationColor: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PointLine extends StatelessWidget {
  const _PointLine({required this.index, required this.text});
  final int index;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22,
            child: Text(
              '$index.',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
