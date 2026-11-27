import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/utils/date_formatters.dart';
import '../../models/journey.dart';
import '../../providers/journey_provider.dart';
import '../../widgets/empty_state_view.dart';

class JourneyHistoryScreen extends StatefulWidget {
  const JourneyHistoryScreen({super.key});

  @override
  State<JourneyHistoryScreen> createState() => _JourneyHistoryScreenState();
}

class _JourneyHistoryScreenState extends State<JourneyHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<JourneyProvider>().loadHistory();
      }
    });
  }

  Future<void> _confirmClearAll(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear journey history?'),
        content: const Text(
          'This removes your past completed and cancelled journeys permanently.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              minimumSize: const Size(88, 42),
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: const Text('Clear all'),
          ),
        ],
      ),
    );

    if (confirm == true && context.mounted) {
      await context.read<JourneyProvider>().clearHistory();
    }
  }

  void _showJourneyDetails(BuildContext context, Journey journey) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    journey.destinationName,
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  _StatusBadge(status: journey.status),
                ],
              ),
              const SizedBox(height: 12),
              _DetailLine(label: 'Origin', value: journey.originName),
              _DetailLine(
                label: 'Destination',
                value: journey.destinationAddress.isNotEmpty
                    ? '${journey.destinationName}, ${journey.destinationAddress}'
                    : journey.destinationName,
              ),
              _DetailLine(
                label: 'Started',
                value: Formatters.shortDateTime(journey.startedAt),
              ),
              if (journey.endedAt != null)
                _DetailLine(
                  label: 'Ended',
                  value: Formatters.shortDateTime(journey.endedAt!),
                ),
              _DetailLine(
                label: 'Duration',
                value: Formatters.duration(journey.duration),
              ),
              if (journey.initialDistanceMeters != null)
                _DetailLine(
                  label: 'Planned distance',
                  value: Formatters.distance(journey.initialDistanceMeters!),
                ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  context.read<JourneyProvider>().deleteHistoryItem(journey.id);
                },
                icon: Icon(Icons.delete_outline_rounded, color: scheme.error),
                label: Text(
                  'Delete record',
                  style: TextStyle(color: scheme.error),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<JourneyProvider>();
    final items =
        provider.history.where((j) => !j.isOngoing).toList();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: () => _confirmClearAll(context),
              child: const Text('Clear'),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: provider.loadHistory,
        child: provider.historyLoading && items.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : items.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 60),
                      EmptyStateView(
                        icon: Icons.history_rounded,
                        title: 'No past journeys yet',
                        subtitle:
                            'Completed and ended trips will appear here with times and durations.',
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, index) {
                      final j = items[index];
                      return Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _showJourneyDetails(context, j),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${j.originName} → ${j.destinationName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _StatusBadge(status: j.status),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${Formatters.shortDateTime(j.startedAt)}'
                                  '${j.endedAt != null ? ' – ${Formatters.timeOnly(j.endedAt!)}' : ''}'
                                  ' • ${Formatters.duration(j.duration)}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final JourneyStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCompleted = status == JourneyStatus.completed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isCompleted
            ? scheme.secondaryContainer
            : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        isCompleted ? 'Completed' : 'Ended',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color:
              isCompleted ? scheme.onSecondaryContainer : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
