import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/match_repository.dart';
import '../../domain/models.dart';
import '../../domain/weekly_report.dart';
import '../../state/providers.dart';
import '../../theme.dart';
import 'share_card.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('السجل'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_forward),
            onPressed: () => Navigator.of(context).pop(),
          ),
          bottom: const TabBar(
            indicatorColor: AppColors.accent,
            labelColor: AppColors.accent,
            unselectedLabelColor: AppColors.ivoryDim,
            tabs: [
              Tab(text: 'الماتشات'),
              Tab(text: 'التقرير الأسبوعي'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_MatchesTab(), _ReportsTab()],
        ),
      ),
    );
  }
}

class _MatchesTab extends ConsumerWidget {
  const _MatchesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider);

    return history.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.accent),
      ),
      error: (e, _) => _Message('مشكلة في قراءة السجل:\n$e'),
      data: (matches) {
        if (matches.isEmpty) {
          return const _Message('لسه مفيش ماتشات خلصت.');
        }

        // عدد مرات فوز كل فريق على مستوى السجل كله.
        final wins = <String, int>{};
        for (final m in matches) {
          final w = m.winner;
          if (w == null) continue;
          final name = m.state.nameOf(w);
          wins[normalizeTeamName(name)] =
              (wins[normalizeTeamName(name)] ?? 0) + 1;
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
          itemCount: matches.length,
          itemBuilder: (context, i) => _MatchTile(
            record: matches[i],
            totalWins: wins[normalizeTeamName(
                  matches[i].state.nameOf(matches[i].winner ?? TeamSide.a),
                )] ??
                0,
          ),
        );
      },
    );
  }
}

class _MatchTile extends StatelessWidget {
  const _MatchTile({required this.record, required this.totalWins});

  final MatchRecord record;
  final int totalWins;

  @override
  Widget build(BuildContext context) {
    final winner = record.winner;
    final finished = record.finishedAt;

    return Card(
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    finished == null ? '' : formatArabicDate(finished),
                    style: const TextStyle(
                      color: AppColors.ivoryDim,
                      fontSize: 12,
                    ),
                  ),
                ),
                Text(
                  '${record.state.rounds.length} دور',
                  style: const TextStyle(
                    color: AppColors.ivoryDim,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _SideScore(
                    name: record.teamA,
                    points: record.state.totalOf(TeamSide.a),
                    isWinner: winner == TeamSide.a,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Text('—', style: TextStyle(color: AppColors.ivoryDim)),
                ),
                Expanded(
                  child: _SideScore(
                    name: record.teamB,
                    points: record.state.totalOf(TeamSide.b),
                    isWinner: winner == TeamSide.b,
                    alignEnd: true,
                  ),
                ),
              ],
            ),
            if (winner != null) ...[
              const SizedBox(height: 8),
              Text(
                'الجلاد: ${record.state.nameOf(winner)}'
                '${totalWins > 1 ? '  ·  $totalWins مرات فوز' : ''}',
                style: const TextStyle(color: AppColors.accent, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SideScore extends StatelessWidget {
  const _SideScore({
    required this.name,
    required this.points,
    required this.isWinner,
    this.alignEnd = false,
  });

  final String name;
  final int points;
  final bool isWinner;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: isWinner ? AppColors.accent : AppColors.ivoryDim,
            fontSize: 14,
          ),
        ),
        Text(
          '$points',
          style: TextStyle(
            fontFamily: AppFonts.display,
            fontSize: 30,
            color: isWinner ? AppColors.ivory : AppColors.ivoryDim,
          ),
        ),
      ],
    );
  }
}

class _ReportsTab extends ConsumerWidget {
  const _ReportsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(currentWeekReportProvider);
    final past = ref.watch(pastWeekReportsProvider).valueOrNull ?? const [];

    return current.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.accent),
      ),
      error: (e, _) => _Message('مشكلة في بناء التقرير:\n$e'),
      data: (report) => ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          _ReportBlock(report: report, isCurrent: true),
          if (past.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 22, 4, 10),
              child: Text(
                'الأسابيع اللي فاتت',
                style: TextStyle(fontFamily: AppFonts.display, fontSize: 19),
              ),
            ),
            for (final r in past) _ReportBlock(report: r, isCurrent: false),
          ],
        ],
      ),
    );
  }
}

class _ReportBlock extends StatelessWidget {
  const _ReportBlock({required this.report, required this.isCurrent});

  final WeeklyReport report;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isCurrent ? AppColors.accent : AppColors.surfaceHigh,
          width: isCurrent ? 1.6 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isCurrent ? 'الأسبوع ده' : formatWeekRange(report),
                  style: const TextStyle(
                    fontFamily: AppFonts.display,
                    fontSize: 20,
                    color: AppColors.accent,
                  ),
                ),
              ),
              if (report.standings.isNotEmpty)
                IconButton(
                  tooltip: 'شارك التقرير',
                  icon: const Icon(Icons.share, size: 20,
                      color: AppColors.ivoryDim),
                  onPressed: () =>
                      shareWeeklyReport(context: context, report: report),
                ),
            ],
          ),
          if (isCurrent)
            Text(
              formatWeekRange(report),
              style: const TextStyle(color: AppColors.ivoryDim, fontSize: 12),
            ),
          const SizedBox(height: 10),
          if (report.isEmpty)
            const Text(
              'مفيش ماتشات خلصت في الأسبوع ده.',
              style: TextStyle(color: AppColors.ivoryDim),
            )
          else ...[
            for (var i = 0; i < report.standings.length; i++)
              _StandingRow(rank: i + 1, standing: report.standings[i]),
            const SizedBox(height: 10),
            if (report.champion != null)
              _Title(
                icon: Icons.sports_mma,
                color: AppColors.accent,
                text: 'جلاد الأسبوع: ${report.champion!.name}',
              ),
            if (report.punchingBag != null)
              _Title(
                icon: Icons.sentiment_very_dissatisfied,
                color: AppColors.danger,
                text: 'زبون الكرباج: ${report.punchingBag!.name}',
              ),
          ],
        ],
      ),
    );
  }
}

class _StandingRow extends StatelessWidget {
  const _StandingRow({required this.rank, required this.standing});

  final int rank;
  final TeamStanding standing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            child: Text(
              '$rank',
              style: TextStyle(
                fontFamily: AppFonts.display,
                fontSize: 18,
                color: rank == 1 ? AppColors.accent : AppColors.ivoryDim,
              ),
            ),
          ),
          Expanded(
            child: Text(
              standing.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15),
            ),
          ),
          Text(
            '${standing.wins} فوز · ${standing.losses} خسارة',
            style: const TextStyle(color: AppColors.ivoryDim, fontSize: 12),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 54,
            child: Text(
              '${standing.pointsFor}',
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: AppColors.ivoryDim,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: color, fontSize: 14),
              ),
            ),
          ],
        ),
      );
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ivoryDim,
              fontSize: 15,
              height: 1.6,
            ),
          ),
        ),
      );
}
