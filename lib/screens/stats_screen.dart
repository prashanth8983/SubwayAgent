import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/trip_record.dart';
import '../services/trip_service.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  List<TripRecord>? _trips;

  @override
  void initState() {
    super.initState();
    TripService().loadHistory().then((t) => setState(() => _trips = t));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Trip Stats',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: _trips == null
          ? const Center(child: CircularProgressIndicator())
          : _trips!.isEmpty
              ? const _EmptyState()
              : _StatsBody(trips: _trips!),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.chartBarBig, color: Colors.grey, size: 52),
          SizedBox(height: 16),
          Text('No trips recorded yet',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text('Complete trips from the map screen to see stats.',
              style: TextStyle(color: Colors.grey, fontSize: 12)),
        ],
      ),
    );
  }
}

class _StatsBody extends StatelessWidget {
  final List<TripRecord> trips;

  const _StatsBody({required this.trips});

  @override
  Widget build(BuildContext context) {
    final withPlanned = trips.where((t) => t.plannedMinutes != null).toList();
    final avgActual = trips.isEmpty
        ? 0
        : trips.map((t) => t.actualMinutes).reduce((a, b) => a + b) ~/
            trips.length;
    final avgPlanned = withPlanned.isEmpty
        ? null
        : withPlanned.map((t) => t.plannedMinutes!).reduce((a, b) => a + b) ~/
            withPlanned.length;
    final avgSaved = withPlanned.isEmpty
        ? null
        : withPlanned.map((t) => t.savedMinutes ?? 0).reduce((a, b) => a + b) ~/
            withPlanned.length;
    final fastest = trips.isEmpty
        ? null
        : trips.reduce(
            (a, b) => a.actualMinutes < b.actualMinutes ? a : b);
    final slowest = trips.isEmpty
        ? null
        : trips.reduce(
            (a, b) => a.actualMinutes > b.actualMinutes ? a : b);
    final onTime = withPlanned.isEmpty
        ? 0
        : withPlanned.where((t) => (t.savedMinutes ?? 0) >= 0).length;
    final onTimePct = withPlanned.isEmpty
        ? 0
        : (onTime * 100 ~/ withPlanned.length);

    // Group by route
    final byRoute = <String, List<TripRecord>>{};
    for (final t in trips) {
      byRoute.putIfAbsent(t.primaryRoute, () => []).add(t);
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // ── Overview card ────────────────────────────────────────────────
        _SectionCard(
          title: 'Overview',
          icon: LucideIcons.layoutDashboard,
          children: [
            _StatRow('Total trips', '${trips.length}'),
            _StatRow('Avg actual time', '$avgActual min'),
            if (avgPlanned != null)
              _StatRow('Avg planned time', '$avgPlanned min'),
            if (avgSaved != null)
              _StatRow(
                'Avg time saved',
                '${avgSaved >= 0 ? '+' : ''}$avgSaved min',
                valueColor: avgSaved >= 0 ? Colors.green : Colors.red,
              ),
            if (withPlanned.isNotEmpty)
              _StatRow('On time or better', '$onTimePct%',
                  valueColor: onTimePct >= 70 ? Colors.green : Colors.orange),
          ],
        ),
        const SizedBox(height: 12),

        // ── Best / worst ─────────────────────────────────────────────────
        if (fastest != null) ...[
          _SectionCard(
            title: 'Records',
            icon: LucideIcons.trophy,
            children: [
              _StatRow(
                'Fastest trip',
                '${fastest.actualMinutes} min  ${fastest.originName} → ${fastest.destinationName}',
                valueColor: Colors.green,
              ),
              if (slowest != null)
                _StatRow(
                  'Slowest trip',
                  '${slowest.actualMinutes} min  ${slowest.originName} → ${slowest.destinationName}',
                  valueColor: Colors.orange,
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],

        // ── Per route ────────────────────────────────────────────────────
        if (byRoute.length > 1)
          _SectionCard(
            title: 'By Route',
            icon: LucideIcons.trainFront,
            children: byRoute.entries.map((e) {
              final routeTrips = e.value;
              final avg = routeTrips
                      .map((t) => t.actualMinutes)
                      .reduce((a, b) => a + b) ~/
                  routeTrips.length;
              return _StatRow('${e.key} train', '$avg min avg · ${routeTrips.length} trips');
            }).toList(),
          ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _SectionCard(
      {required this.title, required this.icon, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: const Color(0xFFFCCC0A), size: 16),
            const SizedBox(width: 8),
            Text(title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          ]),
          const SizedBox(height: 12),
          Divider(color: Theme.of(context).dividerColor, height: 1),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _StatRow(this.label, this.value, {this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
          Text(value,
              style: TextStyle(
                  color: valueColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
