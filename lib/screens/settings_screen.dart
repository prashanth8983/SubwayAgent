import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../data/subway_stations.dart';
import '../services/favorites_service.dart';
import '../services/notification_service.dart';
import '../services/theme_service.dart';
import '../services/trip_service.dart';

class SettingsScreen extends StatefulWidget {
  final ThemeMode currentTheme;
  final ValueChanged<ThemeMode> onThemeChanged;

  const SettingsScreen({
    super.key,
    required this.currentTheme,
    required this.onThemeChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _favService = FavoritesService();
  final _themeService = ThemeService();
  late ThemeMode _theme;

  String? _homeStationId;
  String? _homeDestId;
  CommuteSettings _commute = const CommuteSettings();

  @override
  void initState() {
    super.initState();
    _theme = widget.currentTheme;
    _load();
  }

  Future<void> _load() async {
    final hsId = await _favService.loadHomeStationId();
    final hdId = await _favService.loadHomeDestId();
    final cs = await _favService.loadCommuteSettings();
    if (mounted) {
      setState(() {
        _homeStationId = hsId;
        _homeDestId = hdId;
        _commute = cs;
      });
    }
  }

  SubwayStation? get _homeStation => _homeStationId == null
      ? null
      : kAllStations.where((s) => s.id == _homeStationId).firstOrNull;

  SubwayStation? get _homeDest => _homeDestId == null
      ? null
      : kAllStations.where((s) => s.id == _homeDestId).firstOrNull;

  Future<void> _pickStation({required bool isHome}) async {
    final picked = await _showStationPicker(context);
    if (picked == null) return;
    if (isHome) {
      await _favService.saveHomeStationId(picked.id);
      setState(() => _homeStationId = picked.id);
    } else {
      await _favService.saveHomeDestId(picked.id);
      setState(() => _homeDestId = picked.id);
    }
  }

  Future<void> _setTheme(ThemeMode mode) async {
    await _themeService.save(mode);
    widget.onThemeChanged(mode);
    setState(() => _theme = mode);
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text('This cannot be undone.',
            style: TextStyle(color: Colors.grey)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Clear', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed == true) await TripService().clearHistory();
  }

  Future<void> _pickCommuteTime({required bool isMorning}) async {
    final initial = TimeOfDay(
      hour: isMorning
          ? (_commute.morningHour ?? 8)
          : (_commute.eveningHour ?? 18),
      minute: isMorning
          ? (_commute.morningMinute ?? 0)
          : (_commute.eveningMinute ?? 0),
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    CommuteSettings updated;
    if (isMorning) {
      updated = _commute.copyWith(
          morningHour: picked.hour, morningMinute: picked.minute);
    } else {
      updated = _commute.copyWith(
          eveningHour: picked.hour, eveningMinute: picked.minute);
    }
    await _favService.saveCommuteSettings(updated);
    setState(() => _commute = updated);
    if (_commute.notificationsEnabled) _rescheduleCommute();
  }

  void _rescheduleCommute() async {
    await cancelAllCommuteTasks();
    if (_commute.morningHour != null && _commute.morningOriginName != null) {
      await scheduleCommuteTask(
        hour: _commute.morningHour!,
        minute: _commute.morningMinute ?? 0,
        originName: _commute.morningOriginName!,
        destName: _commute.morningDestName ?? 'destination',
        taskTag: 'commute_morning',
      );
    }
    if (_commute.eveningHour != null && _commute.eveningOriginName != null) {
      await scheduleCommuteTask(
        hour: _commute.eveningHour!,
        minute: _commute.eveningMinute ?? 0,
        originName: _commute.eveningOriginName!,
        destName: _commute.eveningDestName ?? 'destination',
        taskTag: 'commute_evening',
      );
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
        title: const Text('Settings',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Theme ────────────────────────────────────────────────────────
          _Section(
            title: 'Appearance',
            icon: LucideIcons.palette,
            children: [
              _ThemeTile(
                label: 'Dark',
                icon: LucideIcons.moon,
                selected: _theme == ThemeMode.dark,
                onTap: () => _setTheme(ThemeMode.dark),
              ),
              _ThemeTile(
                label: 'Light',
                icon: LucideIcons.sun,
                selected: _theme == ThemeMode.light,
                onTap: () => _setTheme(ThemeMode.light),
              ),
              _ThemeTile(
                label: 'System',
                icon: LucideIcons.smartphone,
                selected: _theme == ThemeMode.system,
                onTap: () => _setTheme(ThemeMode.system),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Home station ─────────────────────────────────────────────────
          _Section(
            title: 'Home Station',
            icon: LucideIcons.house,
            children: [
              _PickerTile(
                label: 'Nearest station',
                value: _homeStation?.name ?? 'Not set',
                onTap: () => _pickStation(isHome: true),
              ),
              _PickerTile(
                label: 'Default destination',
                value: _homeDest?.name ?? 'Not set',
                onTap: () => _pickStation(isHome: false),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Commute mode ─────────────────────────────────────────────────
          _Section(
            title: 'Commute Mode',
            icon: LucideIcons.clock,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Commute notifications',
                    style: TextStyle(fontSize: 14)),
                subtitle: const Text('Get notified when it\'s time to commute',
                    style: TextStyle(color: Colors.grey, fontSize: 12)),
                value: _commute.notificationsEnabled,
                activeColor: const Color(0xFFFCCC0A),
                onChanged: (v) async {
                  final updated =
                      _commute.copyWith(notificationsEnabled: v);
                  await _favService.saveCommuteSettings(updated);
                  setState(() => _commute = updated);
                  if (v) { _rescheduleCommute(); } else { await cancelAllCommuteTasks(); }
                },
              ),
              _CommuteTile(
                label: 'Morning alert',
                hour: _commute.morningHour,
                minute: _commute.morningMinute,
                onTap: () => _pickCommuteTime(isMorning: true),
              ),
              _CommuteTile(
                label: 'Evening alert',
                hour: _commute.eveningHour,
                minute: _commute.eveningMinute,
                onTap: () => _pickCommuteTime(isMorning: false),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Data ─────────────────────────────────────────────────────────
          _Section(
            title: 'Data',
            icon: LucideIcons.database,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.trash2, color: Colors.red, size: 20),
                title: const Text('Clear trip history',
                    style: TextStyle(color: Colors.red, fontSize: 14)),
                onTap: _clearHistory,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Helpers ──────────────────────────────────────────────────────────────────

Future<SubwayStation?> _showStationPicker(BuildContext context) {
  final controller = TextEditingController();
  List<SubwayStation> filtered = kAllStations.take(8).toList();
  return showModalBottomSheet<SubwayStation>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      return StatefulBuilder(builder: (ctx2, set) {
        return Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx2).viewInsets.bottom,
              top: 16,
              left: 16,
              right: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Search station…',
                  hintStyle: const TextStyle(color: Colors.grey),
                  filled: true,
                  fillColor:
                      isDark ? const Color(0xFF3A3A3C) : const Color(0xFFF0F0F5),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none),
                  prefixIcon:
                      const Icon(LucideIcons.search, color: Colors.grey, size: 18),
                ),
                onChanged: (q) {
                  set(() {
                    filtered = q.isEmpty
                        ? kAllStations.take(8).toList()
                        : kAllStations
                            .where((s) =>
                                s.name.toLowerCase().contains(q.toLowerCase()))
                            .take(8)
                            .toList();
                  });
                },
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 300,
                child: ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final s = filtered[i];
                    return ListTile(
                      title: Text(s.name),
                      subtitle: Text(s.lines.join(' · '),
                          style: const TextStyle(
                              color: Colors.grey, fontSize: 11)),
                      onTap: () => Navigator.pop(ctx2, s),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      });
    },
  );
}

class _Section extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _Section(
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
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14)),
          ]),
          const SizedBox(height: 12),
          Divider(color: Theme.of(context).dividerColor, height: 1),
          const SizedBox(height: 4),
          ...children,
        ],
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeTile(
      {required this.label,
      required this.icon,
      required this.selected,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedTextColor = isDark ? Colors.white : Colors.black87;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon,
          color: selected ? const Color(0xFFFCCC0A) : Colors.grey, size: 20),
      title: Text(label,
          style: TextStyle(
              color: selected ? selectedTextColor : Colors.grey, fontSize: 14)),
      trailing: selected
          ? const Icon(LucideIcons.check,
              color: Color(0xFFFCCC0A), size: 18)
          : null,
      onTap: onTap,
    );
  }
}

class _PickerTile extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const _PickerTile(
      {required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label,
          style: const TextStyle(color: Colors.grey, fontSize: 13)),
      subtitle: Text(value, style: const TextStyle(fontSize: 14)),
      trailing:
          const Icon(LucideIcons.chevronRight, color: Colors.grey, size: 18),
      onTap: onTap,
    );
  }
}

class _CommuteTile extends StatelessWidget {
  final String label;
  final int? hour;
  final int? minute;
  final VoidCallback onTap;

  const _CommuteTile(
      {required this.label,
      required this.hour,
      required this.minute,
      required this.onTap});

  String get _timeStr {
    if (hour == null) return 'Not set';
    final h = hour! == 0 ? 12 : (hour! > 12 ? hour! - 12 : hour!);
    final period = hour! < 12 ? 'AM' : 'PM';
    return '$h:${(minute ?? 0).toString().padLeft(2, '0')} $period';
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title:
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
      subtitle: Text(_timeStr, style: const TextStyle(fontSize: 14)),
      trailing:
          const Icon(LucideIcons.chevronRight, color: Colors.grey, size: 18),
      onTap: onTap,
    );
  }
}
