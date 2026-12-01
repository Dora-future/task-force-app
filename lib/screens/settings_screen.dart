import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_preferences.dart';
import '../services/local_auth_session.dart';
import '../services/reminder_service.dart';
import '../services/taskforce_data_store.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const Color navy = Color(0xFF0B1330);
  static const Color blue = Color(0xFF163A70);
  static const Color gold = Color(0xFFF4C95D);
  final TaskForcePreferences prefs = TaskForcePreferences.instance;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: navy,
    appBar: AppBar(
      backgroundColor: blue,
      foregroundColor: Colors.white,
      title: const Text('Settings and Privacy'),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _header(),
          _group('ACCOUNT', Icons.person_outline, [
            _row('Personal details', Icons.badge_outlined),
            _row('Privacy and security', Icons.shield_outlined),
            _row('Username and password', Icons.key_outlined),
            _row('Verification', Icons.verified_user_outlined),
          ]),
          _group('VOICE & REMINDERS', Icons.mic_none, [
            _switch(
              'Voice control',
              'voice_control',
              Icons.record_voice_over_outlined,
            ),
            _switch(
              'Microphone settings',
              'microphone_enabled',
              Icons.mic_outlined,
              note: 'Preference only; microphone capture is not connected.',
            ),
            _switch(
              'Wake word / Activation',
              'wake_word',
              Icons.hearing_outlined,
              note: 'Wake-word listening is not implemented.',
            ),
            _switch(
              'Voice feedback choice',
              'voice_feedback',
              Icons.volume_up_outlined,
            ),
            _switch(
              'Voice note settings',
              'voice_notes',
              Icons.mic_external_on_outlined,
              initial: true,
              note: 'Voice capture is not connected.',
            ),
            _row('Reminder settings', Icons.notifications_active_outlined),
          ]),
          _group('YOUR EXPERIENCE', Icons.tune, [
            _row(
              'Appearance and theme',
              Icons.contrast_outlined,
              trailing: prefs.appearanceLabel,
            ),
            _row('Accessibility controls', Icons.accessibility_new),
            _row(
              'Sound',
              Icons.volume_up_outlined,
              trailing: _bool('sound_enabled', true) ? 'On' : 'Off',
            ),
            _row('Focus and neurodiversity options', Icons.center_focus_strong),
            _row('Task manager', Icons.checklist),
          ]),
          _group('DATA & HELP', Icons.storage_outlined, [
            _switch(
              'Data and sync',
              'sync_enabled',
              Icons.sync_outlined,
              note: 'Cloud sync is not connected.',
            ),
            _row('Developer options', Icons.developer_mode),
            _row('Customer support', Icons.help_outline),
            _row('Contact developer team', Icons.mail_outline),
            _row('Report a fault', Icons.bug_report_outlined),
          ]),
          const Padding(
            padding: EdgeInsets.only(top: 13),
            child: Text(
              'Preferences, events, and tasks save locally. Login, microphone capture, and cloud calendar sync need connected services. Web notifications work only while the app stays open.',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    ),
    bottomNavigationBar: BottomNavigationBar(
      currentIndex: 1,
      type: BottomNavigationBarType.fixed,
      backgroundColor: gold,
      selectedItemColor: blue,
      unselectedItemColor: const Color(0xFF29344B),
      items: const [
        BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Home'),
        BottomNavigationBarItem(
          icon: Icon(Icons.settings_outlined),
          label: 'Settings',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person_outline),
          label: 'Login',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.view_list_outlined),
          label: 'Tasks',
        ),
      ],
      onTap: (index) {
        if (index == 0) {
          Navigator.popUntil(context, (route) => route.isFirst);
        } else if (index == 2) {
          Navigator.pushNamed(context, '/login');
        } else if (index == 3) {
          Navigator.pushNamed(context, '/tasks');
        }
      },
    ),
  );

  bool _bool(String key, [bool fallback = false]) =>
      prefs.boolean(key, fallback);

  Widget _header() => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(18, 17, 18, 14),
    decoration: BoxDecoration(
      color: blue,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFF45679B)),
    ),
    child: Column(
      children: [

        const Text(
          'Settings',
          style: TextStyle(
            color: Colors.white,
            fontSize: 25,
            fontWeight: FontWeight.bold,
            fontFamily: 'Georgia',
          ),
        ),
        const Divider(color: gold, thickness: 2, indent: 65, endIndent: 65),
        const Text(
          'Make Task Force work the way you do.',
          style: TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    ),
  );

  Widget _group(String title, IconData icon, List<Widget> rows) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(3, 0, 3, 6),
          child: Row(
            children: [
              Icon(icon, size: 15, color: gold),
              const SizedBox(width: 7),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1C3155),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF45679B)),
          ),
          child: Column(
            children: [
              for (int i = 0; i < rows.length; i++) ...[
                rows[i],
                if (i < rows.length - 1)
                  const Divider(height: 1, indent: 45, color: Colors.white12),
              ],
            ],
          ),
        ),
      ],
    ),
  );

  Widget _row(String title, IconData icon, {String? trailing}) => ListTile(
    dense: true,
    leading: Icon(icon, color: gold, size: 19),
    title: Text(
      title,
      style: const TextStyle(color: Colors.white, fontSize: 12),
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (trailing != null)
          Text(
            trailing,
            style: const TextStyle(color: Colors.white60, fontSize: 10),
          ),
        const Icon(Icons.chevron_right, color: Colors.white54, size: 19),
      ],
    ),
    onTap: () => _open(title),
  );

  Widget _switch(
    String title,
    String key,
    IconData icon, {
    bool initial = false,
    String? note,
  }) => StatefulBuilder(
    builder: (context, setLocal) => SwitchListTile.adaptive(
      dense: true,
      value: _bool(key, initial),
      activeThumbColor: gold,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      secondary: Icon(icon, color: gold, size: 19),
      title: Text(
        title,
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
      subtitle: note == null
          ? null
          : Text(
              note,
              style: const TextStyle(color: Colors.white54, fontSize: 9),
            ),
      onChanged: (value) async {
        if (key == 'reminders_enabled' && value) {
          final allowed = await ReminderService.instance.requestPermission();
          if (!allowed) {
            if (mounted) {
              await _message(
                'Notifications not enabled',
                'Allow notifications in your device or browser settings, then turn reminders on again.',
              );
            }
            return;
          }
        }
        await prefs.setValue(key, value);
        if (key == 'reminders_enabled') {
          await TaskForceDataStore.instance.syncReminders();
        }
        setLocal(() {});
        if (mounted) setState(() {});
      },
    ),
  );

  Future<void> _open(String item) async {
    switch (item) {
      case 'Personal details':
        await _editName();
      case 'Privacy and security':
        await _privacy();
      case 'Verification':
      case 'Developer options':
        await _mfa();
      case 'Username and password':
        await _message(
          item,
          'Account registration and server-side password authentication are not connected. Do not enter a real password here.',
        );
      case 'Appearance and theme':
        await _appearance();
      case 'Accessibility controls':
        await _preferencesDialog(item, [
          _switch('Larger text', 'large_text', Icons.text_fields),
          _switch('Higher contrast', 'high_contrast', Icons.tonality),
          _switch('Reduce motion', 'reduce_motion', Icons.motion_photos_off),
        ], note: 'Text scaling and reduced motion apply across the app.');
      case 'Reminder settings':
        await _preferencesDialog(
          item,
          [
            _switch(
              'Enable task reminders',
              'reminders_enabled',
              Icons.notifications,
              initial: false,
            ),
            _switch(
              'Gentle focus prompts',
              'focus_prompts',
              Icons.center_focus_strong,
              initial: true,
            ),
          ],
          note:
              'Event and task reminders use local notifications. Web and desktop browsers can notify only while this app is open.',
        );
      case 'Sound':
        await _preferencesDialog(
          item,
          [
            _switch(
              'In-app sound',
              'sound_enabled',
              Icons.volume_up,
              initial: true,
            ),
          ],
          note: 'Saved locally. The prototype does not currently play sounds.',
        );
      case 'Focus and neurodiversity options':
        await _preferencesDialog(item, [
          _switch(
            'Gentle focus prompts',
            'focus_prompts',
            Icons.center_focus_strong,
            initial: true,
          ),
          _switch(
            'Confirm suggested actions',
            'confirm_ai_actions',
            Icons.verified_outlined,
            initial: true,
          ),
        ]);
      case 'Task manager':
        await _preferencesDialog(item, [
          _switch(
            'Show completed tasks',
            'show_completed_tasks',
            Icons.check_circle_outline,
            initial: true,
          ),
          _switch(
            'Confirm AI suggestions before applying',
            'confirm_ai_actions',
            Icons.verified_outlined,
            initial: true,
          ),
        ]);
      case 'Data and sync':
        await _privacy();
      case 'Customer support':
        await _message(
          item,
          'Support links can be added when a support channel is configured.',
        );
      case 'Contact developer team':
        await _message(
          item,
          'No developer contact address is configured in this local build.',
        );
      case 'Report a fault':
        await _reportFault();
      default:
        await _message(
          item,
          'Your preference is saved on this device. Speech capture and microphone access are not connected to this prototype.',
        );
    }
  }

  Future<void> _editName() async {
    final TextEditingController controller = TextEditingController(
      text: prefs.name,
    );
    final String? value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Personal details'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null && value.isNotEmpty) {
      await prefs.setValue('profile_name', value);
    }
  }

  Future<void> _appearance() async {
    String selection = prefs.appearance;
    final String? result = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Appearance and theme'),
          content: DropdownButtonFormField<String>(
            initialValue: selection,
            items: const [
              DropdownMenuItem(
                value: 'system',
                child: Text('Use device setting'),
              ),
              DropdownMenuItem(value: 'light', child: Text('Light')),
              DropdownMenuItem(value: 'dark', child: Text('Dark')),
            ],
            onChanged: (value) {
              if (value != null) setDialog(() => selection = value);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, selection),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (result != null) await prefs.setValue('appearance', result);
  }

  Future<void> _preferencesDialog(
    String title,
    List<Widget> controls, {
    String? note,
  }) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...controls,
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(note, style: Theme.of(context).textTheme.bodySmall),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    ),
  );

  Future<void> _privacy() => _preferencesDialog(
    'Privacy and security',
    [
      _switch(
        'Optional analytics (off by default)',
        'analytics_enabled',
        Icons.analytics_outlined,
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Export local data'),
        subtitle: const Text('Copy a JSON export to your clipboard.'),
        trailing: const Icon(Icons.copy),
        onTap: _exportData,
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Delete local app data'),
        subtitle: const Text('Remove tasks, events, mood notes and settings.'),
        trailing: const Icon(Icons.delete_outline),
        onTap: _confirmDelete,
      ),
    ],
    note: 'These controls cover this device only. No server is connected.',
  );

  Future<void> _exportData() async {
    final Map<String, Object?> data = await prefs.exportLocalData();
    await Clipboard.setData(
      ClipboardData(text: const JsonEncoder.withIndent('  ').convert(data)),
    );
    if (mounted) {
      await _message(
        'Export copied',
        'Available local data was copied as JSON.',
      );
    }
  }

  Future<void> _confirmDelete() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete local app data?'),
        content: const Text(
          'This removes locally saved tasks, events, mood notes, and settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      LocalAuthSession.instance.signOut();
      await prefs.deleteLocalData();
      if (mounted) {
        await _message(
          'Data deleted',
          'Local Task Force data was removed from this device.',
        );
      }
    }
  }

  Future<void> _mfa() async {
    String? code;
    String? feedback;
    DateTime? expiry;
    int tries = 0;
    Timer? timer;
    final TextEditingController input = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialog) {
          timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
            if (expiry != null &&
                DateTime.now().isAfter(expiry!) &&
                context.mounted) {
              setDialog(() {
                code = null;
                feedback = 'Code expired. Generate a new one.';
              });
              timer?.cancel();
            }
          });
          return AlertDialog(
            title: const Text('Developer MFA · local demo'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'This test code is generated and checked on this device. It is not real account authentication.',
                  ),
                  const SizedBox(height: 12),
                  SelectableText(
                    code ?? 'No active code',
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 4,
                    ),
                  ),
                  if (code != null)
                    Text(
                      'Expires in 2 minutes · ${5 - tries} attempts left',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  TextField(
                    controller: input,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: 'Paste the code',
                      counterText: '',
                    ),
                  ),
                  if (feedback != null) Text(feedback!),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  setDialog(() {
                    code = Random.secure()
                        .nextInt(1000000)
                        .toString()
                        .padLeft(6, '0');
                    expiry = DateTime.now().add(const Duration(minutes: 2));
                    tries = 0;
                    feedback = null;
                  });
                },
                child: const Text('Generate code'),
              ),
              if (code != null)
                TextButton(
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: code!)),
                  child: const Text('Copy'),
                ),
              TextButton(
                onPressed: () {
                  if (code == null ||
                      expiry == null ||
                      DateTime.now().isAfter(expiry!)) {
                    setDialog(
                      () => feedback = 'Generate a current test code first.',
                    );
                  } else if (input.text == code) {
                    setDialog(() {
                      feedback =
                          'Verified locally. No account was authenticated.';
                      code = null;
                    });
                    timer?.cancel();
                  } else {
                    setDialog(() {
                      tries++;
                      feedback = tries >= 5
                          ? 'Too many attempts. Generate a new code.'
                          : 'Incorrect code. ${5 - tries} attempts remain.';
                      if (tries >= 5) {
                        code = null;
                        timer?.cancel();
                      }
                    });
                  }
                },
                child: const Text('Verify'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
    timer?.cancel();
    input.dispose();
  }

  Future<void> _reportFault() async {
    final TextEditingController controller = TextEditingController();
    final String? report = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Report a fault'),
        content: TextField(
          controller: controller,
          minLines: 3,
          maxLines: 5,
          decoration: const InputDecoration(hintText: 'Describe what happened'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Copy report'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (report != null && report.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: report));
      if (mounted) {
        await _message(
          'Report copied',
          'The report is on your clipboard. Nothing was sent.',
        );
      }
    }
  }

  Future<void> _message(String title, String message) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}
