import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/profile_stats_service.dart';

/// One aggregate request per profile opening; never subscribes to event data.
class CompletedJajansCard extends StatefulWidget {
  const CompletedJajansCard({super.key, required this.uid});
  final String uid;

  @override
  State<CompletedJajansCard> createState() => _CompletedJajansCardState();
}

class _CompletedJajansCardState extends State<CompletedJajansCard> {
  late Future<int?> count = load();

  Future<int> load() => ProfileStatsService().completedJajans(widget.uid);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFFECE6FF),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFFD6C8F6)),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.emoji_events_rounded,
          size: 40,
          color: Color(0xFF7850AC),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.profileCompletedJajans,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                context.l10n.profileCompletedHint,
                style: const TextStyle(fontSize: 12, color: Color(0xFF584970)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        FutureBuilder<int?>(
          future: count,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return IconButton(
                tooltip:
                    '${context.l10n.profileStatsError} ${context.l10n.retry}',
                onPressed: () => setState(() => count = load()),
                icon: const Icon(Icons.refresh_rounded),
              );
            }
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              );
            }
            return Text(
              '${snapshot.data ?? 0}',
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                color: Color(0xFF584095),
              ),
            );
          },
        ),
      ],
    ),
  );
}
