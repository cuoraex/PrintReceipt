import 'dart:convert';
import 'dart:typed_data';

import '../models/receipt_record.dart';
import 'receipt_formatter.dart';

/// Generates a real multi-sheet Microsoft Excel (`.xlsx`) workbook 100% offline
/// with zero external dependencies using a pure-Dart stored-ZIP builder.
///
/// Creates 5 separate tabs: `Semua`, `Transfer`, `Penjualan`, `Token`, `Tagihan`
/// with green header styling, borders, zebra rows, currency formatting, and
/// live `=SUM(...)` footer formulas.
class ExcelExportService {
  const ExcelExportService();

  static Uint8List buildWorkbook({
    required String storeName,
    required String storePhone,
    required String periodLabel,
    required List<ReceiptRecord> receipts,
  }) {
    final sorted = List<ReceiptRecord>.from(receipts)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    final transfer =
        sorted.where((r) => r.type == ReceiptType.transfer).toList();
    final penjualan =
        sorted.where((r) => r.type == ReceiptType.penjualan).toList();
    final token =
        sorted.where((r) => r.type == ReceiptType.tokenListrik).toList();
    final tagihan =
        sorted.where((r) => r.type == ReceiptType.tagihan).toList();

    final exportedAt = ReceiptFormatter.dateTimeFull(DateTime.now());
    final safeStore = storeName.trim().isEmpty ? 'PrintReceipt' : storeName.trim();
    final subtitle = storePhone.trim().isEmpty
        ? 'Periode: $periodLabel  |  Diekspor: $exportedAt'
        : 'Periode: $periodLabel  |  WA: ${storePhone.trim()}  |  Diekspor: $exportedAt';

    final sheets = <_SheetDef>[
      _buildAllSheet(safeStore, subtitle, sorted),
      _buildTransferSheet(safeStore, subtitle, transfer),
      _buildSalesSheet(safeStore, subtitle, penjualan),
      _buildTokenSheet(safeStore, subtitle, token),
      _buildBillSheet(safeStore, subtitle, tagihan),
    ];

    final zip = _StoredZipBuilder();
    zip.addUtf8('[Content_Types].xml', _contentTypesXml(sheets.length));
    zip.addUtf8('_rels/.rels', _rootRelsXml());
    zip.addUtf8('xl/workbook.xml', _workbookXml(sheets));
    zip.addUtf8('xl/_rels/workbook.xml.rels', _workbookRelsXml(sheets.length));
    zip.addUtf8('xl/styles.xml', _stylesXml());
    for (int i = 0; i < sheets.length; i++) {
      zip.addUtf8('xl/worksheets/sheet${i + 1}.xml', _worksheetXml(sheets[i]));
    }
    return zip.build();
  }

  static _SheetDef _buildAllSheet(
    String store,
    String subtitle,
    List<ReceiptRecord> items,
  ) {
    final rows = <List<_CellVal>>[];
    for (int i = 0; i < items.length; i++) {
      final r = items[i];
      rows.add([
        _CellVal.intNum(i + 1),
        _CellVal.text(_fmtDate(r.createdAt)),
        _CellVal.text(_fmtTime(r.createdAt)),
        _CellVal.text(r.referenceNumber),
        _CellVal.text(r.type.label),
        _CellVal.text(r.provider),
        _CellVal.text(r.customerName),
        _CellVal.text(r.accountNumber),
        _CellVal.text(r.externalRef),
        _CellVal.currency(r.amount),
        _CellVal.currency(r.adminFee),
        _CellVal.currency(r.total),
        _CellVal.text(r.notes.trim()),
      ]);
    }
    return _SheetDef(
      name: 'Semua',
      storeTitle: store,
      subtitle: subtitle,
      headers: const [
        'No', 'Tanggal', 'Jam', 'ID Struk', 'Jenis', 'Bank / Layanan',
        'Nama', 'Tujuan / IDPEL', 'SN / Referensi', 'Nominal (Rp)',
        'Admin (Rp)', 'Total (Rp)', 'Catatan',
      ],
      widths: const [6, 12, 8, 14, 15, 18, 22, 18, 24, 15, 13, 15, 22],
      rows: rows,
      sumColumns: const [9, 10, 11],
    );
  }

  static _SheetDef _buildTransferSheet(
    String store,
    String subtitle,
    List<ReceiptRecord> items,
  ) {
    final rows = <List<_CellVal>>[];
    for (int i = 0; i < items.length; i++) {
      final r = items[i];
      rows.add([
        _CellVal.intNum(i + 1),
        _CellVal.text(_fmtDate(r.createdAt)),
        _CellVal.text(_fmtTime(r.createdAt)),
        _CellVal.text(r.referenceNumber),
        _CellVal.text(r.provider),
        _CellVal.text(r.customerName),
        _CellVal.text(r.accountNumber),
        _CellVal.text(r.externalRef),
        _CellVal.currency(r.amount),
        _CellVal.currency(r.adminFee),
        _CellVal.currency(r.total),
        _CellVal.text(r.notes.trim()),
      ]);
    }
    return _SheetDef(
      name: 'Transfer',
      storeTitle: '$store — Bukti Transfer',
      subtitle: subtitle,
      headers: const [
        'No', 'Tanggal', 'Jam', 'ID Struk', 'Bank', 'Nama Penerima',
        'No. Tujuan', 'SN / Referensi', 'Nominal (Rp)', 'Admin (Rp)',
        'Total (Rp)', 'Catatan',
      ],
      widths: const [6, 12, 8, 14, 18, 22, 18, 24, 15, 13, 15, 22],
      rows: rows,
      sumColumns: const [8, 9, 10],
    );
  }

  static _SheetDef _buildSalesSheet(
    String store,
    String subtitle,
    List<ReceiptRecord> items,
  ) {
    final rows = <List<_CellVal>>[];
    for (int i = 0; i < items.length; i++) {
      final r = items[i];
      final itemSummary = r.items.isNotEmpty
          ? r.items.map((it) => '${it.name} (${it.qty}x)').join(', ')
          : r.subtitle;
      rows.add([
        _CellVal.intNum(i + 1),
        _CellVal.text(_fmtDate(r.createdAt)),
        _CellVal.text(_fmtTime(r.createdAt)),
        _CellVal.text(r.referenceNumber),
        _CellVal.text(r.customerName),
        _CellVal.text(r.accountNumber),
        _CellVal.text(itemSummary),
        _CellVal.currency(r.total),
        _CellVal.text(r.notes.trim()),
      ]);
    }
    return _SheetDef(
      name: 'Penjualan',
      storeTitle: '$store — Struk Penjualan',
      subtitle: subtitle,
      headers: const [
        'No', 'Tanggal', 'Jam', 'ID Struk', 'Pembeli', 'No. HP',
        'Daftar Barang', 'Total (Rp)', 'Catatan',
      ],
      widths: const [6, 12, 8, 14, 18, 16, 36, 15, 22],
      rows: rows,
      sumColumns: const [7],
    );
  }

  static _SheetDef _buildTokenSheet(
    String store,
    String subtitle,
    List<ReceiptRecord> items,
  ) {
    final rows = <List<_CellVal>>[];
    for (int i = 0; i < items.length; i++) {
      final r = items[i];
      rows.add([
        _CellVal.intNum(i + 1),
        _CellVal.text(_fmtDate(r.createdAt)),
        _CellVal.text(_fmtTime(r.createdAt)),
        _CellVal.text(r.referenceNumber),
        _CellVal.text(r.accountNumber),
        _CellVal.text(r.customerName),
        _CellVal.text(r.kwhInfo),
        _CellVal.text(
          r.tokenCode.isNotEmpty
              ? ReceiptFormatter.formatTokenCode(r.tokenCode)
              : '',
        ),
        _CellVal.currency(r.amount),
        _CellVal.currency(r.adminFee),
        _CellVal.currency(r.total),
        _CellVal.text(r.notes.trim()),
      ]);
    }
    return _SheetDef(
      name: 'Token',
      storeTitle: '$store — Token Listrik PLN',
      subtitle: subtitle,
      headers: const [
        'No', 'Tanggal', 'Jam', 'ID Struk', 'No. Meter / IDPEL', 'Nama',
        'TRF/DY & kWh', 'Nomor Token (20 Digit)', 'Nominal (Rp)', 'Admin (Rp)',
        'Total (Rp)', 'Catatan',
      ],
      widths: const [6, 12, 8, 14, 18, 22, 18, 26, 15, 13, 15, 22],
      rows: rows,
      sumColumns: const [8, 9, 10],
    );
  }

  static _SheetDef _buildBillSheet(
    String store,
    String subtitle,
    List<ReceiptRecord> items,
  ) {
    final rows = <List<_CellVal>>[];
    for (int i = 0; i < items.length; i++) {
      final r = items[i];
      rows.add([
        _CellVal.intNum(i + 1),
        _CellVal.text(_fmtDate(r.createdAt)),
        _CellVal.text(_fmtTime(r.createdAt)),
        _CellVal.text(r.referenceNumber),
        _CellVal.text(r.provider),
        _CellVal.text(r.customerName),
        _CellVal.text(r.accountNumber),
        _CellVal.text(r.kwhInfo),
        _CellVal.text(r.externalRef),
        _CellVal.currency(r.amount),
        _CellVal.currency(r.adminFee),
        _CellVal.currency(r.total),
        _CellVal.text(r.notes.trim()),
      ]);
    }
    return _SheetDef(
      name: 'Tagihan',
      storeTitle: '$store — Tagihan',
      subtitle: subtitle,
      headers: const [
        'No', 'Tanggal', 'Jam', 'ID Struk', 'Layanan', 'Nama',
        'IDPEL / VA', 'BL/TH / Periode', 'SN / Referensi', 'Nominal (Rp)',
        'Admin (Rp)', 'Total (Rp)', 'Catatan',
      ],
      widths: const [6, 12, 8, 14, 16, 22, 20, 18, 22, 15, 13, 15, 22],
      rows: rows,
      sumColumns: const [9, 10, 11],
    );
  }

  static String _fmtDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';

  static String _fmtTime(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  static String _xmlEscape(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static String _colName(int zeroBasedIndex) {
    var n = zeroBasedIndex + 1;
    var name = '';
    while (n > 0) {
      final rem = (n - 1) % 26;
      name = String.fromCharCode(65 + rem) + name;
      n = (n - 1) ~/ 26;
    }
    return name;
  }

  static String _contentTypesXml(int sheetCount) {
    final buf = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">')
      ..write('<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>')
      ..write('<Default Extension="xml" ContentType="application/xml"/>')
      ..write('<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>')
      ..write('<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>');
    for (int i = 1; i <= sheetCount; i++) {
      buf.write('<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>');
    }
    buf.write('</Types>');
    return buf.toString();
  }

  static String _rootRelsXml() =>
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';

  static String _workbookXml(List<_SheetDef> sheets) {
    final buf = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" ')
      ..write('xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">')
      ..write('<sheets>');
    for (int i = 0; i < sheets.length; i++) {
      buf.write('<sheet name="${_xmlEscape(sheets[i].name)}" sheetId="${i + 1}" r:id="rId${i + 1}"/>');
    }
    buf.write('</sheets></workbook>');
    return buf.toString();
  }

  static String _workbookRelsXml(int sheetCount) {
    final buf = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">');
    for (int i = 1; i <= sheetCount; i++) {
      buf.write('<Relationship Id="rId$i" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet$i.xml"/>');
    }
    buf.write('<Relationship Id="rId${sheetCount + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>');
    buf.write('</Relationships>');
    return buf.toString();
  }

  // Style indices:
  // 0 = default
  // 1 = store title (bold 14pt #124230)
  // 2 = subtitle (10pt #4C5A53)
  // 3 = table header (bold, #E2F1EA fill, #124230 text, thin border)
  // 4 = data text (white fill, thin border)
  // 5 = data text zebra (#FAFCFB fill, thin border)
  // 6 = data integer center (thin border)
  // 7 = data currency (Rp #,##0, thin border)
  // 8 = data currency zebra (Rp #,##0, #FAFCFB fill, thin border)
  // 9 = footer label bold (#EEF6F2 fill, top medium border)
  // 10 = footer currency bold (#EEF6F2 fill, Rp #,##0, top medium border)
  static String _stylesXml() =>
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<numFmts count="1">'
      '<numFmt numFmtId="164" formatCode="&quot;Rp &quot;#,##0"/>'
      '</numFmts>'
      '<fonts count="4">'
      '<font><sz val="10"/><color rgb="FF1E1B18"/><name val="Calibri"/></font>'
      '<font><b/><sz val="14"/><color rgb="FF124230"/><name val="Calibri"/></font>'
      '<font><b/><sz val="10"/><color rgb="FF124230"/><name val="Calibri"/></font>'
      '<font><sz val="10"/><color rgb="FF4C5A53"/><name val="Calibri"/></font>'
      '</fonts>'
      '<fills count="5">'
      '<fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFE2F1EA"/></patternFill></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFFAFCFB"/></patternFill></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFEEF6F2"/></patternFill></fill>'
      '</fills>'
      '<borders count="4">'
      '<border><left/><right/><top/><bottom/><diagonal/></border>'
      '<border>'
      '<left style="thin"><color rgb="FFE1E6E2"/></left>'
      '<right style="thin"><color rgb="FFE1E6E2"/></right>'
      '<top style="thin"><color rgb="FFE1E6E2"/></top>'
      '<bottom style="thin"><color rgb="FFE1E6E2"/></bottom>'
      '<diagonal/>'
      '</border>'
      '<border>'
      '<left style="thin"><color rgb="FFCFDCD5"/></left>'
      '<right style="thin"><color rgb="FFCFDCD5"/></right>'
      '<top style="thin"><color rgb="FFCFDCD5"/></top>'
      '<bottom style="thin"><color rgb="FF9ABCA9"/></bottom>'
      '<diagonal/>'
      '</border>'
      '<border>'
      '<left style="thin"><color rgb="FFCFDCD5"/></left>'
      '<right style="thin"><color rgb="FFCFDCD5"/></right>'
      '<top style="medium"><color rgb="FF9ABCA9"/></top>'
      '<bottom style="thin"><color rgb="FF9ABCA9"/></bottom>'
      '<diagonal/>'
      '</border>'
      '</borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="11">'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      '<xf numFmtId="0" fontId="3" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      '<xf numFmtId="0" fontId="2" fillId="2" borderId="2" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment vertical="center" wrapText="1"/></xf>'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1" applyAlignment="1"><alignment vertical="center"/></xf>'
      '<xf numFmtId="0" fontId="0" fillId="3" borderId="1" xfId="0" applyFill="1" applyBorder="1" applyAlignment="1"><alignment vertical="center"/></xf>'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>'
      '<xf numFmtId="164" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>'
      '<xf numFmtId="164" fontId="0" fillId="3" borderId="1" xfId="0" applyNumberFormat="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>'
      '<xf numFmtId="0" fontId="2" fillId="4" borderId="3" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>'
      '<xf numFmtId="164" fontId="2" fillId="4" borderId="3" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>'
      '</cellXfs>'
      '</styleSheet>';

  static String _worksheetXml(_SheetDef sheet) {
    final buf = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">')
      ..write('<cols>');
    for (int i = 0; i < sheet.widths.length; i++) {
      buf.write('<col min="${i + 1}" max="${i + 1}" width="${sheet.widths[i]}" customWidth="1"/>');
    }
    buf.write('</cols><sheetData>');

    // Row 1: Store title
    buf.write('<row r="1" ht="24" customHeight="1">'
        '<c r="A1" t="inlineStr" s="1"><is><t>${_xmlEscape(sheet.storeTitle)}</t></is></c>'
        '</row>');
    // Row 2: Subtitle
    buf.write('<row r="2" ht="18" customHeight="1">'
        '<c r="A2" t="inlineStr" s="2"><is><t>${_xmlEscape(sheet.subtitle)}</t></is></c>'
        '</row>');
    // Row 4: Table header
    buf.write('<row r="4" ht="22" customHeight="1">');
    for (int c = 0; c < sheet.headers.length; c++) {
      final ref = '${_colName(c)}4';
      buf.write('<c r="$ref" t="inlineStr" s="3"><is><t>${_xmlEscape(sheet.headers[c])}</t></is></c>');
    }
    buf.write('</row>');

    // Data rows starting at Row 5
    const dataStartRow = 5;
    for (int r = 0; r < sheet.rows.length; r++) {
      final rowIdx = dataStartRow + r;
      final isZebra = r.isOdd;
      buf.write('<row r="$rowIdx" ht="19" customHeight="1">');
      final cells = sheet.rows[r];
      for (int c = 0; c < cells.length; c++) {
        final ref = '${_colName(c)}$rowIdx';
        final cell = cells[c];
        if (cell.isCurrency) {
          final style = isZebra ? 8 : 7;
          buf.write('<c r="$ref" s="$style"><v>${cell.numValue}</v></c>');
        } else if (cell.isInt) {
          buf.write('<c r="$ref" s="6"><v>${cell.numValue}</v></c>');
        } else {
          final style = isZebra ? 5 : 4;
          buf.write('<c r="$ref" t="inlineStr" s="$style"><is><t>${_xmlEscape(cell.textValue)}</t></is></c>');
        }
      }
      buf.write('</row>');
    }

    // Footer TOTAL row with live Excel =SUM() formulas
    final dataEndRow = dataStartRow + sheet.rows.length - 1;
    final totalRowIdx =
        sheet.rows.isEmpty ? dataStartRow : dataStartRow + sheet.rows.length;
    final firstSumCol = sheet.sumColumns.isNotEmpty ? sheet.sumColumns.first : 0;

    buf.write('<row r="$totalRowIdx" ht="22" customHeight="1">');
    for (int c = 0; c < sheet.headers.length; c++) {
      final ref = '${_colName(c)}$totalRowIdx';
      if (c == firstSumCol - 1) {
        buf.write('<c r="$ref" t="inlineStr" s="9"><is><t>TOTAL (${sheet.rows.length} struk)</t></is></c>');
      } else if (sheet.sumColumns.contains(c)) {
        final col = _colName(c);
        if (sheet.rows.isNotEmpty) {
          buf.write('<c r="$ref" s="10"><f>SUM($col$dataStartRow:$col$dataEndRow)</f></c>');
        } else {
          buf.write('<c r="$ref" s="10"><v>0</v></c>');
        }
      } else {
        buf.write('<c r="$ref" s="9"/>');
      }
    }
    buf.write('</row>');

    buf.write('</sheetData>');
    final lastCol = _colName(sheet.headers.length - 1);
    buf.write('<mergeCells count="2">'
        '<mergeCell ref="A1:${lastCol}1"/>'
        '<mergeCell ref="A2:${lastCol}2"/>'
        '</mergeCells>');
    buf.write('</worksheet>');
    return buf.toString();
  }
}

class _SheetDef {
  const _SheetDef({
    required this.name,
    required this.storeTitle,
    required this.subtitle,
    required this.headers,
    required this.widths,
    required this.rows,
    required this.sumColumns,
  });

  final String name;
  final String storeTitle;
  final String subtitle;
  final List<String> headers;
  final List<int> widths;
  final List<List<_CellVal>> rows;
  final List<int> sumColumns;
}

class _CellVal {
  const _CellVal._({
    this.textValue = '',
    this.numValue = 0,
    this.isInt = false,
    this.isCurrency = false,
  });

  factory _CellVal.text(String v) => _CellVal._(textValue: v);
  factory _CellVal.intNum(int v) => _CellVal._(numValue: v, isInt: true);
  factory _CellVal.currency(int v) => _CellVal._(numValue: v, isCurrency: true);

  final String textValue;
  final int numValue;
  final bool isInt;
  final bool isCurrency;
}

/// Minimal pure-Dart stored (uncompressed) ZIP archive builder for `.xlsx`.
class _StoredZipBuilder {
  final List<({String name, Uint8List data, int crc, int offset})> _entries = [];
  final BytesBuilder _body = BytesBuilder(copy: false);

  static final List<int> _crcTable = List<int>.generate(256, (n) {
    var c = n;
    for (int k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
    }
    return c;
  });

  static int _crc32(Uint8List bytes) {
    var crc = 0xFFFFFFFF;
    for (final b in bytes) {
      crc = _crcTable[(crc ^ b) & 0xFF] ^ (crc >>> 8);
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }

  void addUtf8(String path, String content) {
    final data = Uint8List.fromList(utf8.encode(content));
    final nameBytes = utf8.encode(path);
    final crc = _crc32(data);
    final offset = _body.length;

    final header = ByteData(30);
    header.setUint32(0, 0x04034B50, Endian.little);
    header.setUint16(4, 20, Endian.little); // version needed
    header.setUint16(6, 0, Endian.little); // flags
    header.setUint16(8, 0, Endian.little); // stored (no compression)
    header.setUint16(10, 0, Endian.little); // time
    header.setUint16(12, 0, Endian.little); // date
    header.setUint32(14, crc, Endian.little);
    header.setUint32(18, data.length, Endian.little);
    header.setUint32(22, data.length, Endian.little);
    header.setUint16(26, nameBytes.length, Endian.little);
    header.setUint16(28, 0, Endian.little);

    _body.add(header.buffer.asUint8List());
    _body.add(nameBytes);
    _body.add(data);

    _entries.add((name: path, data: data, crc: crc, offset: offset));
  }

  Uint8List build() {
    final cdStart = _body.length;
    final cd = BytesBuilder(copy: false);

    for (final e in _entries) {
      final nameBytes = utf8.encode(e.name);
      final rec = ByteData(46);
      rec.setUint32(0, 0x02014B50, Endian.little);
      rec.setUint16(4, 20, Endian.little);
      rec.setUint16(6, 20, Endian.little);
      rec.setUint16(8, 0, Endian.little);
      rec.setUint16(10, 0, Endian.little);
      rec.setUint16(12, 0, Endian.little);
      rec.setUint16(14, 0, Endian.little);
      rec.setUint32(16, e.crc, Endian.little);
      rec.setUint32(20, e.data.length, Endian.little);
      rec.setUint32(24, e.data.length, Endian.little);
      rec.setUint16(28, nameBytes.length, Endian.little);
      rec.setUint16(30, 0, Endian.little);
      rec.setUint16(32, 0, Endian.little);
      rec.setUint16(34, 0, Endian.little);
      rec.setUint16(36, 0, Endian.little);
      rec.setUint32(38, 0, Endian.little);
      rec.setUint32(42, e.offset, Endian.little);

      cd.add(rec.buffer.asUint8List());
      cd.add(nameBytes);
    }

    final cdBytes = cd.takeBytes();
    final eocd = ByteData(22);
    eocd.setUint32(0, 0x06054B50, Endian.little);
    eocd.setUint16(4, 0, Endian.little);
    eocd.setUint16(6, 0, Endian.little);
    eocd.setUint16(8, _entries.length, Endian.little);
    eocd.setUint16(10, _entries.length, Endian.little);
    eocd.setUint32(12, cdBytes.length, Endian.little);
    eocd.setUint32(16, cdStart, Endian.little);
    eocd.setUint16(20, 0, Endian.little);

    _body.add(cdBytes);
    _body.add(eocd.buffer.asUint8List());
    return _body.takeBytes();
  }
}
