import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/match_state.dart';
import '../../domain/models.dart';
import '../../domain/weekly_report.dart';
import '../../theme.dart';
import '../widgets/jallad_figure.dart';

/// بيرسم ودجت بره الشاشة ويحوّله صورة PNG.
///
/// الودجت بيتحط في Overlay مزحزح برّه حدود الشاشة: بيتبني ويترسم فعلًا
/// (فـ`toImage` بتشتغل)، بس المستخدم ما بيشوفوش. ده أضمن من إننا نسوق
/// pipeline يدوي بنفسنا.
@visibleForTesting
Future<File?> renderCardForTest(
  BuildContext context,
  Widget content, {
  Size size = const Size(540, 675),
}) =>
    _renderToPng(context, content, size: size, fileName: 'el-galad-test.png');

/// الكروت نفسها، متاحة للاختبار.
@visibleForTesting
Widget matchCardForTest(MatchState match, String taunt) =>
    _MatchCard(match: match, taunt: taunt);

@visibleForTesting
Widget reportCardForTest(WeeklyReport report) => _ReportCard(report: report);

Future<File?> _renderToPng(
  BuildContext context,
  Widget content, {
  Size size = const Size(1080, 1350),
  String fileName = 'el-galad.png',
}) async {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return null;

  final key = GlobalKey();
  final completer = Completer<void>();

  final entry = OverlayEntry(
    builder: (context) => Positioned(
      // برّه الشاشة بالكامل، فمحدش بيشوفه.
      left: -size.width - 100,
      top: -size.height - 100,
      child: RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQueryData(size: size, devicePixelRatio: 1),
            child: SizedBox.fromSize(
              size: size,
              child: Material(color: Colors.transparent, child: content),
            ),
          ),
        ),
      ),
    ),
  );

  overlay.insert(entry);
  try {
    // إطار واحد كفاية: البناء والرسم بيحصلوا فيه، والـcallback بتتنادى بعده.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!completer.isCompleted) completer.complete();
      })
      ..ensureVisualUpdate();
    await completer.future;

    final boundary =
        key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null || boundary.debugNeedsPaint) return null;

    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes == null) return null;

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes.buffer.asUint8List());
    return file;
  } on Object catch (e) {
    debugPrint('مشكلة في تحضير الصورة: $e');
    return null;
  } finally {
    entry.remove();
  }
}

/// بيشارك صورة فيها الجلاد والنتيجة النهائية.
Future<void> shareMatchCard({
  required BuildContext context,
  required MatchState match,
  required String taunt,
}) async {
  final file = await _renderToPng(
    context,
    _MatchCard(match: match, taunt: taunt),
    fileName: 'el-galad-match.png',
  );
  if (file == null) {
    if (context.mounted) _shareFailed(context);
    return;
  }

  if (!context.mounted) return;
  await Share.shareXFiles(
    [XFile(file.path)],
    text: 'اتجلدوا في الدومينو 😈',
    sharePositionOrigin: _popoverAnchor(context),
  );
}

/// بيشارك التقرير الأسبوعي كصورة.
Future<void> shareWeeklyReport({
  required BuildContext context,
  required WeeklyReport report,
}) async {
  final file = await _renderToPng(
    context,
    _ReportCard(report: report),
    fileName: 'el-galad-week.png',
  );
  if (file == null) {
    if (context.mounted) _shareFailed(context);
    return;
  }

  if (!context.mounted) return;
  await Share.shareXFiles(
    [XFile(file.path)],
    text: 'تقرير الأسبوع — جلاد الجلادين',
    sharePositionOrigin: _popoverAnchor(context),
  );
}

void _shareFailed(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      const SnackBar(content: Text('مش قادر يحضّر الصورة دلوقتي.')),
    );
}

/// شيت المشاركة على الآيباد لازم له مكان يطلع منه، وإلا بيرمي استثناء.
Rect _popoverAnchor(BuildContext context) {
  final box = context.findRenderObject() as RenderBox?;
  if (box == null || !box.hasSize) {
    final size = MediaQuery.sizeOf(context);
    return Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: 1,
      height: 1,
    );
  }
  return box.localToGlobal(Offset.zero) & box.size;
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.builder});

  /// بياخد معامل تكبير نسبة لعرض 1080، فالكارت يطلع مظبوط على أي مقاس.
  final Widget Function(BuildContext context, double scale) builder;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.3),
          radius: 1.2,
          colors: [Color(0xFF2A1416), AppColors.background],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = constraints.maxWidth / 1080;
          return Padding(
            padding: EdgeInsets.all(56 * scale),
            child: builder(context, scale),
          );
        },
      ),
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.match, required this.taunt});

  final MatchState match;
  final String taunt;

  @override
  Widget build(BuildContext context) {
    final winner = match.winner ?? TeamSide.a;

    return _CardShell(
      builder: (context, scale) => Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'جلاد الجلادين',
            style: TextStyle(
              fontFamily: AppFonts.display,
              fontSize: 54 * scale,
              color: AppColors.accent,
            ),
          ),
          Flexible(
            child: JalladFigure(
              teamName: match.nameOf(winner),
              whipSwing: 1,
              size: 420 * scale,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${match.nameOf(winner)}  ${match.totalOf(winner)}'
                  '   —   '
                  '${match.totalOf(winner.other)}  ${match.nameOf(winner.other)}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: AppFonts.display,
                    fontSize: 46 * scale,
                    color: AppColors.ivory,
                  ),
                ),
              ),
              SizedBox(height: 22 * scale),
              Text(
                taunt,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 32 * scale,
                  color: AppColors.ivoryDim,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report});

  final WeeklyReport report;

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      builder: (context, scale) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'تقرير الأسبوع',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppFonts.display,
              fontSize: 56 * scale,
              color: AppColors.accent,
            ),
          ),
          Text(
            formatWeekRange(report),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26 * scale, color: AppColors.ivoryDim),
          ),
          SizedBox(height: 40 * scale),
          // بنعرض أول 8 فرق بس، والباقي بيتسكّب عشان الكارت ما يطولش.
          Flexible(
            child: ListView(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              children: [
                for (var i = 0; i < report.standings.length && i < 8; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: 18 * scale),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 64 * scale,
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontFamily: AppFonts.display,
                              fontSize: 38 * scale,
                              color: AppColors.accent,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            report.standings[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 34 * scale,
                              color: AppColors.ivory,
                            ),
                          ),
                        ),
                        Text(
                          '${report.standings[i].wins} فوز',
                          style: TextStyle(
                            fontSize: 30 * scale,
                            color: AppColors.ivoryDim,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (report.champion != null)
            Text(
              'جلاد الأسبوع: ${report.champion!.name}',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppFonts.display,
                fontSize: 40 * scale,
                color: AppColors.accent,
              ),
            ),
          if (report.punchingBag != null)
            Padding(
              padding: EdgeInsets.only(top: 10 * scale),
              child: Text(
                'زبون الكرباج: ${report.punchingBag!.name}',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 32 * scale, color: AppColors.danger),
              ),
            ),
        ],
      ),
    );
  }
}
