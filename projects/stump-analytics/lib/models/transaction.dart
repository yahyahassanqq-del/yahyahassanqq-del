class StumpTransaction {
  final int? id;
  final double amount;
  final String type; // 'income' or 'expense'
  final String categoryId;
  final String note;
  final DateTime date;
  final String? contact;
  final String source; // 'mpesa' or 'manual'
  final String? mpesaRef;

  StumpTransaction({
    this.id,
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.note,
    required this.date,
    this.contact,
    required this.source,
    this.mpesaRef,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'amount': amount,
      'type': type,
      'categoryId': categoryId,
      'note': note,
      'date': date.toIso8601String(),
      'contact': contact,
      'source': source,
      'mpesaRef': mpesaRef,
    };
  }

  factory StumpTransaction.fromMap(Map<String, dynamic> map) {
    return StumpTransaction(
      id: map['id'],
      amount: map['amount'],
      type: map['type'],
      categoryId: map['categoryId'],
      note: map['note'],
      date: DateTime.parse(map['date']),
      contact: map['contact'],
      source: map['source'],
      mpesaRef: map['mpesaRef'],
    );
  }
}

