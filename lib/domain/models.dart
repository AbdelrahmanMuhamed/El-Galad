import 'package:meta/meta.dart';

/// أقصى طول لاسم الفريق — الواجهة لازم تستحمله من غير ما تتكسر.
const int kMaxTeamNameLength = 20;

/// حد المكسب الافتراضي.
const int kDefaultWinTarget = 151;

enum TeamSide { a, b }

extension TeamSideX on TeamSide {
  TeamSide get other => this == TeamSide.a ? TeamSide.b : TeamSide.a;
}

/// دور واحد: مين كسب وكام نقطة.
@immutable
class Round {
  const Round({required this.winner, required this.points});

  final TeamSide winner;
  final int points;

  Round copyWith({TeamSide? winner, int? points}) =>
      Round(winner: winner ?? this.winner, points: points ?? this.points);

  Map<String, Object?> toJson() => {'winner': winner.name, 'points': points};

  static Round fromJson(Map<String, Object?> json) => Round(
        winner: TeamSide.values.byName(json['winner'] as String),
        points: json['points'] as int,
      );

  @override
  bool operator ==(Object other) =>
      other is Round && other.winner == winner && other.points == points;

  @override
  int get hashCode => Object.hash(winner, points);

  @override
  String toString() => 'Round(${winner.name}, $points)';
}

/// نتيجة التحقق من رقم النقاط قبل ما يتسجل.
sealed class PointsValidation {
  const PointsValidation();
  bool get isValid => this is ValidPoints;
}

class ValidPoints extends PointsValidation {
  const ValidPoints(this.points);
  final int points;
}

class InvalidPoints extends PointsValidation {
  const InvalidPoints(this.reason);

  /// رسالة جاهزة للعرض بالعربي.
  final String reason;
}
