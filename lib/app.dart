import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'state/providers.dart';
import 'theme.dart';
import 'ui/screens/start_screen.dart';

class ElGaladApp extends ConsumerWidget {
  const ElGaladApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // الإعدادات لازم تتحمّل قبل أي شاشة، عشان حد المكسب والصوت يبقوا جاهزين.
    final settings = ref.watch(settingsServiceProvider);

    return MaterialApp(
      title: 'جلاد الجلادين',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: switch (settings) {
        AsyncData() => const StartScreen(),
        AsyncError(:final error) => _StartupError(error: error),
        _ => const _Splash(),
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppColors.accent),
        ),
      );
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(28),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: AppColors.danger, size: 56),
              const SizedBox(height: 16),
              const Text(
                'التطبيق مش قادر يفتح',
                style: TextStyle(fontFamily: AppFonts.display, fontSize: 26),
              ),
              const SizedBox(height: 10),
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.ivoryDim),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
