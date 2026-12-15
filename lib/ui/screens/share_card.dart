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
/// الصورة بتتحفظ في مجلد مؤقت وبتتشارك من غير ما تخرج أي بيانات تانية.
Future<File?> _renderToPng(
  BuildContext context,
  Widget content, {
  Size size = const Size(1080, 1350),
  String fileName = 'el-galad.png',
}) async {
  final boundary = RenderRepaintBoundary();
  final view = View.of(context);

  final pipeline = PipelineOwner();
  final buildOwner = BuildOwner(focusManager: FocusManager());

  final root = RenderPositionedBox(
    alignment: Alignment.center,
    child: boundary,
  );

  final adapter = RenderView(
    view: view,
    child: root,
    configuration: ViewConfiguration(
      physicalConstraints: BoxConstraints.tight(size),
      logicalConstraints: BoxConstraints.tight(size),
      devicePixelRatio: 1,
    ),
  );

  pipeline.rootNode = adapter;
  adapter.prepareInitialFrame();

  final element = RenderObjectToWidgetAdapter<RenderBox>(
    container: boundary,
    child: Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
        data: MediaQueryData(size: size),
        child: SizedBox.fromSize(size: size, child: content),
      ),
    ),
  ).attachToRenderTree(buildOwner);

  buildOwner
    ..buildScope(element)
    ..finalizeTree();
  pipeline
    ..flushLayout()
    ..flushCompositingBits()
    ..flushPaint();

  final image = await boundary.toImage();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  if (bytes == null) return null;

  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsBytes(bytes.buffer.asUint8List());
  return file;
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
  if (file == null) return;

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
  if (file == null) return;

  if (!context.mounted) return;
  await Share.shareXFiles(
    [XFile(file.path)],
    text: 'تقرير الأسبوع — جلاد الجلادين',
    sharePositionOrigin: _popoverAnchor(context),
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
  const _CardShell({required this.child});

  final Widget child;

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
      padding: const EdgeInsets.all(56),
      child: child,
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
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'جلاد الجلادين',
            style: TextStyle(
              fontFamily: AppFonts.display,
              fontSize: 54,
              color: AppColors.accent,
            ),
          ),
          JalladFigure(
            teamName: match.nameOf(winner),
            whipSwing: 1,
            size: 420,
          ),
          Column(
            children: [
              Text(
                '${match.nameOf(winner)}  ${match.totalOf(winner)}'
                '   —   '
                '${match.totalOf(winner.other)}  ${match.nameOf(winner.other)}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: AppFonts.display,
                  fontSize: 46,
                  color: AppColors.ivory,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                taunt,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 32,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'تقرير الأسبوع',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppFonts.display,
              fontSize: 56,
              color: AppColors.accent,
            ),
          ),
          Text(
            formatWeekRange(report),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, color: AppColors.ivoryDim),
          ),
          const SizedBox(height: 40),
          for (var i = 0; i < report.standings.length && i < 8; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        fontFamily: AppFonts.display,
                        fontSize: 38,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      report.standings[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 34, color: AppColors.ivory),
                    ),
                  ),
                  Text(
                    '${report.standings[i].wins} فوز',
                    style: const TextStyle(fontSize: 30, color: AppColors.ivoryDim),
                  ),
                ],
              ),
            ),
          const Spacer(),
          if (report.champion != null)
            Text(
              'جلاد الأسبوع: ${report.champion!.name}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: AppFonts.display,
                fontSize: 40,
                color: AppColors.accent,
              ),
            ),
          if (report.punchingBag != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'زبون الكرباج: ${report.punchingBag!.name}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 32, color: AppColors.danger),
              ),
            ),
        ],
      ),
    );
  }
}
