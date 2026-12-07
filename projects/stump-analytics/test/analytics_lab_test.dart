import 'package:test/test.dart';
import 'package:stump_analytics/models/transaction.dart';
import 'package:stump_analytics/services/analytics_lab.dart';

StumpTransaction tx(double amount, String type, String cat, DateTime d, {String note = ''}) =>
    StumpTransaction(amount: amount, type: type, categoryId: cat, note: note, date: d, source: 'manual');

void main() {
  final txns = [
    tx(50000, 'income', 'income', DateTime(2026, 9, 1)),
    tx(1200, 'expense', 'food', DateTime(2026, 9, 2), note: 'Nyama choma'),
    tx(300, 'expense', 'food', DateTime(2026, 9, 2)),
    tx(8000, 'expense', 'shopping', DateTime(2026, 9, 5), note: 'Shoes'),
    tx(200, 'expense', 'transport', DateTime(2026, 9, 5)),
    tx(200, 'expense', 'transport', DateTime(2026, 9, 6)),
    tx(9000, 'expense', 'shopping', DateTime(2026, 8, 10)),
    tx(12000, 'expense', 'family', DateTime(2026, 8, 20)),
  ];
  final now = DateTime(2026, 9, 10);

  test('daily points, category totals and bubbles', () {
    final days = AnalyticsLab.daily(txns, 2026, 9);
    expect(days.length, 30);
    expect(days[1].spent, 1500);
    expect(days[1].topExpense!.note, 'Nyama choma');
    expect(days[0].income, 50000);
    expect(AnalyticsLab.categoryTotals(txns, 2026, 9), {'food': 1500, 'shopping': 8000, 'transport': 400});
    final b = AnalyticsLab.bubbles(txns, 2026, 9);
    expect(b.first.categoryId, 'shopping');
    expect(b.firstWhere((x) => x.categoryId == 'transport').count, 2);
    final r = AnalyticsLab.radar(txns, 2026, 9, ['food', 'shopping', 'family']);
    expect(r['shopping'], 1);
    expect(r['family'], 0);
  });

  test('forecast is a least-squares line through the last three', () {
    final f = AnalyticsLab.forecast([100, 200, 300, 400]);
    expect(f.history, [200, 300, 400]);
    expect(f.next, closeTo(500, 1e-9));
    expect(AnalyticsLab.forecast([50]).usable, isFalse);
    expect(AnalyticsLab.forecast([500, 100]).next, 0); // never negative
    expect(AnalyticsLab.monthlyTotals(txns, 2026, 9, 3), [0, 21000, 9900]);
  });

  test('fun stats', () {
    final f = AnalyticsLab.funStats(txns, 2026, 9, now: now);
    expect(f.mostExpensiveMeal!.amount, 1200);
    expect(f.biggestPurchase!.amount, 8000);
    expect(f.favoriteCategory, anyOf('food', 'transport'));
    expect(f.biggestSavingDay!.day.day, 1);
    expect(f.longestSavingStreak, 1);
    expect(f.averageDailySpend, closeTo(9900 / 10, 1e-9));
  });

  test('markers: salary, goal deadline, holidays, recorded achievements', () {
    final m = AnalyticsLab.markers(
      txns: txns,
      year: 2026,
      month: 10,
      goalDeadlines: [(DateTime(2026, 10, 3), 'Laptop')],
      achievementUnlocks: {'First Steps': DateTime(2026, 10, 4)},
    );
    expect(m.map((x) => x.kind), containsAll([MarkerKind.goalDeadline, MarkerKind.holiday, MarkerKind.achievement]));
    expect(
      m.where((x) => x.kind == MarkerKind.holiday).map((x) => x.label),
      containsAll(['Mazingira Day', 'Mashujaa Day']),
    );
    expect(AnalyticsLab.markers(txns: txns, year: 2026, month: 9).any((x) => x.kind == MarkerKind.salary), isTrue);
    // Easter 2026 is 5 April: Good Friday 3 April, Easter Monday 6 April.
    final april = AnalyticsLab.kenyaHolidays(2026).where((h) => h.$1.month == 4).map((h) => h.$1.day).toList();
    expect(april, [3, 6]);
  });
}
