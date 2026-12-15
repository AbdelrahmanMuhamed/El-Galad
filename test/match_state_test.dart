import 'package:el_galad/domain/match_state.dart';
import 'package:el_galad/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

MatchState fresh({int target = kDefaultWinTarget}) =>
    MatchState(teamA: 'الحيتان', teamB: 'الأسود', winTarget: target);

void main() {
  group('الحساب الأساسي', () {
    test('ماتش جديد يبدأ بصفر ومفيش كسبان', () {
      final m = fresh();
      expect(m.totalOf(TeamSide.a), 0);
      expect(m.totalOf(TeamSide.b), 0);
      expect(m.winner, isNull);
      expect(m.isFinished, isFalse);
      expect(m.canRecord, isTrue);
    });

    test('المجموع بيتجمع لكل فريق لوحده', () {
      final m = fresh()
          .recordRound(TeamSide.a, 20)
          .recordRound(TeamSide.b, 35)
          .recordRound(TeamSide.a, 15);
      expect(m.totalOf(TeamSide.a), 35);
      expect(m.totalOf(TeamSide.b), 35);
      expect(m.rounds.length, 3);
    });

    test('الباقي على 151 بيقل مع كل دور وما ينزلش تحت صفر', () {
      final m = fresh().recordRound(TeamSide.a, 40);
      expect(m.remainingFor(TeamSide.a), 111);
      expect(m.remainingFor(TeamSide.b), 151);

      final done = m.recordRound(TeamSide.a, 200);
      expect(done.remainingFor(TeamSide.a), 0);
    });

    test('شريط التقدم بين صفر وواحد', () {
      final m = fresh().recordRound(TeamSide.a, 75);
      expect(m.progressOf(TeamSide.a), closeTo(75 / 151, 1e-9));
      expect(m.recordRound(TeamSide.b, 400).progressOf(TeamSide.b), 1.0);
    });
  });

  group('التحقق من النقاط', () {
    test('لازم رقم صحيح أكبر من صفر', () {
      expect(MatchState.validatePoints(1).isValid, isTrue);
      expect(MatchState.validatePoints(0).isValid, isFalse);
      expect(MatchState.validatePoints(-5).isValid, isFalse);
      expect(MatchState.validatePoints(null).isValid, isFalse);
    });

    test('بيمسك غلطات الكتابة الكبيرة', () {
      expect(MatchState.validatePoints(kMaxRoundPoints).isValid, isTrue);
      expect(MatchState.validatePoints(kMaxRoundPoints + 1).isValid, isFalse);
    });

    test('التسجيل بنقاط غلط بيرفض', () {
      expect(() => fresh().recordRound(TeamSide.a, 0), throwsStateError);
    });
  });

  group('المكسب والقفل', () {
    test('معيار القبول: 140 + 11 يكسب فورًا، و140 + 10 لأ', () {
      final at140 = fresh().recordRound(TeamSide.a, 140);
      expect(at140.recordRound(TeamSide.a, 11).winner, TeamSide.a);
      expect(at140.recordRound(TeamSide.a, 11).isFinished, isTrue);

      final at150 = at140.recordRound(TeamSide.a, 10);
      expect(at150.totalOf(TeamSide.a), 150);
      expect(at150.winner, isNull, reason: '150 لسه تحت الحد');
      expect(at150.canRecord, isTrue);
    });

    test('بعد المكسب التسجيل بيتقفل', () {
      final done = fresh().recordRound(TeamSide.a, 151);
      expect(done.canRecord, isFalse);
      expect(() => done.recordRound(TeamSide.b, 10), throwsStateError);
    });

    test('حد المكسب قابل للتغيير', () {
      final m = fresh(target: 101).recordRound(TeamSide.b, 101);
      expect(m.winner, TeamSide.b);
      expect(fresh(target: 201).recordRound(TeamSide.b, 101).winner, isNull);
    });
  });

  group('التراجع والتعديل', () {
    test('معيار القبول: التراجع بعد الاحتفال يرجّع الماتش مفتوح بالمجموع الصحيح', () {
      final done = fresh().recordRound(TeamSide.a, 140).recordRound(TeamSide.a, 20);
      expect(done.isFinished, isTrue);

      final back = done.undoLastRound();
      expect(back.isFinished, isFalse);
      expect(back.canRecord, isTrue);
      expect(back.totalOf(TeamSide.a), 140);
      expect(back.rounds.length, 1);
    });

    test('التراجع على ماتش فاضي ما بيكسرش حاجة', () {
      expect(fresh().undoLastRound().rounds, isEmpty);
    });

    test('مسح دور من النص بيعيد الحساب', () {
      final m = fresh()
          .recordRound(TeamSide.a, 30)
          .recordRound(TeamSide.b, 40)
          .recordRound(TeamSide.a, 25);
      final after = m.removeRoundAt(1);
      expect(after.totalOf(TeamSide.a), 55);
      expect(after.totalOf(TeamSide.b), 0);
      expect(after.rounds.length, 2);
    });

    test('تعديل دور بيغيّر المجموع والفائز', () {
      final m = fresh().recordRound(TeamSide.a, 160);
      expect(m.winner, TeamSide.a);

      final fixed = m.editRoundAt(0, points: 60);
      expect(fixed.winner, isNull);
      expect(fixed.totalOf(TeamSide.a), 60);

      final moved = fixed.editRoundAt(0, winner: TeamSide.b);
      expect(moved.totalOf(TeamSide.a), 0);
      expect(moved.totalOf(TeamSide.b), 60);
    });

    test('تعديل بنقاط غلط بيترفض والحالة ما تتغيرش', () {
      final m = fresh().recordRound(TeamSide.a, 30);
      expect(() => m.editRoundAt(0, points: 0), throwsStateError);
      expect(m.totalOf(TeamSide.a), 30);
    });

    test('رقم دور مش موجود بيرمي خطأ', () {
      expect(() => fresh().removeRoundAt(0), throwsRangeError);
      expect(() => fresh().editRoundAt(3, points: 10), throwsRangeError);
    });
  });

  group('حالات خاصة', () {
    test('الفضيحة الكبرى لما الخسران مجموعه صفر', () {
      final m = fresh().recordRound(TeamSide.a, 151);
      expect(m.isCleanSweep, isTrue);
      expect(m.loser, TeamSide.b);
    });

    test('مش فضيحة كبرى لو الخسران عنده نقط', () {
      final m = fresh().recordRound(TeamSide.b, 10).recordRound(TeamSide.a, 151);
      expect(m.isCleanSweep, isFalse);
    });

    test('لو الاتنين عدّوا الحد بعد تعديل، الأعلى هو الكسبان', () {
      final m = MatchState(
        teamA: 'أ',
        teamB: 'ب',
        rounds: const [
          Round(winner: TeamSide.a, points: 160),
          Round(winner: TeamSide.b, points: 155),
        ],
      );
      expect(m.winner, TeamSide.a);
    });

    test('تعادل فوق الحد يعني الماتش لسه مكمّل', () {
      final m = MatchState(
        teamA: 'أ',
        teamB: 'ب',
        rounds: const [
          Round(winner: TeamSide.a, points: 160),
          Round(winner: TeamSide.b, points: 160),
        ],
      );
      expect(m.winner, isNull);
      expect(m.canRecord, isTrue);
    });
  });

  group('الحفظ والاسترجاع', () {
    test('معيار القبول: قفل التطبيق وفتحه ما يضيّعش أي نقطة', () {
      final m = fresh()
          .recordRound(TeamSide.a, 30)
          .recordRound(TeamSide.b, 45)
          .recordRound(TeamSide.a, 12);
      final restored = MatchState.fromJson(m.toJson());
      expect(restored.teamA, m.teamA);
      expect(restored.teamB, m.teamB);
      expect(restored.winTarget, m.winTarget);
      expect(restored.rounds, m.rounds);
      expect(restored.totalOf(TeamSide.a), 42);
      expect(restored.totalOf(TeamSide.b), 45);
    });
  });
}
