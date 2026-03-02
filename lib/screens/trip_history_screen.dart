import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/trip_record.dart';
import '../services/trip_service.dart';

class TripHistoryScreen extends StatefulWidget {
  const TripHistoryScreen({super.key});

  @override
  State<TripHistoryScreen> createState() => _TripHistoryScreenState();
}

class _TripHistoryScreenState extends State<TripHistoryScreen> {
  final _service = TripService();
  List<TripRecord>? _trips;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final trips = await _service.loadHistory();
    if (mounted) setState(() => _trips = trips);
  }

  Future<void> _clearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text('All recorded trips will be deleted.',
            style: TextStyle(color: Colors.grey)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Clear', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed == true) {
      await _service.clearHistory();
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Trip History',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        actions: [
          if (_trips != null && _trips!.isNotEmpty)
            IconButton(
              icon: const Icon(LucideIcons.trash2, color: Colors.grey),
              tooltip: 'Clear all',
              onPressed: _clearAll,
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_trips == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_trips!.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.history, color: Colors.grey, size: 52),
              SizedBox(height: 16),
              Text('No trips recorded yet',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Text(
                'Start a trip from the map screen to record your travel time.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      itemCount: _trips!.length,
      itemBuilder: (ctx, i) => _TripCard(trip: _trips![i]),
    );
  }
}

// ── Trip card ────────────────────────────────────────────────────────────────

class _TripCard extends StatelessWidget {
  final TripRecord trip;
  const _TripCard({required this.trip});

  @override
  Widget build(BuildContext context) {
    final saved = trip.savedMinutes;

    return Card(
      color: Theme.of(context).cardColor,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Route header
            Row(
              children: [
                _RouteBadge(trip.primaryRoute),
                if (trip.usedTransfer && trip.transferStationName != null) ...[
                  const SizedBox(width: 4),
                  const Icon(LucideIcons.arrowRight, size: 12, color: Colors.grey),
                  const SizedBox(width: 4),
                  _RouteBadge(trip.primaryRoute == 'R' ? 'N' : trip.primaryRoute),
                ],
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${trip.originName} → ${trip.destinationName}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 6),

            // Date + time
            Text(
              _formatDate(trip.startTime),
              style: const TextStyle(color: Colors.grey, fontSize: 11),
            ),

            const SizedBox(height: 10),
            Divider(color: Theme.of(context).dividerColor, height: 1),
            const SizedBox(height: 10),

            // Time stats
            Row(
              children: [
                _StatChip(
                  label: 'Actual',
                  value: '${trip.actualMinutes} min',
                  color: Colors.white,
                ),
                if (trip.plannedMinutes != null) ...[
                  const SizedBox(width: 8),
                  _StatChip(
                    label: 'Planned',
                    value: '${trip.plannedMinutes} min',
                    color: Colors.grey,
                  ),
                  const SizedBox(width: 8),
                  if (saved != null)
                    _StatChip(
                      label: saved >= 0 ? 'Saved' : 'Over',
                      value: '${saved.abs()} min',
                      color: saved >= 0 ? Colors.green : Colors.red,
                    ),
                ],
              ],
            ),

            if (trip.usedTransfer && trip.transferStationName != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(LucideIcons.arrowLeftRight, size: 12, color: Colors.orange),
                  const SizedBox(width: 4),
                  Text('Transferred at ${trip.transferStationName}',
                      style: const TextStyle(color: Colors.orange, fontSize: 11)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final h = dt.hour, m = dt.minute;
    final period = h < 12 ? 'AM' : 'PM';
    final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '${months[dt.month - 1]} ${dt.day} · $h12:${m.toString().padLeft(2, '0')} $period';
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatChip({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF3A3A3C) : const Color(0xFFF0F0F5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 9)),
          Text(value,
              style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _RouteBadge extends StatelessWidget {
  final String letter;
  const _RouteBadge(this.letter);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24, height: 24,
      decoration: const BoxDecoration(color: Color(0xFFFCCC0A), shape: BoxShape.circle),
      child: Center(
        child: Text(letter,
            style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12)),
      ),
    );
  }
}
