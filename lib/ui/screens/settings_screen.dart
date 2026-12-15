import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/backup_service.dart';
import '../../services/notification_service.dart';
import '../../services/lock_gate.dart';
import '../../services/pin_service.dart';
import '../../services/settings_service.dart';
import '../../state/providers.dart';
import '../../theme.dart';
import 'lock_prompt.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    // ماتش خالص مش مانع: حد المكسب بيتقفل بس وفيه ماتش لسه شغال.
    final current = ref.watch(matchProvider).valueOrNull;
    final hasOpenMatch = current != null && !current.isFinished;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإعدادات'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const _SectionTitle('اللعب'),
          SwitchListTile(
            value: settings.soundOn,
            onChanged: controller.setSound,
            title: const Text('الصوت'),
            subtitle: const Text(
              'الكرباج والطبلة. بيسكت لوحده لو الموبايل على صامت.',
              style: TextStyle(color: AppColors.ivoryDim, fontSize: 12),
            ),
            secondary: const Icon(Icons.volume_up, color: AppColors.accent),
          ),
          SwitchListTile(
            value: settings.vibrationOn,
            onChanged: controller.setVibration,
            title: const Text('الاهتزاز'),
            secondary: const Icon(Icons.vibration, color: AppColors.accent),
          ),
          _WinTargetTile(
            settings: settings,
            locked: hasOpenMatch,
            onChange: (value) async {
              // تغيير حد المكسب فعل محمي بالقفل.
              if (settings.lockReady) {
                final ok = await askForUnlock(
                  context: context,
                  action: ProtectedAction.changeWinTarget,
                  settings: settings,
                  gate: ref.read(lockGateProvider),
                );
                if (!ok) return;
              }
              await controller.setWinTarget(value);
            },
          ),

          const _SectionTitle('التقرير الأسبوعي'),
          SwitchListTile(
            value: settings.weeklyReminderOn,
            onChanged: (on) => _toggleReminder(context, ref, on),
            title: const Text('تذكير مساء الجمعة'),
            subtitle: const Text(
              'إشعار بترتيب الأسبوع.',
              style: TextStyle(color: AppColors.ivoryDim, fontSize: 12),
            ),
            secondary: const Icon(Icons.notifications_active_outlined,
                color: AppColors.accent),
          ),

          const _SectionTitle('الأمان'),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Text(
              'القفل بيحمي التعديل والمسح وتغيير حد المكسب بس — '
              'التسجيل العادي بيفضل مفتوح عشان ما يبطّأش اللعب.',
              style: TextStyle(color: AppColors.ivoryDim, fontSize: 12, height: 1.6),
            ),
          ),
          SwitchListTile(
            value: settings.lockOn,
            onChanged: (on) => _toggleLock(context, ref, on),
            title: const Text('قفل الأفعال الحسّاسة'),
            subtitle: settings.lockOn && !settings.hasPin
                ? const Text(
                    'محتاج رقم سري عشان يشتغل.',
                    style: TextStyle(color: AppColors.danger, fontSize: 12),
                  )
                : null,
            secondary: const Icon(Icons.lock_outline, color: AppColors.accent),
          ),
          if (settings.lockOn) ...[
            SwitchListTile(
              value: settings.useBiometrics,
              onChanged: controller.setBiometrics,
              title: const Text('البصمة أو الوش'),
              subtitle: const Text(
                'والرقم السري بديل لو مانفعش.',
                style: TextStyle(color: AppColors.ivoryDim, fontSize: 12),
              ),
              secondary: const Icon(Icons.fingerprint, color: AppColors.accent),
            ),
            ListTile(
              leading: const Icon(Icons.pin_outlined, color: AppColors.accent),
              title: Text(settings.hasPin ? 'غيّر الرقم السري' : 'اعمل رقم سري'),
              onTap: () => _setPin(context, ref),
            ),
          ],

          const _SectionTitle('النتايج'),
          ListTile(
            leading: const Icon(Icons.ios_share, color: AppColors.accent),
            title: const Text('تصدير نسخة احتياطية'),
            subtitle: const Text(
              'ملف بكل النتايج تقدر ترجّعه بعدين.',
              style: TextStyle(color: AppColors.ivoryDim, fontSize: 12),
            ),
            onTap: () => _export(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined, color: AppColors.accent),
            title: const Text('استرجاع نسخة احتياطية'),
            subtitle: const Text(
              'الملف بيتفحص بالكامل قبل القبول.',
              style: TextStyle(color: AppColors.ivoryDim, fontSize: 12),
            ),
            onTap: () => _import(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: AppColors.danger),
            title: const Text('مسح كل النتايج',
                style: TextStyle(color: AppColors.danger)),
            onTap: () => _clearHistory(context, ref),
          ),

          const _SectionTitle('عن التطبيق'),
          const ListTile(
            leading: Icon(Icons.shield_outlined, color: AppColors.accent),
            title: Text('التطبيق ما بيجمعش أي بيانات'),
            subtitle: Text(
              'مفيش إنترنت، مفيش إعلانات، مفيش تتبّع. كل حاجة على موبايلك '
              'في قاعدة بيانات مشفّرة، ولو مسحت التطبيق بتروح معاه.',
              style: TextStyle(color: AppColors.ivoryDim, fontSize: 12, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleLock(BuildContext context, WidgetRef ref, bool on) async {
    final settings = ref.read(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);

    if (on) {
      await controller.setLock(true);
      if (!settings.hasPin && context.mounted) {
        await _setPin(context, ref);
      }
      return;
    }

    // قفل القفل نفسه فعل محمي — عشان حد ماياخدش الموبايل ويقفله.
    if (settings.lockReady) {
      final ok = await askForUnlock(
        context: context,
        action: ProtectedAction.changeWinTarget,
        settings: settings,
        gate: ref.read(lockGateProvider),
      );
      if (!ok) return;
    }
    await controller.update(
      settings.copyWith(lockOn: false, clearPin: true),
    );
  }

  Future<void> _setPin(BuildContext context, WidgetRef ref) async {
    final pin = await showDialog<String>(
      context: context,
      builder: (context) => const _NewPinDialog(),
    );
    if (pin == null) return;

    final settings = ref.read(settingsProvider);
    final hash = await Future(() => PinService.hashPin(pin));
    await ref.read(settingsProvider.notifier).update(
          settings.copyWith(pin: hash, lockOn: true),
        );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الرقم السري اتسجل.')),
      );
    }
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final matches = await ref.read(repositoryProvider).finishedMatches();
    if (matches.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('مفيش نتايج تتصدّر.')),
        );
      }
      return;
    }

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/el-galad-backup.json');
    await file.writeAsString(BackupService.export(matches), encoding: utf8);

    if (!context.mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'نسخة احتياطية — جلاد الجلادين',
      sharePositionOrigin:
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    );
  }

  Future<void> _toggleReminder(
    BuildContext context,
    WidgetRef ref,
    bool on,
  ) async {
    if (!on) {
      await NotificationService.instance.cancelWeekly();
      await ref.read(settingsProvider.notifier).setWeeklyReminder(false);
      return;
    }

    final granted = await NotificationService.instance.requestPermission();
    if (!granted) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('الإشعارات مقفولة من إعدادات الموبايل.'),
          ),
        );
      }
      return;
    }

    await NotificationService.instance.scheduleWeekly();
    await ref.read(settingsProvider.notifier).setWeeklyReminder(true);
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final settings = ref.read(settingsProvider);
    if (settings.lockReady) {
      final ok = await askForUnlock(
        context: context,
        action: ProtectedAction.importBackup,
        settings: settings,
        gate: ref.read(lockGateProvider),
      );
      if (!ok) return;
    }

    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (file == null) return;

    String raw;
    try {
      final bytes = await file.xFile.readAsBytes();
      if (bytes.isEmpty) throw const FormatException('ملف فاضي');
      // allowMalformed: ملف بايظ بيوصل للفحص ويترفض برسالة واضحة
      // بدل ما يرمي استثناء هنا.
      raw = utf8.decode(bytes, allowMalformed: true);
    } on Object {
      if (context.mounted) _toast(context, 'مش قادر يقرا الملف.');
      return;
    }

    final result = BackupService.parse(raw);
    if (!context.mounted) return;

    switch (result) {
      case BackupInvalid(:final reason):
        _toast(context, reason);
      case BackupValid(:final matches):
        if (matches.isEmpty) {
          _toast(context, 'الملف مفيهوش ماتشات.');
          return;
        }
        final confirmed = await _confirmImport(context, matches.length);
        if (!confirmed || !context.mounted) return;

        final added =
            await ref.read(repositoryProvider).importMatches(matches);
        await ref.read(matchProvider.notifier).refresh();
        if (context.mounted) {
          _toast(
            context,
            added == matches.length
                ? 'اترجع $added ماتش.'
                : 'اترجع $added ماتش، والباقي كان موجود قبل كده.',
          );
        }
    }
  }

  Future<bool> _confirmImport(BuildContext context, int count) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'استرجاع النتايج؟',
          style: TextStyle(fontFamily: AppFonts.display, fontSize: 22),
        ),
        content: Text(
          'الملف فيه $count ماتش. هيتضافوا للسجل من غير ما يمسحوا اللي موجود، '
          'والماتشات المكررة هتتسكّب.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('بلاش',
                style: TextStyle(color: AppColors.ivoryDim)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('استرجع'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _clearHistory(BuildContext context, WidgetRef ref) async {
    final settings = ref.read(settingsProvider);
    if (settings.lockReady) {
      final ok = await askForUnlock(
        context: context,
        action: ProtectedAction.clearHistory,
        settings: settings,
        gate: ref.read(lockGateProvider),
      );
      if (!ok) return;
    }
    if (!context.mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'مسح كل النتايج؟',
          style: TextStyle(fontFamily: AppFonts.display, fontSize: 22),
        ),
        content: const Text(
          'كل الماتشات والتقارير هتروح، ومفيش رجوع. '
          'لو عايز تحتفظ بيها، صدّر نسخة احتياطية الأول.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('بلاش', style: TextStyle(color: AppColors.ivoryDim)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('امسح'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref.read(repositoryProvider).clearHistory();
    await ref.read(matchProvider.notifier).refresh();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اتمسحت كلها.')),
      );
    }
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 6),
        child: Text(
          text,
          style: const TextStyle(
            fontFamily: AppFonts.display,
            fontSize: 19,
            color: AppColors.accent,
          ),
        ),
      );
}

class _WinTargetTile extends StatelessWidget {
  const _WinTargetTile({
    required this.settings,
    required this.locked,
    required this.onChange,
  });

  final AppSettings settings;
  final bool locked;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.flag_outlined, color: AppColors.accent),
      title: const Text('حد المكسب'),
      subtitle: Text(
        locked
            ? 'فيه ماتش شغال — الحد بيتغير قبل بداية الماتش بس.'
            : '${settings.winTarget} نقطة',
        style: TextStyle(
          color: locked ? AppColors.danger : AppColors.ivoryDim,
          fontSize: 12,
        ),
      ),
      enabled: !locked,
      trailing: const Icon(Icons.chevron_left, color: AppColors.ivoryDim),
      onTap: locked ? null : () => _pick(context),
    );
  }

  Future<void> _pick(BuildContext context) async {
    var value = settings.winTarget;
    final picked = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text(
            'حد المكسب',
            style: TextStyle(fontFamily: AppFonts.display, fontSize: 22),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$value',
                style: const TextStyle(
                  fontFamily: AppFonts.display,
                  fontSize: 52,
                  color: AppColors.accent,
                ),
              ),
              Slider(
                value: value.toDouble(),
                min: kMinWinTarget.toDouble(),
                max: kMaxWinTarget.toDouble(),
                divisions: (kMaxWinTarget - kMinWinTarget) ~/ 5,
                activeColor: AppColors.primary,
                onChanged: (v) => setState(() => value = (v ~/ 5) * 5),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final preset in [101, 151, 201])
                    ActionChip(
                      label: Text('$preset'),
                      backgroundColor: AppColors.surfaceHigh,
                      onPressed: () => setState(() => value = preset),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء',
                  style: TextStyle(color: AppColors.ivoryDim)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, value),
              child: const Text('تمام'),
            ),
          ],
        ),
      ),
    );
    if (picked != null) onChange(picked);
  }
}

class _NewPinDialog extends StatefulWidget {
  const _NewPinDialog();

  @override
  State<_NewPinDialog> createState() => _NewPinDialogState();
}

class _NewPinDialogState extends State<_NewPinDialog> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _submit() {
    if (!PinPolicy.isWellFormed(_first.text)) {
      setState(() => _error =
          'الرقم لازم من ${PinPolicy.minLength} لـ ${PinPolicy.maxLength} أرقام.');
      return;
    }
    if (_first.text != _second.text) {
      setState(() => _error = 'الرقمين مش زي بعض.');
      return;
    }
    Navigator.pop(context, _first.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text(
        'رقم سري جديد',
        style: TextStyle(fontFamily: AppFonts.display, fontSize: 22),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PinField(controller: _first, label: 'الرقم السري', autofocus: true),
          const SizedBox(height: 12),
          _PinField(controller: _second, label: 'اكتبه تاني'),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                _error!,
                style: const TextStyle(color: AppColors.danger, fontSize: 13),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء', style: TextStyle(color: AppColors.ivoryDim)),
        ),
        FilledButton(onPressed: _submit, child: const Text('تمام')),
      ],
    );
  }
}

class _PinField extends StatelessWidget {
  const _PinField({
    required this.controller,
    required this.label,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        autofocus: autofocus,
        obscureText: true,
        keyboardType: TextInputType.number,
        maxLength: PinPolicy.maxLength,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 22, letterSpacing: 6),
        decoration: InputDecoration(labelText: label, counterText: ''),
      );
}
