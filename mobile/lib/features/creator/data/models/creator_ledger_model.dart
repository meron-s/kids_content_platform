class CreatorBalanceModel {
  final double currentBalance;
  final double totalEarnings;
  final double totalWithdrawn;
  final double pendingWithdrawals;
  final String currency;

  const CreatorBalanceModel({
    required this.currentBalance,
    required this.totalEarnings,
    required this.totalWithdrawn,
    required this.pendingWithdrawals,
    this.currency = 'ETB',
  });

  factory CreatorBalanceModel.fromJson(Map<String, dynamic> json) {
    return CreatorBalanceModel(
      currentBalance: (json['currentBalance'] as num?)?.toDouble() ?? 0.0,
      totalEarnings: (json['totalEarnings'] as num?)?.toDouble() ?? 0.0,
      totalWithdrawn: (json['totalWithdrawn'] as num?)?.toDouble() ?? 0.0,
      pendingWithdrawals: (json['pendingWithdrawals'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'ETB',
    );
  }
}

class LedgerEntryModel {
  final String id;
  final String entryType; // 'CREDIT', 'DEBIT'
  final double amount;
  final String currency;
  final String reason;
  final String? referenceId;
  final double balanceAfter;
  final DateTime? createdAt;

  const LedgerEntryModel({
    required this.id,
    required this.entryType,
    required this.amount,
    required this.currency,
    required this.reason,
    this.referenceId,
    required this.balanceAfter,
    this.createdAt,
  });

  bool get isCredit => entryType == 'CREDIT';

  factory LedgerEntryModel.fromJson(Map<String, dynamic> json) {
    return LedgerEntryModel(
      id: json['id'] as String? ?? '',
      entryType: json['entryType'] as String? ?? 'CREDIT',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'ETB',
      reason: json['reason'] as String? ?? '',
      referenceId: json['referenceId'] as String?,
      balanceAfter: (json['balanceAfter'] as num?)?.toDouble() ?? 0.0,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

class CreatorWithdrawalModel {
  final String id;
  final double amount;
  final String currency;
  final String paymentMethod; // 'TELEBIRR', 'CBE_BIRR', 'BANK_TRANSFER'
  final String paymentAccount;
  final String? accountName;
  final String status; // 'PENDING', 'APPROVED', 'DISBURSED', 'REJECTED'
  final String? rejectionReason;
  final String? transactionRef;
  final String? notes;
  final DateTime? disbursedAt;
  final DateTime? createdAt;

  const CreatorWithdrawalModel({
    required this.id,
    required this.amount,
    required this.currency,
    required this.paymentMethod,
    required this.paymentAccount,
    this.accountName,
    required this.status,
    this.rejectionReason,
    this.transactionRef,
    this.notes,
    this.disbursedAt,
    this.createdAt,
  });

  bool get isDisbursed => status == 'DISBURSED';
  bool get isPending => status == 'PENDING';
  bool get isApproved => status == 'APPROVED';
  bool get isRejected => status == 'REJECTED';

  String get readableMethod {
    switch (paymentMethod.toUpperCase()) {
      case 'TELEBIRR':
        return 'Telebirr';
      case 'CBE_BIRR':
      case 'CBE':
        return 'CBE';
      default:
        return paymentMethod.replaceAll('_', ' ');
    }
  }

  factory CreatorWithdrawalModel.fromJson(Map<String, dynamic> json) {
    return CreatorWithdrawalModel(
      id: json['id'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'ETB',
      paymentMethod: json['paymentMethod'] as String? ?? 'TELEBIRR',
      paymentAccount: json['paymentAccount'] as String? ?? '',
      accountName: json['accountName'] as String?,
      status: json['status'] as String? ?? 'PENDING',
      rejectionReason: json['rejectionReason'] as String?,
      transactionRef: json['transactionRef'] as String?,
      notes: json['notes'] as String?,
      disbursedAt: json['disbursedAt'] != null
          ? DateTime.tryParse(json['disbursedAt'].toString())
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}
