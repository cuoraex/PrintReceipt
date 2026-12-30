import 'package:material_ui/material_ui.dart';

import '../theme/material3_theme.dart';

enum ReceiptType {
  transfer,
  penjualan,
  tokenListrik,
  tagihan;

  String get label => switch (this) {
    ReceiptType.transfer => 'Bukti Transfer',
    ReceiptType.penjualan => 'Struk Penjualan',
    ReceiptType.tokenListrik => 'Token Listrik',
    ReceiptType.tagihan => 'Tagihan',
  };

  String get shortLabel => switch (this) {
    ReceiptType.transfer => 'Transfer',
    ReceiptType.penjualan => 'Penjualan',
    ReceiptType.tokenListrik => 'Token',
    ReceiptType.tagihan => 'Tagihan',
  };

  String get receiptTitle => switch (this) {
    ReceiptType.transfer => 'BUKTI TRANSFER',
    ReceiptType.penjualan => 'STRUK PENJUALAN',
    ReceiptType.tokenListrik => 'STRUK TOKEN LISTRIK',
    ReceiptType.tagihan => 'STRUK TAGIHAN',
  };

  IconData get icon => switch (this) {
    ReceiptType.transfer => Icons.swap_horiz_rounded,
    ReceiptType.penjualan => Icons.shopping_bag_outlined,
    ReceiptType.tokenListrik => Icons.bolt_rounded,
    ReceiptType.tagihan => Icons.receipt_long_rounded,
  };

  Color get color => switch (this) {
    ReceiptType.transfer => AppColors.ink,
    ReceiptType.penjualan => AppColors.secondary,
    ReceiptType.tokenListrik => AppColors.tertiary,
    ReceiptType.tagihan => AppColors.secondary,
  };

  Color get containerColor => switch (this) {
    ReceiptType.transfer => AppColors.primaryContainer,
    ReceiptType.penjualan => AppColors.limeContainer,
    ReceiptType.tokenListrik => AppColors.tertiaryContainer,
    ReceiptType.tagihan => AppColors.secondaryContainer,
  };
}

class BillItem {
  const BillItem({
    required this.name,
    required this.qty,
    required this.price,
  });

  final String name;
  final int qty;
  final int price;

  int get subtotal => qty * price;

  Map<String, dynamic> toJson() => {
    'name': name,
    'qty': qty,
    'price': price,
  };

  factory BillItem.fromJson(Map<String, dynamic> json) => BillItem(
    name: json['name'] as String? ?? '',
    qty: (json['qty'] as num?)?.toInt() ?? 1,
    price: (json['price'] as num?)?.toInt() ?? 0,
  );
}

class ReceiptRecord {
  const ReceiptRecord({
    required this.id,
    required this.type,
    required this.createdAt,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.adminFee,
    this.provider = '',
    this.accountNumber = '',
    this.customerName = '',
    this.referenceNumber = '',
    this.externalRef = '',
    this.externalRefLabel = 'SN',
    this.tokenCode = '',
    this.kwhInfo = '',
    this.idpel = '',
    this.notes = '',
    this.items = const [],
  });

  final String id;
  final ReceiptType type;
  final DateTime createdAt;
  final String title;
  final String subtitle;
  final int amount;
  final int adminFee;

  // Transfer & Tagihan metadata
  final String provider;
  final String accountNumber;
  final String customerName;
  final String referenceNumber;
  final String externalRef;
  final String externalRefLabel;

  // Token Listrik metadata
  final String tokenCode;
  final String kwhInfo;
  final String idpel;

  // Optional notes & itemized bill list
  final String notes;
  final List<BillItem> items;

  int get total => amount + adminFee;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'createdAt': createdAt.toIso8601String(),
    'title': title,
    'subtitle': subtitle,
    'amount': amount,
    'adminFee': adminFee,
    'provider': provider,
    'accountNumber': accountNumber,
    'customerName': customerName,
    'referenceNumber': referenceNumber,
    'externalRef': externalRef,
    'externalRefLabel': externalRefLabel,
    'tokenCode': tokenCode,
    'kwhInfo': kwhInfo,
    'idpel': idpel,
    'notes': notes,
    'items': items.map((e) => e.toJson()).toList(),
  };

  factory ReceiptRecord.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'transfer';
    final type = ReceiptType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => ReceiptType.transfer,
    );
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    return ReceiptRecord(
      id: json['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
      type: type,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      title: json['title'] as String? ?? type.label,
      subtitle: json['subtitle'] as String? ?? '',
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      adminFee: (json['adminFee'] as num?)?.toInt() ?? 0,
      provider: json['provider'] as String? ?? '',
      accountNumber: json['accountNumber'] as String? ?? '',
      customerName: json['customerName'] as String? ?? '',
      referenceNumber: json['referenceNumber'] as String? ?? '',
      externalRef: json['externalRef'] as String? ?? '',
      externalRefLabel: json['externalRefLabel'] as String? ?? 'SN',
      tokenCode: json['tokenCode'] as String? ?? '',
      kwhInfo: json['kwhInfo'] as String? ?? '',
      idpel: json['idpel'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(BillItem.fromJson)
          .toList(),
    );
  }
}

enum AppThemeMode {
  light,
  dark,
  system;

  String get label => switch (this) {
    AppThemeMode.light => 'Terang',
    AppThemeMode.dark => 'Gelap',
    AppThemeMode.system => 'Sistem',
  };
}

enum AppThemePalette {
  sageMint,
  electricLime,
  warmAmber,
  terracotta,
  softCoral,
  champagne;

  String get label => switch (this) {
    AppThemePalette.electricLime => 'Electric Lime',
    AppThemePalette.warmAmber => 'Warm Amber',
    AppThemePalette.terracotta => 'Terracotta',
    AppThemePalette.softCoral => 'Soft Coral',
    AppThemePalette.sageMint => 'Sage Mint',
    AppThemePalette.champagne => 'Champagne',
  };
}

enum StoreNameSize {
  medium,
  large;

  String get label => switch (this) {
    StoreNameSize.medium => 'Sedang',
    StoreNameSize.large => 'Besar',
  };
}

enum AdminFeeMode {
  fixed,
  dynamic;

  String get label => switch (this) {
    AdminFeeMode.fixed => 'Admin Tetap',
    AdminFeeMode.dynamic => 'Admin Dinamis',
  };
}

class AdminFeeTier {
  const AdminFeeTier({
    required this.id,
    required this.minAmount,
    required this.maxAmount,
    required this.fee,
  });

  final String id;
  final int minAmount;
  final int maxAmount;
  final int fee;

  AdminFeeTier copyWith({
    String? id,
    int? minAmount,
    int? maxAmount,
    int? fee,
  }) =>
      AdminFeeTier(
        id: id ?? this.id,
        minAmount: minAmount ?? this.minAmount,
        maxAmount: maxAmount ?? this.maxAmount,
        fee: fee ?? this.fee,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'minAmount': minAmount,
        'maxAmount': maxAmount,
        'fee': fee,
      };

  factory AdminFeeTier.fromJson(Map<String, dynamic> json) => AdminFeeTier(
        id: json['id'] as String? ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        minAmount: (json['minAmount'] as num?)?.toInt() ?? 0,
        maxAmount: (json['maxAmount'] as num?)?.toInt() ?? 0,
        fee: (json['fee'] as num?)?.toInt() ?? 0,
      );
}

enum AutoBackupFrequency {
  onChange('Setiap Perubahan'),
  daily('Harian (1x sehari)');

  const AutoBackupFrequency(this.label);
  final String label;
}

class CounterSettings {
  const CounterSettings({
    this.storeName = '',
    this.storeAddress = '',
    this.storePhone = '',
    this.footerNote = '',
    this.logoPath = '',
    this.logoSize = 1.0,
    this.showLogo = true,
    this.paperWidthMm = 58,
    this.defaultTransferFee = 0,
    this.defaultTokenFee = 0,
    this.defaultBillFee = 0,
    this.storeNameSize = StoreNameSize.large,
    this.showAdmin = false,
    this.adminFeeMode = AdminFeeMode.fixed,
    this.adminFeeTiers = const [],
    this.themePalette = AppThemePalette.sageMint,
    this.themeMode = AppThemeMode.light,
    this.autoBackupEnabled = false,
    this.autoBackupTreeUri = '',
    this.autoBackupFolderLabel = '',
    this.autoBackupFrequency = AutoBackupFrequency.onChange,
    this.lastAutoBackupAt = '',
    this.lastAutoBackupError = '',
  });

  final String storeName;
  final String storeAddress;
  final String storePhone;
  final String footerNote;
  final String logoPath;
  final double logoSize; // 0.5 (Kecil) .. 1.5 (Besar)
  final bool showLogo;
  final int paperWidthMm; // 58 or 80
  final int defaultTransferFee;
  final int defaultTokenFee;
  final int defaultBillFee;
  final StoreNameSize storeNameSize;
  final bool showAdmin;
  final AdminFeeMode adminFeeMode;
  final List<AdminFeeTier> adminFeeTiers;
  final AppThemePalette themePalette;
  final AppThemeMode themeMode;
  final bool autoBackupEnabled;
  final String autoBackupTreeUri;
  final String autoBackupFolderLabel;
  final AutoBackupFrequency autoBackupFrequency;
  final String lastAutoBackupAt;
  final String lastAutoBackupError;

  /// Resolves the automatic admin fee for a transaction:
  /// - `Token Listrik` & `Tagihan` always use flat fees (`defaultTokenFee` / `defaultBillFee`).
  /// - `Bukti Transfer` always uses dynamic tiered ranges (`adminFeeTiers`).
  /// - `Penjualan` has no admin fee (`0`).
  int resolveAdminFee(ReceiptType type, int amount) {
    if (!showAdmin || type == ReceiptType.penjualan) return 0;
    if (type == ReceiptType.transfer) {
      for (final tier in adminFeeTiers) {
        if (amount >= tier.minAmount && amount <= tier.maxAmount) {
          return tier.fee;
        }
      }
      return 0;
    }
    return switch (type) {
      ReceiptType.tokenListrik => defaultTokenFee,
      ReceiptType.tagihan => defaultBillFee,
      ReceiptType.transfer || ReceiptType.penjualan => 0,
    };
  }

  CounterSettings copyWith({
    String? storeName,
    String? storeAddress,
    String? storePhone,
    String? footerNote,
    String? logoPath,
    double? logoSize,
    bool? showLogo,
    int? paperWidthMm,
    int? defaultTransferFee,
    int? defaultTokenFee,
    int? defaultBillFee,
    StoreNameSize? storeNameSize,
    bool? showAdmin,
    AdminFeeMode? adminFeeMode,
    List<AdminFeeTier>? adminFeeTiers,
    AppThemePalette? themePalette,
    AppThemeMode? themeMode,
    bool? autoBackupEnabled,
    String? autoBackupTreeUri,
    String? autoBackupFolderLabel,
    AutoBackupFrequency? autoBackupFrequency,
    String? lastAutoBackupAt,
    String? lastAutoBackupError,
  }) {
    return CounterSettings(
      storeName: storeName ?? this.storeName,
      storeAddress: storeAddress ?? this.storeAddress,
      storePhone: storePhone ?? this.storePhone,
      footerNote: footerNote ?? this.footerNote,
      logoPath: logoPath ?? this.logoPath,
      logoSize: logoSize ?? this.logoSize,
      showLogo: showLogo ?? this.showLogo,
      paperWidthMm: paperWidthMm ?? this.paperWidthMm,
      defaultTransferFee: defaultTransferFee ?? this.defaultTransferFee,
      defaultTokenFee: defaultTokenFee ?? this.defaultTokenFee,
      defaultBillFee: defaultBillFee ?? this.defaultBillFee,
      storeNameSize: storeNameSize ?? this.storeNameSize,
      showAdmin: showAdmin ?? this.showAdmin,
      adminFeeMode: adminFeeMode ?? this.adminFeeMode,
      adminFeeTiers: adminFeeTiers ?? this.adminFeeTiers,
      themePalette: themePalette ?? this.themePalette,
      themeMode: themeMode ?? this.themeMode,
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      autoBackupTreeUri: autoBackupTreeUri ?? this.autoBackupTreeUri,
      autoBackupFolderLabel:
          autoBackupFolderLabel ?? this.autoBackupFolderLabel,
      autoBackupFrequency: autoBackupFrequency ?? this.autoBackupFrequency,
      lastAutoBackupAt: lastAutoBackupAt ?? this.lastAutoBackupAt,
      lastAutoBackupError: lastAutoBackupError ?? this.lastAutoBackupError,
    );
  }

  Map<String, dynamic> toJson() => {
    'storeName': storeName,
    'storeAddress': storeAddress,
    'storePhone': storePhone,
    'footerNote': footerNote,
    'logoPath': logoPath,
    'logoSize': logoSize,
    'showLogo': showLogo,
    'paperWidthMm': paperWidthMm,
    'defaultTransferFee': defaultTransferFee,
    'defaultTokenFee': defaultTokenFee,
    'defaultBillFee': defaultBillFee,
    'storeNameSize': storeNameSize.name,
    'showAdmin': showAdmin,
    'adminFeeMode': adminFeeMode.name,
    'adminFeeTiers': adminFeeTiers.map((e) => e.toJson()).toList(),
    'themePalette': themePalette.name,
    'themeMode': themeMode.name,
    'autoBackupEnabled': autoBackupEnabled,
    'autoBackupTreeUri': autoBackupTreeUri,
    'autoBackupFolderLabel': autoBackupFolderLabel,
    'autoBackupFrequency': autoBackupFrequency.name,
    'lastAutoBackupAt': lastAutoBackupAt,
    'lastAutoBackupError': lastAutoBackupError,
  };

  factory CounterSettings.fromJson(Map<String, dynamic> json) {
    final storeSizeName = json['storeNameSize'] as String? ?? 'large';
    final storeNameSize = StoreNameSize.values.firstWhere(
      (e) => e.name == storeSizeName,
      orElse: () => StoreNameSize.large,
    );
    final adminModeName = json['adminFeeMode'] as String? ?? 'fixed';
    final adminFeeMode = AdminFeeMode.values.firstWhere(
      (e) => e.name == adminModeName,
      orElse: () => AdminFeeMode.fixed,
    );
    final rawTiers = json['adminFeeTiers'] as List<dynamic>? ?? const [];
    final adminFeeTiers = rawTiers
        .whereType<Map<String, dynamic>>()
        .map(AdminFeeTier.fromJson)
        .toList()
      ..sort((a, b) => a.minAmount.compareTo(b.minAmount));
    final paletteName = json['themePalette'] as String? ?? 'sageMint';
    final themePalette = AppThemePalette.values.firstWhere(
      (e) => e.name == paletteName,
      orElse: () => AppThemePalette.sageMint,
    );
    final modeName = json['themeMode'] as String? ?? 'light';
    final themeMode = AppThemeMode.values.firstWhere(
      (e) => e.name == modeName,
      orElse: () => AppThemeMode.light,
    );
    final freqName = json['autoBackupFrequency'] as String? ?? 'onChange';
    final autoBackupFrequency = AutoBackupFrequency.values.firstWhere(
      (e) => e.name == freqName,
      orElse: () => AutoBackupFrequency.onChange,
    );
    return CounterSettings(
      storeName: json['storeName'] as String? ?? '',
      storeAddress: json['storeAddress'] as String? ?? '',
      storePhone: json['storePhone'] as String? ?? '',
      footerNote: json['footerNote'] as String? ?? '',
      logoPath: json['logoPath'] as String? ?? '',
      logoSize: ((json['logoSize'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 1.5),
      showLogo: json['showLogo'] as bool? ?? true,
      paperWidthMm: (json['paperWidthMm'] as num?)?.toInt() ?? 58,
      defaultTransferFee: (json['defaultTransferFee'] as num?)?.toInt() ?? 0,
      defaultTokenFee: (json['defaultTokenFee'] as num?)?.toInt() ?? 0,
      defaultBillFee: (json['defaultBillFee'] as num?)?.toInt() ?? 0,
      storeNameSize: storeNameSize,
      showAdmin: json['showAdmin'] as bool? ?? false,
      adminFeeMode: adminFeeMode,
      adminFeeTiers: adminFeeTiers,
      themePalette: themePalette,
      themeMode: themeMode,
      autoBackupEnabled: json['autoBackupEnabled'] as bool? ?? false,
      autoBackupTreeUri: json['autoBackupTreeUri'] as String? ?? '',
      autoBackupFolderLabel: json['autoBackupFolderLabel'] as String? ?? '',
      autoBackupFrequency: autoBackupFrequency,
      lastAutoBackupAt: json['lastAutoBackupAt'] as String? ?? '',
      lastAutoBackupError: json['lastAutoBackupError'] as String? ?? '',
    );
  }
}

class PrinterDevice {
  const PrinterDevice({
    required this.name,
    required this.address,
    this.paperWidthMm = 58,
  });

  final String name;
  final String address;
  final int paperWidthMm;

  Map<String, dynamic> toJson() => {
    'name': name,
    'address': address,
    'paperWidthMm': paperWidthMm,
  };

  factory PrinterDevice.fromJson(Map<String, dynamic> json) => PrinterDevice(
    name: json['name'] as String? ?? 'Thermal Printer',
    address: json['address'] as String? ?? '00:00:00:00:00:00',
    paperWidthMm: (json['paperWidthMm'] as num?)?.toInt() ?? 58,
  );
}

class ProductItem {
  const ProductItem({
    required this.id,
    required this.name,
    required this.price,
    this.qty = 0,
  });

  final String id;
  final String name;
  final int price;
  final int qty;

  ProductItem copyWith({
    String? id,
    String? name,
    int? price,
    int? qty,
  }) {
    return ProductItem(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      qty: qty ?? this.qty,
    );
  }
}
