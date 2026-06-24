import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  static const _keys = {
    'jobMatches': 'notif_job_matches',
    'appUpdates': 'notif_app_updates',
    'cvTips': 'notif_cv_tips',
  };

  bool _jobMatches = true;
  bool _appUpdates = true;
  bool _cvTips = true;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    setState(() {
      _jobMatches = sp.getBool(_keys['jobMatches']!) ?? true;
      _appUpdates = sp.getBool(_keys['appUpdates']!) ?? true;
      _cvTips = sp.getBool(_keys['cvTips']!) ?? true;
      _loaded = true;
    });
  }

  Future<void> _save(String key, bool value) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(key, value);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notification settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                children: [
                  _Toggle(
                    title: 'New job matches',
                    subtitle: "We'll notify you when new roles fit your CV.",
                    value: _jobMatches,
                    onChanged: (v) {
                      setState(() => _jobMatches = v);
                      _save(_keys['jobMatches']!, v);
                    },
                  ),
                  _Toggle(
                    title: 'Application updates',
                    subtitle: 'Status changes on jobs you applied to.',
                    value: _appUpdates,
                    onChanged: (v) {
                      setState(() => _appUpdates = v);
                      _save(_keys['appUpdates']!, v);
                    },
                  ),
                  _Toggle(
                    title: 'CV tips and suggestions',
                    subtitle: 'Smart nudges when we spot an improvement.',
                    value: _cvTips,
                    onChanged: (v) {
                      setState(() => _cvTips = v);
                      _save(_keys['cvTips']!, v);
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Changes are saved automatically.',
                    style: txt.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _Toggle extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _Toggle({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border.all(color: cs.outline),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: txt.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: txt.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
