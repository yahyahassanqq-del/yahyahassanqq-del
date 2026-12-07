import 'dart:math';
import '../models/transaction.dart';

/// Pure, offline analytics for the Analytics Lab (design bible 9). No DB or
/// UI here: everything is a function of transactions, so it is testable and
/// never touches the finance engine.

class DayPoint {
  final DateTime day;
  final double spent;
  final double income;
  final int count;

  /// Largest expense that day (shown in the chart tooltip).
  final StumpTransaction? topExpense;

  const DayPoint({required this.day, required this.spent, required this.income, required this.count, this.topExpense});

  double get net => income - spent;
}

enum MarkerKind { salary, goalDeadline, holiday, achievement }

class TimelineMarker {
  final DateTime day;
  final MarkerKind kind;
  final String label;
  const TimelineMarker(this.day, this.kind, this.label);
}

class BubblePoint {
  final String categoryId;
  final int count;
  final double total;
  const BubblePoint(this.categoryId, this.count, this.total);
  double get average => count == 0 ? 0 : total / count;
}

class Forecast {
  /// Totals the line is fitted to, oldest first.
  final List<double> history;
  final double slope;
  final double intercept;

  const Forecast(this.history, this.slope, this.intercept);

  /// Estimate for the period after the last history point (never negative).
  double get next => max(0, intercept + slope * history.length);
  bool get usable => history.length >= 2;
}

class FunStats {
  final StumpTransaction? mostExpensiveMeal;
  final StumpTransaction? biggestPurchase;
  final int longestSavingStreak; // consecutive days where income >= spend
  final DayPoint? biggestSavingDay;
  final double averageDailySpend;
  final String? favoriteCategory; // most frequent expense category
  const FunStats({
    this.mostExpensiveMeal,
    this.biggestPurchase,
    this.longestSavingStreak = 0,
    this.biggestSavingDay,
    this.averageDailySpend = 0,
    this.favoriteCategory,
  });
}

class MonthRecap {
  final int year;
  final int month;
  final double spent;
  final double income;
  final double previousSpent;
  final int noSpendDays;
  final String? topCategory;
  final double topCategoryShare;
  final int transactionCount;
  const MonthRecap({
    required this.year,
    required this.month,
    required this.spent,
    required this.income,
    required this.previousSpent,
    required this.noSpendDays,
    required this.topCategory,
    required this.topCategoryShare,
    required this.transactionCount,
  });

  double get savingsRate => income <= 0 ? 0 : (income - spent) / income;
  double get changeVsPrevious => previousSpent <= 0 ? 0 : (spent - previousSpent) / previousSpent;
}

class AnalyticsLab {
  static const double salaryThreshold = 10000;

  static bool _inMonth(DateTime d, int y, int m) => d.year == y && d.month == m;
  static int daysInMonth(int y, int m) => DateTime(y, m + 1, 0).day;

  /// (year, month) shifted by [delta] months.
  static (int, int) shiftMonth(int y, int m, int delta) {
    final d = DateTime(y, m + delta, 1);
    return (d.year, d.month);
  }

  static List<StumpTransaction> monthTxns(List<StumpTransaction> txns, int y, int m) =>
      txns.where((t) => _inMonth(t.date, y, m)).toList();

  /// One point per calendar day of the month.
  static List<DayPoint> daily(List<StumpTransaction> txns, int y, int m) {
    final n = daysInMonth(y, m);
    final spent = List<double>.filled(n, 0);
    final income = List<double>.filled(n, 0);
    final count = List<int>.filled(n, 0);
    final top = List<StumpTransaction?>.filled(n, null);
    for (final t in txns) {
      if (!_inMonth(t.date, y, m)) continue;
      final i = t.date.day - 1;
      count[i]++;
      if (t.type == 'expense') {
        spent[i] += t.amount;
        if (top[i] == null || t.amount > top[i]!.amount) top[i] = t;
      } else if (t.type == 'income') {
        income[i] += t.amount;
      }
    }
    return [
      for (int i = 0; i < n; i++)
        DayPoint(day: DateTime(y, m, i + 1), spent: spent[i], income: income[i], count: count[i], topExpense: top[i]),
    ];
  }

  static Map<String, double> categoryTotals(List<StumpTransaction> txns, int y, int m) {
    final out = <String, double>{};
    for (final t in txns) {
      if (t.type != 'expense' || !_inMonth(t.date, y, m)) continue;
      out[t.categoryId] = (out[t.categoryId] ?? 0) + t.amount;
    }
    return out;
  }

  /// Bubble chart: spend frequency (x) vs average amount (y), size = total.
  static List<BubblePoint> bubbles(List<StumpTransaction> txns, int y, int m) {
    final counts = <String, int>{};
    final totals = <String, double>{};
    for (final t in txns) {
      if (t.type != 'expense' || !_inMonth(t.date, y, m)) continue;
      counts[t.categoryId] = (counts[t.categoryId] ?? 0) + 1;
      totals[t.categoryId] = (totals[t.categoryId] ?? 0) + t.amount;
    }
    return [for (final k in counts.keys) BubblePoint(k, counts[k]!, totals[k]!)]
      ..sort((a, b) => b.total.compareTo(a.total));
  }

  /// Radar: each axis category's spend relative to the largest (0..1).
  static Map<String, double> radar(List<StumpTransaction> txns, int y, int m, List<String> axes) {
    final totals = categoryTotals(txns, y, m);
    final peak = axes.map((a) => totals[a] ?? 0).fold<double>(0, max);
    return {for (final a in axes) a: peak <= 0 ? 0 : (totals[a] ?? 0) / peak};
  }

  /// Least-squares line through [history] (x = 0..n-1).
  static Forecast forecast(List<double> history) {
    final h = history.length > 3 ? history.sublist(history.length - 3) : List<double>.of(history);
    if (h.length < 2) return Forecast(h, 0, h.isEmpty ? 0 : h.first);
    final n = h.length;
    final meanX = (n - 1) / 2;
    final meanY = h.reduce((a, b) => a + b) / n;
    var num = 0.0, den = 0.0;
    for (int i = 0; i < n; i++) {
      num += (i - meanX) * (h[i] - meanY);
      den += (i - meanX) * (i - meanX);
    }
    final slope = den == 0 ? 0.0 : num / den;
    return Forecast(h, slope, meanY - slope * meanX);
  }

  /// Monthly expense totals for the [count] months ending at (y, m), oldest first.
  static List<double> monthlyTotals(List<StumpTransaction> txns, int y, int m, int count) {
    return [
      for (int k = count - 1; k >= 0; k--)
        () {
          final (yy, mm) = shiftMonth(y, m, -k);
          return txns
              .where((t) => t.type == 'expense' && _inMonth(t.date, yy, mm))
              .fold<double>(0, (a, t) => a + t.amount);
        }(),
    ];
  }

  static FunStats funStats(List<StumpTransaction> txns, int y, int m, {DateTime? now}) {
    final month = monthTxns(txns, y, m);
    final expenses = month.where((t) => t.type == 'expense').toList();
    StumpTransaction? maxOf(Iterable<StumpTransaction> list) =>
        list.isEmpty ? null : list.reduce((a, b) => b.amount > a.amount ? b : a);

    final days = daily(txns, y, m);
    final today = now ?? DateTime.now();
    final elapsed = (today.year == y && today.month == m) ? today.day : daysInMonth(y, m);
    final considered = days.take(elapsed).toList();

    var streak = 0, best = 0;
    DayPoint? bestDay;
    for (final d in considered) {
      final active = d.count > 0 || d.income > 0;
      if (active && d.income >= d.spent) {
        streak++;
        best = max(best, streak);
      } else if (d.spent > d.income) {
        streak = 0;
      }
      if (d.net > 0 && (bestDay == null || d.net > bestDay.net)) bestDay = d;
    }

    final freq = <String, int>{};
    for (final t in expenses) {
      freq[t.categoryId] = (freq[t.categoryId] ?? 0) + 1;
    }
    String? favorite;
    if (freq.isNotEmpty) favorite = (freq.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;

    final totalSpent = expenses.fold<double>(0, (a, t) => a + t.amount);
    return FunStats(
      mostExpensiveMeal: maxOf(expenses.where((t) => t.categoryId == 'food')),
      biggestPurchase: maxOf(expenses),
      longestSavingStreak: best,
      biggestSavingDay: bestDay,
      averageDailySpend: elapsed <= 0 ? 0 : totalSpent / elapsed,
      favoriteCategory: favorite,
    );
  }

  static MonthRecap recap(List<StumpTransaction> txns, int y, int m, {DateTime? now}) {
    final month = monthTxns(txns, y, m);
    final spent = month.where((t) => t.type == 'expense').fold<double>(0, (a, t) => a + t.amount);
    final income = month.where((t) => t.type == 'income').fold<double>(0, (a, t) => a + t.amount);
    final (py, pm) = shiftMonth(y, m, -1);
    final prevSpent = txns
        .where((t) => t.type == 'expense' && _inMonth(t.date, py, pm))
        .fold<double>(0, (a, t) => a + t.amount);
    final today = now ?? DateTime.now();
    final elapsed = (today.year == y && today.month == m) ? today.day : daysInMonth(y, m);
    final noSpend = daily(txns, y, m).take(elapsed).where((d) => d.spent == 0).length;
    final totals = categoryTotals(txns, y, m);
    String? top;
    double share = 0;
    if (totals.isNotEmpty && spent > 0) {
      final e = (totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first;
      top = e.key;
      share = e.value / spent;
    }
    return MonthRecap(
      year: y,
      month: m,
      spent: spent,
      income: income,
      previousSpent: prevSpent,
      noSpendDays: noSpend,
      topCategory: top,
      topCategoryShare: share,
      transactionCount: month.length,
    );
  }

  /// Kenyan public holidays that can be computed offline: fixed dates plus
  /// Good Friday / Easter Monday (Computus). Eid dates follow the moon and
  /// are announced yearly, so they are not predicted here.
  static List<(DateTime, String)> kenyaHolidays(int year) {
    final easter = _easterSunday(year);
    return [
      (DateTime(year, 1, 1), "New Year's Day"),
      (easter.subtract(const Duration(days: 2)), 'Good Friday'),
      (easter.add(const Duration(days: 1)), 'Easter Monday'),
      (DateTime(year, 5, 1), 'Labour Day'),
      (DateTime(year, 6, 1), 'Madaraka Day'),
      (DateTime(year, 10, 10), 'Mazingira Day'),
      (DateTime(year, 10, 20), 'Mashujaa Day'),
      (DateTime(year, 12, 12), 'Jamhuri Day'),
      (DateTime(year, 12, 25), 'Christmas Day'),
      (DateTime(year, 12, 26), 'Boxing Day'),
    ];
  }

  static DateTime _easterSunday(int y) {
    final a = y % 19, b = y ~/ 100, c = y % 100, d = b ~/ 4, e = b % 4;
    final f = (b + 8) ~/ 25, g = (b - f + 1) ~/ 3, h = (19 * a + b - d - g + 15) % 30;
    final i = c ~/ 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7, m = (a + 11 * h + 22 * l) ~/ 451;
    final month = (h + l - 7 * m + 114) ~/ 31, day = ((h + l - 7 * m + 114) % 31) + 1;
    return DateTime(y, month, day);
  }

  /// Timeline markers for (y, m): salary days (income >= threshold), goal
  /// deadlines, holidays and recorded achievement unlocks.
  static List<TimelineMarker> markers({
    required List<StumpTransaction> txns,
    required int year,
    required int month,
    List<(DateTime, String)> goalDeadlines = const [],
    Map<String, DateTime> achievementUnlocks = const {},
  }) {
    final out = <TimelineMarker>[];
    final salaryDays = <int>{};
    for (final t in txns) {
      if (t.type == 'income' &&
          t.amount >= salaryThreshold &&
          _inMonth(t.date, year, month) &&
          salaryDays.add(t.date.day)) {
        out.add(TimelineMarker(DateTime(year, month, t.date.day), MarkerKind.salary, 'Salary'));
      }
    }
    for (final (d, name) in goalDeadlines) {
      if (_inMonth(d, year, month)) {
        out.add(TimelineMarker(DateTime(year, month, d.day), MarkerKind.goalDeadline, name));
      }
    }
    for (final (d, name) in kenyaHolidays(year)) {
      if (_inMonth(d, year, month)) out.add(TimelineMarker(d, MarkerKind.holiday, name));
    }
    for (final e in achievementUnlocks.entries) {
      if (_inMonth(e.value, year, month)) {
        out.add(TimelineMarker(DateTime(year, month, e.value.day), MarkerKind.achievement, e.key));
      }
    }
    out.sort((a, b) => a.day.compareTo(b.day));
    return out;
  }
}
