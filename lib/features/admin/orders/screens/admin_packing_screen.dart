import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../services/admin_order_service.dart';
import '../services/admin_chat_service.dart';
class AdminPackingScreen extends StatefulWidget {
  final String orderId;

  const AdminPackingScreen({
    super.key,
    required this.orderId,
  });

  @override
  State<AdminPackingScreen> createState() =>
      _AdminPackingScreenState();
}

class _AdminPackingScreenState
    extends State<AdminPackingScreen> {

  ///////////////////////////////////////////////////////////
  /// STATE
  ///////////////////////////////////////////////////////////

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isGeneratingPdf = false;
  double _pdfProgress = 0;
  String _pdfProgressLabel = 'Preparing report...';
  Uint8List? _generatedPdfBytes;
  String? _generatedPdfFilename;

  final PageController _productPageController = PageController();
  int _currentProductIndex = 0;

  List<Map<String, dynamic>> _items = [];

  // Original checkout data is stored in orders/{orderId}.
  Map<String, dynamic> _orderData = {};
  Map<String, dynamic> _chatData = {};

  double _pdfNumber(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString().replaceAll(',', '').trim() ?? '') ?? 0;
  }

  String _pdfMoney(dynamic value) => 'Rs. ${_pdfNumber(value).toStringAsFixed(2)}';

  String _pdfText(dynamic value, {String fallback = 'Not provided'}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty || text.toLowerCase() == 'null' ? fallback : text;
  }

  String _pdfAddress(Map<String, dynamic> info) {
    return [
      info['addressLine1'],
      info['addressLine2'],
      info['city'],
      info['state'],
      info['pincode'],
      info['country'],
    ].where((part) => part != null && part.toString().trim().isNotEmpty)
     .map((part) => part.toString().trim()).join(', ');
  }

///////////////////////////////////////////////////////////
/// ADMIN NAME CACHE
///////////////////////////////////////////////////////////

final Map<String, String> _adminNames = {};
  ///////////////////////////////////////////////////////////
  /// CONTROLLERS
  ///////////////////////////////////////////////////////////

  final Map<int, TextEditingController>
      _codeControllers = {};

  final Map<int, TextEditingController>
      _variantControllers = {};

  final Map<int, TextEditingController>
      _noteControllers = {};

  ///////////////////////////////////////////////////////////
  /// IMAGE CONTROLLERS
  ///////////////////////////////////////////////////////////

  final Map<int, PageController>
      _imageControllers = {};

  final Map<int, int>
      _currentImageIndex = {};

  ///////////////////////////////////////////////////////////
  /// INITIALIZE
  ///////////////////////////////////////////////////////////

  @override
  void initState() {
    super.initState();

    _loadItems();
  }

  ///////////////////////////////////////////////////////////
  /// DISPOSE
  ///////////////////////////////////////////////////////////

  @override
  void dispose() {
    for (final controller
        in _codeControllers.values) {
      controller.dispose();
    }

    for (final controller
        in _variantControllers.values) {
      controller.dispose();
    }

    for (final controller
        in _noteControllers.values) {
      controller.dispose();
    }

    for (final controller
        in _imageControllers.values) {
      controller.dispose();
    }
    _productPageController.dispose();

    super.dispose();
  }

  ///////////////////////////////////////////////////////////
  /// PDF IMAGE DOWNLOAD
  ///////////////////////////////////////////////////////////

  Future<Uint8List?> _downloadPdfImage(String url) async {
    final normalizedUrl = url.trim();
    if (normalizedUrl.isEmpty) return null;

    HttpClient? client;
    try {
      client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 12);

      final request = await client
          .getUrl(Uri.parse(normalizedUrl))
          .timeout(const Duration(seconds: 15));

      final response = await request
          .close()
          .timeout(const Duration(seconds: 20));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }

      final responseBytes = await response
          .fold<List<int>>(<int>[], (buffer, chunk) {
            buffer.addAll(chunk);
            return buffer;
          })
          .timeout(const Duration(seconds: 20));

      if (responseBytes.isEmpty) return null;
      return Uint8List.fromList(responseBytes);
    } catch (e) {
      debugPrint('Packing PDF image download failed: $e');
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  ///////////////////////////////////////////////////////////
  /// GENERATE AND SHARE PACKING PDF
  ///////////////////////////////////////////////////////////

  void _updatePdfProgress(double value, String label) {
    if (!mounted) return;
    setState(() {
      _pdfProgress = value.clamp(0.0, 1.0).toDouble();
      _pdfProgressLabel = label;
    });
  }

  Future<void> _openGeneratedPdf() async {
    final bytes = _generatedPdfBytes;
    final filename = _generatedPdfFilename;
    if (bytes == null || filename == null) return;

    try {
      await Printing.layoutPdf(
        name: filename,
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      if (mounted) _showError('Unable to open PDF: $e');
    }
  }

  Future<void> _shareGeneratedPdf() async {
    final bytes = _generatedPdfBytes;
    final filename = _generatedPdfFilename;
    if (bytes == null || filename == null) return;

    try {
      await Printing.sharePdf(bytes: bytes, filename: filename);
    } catch (e) {
      if (mounted) _showError('Unable to share PDF: $e');
    }
  }

  Future<void> _generatePackingPdf() async {
    if (_items.isEmpty) {
      _showError('There are no packing items to export.');
      return;
    }
    if (_isGeneratingPdf) return;

    setState(() {
      _isGeneratingPdf = true;
      _generatedPdfBytes = null;
      _generatedPdfFilename = null;
      _pdfProgress = 0.02;
      _pdfProgressLabel = 'Saving product details...';
    });

    try {
      // Save currently edited values before creating the PDF.
      for (var index = 0; index < _items.length; index++) {
        final code = _codeControllers[index]?.text.trim();
        final variant = _variantControllers[index]?.text.trim();
        final note = _noteControllers[index]?.text.trim();

        if (code != null &&
            code != (_items[index]['productCode'] ?? '').toString()) {
          _items[index]['productCode'] = code;
          await _saveProductCode(index, code);
        }
        if (variant != null && variant != _getVariant(_items[index])) {
          _items[index]['variationLabel'] = variant;
          _items[index]['packingVariant'] = variant;
          await _saveVariant(index, variant);
        }
        if (note != null &&
            note != (_items[index]['adminNote'] ?? '').toString()) {
          _items[index]['adminNote'] = note;
          await _saveNote(index, note);
        }
      }

      final imageBytesByUrl = <String, Uint8List>{};
      final imageProviders = <int, pw.ImageProvider>{};
      final itemsWithImages = <int>[];

      for (var index = 0; index < _items.length; index++) {
        if (_getImages(_items[index]).isNotEmpty) {
          itemsWithImages.add(index);
        }
      }

      _updatePdfProgress(0.10, 'Preparing product images...');
      for (var position = 0; position < itemsWithImages.length; position++) {
        final index = itemsWithImages[position];
        final url = _getImages(_items[index]).first;
        Uint8List? bytes = imageBytesByUrl[url];

        if (bytes == null) {
          bytes = await _downloadPdfImage(url);
          if (bytes != null) imageBytesByUrl[url] = bytes;
        }
        if (bytes != null) {
          imageProviders[index] = pw.MemoryImage(bytes);
        }

        final progress = itemsWithImages.isEmpty
            ? 0.78
            : 0.10 + (0.68 * (position + 1) / itemsWithImages.length);
        _updatePdfProgress(
          progress,
          'Loading images ${position + 1}/${itemsWithImages.length}...',
        );
      }

      _updatePdfProgress(0.82, 'Designing packing report...');
      final pdf = pw.Document();
      final generatedAt = DateTime.now();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(28, 30, 28, 34),
          theme: pw.ThemeData.withFont(
            base: pw.Font.helvetica(),
            bold: pw.Font.helveticaBold(),
          ),
          header: (context) => pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 12),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.8),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'PACKING REPORT',
                      style: pw.TextStyle(
                        fontSize: 17,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(0xff241B2F),
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Order: ${widget.orderId}',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
                pw.Text(
                  _formatDate(generatedAt),
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
          ),
          footer: (context) => pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(top: 12),
            child: pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(
                fontSize: 8,
                color: PdfColors.grey600,
              ),
            ),
          ),
          build: (context) {
            final billingInfo = _orderData['billingInfo'] is Map
                ? Map<String, dynamic>.from(_orderData['billingInfo'])
                : <String, dynamic>{};
            final shippingInfo = _orderData['shippingInfo'] is Map
                ? Map<String, dynamic>.from(_orderData['shippingInfo'])
                : <String, dynamic>{};
            final billingAddress = _pdfAddress(billingInfo);
            final shippingAddress = _pdfAddress(shippingInfo);
            final widgets = <pw.Widget>[
              pw.SizedBox(height: 14),
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(0xffF7F3F5),
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Row(
                  children: [
                    _pdfSummaryCell('PRODUCT LINES', '$_totalProductLines'),
                    _pdfSummaryCell('TOTAL ORDERED QTY', '$_totalItems'),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),
              pw.Container(
                padding: const pw.EdgeInsets.all(11),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: pw.BorderRadius.circular(7),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('CUSTOMER DETAILS',
                      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(0xff241B2F))),
                    pw.SizedBox(height: 6),
                    pw.Text('Name: ${_pdfText(billingInfo['fullName'], fallback: _pdfText(_chatData['customerName']))}',
                      style: const pw.TextStyle(fontSize: 8)),
                    pw.Text('Phone: ${_pdfText(billingInfo['phoneNumber'], fallback: _pdfText(_chatData['customerPhone']))}',
                      style: const pw.TextStyle(fontSize: 8)),
                    pw.Text('Email: ${_pdfText(billingInfo['email'])}',
                      style: const pw.TextStyle(fontSize: 8)),
                    pw.Text('Billing address: ${billingAddress.isEmpty ? 'Not provided' : billingAddress}',
                      style: const pw.TextStyle(fontSize: 8)),
                    pw.Text('Shipping address: ${shippingAddress.isEmpty ? 'Same as billing / not provided' : shippingAddress}',
                      style: const pw.TextStyle(fontSize: 8)),
                    pw.SizedBox(height: 7),
                    pw.Text('ORDER & DELIVERY',
                      style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(0xff241B2F))),
                    pw.Text('Delivery: ${_pdfText(_orderData['deliveryMethod'])}  |  Payment: ${_pdfText(_orderData['paymentMethod'])}  |  Status: ${_pdfText(_orderData['paymentStatus'], fallback: _pdfText(_chatData['paymentStatus']))}',
                      style: const pw.TextStyle(fontSize: 8)),
                    pw.Text('Order notes: ${_pdfText(_orderData['notes'])}',
                      style: const pw.TextStyle(fontSize: 8)),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),
              pw.Text(
                'PRODUCT DETAILS',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromInt(0xff241B2F),
                ),
              ),
              pw.SizedBox(height: 8),
            ];

            for (var index = 0; index < _items.length; index++) {
              final item = _items[index];
              final productName =
                  (item['productName'] ?? 'Product').toString().trim();
              final productCode =
                  (item['productCode'] ?? '').toString().trim();
              final variant = _getVariant(item);
              final ordered = _orderedQuantity(item);
              final productImage = imageProviders[index];

              widgets.add(
                pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 9),
                  padding: const pw.EdgeInsets.all(9),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(
                      color: PdfColors.grey300,
                      width: 0.7,
                    ),
                    borderRadius: pw.BorderRadius.circular(7),
                  ),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Container(
                        width: 66,
                        height: 66,
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          color: PdfColors.grey100,
                          borderRadius: pw.BorderRadius.circular(5),
                        ),
                        child: productImage != null
                            ? pw.ClipRRect(
                                horizontalRadius: 5,
                                verticalRadius: 5,
                                child: pw.Image(
                                  productImage,
                                  width: 66,
                                  height: 66,
                                  fit: pw.BoxFit.cover,
                                ),
                              )
                            : pw.Text(
                                'NO IMAGE',
                                textAlign: pw.TextAlign.center,
                                style: const pw.TextStyle(
                                  fontSize: 7,
                                  color: PdfColors.grey600,
                                ),
                              ),
                      ),
                      pw.SizedBox(width: 10),
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              productName.isEmpty ? 'Product' : productName,
                              style: pw.TextStyle(
                                fontSize: 10,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColor.fromInt(0xff241B2F),
                              ),
                            ),
                            pw.SizedBox(height: 4),
                            pw.Text(
                              'Code: ${productCode.isEmpty ? 'N/A' : productCode}',
                              style: const pw.TextStyle(fontSize: 8),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              variant,
                              style: const pw.TextStyle(fontSize: 8),
                            ),
                            pw.SizedBox(height: 6),
                            pw.Wrap(
                              spacing: 5,
                              runSpacing: 4,
                              children: [
                                _pdfQuantityChip('Ordered', ordered, PdfColors.blueGrey100),
                                _pdfQuantityChip('Received', _receivedQuantity(item), PdfColors.green100),
                                _pdfQuantityChip('Missing', _missingQuantity(item), PdfColors.red100),
                              ],
                            ),
                            pw.SizedBox(height: 5),
                            pw.Text(
                              'Unit price: ${_pdfMoney(item['priceAtTimeOfOrder'])}   |   Line total: ${_pdfMoney(item['totalPrice'] ?? (_pdfNumber(item['priceAtTimeOfOrder']) * ordered))}',
                              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold,
                                color: PdfColor.fromInt(0xff8E3156)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            final billType = _pdfText(_orderData['billType'], fallback: 'Not specified');

            widgets.addAll([
              pw.SizedBox(height: 8),
              pw.Text('BILLING SUMMARY',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromInt(0xff241B2F))),
              pw.SizedBox(height: 7),
              pw.Container(
                padding: const pw.EdgeInsets.all(11),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(0xffF7F3F5),
                  borderRadius: pw.BorderRadius.circular(7),
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Column(
                  children: [
                    _pdfAmountRow('Subtotal', _pdfMoney(_orderData['subtotal'])),
                    _pdfAmountRow('Discount', _pdfMoney(_orderData['discount'])),
                    _pdfAmountRow('GST', _pdfMoney(_orderData['gst'])),
                    _pdfAmountRow('Packaging charges', _orderData.containsKey('packagingCharges') ? _pdfMoney(_orderData['packagingCharges']) : 'Not specified'),
                    _pdfAmountRow('Shipping / delivery', _pdfMoney(_orderData['shippingFee'])),
                    pw.Divider(color: PdfColors.grey400),
                    _pdfAmountRow('GRAND TOTAL', _pdfMoney(_orderData['totalAmount']), isTotal: true),
                    pw.SizedBox(height: 5),
                    pw.Align(
                      alignment: pw.Alignment.centerLeft,
                      child: pw.Text('Bill type: $billType',
                        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    ),
                  ],
                ),
              ),
            ]);

            return widgets;
          },
        ),
      );

      _updatePdfProgress(0.92, 'Rendering PDF...');
      final bytes = await pdf.save();
      final safeOrderId =
          widget.orderId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final filename = 'Packing_Report_$safeOrderId.pdf';

      if (!mounted) return;
      setState(() {
        _generatedPdfBytes = bytes;
        _generatedPdfFilename = filename;
        _pdfProgress = 1;
        _pdfProgressLabel = 'PDF ready';
      });
      _showSuccess('Packing PDF generated. Tap Open PDF to view it.');
    } catch (e, stackTrace) {
      debugPrint('Packing PDF generation failed: $e');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) _showError('Failed to generate packing PDF: $e');
    } finally {
      if (mounted) {
        setState(() => _isGeneratingPdf = false);
      }
    }
  }

  pw.Widget _pdfAmountRow(String label, String value, {bool isTotal = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(
            fontSize: isTotal ? 10 : 8,
            fontWeight: isTotal ? pw.FontWeight.bold : pw.FontWeight.normal,
          )),
          pw.Text(value, style: pw.TextStyle(
            fontSize: isTotal ? 11 : 8,
            fontWeight: pw.FontWeight.bold,
            color: isTotal ? PdfColor.fromInt(0xff8E3156) : PdfColors.black,
          )),
        ],
      ),
    );
  }

  pw.Widget _pdfSummaryCell(String label, String value) {
    return pw.Expanded(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label,
            style: const pw.TextStyle(
              fontSize: 6.5,
              color: PdfColors.grey700,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfQuantityChip(String label, int value, PdfColor color) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: pw.BoxDecoration(
        color: color,
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        '$label: $value',
        style: pw.TextStyle(
          fontSize: 7,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// CONTROLLER HELPERS
  ///////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////
/// BUILD FULL PACKING REPORT
///////////////////////////////////////////////////////////

String _buildFullPackingReport() {
  final buffer = StringBuffer();

  buffer.writeln("📦 PACKING REPORT");
  buffer.writeln("");
  buffer.writeln("Order ID: ${widget.orderId}");
  buffer.writeln("");

  buffer.writeln("━━━━━━━━━━━━━━━━━━━━");
  buffer.writeln("ORDER SUMMARY");
  buffer.writeln("━━━━━━━━━━━━━━━━━━━━");

  buffer.writeln(
    "Product Lines: $_totalProductLines",
  );

  buffer.writeln(
    "Ordered: $_totalItems",
  );

  buffer.writeln(
    "Received: $_receivedItems",
  );

  buffer.writeln(
    "Missing: $_missingItems",
  );

  buffer.writeln(
    "Confirmed: $_confirmedCount / $_totalProductLines",
  );

  buffer.writeln("");

  /////////////////////////////////////////////////////////
  /// EACH PRODUCT
  /////////////////////////////////////////////////////////

  for (
    int index = 0;
    index < _items.length;
    index++
  ) {
    final item = _items[index];

    // Keep report quantities local to this item.
    final ordered = _orderedQuantity(item);
    final received = _receivedQuantity(item);
    final missing = (ordered - received).clamp(0, ordered);

    final code =
        (item["productCode"] ?? "")
            .toString()
            .trim();

    final variant =
        _getVariant(item);

    final confirmed =
        _isItemConfirmed(item);

    buffer.writeln(
      "━━━━━━━━━━━━━━━━━━━━",
    );

    buffer.writeln(
      "ITEM ${index + 1}",
    );

    buffer.writeln("");

    buffer.writeln(
      "Product Code: "
      "${code.isEmpty ? "N/A" : code}",
    );

    buffer.writeln(
      "Variant: $variant",
    );

    buffer.writeln(
      "Ordered: $ordered",
    );

    buffer.writeln(
      "Received: $received",
    );

    buffer.writeln(
      "Missing: $missing",
    );

    buffer.writeln(
      "Status: "
      "${confirmed ? "CONFIRMED" : "PENDING"}",
    );

    final note =
        (item["adminNote"] ?? "")
            .toString()
            .trim();

    if (note.isNotEmpty) {
      buffer.writeln(
        "Note: $note",
      );
    }

    buffer.writeln("");
  }

  /////////////////////////////////////////////////////////
  /// FINAL STATUS
  /////////////////////////////////////////////////////////

  buffer.writeln(
    "━━━━━━━━━━━━━━━━━━━━",
  );

  if (_confirmedCount ==
      _totalProductLines) {
    buffer.writeln(
      "✅ PACKING COMPLETED",
    );
  } else {
    buffer.writeln(
      "⏳ PACKING PENDING",
    );
  }

  buffer.writeln("");

  buffer.writeln(
    "Received + Missing = "
    "$_receivedItems + $_missingItems",
  );

  buffer.writeln(
    "Ordered = $_totalItems",
  );

  return buffer.toString().trim();
}
///////////////////////////////////////////////////////////
/// SEND FULL PACKING REPORT
///////////////////////////////////////////////////////////

Future<void> _sendFullPackingReport() async {
  if (_items.isEmpty) {
    _showError(
      "There are no packing items to send.",
    );
    return;
  }

  if (_isSaving) {
    return;
  }

  setState(() {
    _isSaving = true;
  });

  try {
    final report =
        _buildFullPackingReport();

    await AdminChatService.instance
    .sendPackingReport(
  orderId: widget.orderId,

  totalItems:
      _totalItems,

  receivedItems:
      _receivedItems,

  missingItems:
      _missingItems,

  confirmedItems:
      _confirmedCount,

  status:
      _confirmedCount ==
              _totalProductLines
          ? "completed"
          : "pending",
);

    if (!mounted) {
      return;
    }

    _showSuccess(
      "Full packing report sent to customer.",
    );
  } catch (e) {
    if (!mounted) {
      return;
    }

    _showError(
      "Failed to send packing report: $e",
    );

    debugPrint(
      "Packing report error: $e",
    );
  } finally {
    if (!mounted) {
      return;
    }

    setState(() {
      _isSaving = false;
    });
  }
}
  TextEditingController _codeController(
    int index,
    String value,
  ) {
    return _codeControllers.putIfAbsent(
      index,
      () => TextEditingController(
        text: value,
      ),
    );
  }

  TextEditingController _variantController(
    int index,
    String value,
  ) {
    return _variantControllers.putIfAbsent(
      index,
      () => TextEditingController(
        text: value,
      ),
    );
  }

  TextEditingController _noteController(
    int index,
    String value,
  ) {
    return _noteControllers.putIfAbsent(
      index,
      () => TextEditingController(
        text: value,
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// QUANTITY HELPERS
  ///////////////////////////////////////////////////////////

  int _toInt(dynamic value) {
    return int.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  int _orderedQuantity(
    Map<String, dynamic> item,
  ) {
    return _toInt(
      item["orderedQuantity"] ??
          item["quantity"],
    );
  }

  int _receivedQuantity(
    Map<String, dynamic> item,
  ) {
    return _toInt(
      item["receivedQuantity"],
    );
  }

  int _missingQuantity(
    Map<String, dynamic> item,
  ) {
    return _toInt(
      item["missingQuantity"],
    );
  }

  ///////////////////////////////////////////////////////////
  /// COMPLETE = RECEIVED + MISSING == ORDERED
  ///
  /// IMPORTANT:
  /// Complete does NOT mean Confirmed.
  ///////////////////////////////////////////////////////////

  bool _isItemComplete(
    Map<String, dynamic> item,
  ) {
    final ordered =
        _orderedQuantity(item);

    final received =
        _receivedQuantity(item);

    final missing =
        _missingQuantity(item);

    return ordered >= 0 &&
        received >= 0 &&
        missing >= 0 &&
        received + missing == ordered;
  }
///////////////////////////////////////////////////////////
/// GET ADMIN NAME
///////////////////////////////////////////////////////////

Future<String> _getAdminName(
  String adminId,
) async {
  final id = adminId.trim();

  if (id.isEmpty) {
    return "Unknown Admin";
  }

  // Already loaded
  if (_adminNames.containsKey(id)) {
    return _adminNames[id]!;
  }

  try {
    final adminDoc = await FirebaseFirestore
        .instance
        .collection("admins")
        .doc(id)
        .get();

    if (adminDoc.exists) {
      final data =
          adminDoc.data() ?? {};

      final fullName =
          (data["fullName"] ?? "")
              .toString()
              .trim();

      if (fullName.isNotEmpty) {
        _adminNames[id] = fullName;
        return fullName;
      }

      final email =
          (data["email"] ?? "")
              .toString()
              .trim();

      if (email.isNotEmpty) {
        _adminNames[id] = email;
        return email;
      }
    }
  } catch (_) {}

  _adminNames[id] = id;

  return id;
}
  ///////////////////////////////////////////////////////////
  /// CONFIRMED
  ///////////////////////////////////////////////////////////

  bool _isItemConfirmed(
    Map<String, dynamic> item,
  ) {
    return item["packingStatus"]
            ?.toString()
            .trim()
            .toLowerCase() ==
        "confirmed";
  }

  ///////////////////////////////////////////////////////////
  /// TOTAL ORDERED
  ///////////////////////////////////////////////////////////

  int get _totalItems {
    return _items.fold<int>(
      0,
      (sum, item) =>
          sum + _orderedQuantity(item),
    );
  }

  ///////////////////////////////////////////////////////////
  /// TOTAL RECEIVED
  ///////////////////////////////////////////////////////////

  int get _receivedItems {
    return _items.fold<int>(
      0,
      (sum, item) =>
          sum + _receivedQuantity(item),
    );
  }

  ///////////////////////////////////////////////////////////
  /// TOTAL MISSING
  ///////////////////////////////////////////////////////////

  int get _missingItems {
    return _items.fold<int>(
      0,
      (sum, item) =>
          sum + _missingQuantity(item),
    );
  }

  ///////////////////////////////////////////////////////////
  /// CONFIRMED COUNT
  ///
  /// IMPORTANT:
  /// Only actual "confirmed" status counts.
  ///////////////////////////////////////////////////////////

  int get _confirmedCount {
    return _items
        .where(_isItemConfirmed)
        .length;
  }

  ///////////////////////////////////////////////////////////
  /// PENDING COUNT
  ///////////////////////////////////////////////////////////

  int get _pendingCount {
    return _items.length -
        _confirmedCount;
  }

  ///////////////////////////////////////////////////////////
  /// READY TO CONFIRM
  ///////////////////////////////////////////////////////////

  int get _readyToConfirmCount {
    return _items
        .where(
          (item) =>
              _isItemComplete(item) &&
              !_isItemConfirmed(item),
        )
        .length;
  }

  ///////////////////////////////////////////////////////////
  /// TOTAL PRODUCT LINES
  ///////////////////////////////////////////////////////////

  int get _totalProductLines {
    return _items.length;
  }

  ///////////////////////////////////////////////////////////
  /// LOAD EVERYTHING
  ///////////////////////////////////////////////////////////

  Future<void> _loadItems() async {
    try {
      if (mounted) {
        setState(() {
          _isLoading = true;
        });
      }

      final originalItems =
          await AdminOrderService.instance
              .getOrderItems(
        widget.orderId,
      );

      final packingData =
          await AdminOrderService.instance
              .getPackingData(
        widget.orderId,
      );

      // Fetch the authoritative checkout and customer details.
      final orderSnapshot = await FirebaseFirestore.instance
          .collection('orders')
          .doc(widget.orderId)
          .get();
      final chatSnapshot = await AdminOrderService.instance
          .getOrderChat(widget.orderId);

      final loadedOrderData = orderSnapshot.data() ?? <String, dynamic>{};
      final loadedChatData = chatSnapshot.data() ?? <String, dynamic>{};

      final rawPackingItems =
          packingData["items"];

      final List<dynamic>
          savedPackingItems =
          rawPackingItems is List
              ? rawPackingItems
              : [];

      final mergedItems =
          <Map<String, dynamic>>[];

      /////////////////////////////////////////////////////////
      /// MERGE ORIGINAL ORDER + PACKING DATA
      /////////////////////////////////////////////////////////

      for (
        int index = 0;
        index < originalItems.length;
        index++
      ) {
        final original =
            Map<String, dynamic>.from(
          originalItems[index],
        );

        ///////////////////////////////////////////////////////
        /// ORDERED IS ALWAYS FROM ORIGINAL ORDER
        ///////////////////////////////////////////////////////

        final ordered =
            _toInt(
          original["quantity"],
        );

        original["orderedQuantity"] =
            ordered;

        ///////////////////////////////////////////////////////
        /// DEFAULT VALUES
        ///////////////////////////////////////////////////////

        int received = 0;
        int missing = 0;

        String packingStatus = "";

        ///////////////////////////////////////////////////////
        /// LOAD SAVED PACKING DATA
        ///////////////////////////////////////////////////////

        if (
          index <
          savedPackingItems.length
        ) {
          final saved =
              savedPackingItems[index];

          if (saved is Map) {
            final savedMap =
                Map<String, dynamic>.from(
              saved,
            );

            ///////////////////////////////////////////////////
            /// PRODUCT CODE
            ///////////////////////////////////////////////////

            if (
              savedMap["productCode"] !=
              null
            ) {
              original["productCode"] =
                  savedMap[
                    "productCode"
                  ];
            }

            ///////////////////////////////////////////////////
            /// VARIANT
            ///////////////////////////////////////////////////

            if (
              savedMap["variant"] !=
              null
            ) {
              original[
                    "variationLabel"] =
                  savedMap[
                    "variant"
                  ];
            }

            ///////////////////////////////////////////////////
            /// RECEIVED
            ///
            /// Backward compatibility:
            /// old "quantity" is treated as received.
            ///////////////////////////////////////////////////

            if (
              savedMap["quantity"] !=
              null
            ) {
              received =
                  _toInt(
                savedMap[
                  "quantity"
                ],
              );
            }

            ///////////////////////////////////////////////////
            /// NEW RECEIVED QUANTITY
            ///////////////////////////////////////////////////

            if (
              savedMap[
                    "receivedQuantity"
                  ] !=
                  null
            ) {
              received =
                  _toInt(
                savedMap[
                  "receivedQuantity"
                ],
              );
            }

            ///////////////////////////////////////////////////
            /// MISSING
            ///////////////////////////////////////////////////

            if (
              savedMap[
                    "missingQuantity"
                  ] !=
                  null
            ) {
              missing =
                  _toInt(
                savedMap[
                  "missingQuantity"
                ],
              );
            }

            ///////////////////////////////////////////////////
            /// ADMIN NOTE
            ///////////////////////////////////////////////////

            if (
              savedMap[
                    "adminNote"
                  ] !=
                  null
            ) {
              original[
                    "adminNote"] =
                  savedMap[
                    "adminNote"
                  ];
            }

            ///////////////////////////////////////////////////
            /// STATUS
            ///////////////////////////////////////////////////

            packingStatus =
                (
                  savedMap["status"] ??
                      savedMap[
                        "packingStatus"
                      ] ??
                      ""
                )
                    .toString()
                    .trim();

            ///////////////////////////////////////////////////
            /// CONFIRMATION META
            ///
            /// These are loaded if the service already
            /// stores them.
            ///////////////////////////////////////////////////

            if (
              savedMap[
                    "confirmedBy"
                  ] !=
                  null
            ) {
              original[
                    "confirmedBy"] =
                  savedMap[
                    "confirmedBy"
                  ];
            }

            if (
              savedMap[
                    "confirmedAt"
                  ] !=
                  null
            ) {
              original[
                    "confirmedAt"] =
                  savedMap[
                    "confirmedAt"
                  ];
            }

            ///////////////////////////////////////////////////
            /// UPDATED META
            ///////////////////////////////////////////////////

            if (
              savedMap[
                    "updatedBy"
                  ] !=
                  null
            ) {
              original[
                    "updatedBy"] =
                  savedMap[
                    "updatedBy"
                  ];
            }

            if (
              savedMap[
                    "updatedAt"
                  ] !=
                  null
            ) {
              original[
                    "updatedAt"] =
                  savedMap[
                    "updatedAt"
                  ];
            }
          }
        }

        ///////////////////////////////////////////////////////
        /// SANITIZE VALUES
        ///////////////////////////////////////////////////////

        if (received < 0) received = 0;
        if (received > ordered) received = ordered;

        // Missing is always calculated from the ordered quantity.
        // This prevents stale manually-entered values from drifting.
        missing = ordered - received;

        ///////////////////////////////////////////////////////
        /// STORE LOCAL VALUES
        ///////////////////////////////////////////////////////

        original[
              "receivedQuantity"] =
            received;

        original[
              "missingQuantity"] =
            missing;

        original[
              "packingStatus"] =
            packingStatus;

        mergedItems.add(
          original,
        );
      }

      if (!mounted) return;

      final preservedIndex = mergedItems.isEmpty
          ? 0
          : _currentProductIndex.clamp(0, mergedItems.length - 1);

      setState(() {
        _items = mergedItems;
        _orderData = loadedOrderData;
        _chatData = loadedChatData;
        _currentProductIndex = preservedIndex;
        _isLoading = false;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _productPageController.hasClients &&
            _productPageController.page?.round() != preservedIndex) {
          _productPageController.jumpToPage(preservedIndex);
        }
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showError(
        "Failed to load packing items: $e",
      );
    }
  }

  ///////////////////////////////////////////////////////////
  /// ERROR
  ///////////////////////////////////////////////////////////

  void _showError(
    String message,
  ) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        behavior:
            SnackBarBehavior.floating,
        backgroundColor:
            const Color(0xff241B2F),
        margin:
            const EdgeInsets.all(16),
        shape:
            RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(
            14,
          ),
        ),
        content:
            Text(
          message,
          style:
              const TextStyle(
            color: Colors.white,
            fontWeight:
                FontWeight.w700,
          ),
        ),
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// SUCCESS
  ///////////////////////////////////////////////////////////

  void _showSuccess(
    String message,
  ) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        behavior:
            SnackBarBehavior.floating,
        backgroundColor:
            Colors.green.shade700,
        margin:
            const EdgeInsets.all(16),
        shape:
            RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(
            14,
          ),
        ),
        content:
            Text(
          message,
          style:
              const TextStyle(
            color: Colors.white,
            fontWeight:
                FontWeight.w700,
          ),
        ),
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// SAVE RECEIVED QUANTITY
  ///////////////////////////////////////////////////////////

  Future<void> _saveReceivedQuantity(
    int index,
    int quantity,
  ) async {
    if (index < 0 || index >= _items.length || quantity < 0) return;

    final item = _items[index];
    final ordered = _orderedQuantity(item);
    if (quantity > ordered) return;

    final previousReceived = _receivedQuantity(item);
    final previousMissing = _missingQuantity(item);
    final previousStatus = item["packingStatus"];
    final nextMissing = ordered - quantity;
    final wasConfirmed = _isItemConfirmed(item);

    setState(() {
      item["receivedQuantity"] = quantity;
      item["missingQuantity"] = nextMissing;
      if (wasConfirmed) item["packingStatus"] = "";
    });

    try {
      await AdminOrderService.instance.updatePackingItemDetails(
        orderId: widget.orderId,
        itemIndex: index,
        receivedQuantity: quantity,
        missingQuantity: nextMissing,
      );

      if (wasConfirmed) {
        await AdminOrderService.instance.savePackingItemStatus(
          orderId: widget.orderId,
          itemIndex: index,
          status: "pending",
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        item["receivedQuantity"] = previousReceived;
        item["missingQuantity"] = previousMissing;
        item["packingStatus"] = previousStatus;
      });
      _showError("Failed to update received quantity: $e");
    }
  }

  ///////////////////////////////////////////////////////////
  /// CONFIRM ITEM
  ///////////////////////////////////////////////////////////

  ///////////////////////////////////////////////////////////
/// CONFIRM ITEM
///////////////////////////////////////////////////////////

Future<void> _confirmItem(
  int index,
) async {
  if (
    index < 0 ||
    index >= _items.length
  ) {
    return;
  }

  if (_isSaving) {
    return;
  }

  final item = _items[index];

  final ordered =
      _orderedQuantity(item);

  final received =
      _receivedQuantity(item);

  final missing =
      _missingQuantity(item);

  /////////////////////////////////////////////////////////
  /// VALIDATE
  /////////////////////////////////////////////////////////

  if (
    received + missing !=
    ordered
  ) {
    _showError(
      "Received + Missing must equal Ordered quantity before confirming.",
    );
    return;
  }

  /////////////////////////////////////////////////////////
  /// ALREADY CONFIRMED
  /////////////////////////////////////////////////////////

  if (_isItemConfirmed(item)) {
    return;
  }

  /////////////////////////////////////////////////////////
  /// SAVE LOCK
  /////////////////////////////////////////////////////////

  setState(() {
    _isSaving = true;
  });

  try {
    /////////////////////////////////////////////////////////
    /// CONFIRM THROUGH SERVICE
    ///
    /// IMPORTANT:
    /// This saves:
    /// confirmedBy
    /// confirmedAt
    /// status = confirmed
    /////////////////////////////////////////////////////////

    await AdminOrderService.instance
        .confirmPackingItem(
      orderId: widget.orderId,
      itemIndex: index,
    );

    if (!mounted) return;

    /////////////////////////////////////////////////////////
    /// LOCAL STATUS
    /////////////////////////////////////////////////////////

    setState(() {
      item["packingStatus"] =
          "confirmed";

      // Keep local confirmation
      // information visible immediately.
      //
      // The actual confirmedBy / confirmedAt
      // values are saved by Firestore service.
    });

    _showSuccess(
      "Item confirmed successfully.",
    );

    // Keep the current swipe position; the local status is already updated.

  } catch (e) {
    if (!mounted) return;

    _showError(
      "Failed to confirm item: $e",
    );
  } finally {
    if (!mounted) return;

    setState(() {
      _isSaving = false;
    });
  }
}

  ///////////////////////////////////////////////////////////
  /// SAVE CODE
  ///////////////////////////////////////////////////////////

  Future<void> _saveProductCode(
    int index,
    String value,
  ) async {
    try {
      await AdminOrderService.instance
          .updatePackingItemDetails(
        orderId: widget.orderId,
        itemIndex: index,
        productCode: value,
      );
    } catch (e) {
      _showError(
        "Failed to save product code: $e",
      );
    }
  }

  ///////////////////////////////////////////////////////////
  /// SAVE VARIANT
  ///////////////////////////////////////////////////////////

  Future<void> _saveVariant(
    int index,
    String value,
  ) async {
    try {
      await AdminOrderService.instance
          .updatePackingItemDetails(
        orderId: widget.orderId,
        itemIndex: index,
        variant: value,
      );
    } catch (e) {
      _showError(
        "Failed to save variant: $e",
      );
    }
  }

  ///////////////////////////////////////////////////////////
  /// SAVE NOTE
  ///////////////////////////////////////////////////////////

  Future<void> _saveNote(
    int index,
    String value,
  ) async {
    try {
      await AdminOrderService.instance
          .updatePackingItemDetails(
        orderId: widget.orderId,
        itemIndex: index,
        adminNote: value,
      );
    } catch (e) {
      _showError(
        "Failed to save admin note: $e",
      );
    }
  }

  ///////////////////////////////////////////////////////////
  /// VARIANT TEXT
  ///////////////////////////////////////////////////////////

  String _getVariant(Map<String, dynamic> item) {
    final candidates = [
      item['packingVariant'],
      item['variationLabel'],
      item['variant'],
      item['variation'],
    ];

    dynamic source;
    for (final candidate in candidates) {
      if (candidate != null &&
          candidate.toString().trim().isNotEmpty) {
        source = candidate;
        break;
      }
    }

    if (source == null) return 'No variant';

    String? color;
    String? size;

    void readPair(String key, dynamic value) {
      final normalizedKey = key
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z]'), '');
      final text = value?.toString().trim() ?? '';
      if (text.isEmpty || text.toLowerCase() == 'null') return;

      if (['color', 'colour', 'variantcolor'].contains(normalizedKey)) {
        color = text;
      } else if (['size', 'variantsize'].contains(normalizedKey)) {
        size = text;
      }
    }

    if (source is Map) {
      source.forEach((key, value) => readPair(key.toString(), value));
    } else {
      final raw = source.toString().trim();
      // Older packing records stored a serialized map-like string:
      // "quantity: 7 / color: White / size: XL / initialQuantity: 12".
      final parts = raw.split(RegExp(r'\s*(?:/|\||,)\s*'));
      var foundStructuredValue = false;
      for (final part in parts) {
        final separator = part.indexOf(':');
        if (separator <= 0) continue;
        foundStructuredValue = true;
        readPair(
          part.substring(0, separator).trim(),
          part.substring(separator + 1).trim(),
        );
      }

      // Keep a genuine simple variant label, but never expose internal
      // inventory fields such as quantity or initialQuantity.
      if (!foundStructuredValue && raw.isNotEmpty) {
        return raw;
      }
    }

    final labels = <String>[];
    if (color != null) labels.add('Color: $color');
    if (size != null) labels.add('Size: $size');

    return labels.isEmpty ? 'No variant' : labels.join('  •  ');
  }

  ///////////////////////////////////////////////////////////
  /// IMAGES
  ///////////////////////////////////////////////////////////

  List<String> _getImages(
    Map<String, dynamic> item,
  ) {
    final imagesRaw =
        item["images"];

    final images =
        <String>[];

    /////////////////////////////////////////////////////////
    /// MULTIPLE IMAGES
    /////////////////////////////////////////////////////////

    if (imagesRaw is List) {
      for (
        final image
        in imagesRaw
      ) {
        final url =
            image
                .toString()
                .trim();

        if (url.isNotEmpty) {
          images.add(url);
        }
      }
    }

    /////////////////////////////////////////////////////////
    /// SINGLE IMAGE FALLBACK
    /////////////////////////////////////////////////////////

    final singleImage =
        (item["image"] ?? "")
            .toString()
            .trim();

    if (
      images.isEmpty &&
      singleImage.isNotEmpty
    ) {
      images.add(
        singleImage,
      );
    }

    return images;
  }

  ///////////////////////////////////////////////////////////
  /// PRODUCT IMAGE
  ///////////////////////////////////////////////////////////

  Widget _buildProductImage(
    Map<String, dynamic> item,
    int index,
  ) {
    final images =
        _getImages(item);

    /////////////////////////////////////////////////////////
    /// NO IMAGE
    /////////////////////////////////////////////////////////

    if (images.isEmpty) {
      return Container(
        height: 158,
        width: double.infinity,
        decoration:
            BoxDecoration(
          color:
              const Color(
            0xffF5F2F3,
          ),
          borderRadius:
              BorderRadius.circular(
            20,
          ),
        ),
        child:
            const Center(
          child: Icon(
            Icons
                .image_not_supported_outlined,
            size: 50,
            color: Colors.grey,
          ),
        ),
      );
    }

    /////////////////////////////////////////////////////////
    /// CONTROLLER
    /////////////////////////////////////////////////////////

    final controller =
        _imageControllers
            .putIfAbsent(
      index,
      () => PageController(),
    );

    final currentIndex =
        _currentImageIndex[
                index] ??
            0;

    /////////////////////////////////////////////////////////
    /// IMAGE VIEW
    /////////////////////////////////////////////////////////

    return Column(
      children: [
        Stack(
          children: [
            ClipRRect(
              borderRadius:
                  BorderRadius.circular(
                20,
              ),
              child: SizedBox(
                height: 158,
                width:
                    double.infinity,
                child:
                    PageView.builder(
                  controller:
                      controller,
                  itemCount:
                      images.length,
                  onPageChanged:
                      (page) {
                    if (!mounted) {
                      return;
                    }

                    setState(() {
                      _currentImageIndex[
                              index] =
                          page;
                    });
                  },
                  itemBuilder:
                      (
                    context,
                    imageIndex,
                  ) {
                    return GestureDetector(
                      onTap: () {
                        _showFullImage(
                          images,
                          imageIndex,
                        );
                      },
                      child:
                          Image.network(
                        images[
                            imageIndex],
                        fit:
                            BoxFit.cover,
                        width:
                            double.infinity,
                        errorBuilder:
                            (
                          _,
                          __,
                          ___,
                        ) {
                          return Container(
                            color:
                                const Color(
                              0xffF5F2F3,
                            ),
                            child:
                                const Center(
                              child:
                                  Icon(
                                Icons
                                    .broken_image_outlined,
                                size:
                                    50,
                                color:
                                    Colors.grey,
                              ),
                            ),
                          );
                        },
                        loadingBuilder:
                            (
                          context,
                          child,
                          progress,
                        ) {
                          if (progress ==
                              null) {
                            return child;
                          }

                          return Container(
                            color:
                                const Color(
                              0xffF5F2F3,
                            ),
                            child:
                                const Center(
                              child:
                                  CircularProgressIndicator(),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ),

            ///////////////////////////////////////////////////
            /// IMAGE COUNTER
            ///////////////////////////////////////////////////

            Positioned(
              top: 12,
              right: 12,
              child:
                  Container(
                padding:
                    const EdgeInsets
                        .symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration:
                    BoxDecoration(
                  color:
                      Colors.black
                          .withOpacity(
                    .68,
                  ),
                  borderRadius:
                      BorderRadius.circular(
                    20,
                  ),
                ),
                child:
                    Text(
                  "${currentIndex + 1} / ${images.length}",
                  style:
                      const TextStyle(
                    color:
                        Colors.white,
                    fontSize:
                        11,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),
              ),
            ),

            ///////////////////////////////////////////////////
            /// PREVIOUS
            ///////////////////////////////////////////////////

            if (
              images.length > 1 &&
              currentIndex > 0
            )
              Positioned(
                left: 10,
                top: 0,
                bottom: 0,
                child:
                    Center(
                  child:
                      _imageArrow(
                    icon: Icons
                        .chevron_left_rounded,
                    onTap: () {
                      controller
                          .previousPage(
                        duration:
                            const Duration(
                          milliseconds:
                              220,
                        ),
                        curve:
                            Curves.easeOut,
                      );
                    },
                  ),
                ),
              ),

            ///////////////////////////////////////////////////
            /// NEXT
            ///////////////////////////////////////////////////

            if (
              images.length > 1 &&
              currentIndex <
                  images.length - 1
            )
              Positioned(
                right: 10,
                top: 0,
                bottom: 0,
                child:
                    Center(
                  child:
                      _imageArrow(
                    icon: Icons
                        .chevron_right_rounded,
                    onTap: () {
                      controller
                          .nextPage(
                        duration:
                            const Duration(
                          milliseconds:
                              220,
                        ),
                        curve:
                            Curves.easeOut,
                      );
                    },
                  ),
                ),
              ),
          ],
        ),

        ///////////////////////////////////////////////////////
        /// DOTS
        ///////////////////////////////////////////////////////

        if (images.length > 1)
          Padding(
            padding:
                const EdgeInsets.only(
              top: 10,
            ),
            child:
                Row(
              mainAxisAlignment:
                  MainAxisAlignment
                      .center,
              children:
                  List.generate(
                images.length,
                (dotIndex) {
                  final selected =
                      dotIndex ==
                          currentIndex;

                  return AnimatedContainer(
                    duration:
                        const Duration(
                      milliseconds:
                          180,
                    ),
                    margin:
                        const EdgeInsets
                            .symmetric(
                      horizontal: 3,
                    ),
                    width:
                        selected
                            ? 18
                            : 6,
                    height: 6,
                    decoration:
                        BoxDecoration(
                      color: selected
                          ? Colors.black
                          : Colors
                              .grey
                              .shade300,
                      borderRadius:
                          BorderRadius
                              .circular(
                        10,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  ///////////////////////////////////////////////////////////
  /// IMAGE ARROW
  ///////////////////////////////////////////////////////////

  Widget _imageArrow({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color:
          Colors.black.withOpacity(
        .55,
      ),
      shape:
          const CircleBorder(),
      child:
          InkWell(
        customBorder:
            const CircleBorder(),
        onTap:
            onTap,
        child:
            Padding(
          padding:
              const EdgeInsets.all(
            6,
          ),
          child:
              Icon(
            icon,
            color:
                Colors.white,
            size: 25,
          ),
        ),
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// FULL IMAGE DIALOG
  ///////////////////////////////////////////////////////////

  void _showFullImage(
    List<String> images,
    int initialIndex,
  ) {
    showDialog(
      context: context,
      barrierColor:
          Colors.black.withOpacity(
        .88,
      ),
      builder: (_) {
        return Dialog(
          backgroundColor:
              Colors.transparent,
          insetPadding:
              const EdgeInsets.all(
            14,
          ),
          child:
              Stack(
            children: [
              ClipRRect(
                borderRadius:
                    BorderRadius.circular(
                  20,
                ),
                child:
                    InteractiveViewer(
                  child:
                      Image.network(
                    images[
                        initialIndex],
                    fit:
                        BoxFit.contain,
                    errorBuilder:
                        (
                      _,
                      __,
                      ___,
                    ) {
                      return Container(
                        height:
                            400,
                        color:
                            Colors.white,
                        child:
                            const Center(
                          child:
                              Icon(
                            Icons
                                .broken_image_outlined,
                            size: 50,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              Positioned(
                top: 10,
                right: 10,
                child:
                    Material(
                  color:
                      Colors.black
                          .withOpacity(
                    .55,
                  ),
                  shape:
                      const CircleBorder(),
                  child:
                      IconButton(
                    onPressed: () {
                      Navigator.pop(
                        context,
                      );
                    },
                    icon:
                        const Icon(
                      Icons
                          .close_rounded,
                      color:
                          Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  ///////////////////////////////////////////////////////////
  /// EDITABLE FIELD
  ///////////////////////////////////////////////////////////

  Widget _editableField({
    required TextEditingController
        controller,
    required String label,
    required IconData icon,
    required ValueChanged<String>
        onChanged,
    int maxLines = 1,
    TextInputType? keyboardType,
    VoidCallback? onEditingComplete,
  }) {
    return TextField(
      controller:
          controller,
      maxLines:
          maxLines,
      keyboardType:
          keyboardType,
      onChanged:
          onChanged,
      onEditingComplete:
          onEditingComplete,
      textInputAction:
          maxLines > 1
              ? TextInputAction
                  .newline
              : TextInputAction
                  .done,
      decoration:
          InputDecoration(
        prefixIcon:
            Icon(
          icon,
          color:
              const Color(
            0xff6A5962,
          ),
        ),
        labelText:
            label,
        labelStyle:
            const TextStyle(
          fontSize: 12,
          fontWeight:
              FontWeight.w600,
        ),
        filled:
            true,
        fillColor:
            const Color(
          0xffF7F4F5,
        ),
        contentPadding:
            const EdgeInsets
                .symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(
            14,
          ),
          borderSide:
              BorderSide.none,
        ),
        enabledBorder:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(
            14,
          ),
          borderSide:
              const BorderSide(
            color:
                Color(
              0xffECE3E7,
            ),
          ),
        ),
        focusedBorder:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(
            14,
          ),
          borderSide:
              const BorderSide(
            color:
                Colors.black,
            width: 1.1,
          ),
        ),
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// INFO ROW
  ///////////////////////////////////////////////////////////

  Widget _infoRow(
    IconData icon,
    String title,
    String value,
  ) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment
              .start,
      children: [
        Icon(
          icon,
          size: 18,
          color:
              const Color(
            0xff76656D,
          ),
        ),
        const SizedBox(
          width: 8,
        ),
        Text(
          "$title: ",
          style:
              const TextStyle(
            fontSize: 12,
            fontWeight:
                FontWeight.w800,
          ),
        ),
        Expanded(
          child:
              Text(
            value,
            style:
                const TextStyle(
              fontSize: 12,
              color:
                  Color(
                0xff76656D,
              ),
            ),
          ),
        ),
      ],
    );
  }

  ///////////////////////////////////////////////////////////
  /// ORDERED QUANTITY
  ///////////////////////////////////////////////////////////

  Widget _buildOrderedQuantity({
    required Map<String, dynamic>
        item,
  }) {
    final quantity =
        _orderedQuantity(item);

    return _staticQuantityCard(
      icon:
          Icons.shopping_cart_outlined,
      title:
          "Ordered Quantity",
      value:
          quantity,
      color:
          const Color(
        0xffF3F0F2,
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// RECEIVED QUANTITY
  ///////////////////////////////////////////////////////////

  Widget _buildReceivedQuantityEditor({
    required int index,
    required Map<String, dynamic>
        item,
  }) {
    final received =
        _receivedQuantity(item);

    final ordered =
        _orderedQuantity(item);

    final maxReceived = ordered;

    return _counterCard(
      icon:
          Icons.inventory_2_outlined,
      title:
          "Received Quantity",
      value:
          received,
      color:
          const Color(
        0xffEEF8F1,
      ),
      iconColor:
          Colors.green.shade700,
      onMinus:
          received > 0
              ? () =>
                  _saveReceivedQuantity(
                    index,
                    received - 1,
                  )
              : null,
      onPlus:
          received < maxReceived
              ? () =>
                  _saveReceivedQuantity(
                    index,
                    received + 1,
                  )
              : null,
    );
  }

  ///////////////////////////////////////////////////////////
  /// MISSING QUANTITY
  ///////////////////////////////////////////////////////////

  Widget _buildMissingQuantityDisplay({
    required int index,
    required Map<String, dynamic> item,
  }) {
    final missing = _missingQuantity(item);

    return _staticQuantityCard(
      icon: Icons.warning_amber_outlined,
      title: "Missing (Auto)",
      value: missing,
      color: const Color(0xfffff8e1),
    );
  }

  ///////////////////////////////////////////////////////////
  /// STATIC QUANTITY CARD
  ///////////////////////////////////////////////////////////

  Widget _staticQuantityCard({
    required IconData icon,
    required String title,
    required int value,
    required Color color,
  }) {
    return Container(
      padding:
          const EdgeInsets.all(
        13,
      ),
      decoration:
          BoxDecoration(
        color: color,
        borderRadius:
            BorderRadius.circular(
          14,
        ),
      ),
      child:
          Row(
        children: [
          Icon(
            icon,
            color:
                const Color(
              0xff4E4348,
            ),
          ),
          const SizedBox(
            width: 10,
          ),
          Expanded(
            child:
                Text(
              title,
              style:
                  const TextStyle(
                fontSize: 12,
                fontWeight:
                    FontWeight.w800,
              ),
            ),
          ),
          Text(
            "$value",
            style:
                const TextStyle(
              fontSize: 17,
              fontWeight:
                  FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// COUNTER CARD
  ///////////////////////////////////////////////////////////

  Widget _counterCard({
    required IconData icon,
    required String title,
    required int value,
    required Color color,
    Color? iconColor,
    required VoidCallback? onMinus,
    required VoidCallback? onPlus,
  }) {
    return Container(
      padding:
          const EdgeInsets.all(
        13,
      ),
      decoration:
          BoxDecoration(
        color: color,
        borderRadius:
            BorderRadius.circular(
          14,
        ),
      ),
      child:
          Row(
        children: [
          Icon(
            icon,
            color:
                iconColor ??
                    const Color(
                  0xff4E4348,
                ),
          ),
          const SizedBox(
            width: 10,
          ),
          Expanded(
            child:
                Text(
              title,
              style:
                  const TextStyle(
                fontSize: 12,
                fontWeight:
                    FontWeight.w800,
              ),
            ),
          ),

          ///////////////////////////////////////////////////
          /// MINUS
          ///////////////////////////////////////////////////

          IconButton(
            visualDensity:
                VisualDensity
                    .compact,
            onPressed:
                onMinus,
            icon:
                const Icon(
              Icons
                  .remove_circle_outline,
            ),
          ),

          ///////////////////////////////////////////////////
          /// VALUE
          ///////////////////////////////////////////////////

          Text(
            "$value",
            style:
                const TextStyle(
              fontSize: 17,
              fontWeight:
                  FontWeight.w900,
            ),
          ),

          ///////////////////////////////////////////////////
          /// PLUS
          ///////////////////////////////////////////////////

          IconButton(
            visualDensity:
                VisualDensity
                    .compact,
            onPressed:
                onPlus,
            icon:
                const Icon(
              Icons
                  .add_circle_outline,
            ),
          ),
        ],
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// CONFIRMATION META
  ///////////////////////////////////////////////////////////

  ///////////////////////////////////////////////////////////
/// CONFIRMATION + UPDATE META
///////////////////////////////////////////////////////////

Widget _buildConfirmationInfo(
  Map<String, dynamic> item,
) {
  final confirmed =
      _isItemConfirmed(item);

  /////////////////////////////////////////////////////////
  /// CONFIRMED DATA
  /////////////////////////////////////////////////////////

  final confirmedById =
    (item["confirmedBy"] ?? "")
        .toString()
        .trim();

  final confirmedAt =
      item["confirmedAt"];

  /////////////////////////////////////////////////////////
  /// UPDATED DATA
  /////////////////////////////////////////////////////////

 final updatedById =
    (item["updatedBy"] ?? "")
        .toString()
        .trim();

  final updatedAt =
      item["updatedAt"];

  /////////////////////////////////////////////////////////
  /// NOTHING YET
  /////////////////////////////////////////////////////////

  if (!confirmed &&
    updatedById.isEmpty &&
    updatedAt == null) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xffF7F4F5),
        borderRadius:
            BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xffECE3E7),
        ),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.pending_actions,
            size: 18,
            color: Color(0xff76656D),
          ),
          SizedBox(width: 9),
          Expanded(
            child: Text(
              "Not confirmed yet",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xff76656D),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /////////////////////////////////////////////////////////
  /// CARD
  /////////////////////////////////////////////////////////

  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: confirmed
          ? const Color(0xffF0F9F2)
          : const Color(0xffF7F4F5),
      borderRadius:
          BorderRadius.circular(14),
      border: Border.all(
        color: confirmed
            ? Colors.green.shade200
            : const Color(0xffECE3E7),
      ),
    ),
    child: Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [

        ///////////////////////////////////////////////////
        /// STATUS
        ///////////////////////////////////////////////////

        Row(
          children: [
            Icon(
              confirmed
                  ? Icons.check_circle_rounded
                  : Icons.pending_actions,
              size: 19,
              color: confirmed
                  ? Colors.green.shade700
                  : const Color(0xff76656D),
            ),

            const SizedBox(width: 8),

            Expanded(
              child: Text(
                confirmed
                    ? "Confirmed"
                    : "Pending Confirmation",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: confirmed
                      ? const Color(0xff256B36)
                      : const Color(0xff76656D),
                ),
              ),
            ),
          ],
        ),

        ///////////////////////////////////////////////////
        /// CONFIRMED BY
        ///////////////////////////////////////////////////

        if (confirmedById.isNotEmpty) ...[
  const SizedBox(height: 10),

  FutureBuilder<String>(
    future: _getAdminName(confirmedById),
    builder: (
      context,
      snapshot,
    ) {
      return _infoRow(
        Icons.person_outline,
        "Confirmed By",
        snapshot.data ?? "Loading...",
      );
    },
  ),
],

        ///////////////////////////////////////////////////
        /// CONFIRMED AT
        ///////////////////////////////////////////////////

        if (confirmedAt != null) ...[
          const SizedBox(height: 8),

          _infoRow(
            Icons.schedule_outlined,
            "Confirmed At",
            _formatDateTime(
              confirmedAt,
            ),
          ),
        ],

        ///////////////////////////////////////////////////
        /// DIVIDER
        ///////////////////////////////////////////////////

        if (updatedById.isNotEmpty ||
    updatedAt != null) ...[
          const SizedBox(height: 12),

          Divider(
            height: 1,
            color: confirmed
                ? Colors.green.shade200
                : const Color(0xffE5DDE1),
          ),

          const SizedBox(height: 12),
        ],

        ///////////////////////////////////////////////////
        /// LAST UPDATED
        ///////////////////////////////////////////////////
if (updatedById.isNotEmpty) ...[
  FutureBuilder<String>(
    future: _getAdminName(updatedById),
    builder: (
      context,
      snapshot,
    ) {
      return _infoRow(
        Icons.edit_outlined,
        "Last Updated By",
        snapshot.data ?? "Loading...",
      );
    },
  ),
],

        ///////////////////////////////////////////////////
        /// LAST UPDATED AT
        ///////////////////////////////////////////////////

        if (updatedAt != null) ...[
          const SizedBox(height: 8),

          _infoRow(
            Icons.update_outlined,
            "Last Updated At",
            _formatDateTime(
              updatedAt,
            ),
          ),
        ],
      ],
    ),
  );
}

  ///////////////////////////////////////////////////////////
  /// FORMAT DATE
  ///////////////////////////////////////////////////////////

  ///////////////////////////////////////////////////////////
/// FORMAT DATE TIME
///////////////////////////////////////////////////////////

String _formatDateTime(
  dynamic value,
) {
  if (value == null) {
    return "N/A";
  }

  try {
    DateTime? date;

    /////////////////////////////////////////////////////////
    /// FIRESTORE TIMESTAMP
    /////////////////////////////////////////////////////////

    if (value is Timestamp) {
      date = value.toDate();
    }

    /////////////////////////////////////////////////////////
    /// DATETIME
    /////////////////////////////////////////////////////////

    else if (value is DateTime) {
      date = value;
    }

    /////////////////////////////////////////////////////////
    /// STRING
    /////////////////////////////////////////////////////////

    else if (value is String) {
      date = DateTime.tryParse(value);
    }

    /////////////////////////////////////////////////////////
    /// FORMAT
    /////////////////////////////////////////////////////////

    if (date != null) {
      return _formatDate(date);
    }
  } catch (_) {}

  return "N/A";
}

  String _formatDate(
    DateTime date,
  ) {
    final day =
        date.day
            .toString()
            .padLeft(2, '0');

    final month =
        date.month
            .toString()
            .padLeft(2, '0');

    final year =
        date.year
            .toString();

    final hour =
        date.hour
            .toString()
            .padLeft(2, '0');

    final minute =
        date.minute
            .toString()
            .padLeft(2, '0');

    return "$day/$month/$year $hour:$minute";
  }

  ///////////////////////////////////////////////////////////
  /// ITEM CARD
  ///////////////////////////////////////////////////////////

  Widget _buildItemCard(
    Map<String, dynamic> item,
    int index,
  ) {
    final productName =
        (item["productName"] ??
                "Product")
            .toString();

    final productCode =
        (item["productCode"] ??
                "N/A")
            .toString();

    final variant =
        _getVariant(item);

    final complete =
        _isItemComplete(item);

    final confirmed =
        _isItemConfirmed(item);

    final codeController =
        _codeController(
      index,
      productCode,
    );

    final variantController =
        _variantController(
      index,
      variant,
    );

    return Container(
      margin:
          const EdgeInsets.only(
        bottom: 8,
      ),
      padding:
          const EdgeInsets.all(
        10,
      ),
      decoration:
          BoxDecoration(
        color:
            Colors.white,
        borderRadius:
            BorderRadius.circular(
          22,
        ),
        border:
            Border.all(
          color:
              const Color(
            0xffEEE7EA,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color:
                Colors.black
                    .withOpacity(
              .045,
            ),
            blurRadius: 18,
            offset:
                const Offset(
              0,
              7,
            ),
          ),
        ],
      ),
      child:
          Column(
        crossAxisAlignment:
            CrossAxisAlignment
                .start,
        children: [

          ///////////////////////////////////////////////////
          /// IMAGE
          ///////////////////////////////////////////////////

          _buildProductImage(
            item,
            index,
          ),

          const SizedBox(
            height: 8,
          ),

          ///////////////////////////////////////////////////
          /// PRODUCT NAME
          ///////////////////////////////////////////////////

          Text(
            productName,
            style:
                const TextStyle(
              fontSize: 16,
              fontWeight:
                  FontWeight.w900,
              color:
                  Color(
                0xff241B2F,
              ),
            ),
          ),

          const SizedBox(height: 8),

          ///////////////////////////////////////////////////
          /// PRODUCT CODE
          ///////////////////////////////////////////////////

          _editableField(
            controller:
                codeController,
            label:
                "Product Code",
            icon:
                Icons.qr_code_2,
            onChanged:
                (_) {},
            onEditingComplete:
                () {
              _saveProductCode(
                index,
                codeController
                    .text,
              );

              FocusScope.of(
                context,
              ).unfocus();
            },
          ),

          const SizedBox(
            height: 8,
          ),

          ///////////////////////////////////////////////////
          /// VARIANT
          ///////////////////////////////////////////////////

          _editableField(
            controller:
                variantController,
            label:
                "Variant",
            icon:
                Icons.tune,
            onChanged:
                (_) {},
            onEditingComplete:
                () {
              _saveVariant(
                index,
                variantController
                    .text,
              );

              FocusScope.of(
                context,
              ).unfocus();
            },
          ),

          const SizedBox(
            height: 8,
          ),

          ///////////////////////////////////////////////////
          /// ORDERED
          ///////////////////////////////////////////////////

          _buildOrderedQuantity(
            item: item,
          ),

          const SizedBox(
            height: 8,
          ),

          ///////////////////////////////////////////////////
          /// RECEIVED
          ///////////////////////////////////////////////////

          _buildReceivedQuantityEditor(
            index: index,
            item: item,
          ),

          const SizedBox(
            height: 8,
          ),

          ///////////////////////////////////////////////////
          /// MISSING
          ///////////////////////////////////////////////////

          _buildMissingQuantityDisplay(
            index: index,
            item: item,
          ),

          const SizedBox(
            height: 8,
          ),


          ///////////////////////////////////////////////////
          /// CONFIRM BUTTON
          ///////////////////////////////////////////////////

          SizedBox(
            width:
                double.infinity,
            child:
                ElevatedButton.icon(
              onPressed:
                  complete &&
                          !confirmed &&
                          !_isSaving
                      ? () =>
                          _confirmItem(
                            index,
                          )
                      : null,

              icon:
                  _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 10,
                          child:
                              CircularProgressIndicator(
                            strokeWidth:
                                2,
                            color:
                                Colors.white,
                          ),
                        )
                      : Icon(
                          confirmed
                              ? Icons
                                  .check_circle_rounded
                              : complete
                                  ? Icons
                                      .check_circle_outline
                                  : Icons
                                      .lock_outline_rounded,
                        ),

              label:
                  Text(
                _isSaving
                    ? "Saving..."
                    : confirmed
                        ? "Confirmed"
                        : complete
                            ? "Confirm item"
                            : "Update received quantity",
              ),

              style:
                  ElevatedButton
                      .styleFrom(
                elevation: 0,

                backgroundColor:
                    confirmed
                        ? Colors
                            .green
                            .shade100
                        : complete
                            ? const Color(
                                0xff241B2F,
                              )
                            : const Color(
                                0xffE9E5E7,
                              ),

                foregroundColor:
                    confirmed
                        ? Colors
                            .green
                            .shade800
                        : complete
                            ? Colors.white
                            : const Color(
                                0xff8A7C82,
                              ),

                disabledBackgroundColor:
                    confirmed
                        ? Colors
                            .green
                            .shade100
                        : const Color(
                            0xffE9E5E7,
                          ),

                disabledForegroundColor:
                    confirmed
                        ? Colors
                            .green
                            .shade800
                        : const Color(
                            0xff8A7C82,
                          ),

                padding:
                    const EdgeInsets
                        .symmetric(
                  vertical: 15,
                ),

                shape:
                    RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius
                          .circular(
                    14,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// PACKING PROGRESS
  ///////////////////////////////////////////////////////////

  ///////////////////////////////////////////////////////////
  /// SUMMARY
  ///////////////////////////////////////////////////////////

  Widget _buildSummary() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xff241B2F),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          _summaryItem('Lines', '$_totalProductLines'),
          _summaryItem('Ordered', '$_totalItems'),
          _summaryItem('Received', '$_receivedItems'),
          _summaryItem('Missing', '$_missingItems'),
          _summaryItem('Done', '$_confirmedCount'),
        ],
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// SUMMARY ITEM
  ///////////////////////////////////////////////////////////

  Widget _summaryItem(
    String title,
    String value,
  ) {
    return Expanded(
      child:
          Column(
        children: [
          Text(
            value,
            style:
                const TextStyle(
              color:
                  Colors.white,
              fontSize: 16,
              fontWeight:
                  FontWeight.w900,
            ),
          ),

          const SizedBox(
            height: 4,
          ),

          Text(
            title,
            style:
                const TextStyle(
              color:
                  Colors.white70,
              fontSize: 9,
              fontWeight:
                  FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// BUILD
  ///////////////////////////////////////////////////////////

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF7F5F6),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xff241B2F),
        title: const Text(
          'Packing',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading ? null : _loadItems,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? _buildEmptyState()
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: const Color(0xffEEE7EA)),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.inventory_2_outlined,
                              color: Color(0xffE91E63),
                              size: 21,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'PACKING ORDER',
                                    style: TextStyle(
                                      fontSize: 9,
                                      letterSpacing: 1,
                                      color: Color(0xff8A7881),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.orderId,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xff241B2F),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xffFFF0F5),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${_currentProductIndex + 1}/${_items.length}',
                                style: const TextStyle(
                                  color: Color(0xffE91E63),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: _buildSummary(),
                    ),
                    Expanded(
                      child: PageView.builder(
                        controller: _productPageController,
                        itemCount: _items.length,
                        onPageChanged: (index) {
                          if (!mounted) return;
                          setState(() => _currentProductIndex = index);
                        },
                        itemBuilder: (context, index) {
                          return SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                            child: _buildItemCard(_items[index], index),
                          );
                        },
                      ),
                    ),
                  ],
                ),
      bottomNavigationBar: _isLoading || _items.isEmpty
          ? null
          : SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: Color(0xffEEE7EA)),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isGeneratingPdf) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _pdfProgressLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xff76656D),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            '${(_pdfProgress * 100).round()}%',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xffE91E63),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: LinearProgressIndicator(
                          value: _pdfProgress,
                          minHeight: 5,
                          backgroundColor: const Color(0xffF3E8ED),
                          valueColor: const AlwaysStoppedAnimation(
                            Color(0xffE91E63),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _currentProductIndex > 0
                                ? () => _productPageController.previousPage(
                                      duration: const Duration(milliseconds: 240),
                                      curve: Curves.easeOut,
                                    )
                                : null,
                            icon: const Icon(Icons.chevron_left_rounded),
                            label: const Text('Previous'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xff241B2F),
                              side: const BorderSide(color: Color(0xffE9E1E5)),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _currentProductIndex < _items.length - 1
                                ? () => _productPageController.nextPage(
                                      duration: const Duration(milliseconds: 240),
                                      curve: Curves.easeOut,
                                    )
                                : null,
                            icon: const Icon(Icons.chevron_right_rounded),
                            label: const Text('Next item'),
                            style: ElevatedButton.styleFrom(
                              elevation: 0,
                              backgroundColor: const Color(0xff241B2F),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (_generatedPdfBytes == null)
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _isGeneratingPdf ? null : _generatePackingPdf,
                              icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                              label: const Text('Generate PDF'),
                              style: ElevatedButton.styleFrom(
                                elevation: 0,
                                backgroundColor: const Color(0xffE91E63),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          )
                        else ...[
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _openGeneratedPdf,
                              icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                              label: const Text('Open PDF'),
                              style: ElevatedButton.styleFrom(
                                elevation: 0,
                                backgroundColor: const Color(0xffE91E63),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            tooltip: 'Share PDF',
                            onPressed: _shareGeneratedPdf,
                            icon: const Icon(Icons.share_rounded),
                            style: IconButton.styleFrom(
                              foregroundColor: const Color(0xffE91E63),
                              backgroundColor: const Color(0xffFFF0F5),
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isSaving ? null : _sendFullPackingReport,
                            icon: _isSaving
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.send_rounded, size: 17),
                            label: Text(_isSaving ? 'Sending' : 'Send report'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xff241B2F),
                              side: const BorderSide(color: Color(0xffDDD4D9)),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// EMPTY
  ///////////////////////////////////////////////////////////

  Widget _buildEmptyState() {
    return Center(
      child:
          Padding(
        padding:
            const EdgeInsets.all(
          30,
        ),
        child:
            Column(
          mainAxisAlignment:
              MainAxisAlignment
                  .center,
          children: [
            Container(
              width: 75,
              height: 75,
              decoration:
                  BoxDecoration(
                color:
                    const Color(
                  0xffF0EAED,
                ),
                borderRadius:
                    BorderRadius.circular(
                  22,
                ),
              ),
              child:
                  const Icon(
                Icons
                    .inventory_2_outlined,
                size: 36,
                color:
                    Color(
                  0xff75656D,
                ),
              ),
            ),

            const SizedBox(
              height: 18,
            ),

            const Text(
              "No items found",
              style:
                  TextStyle(
                fontSize: 18,
                fontWeight:
                    FontWeight.w900,
              ),
            ),

            const SizedBox(
              height: 7,
            ),

            const Text(
              "This order does not contain any packing items.",
              textAlign:
                  TextAlign.center,
              style:
                  TextStyle(
                color:
                    Color(
                  0xff82727A,
                ),
                fontSize: 13,
              ),
            ),

            const SizedBox(
              height: 18,
            ),

            OutlinedButton.icon(
              onPressed:
                  _loadItems,
              icon:
                  const Icon(
                Icons
                    .refresh_rounded,
              ),
              label:
                  const Text(
                "Try Again",
              ),
            ),
          ],
        ),
      ),
    );
  }
}