import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../admin/orders/services/admin_order_service.dart';
class CustomerPackingReportScreen extends StatefulWidget {
  final String orderId;

  const CustomerPackingReportScreen({
    super.key,
    required this.orderId,
  });

  @override
  State<CustomerPackingReportScreen> createState() =>
      _CustomerPackingReportScreenState();
}

class _CustomerPackingReportScreenState
    extends State<CustomerPackingReportScreen> {
  ///////////////////////////////////////////////////////////
  /// STATE
  ///////////////////////////////////////////////////////////

  bool _isLoading = true;
  bool _isGeneratingPdf = false;
  double _pdfProgress = 0;
  String _pdfProgressLabel = 'Preparing report...';
  final PageController _productPageController = PageController();
  int _currentProductIndex = 0;
  Uint8List? _generatedPdfBytes;
  String? _generatedPdfFilename;
  Map<String, dynamic> _orderData = {};
  Map<String, dynamic> _chatData = {};

  String? _error;

  List<Map<String, dynamic>> _items = [];

  final TextEditingController _searchController =
      TextEditingController();

  String _searchQuery = '';

  ///////////////////////////////////////////////////////////
  /// INIT
  ///////////////////////////////////////////////////////////

  @override
  void initState() {
    super.initState();

    _searchController.addListener(() {
      if (!mounted) return;

      setState(() {
        _searchQuery = _searchController.text.trim().toLowerCase();
        _currentProductIndex = 0;
      });
      if (_productPageController.hasClients) {
        _productPageController.jumpToPage(0);
      }
    });

    _loadReport();
  }

  ///////////////////////////////////////////////////////////
  /// DISPOSE
  ///////////////////////////////////////////////////////////

  @override
  void dispose() {
    _searchController.dispose();
    _productPageController.dispose();
    super.dispose();
  }

  ///////////////////////////////////////////////////////////
  /// LOAD REPORT
  ///////////////////////////////////////////////////////////

  Future<void> _loadReport() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      /////////////////////////////////////////////////////////
      /// ORIGINAL ORDER ITEMS
      /////////////////////////////////////////////////////////

      final orderSnapshot = await FirebaseFirestore.instance
          .collection('orders')
          .doc(widget.orderId)
          .get();
      final chatSnapshot = await AdminOrderService.instance
          .getOrderChat(widget.orderId);
      final loadedOrderData = orderSnapshot.data() ?? <String, dynamic>{};
      final loadedChatData = chatSnapshot.data() ?? <String, dynamic>{};

      final originalItems =
          await AdminOrderService.instance
              .getOrderItems(widget.orderId);

      /////////////////////////////////////////////////////////
      /// SAVED PACKING DATA
      /////////////////////////////////////////////////////////

      final packingData =
          await AdminOrderService.instance
              .getPackingData(widget.orderId);

      final rawPackingItems =
          packingData["items"];

      final List<dynamic> savedPackingItems =
          rawPackingItems is List
              ? rawPackingItems
              : [];

      /////////////////////////////////////////////////////////
      /// MERGED ITEMS
      /////////////////////////////////////////////////////////

      final mergedItems =
          <Map<String, dynamic>>[];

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
        /// ORDERED
        ///////////////////////////////////////////////////////

        final ordered =
            _toInt(
          original["quantity"],
        );

        original["orderedQuantity"] =
            ordered;

        ///////////////////////////////////////////////////////
        /// DEFAULTS
        ///////////////////////////////////////////////////////

        int received = 0;
        int missing = 0;

        String packingStatus = "";

        ///////////////////////////////////////////////////////
        /// SAVED PACKING ITEM
        ///////////////////////////////////////////////////////

        if (index <
            savedPackingItems.length) {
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

            if (savedMap["productCode"] != null) {
              original["productCode"] =
                  savedMap["productCode"];
            }

            ///////////////////////////////////////////////////
            /// VARIANT
            ///////////////////////////////////////////////////

            if (savedMap["variant"] != null) {
              original["variationLabel"] =
                  savedMap["variant"];
            }

            ///////////////////////////////////////////////////
            /// OLD QUANTITY SUPPORT
            ///////////////////////////////////////////////////

            if (savedMap["quantity"] != null) {
              received =
                  _toInt(
                savedMap["quantity"],
              );
            }

            ///////////////////////////////////////////////////
            /// RECEIVED
            ///////////////////////////////////////////////////

            if (savedMap["receivedQuantity"] != null) {
              received =
                  _toInt(
                savedMap["receivedQuantity"],
              );
            }

            ///////////////////////////////////////////////////
            /// MISSING
            ///////////////////////////////////////////////////

            if (savedMap["missingQuantity"] != null) {
              missing =
                  _toInt(
                savedMap["missingQuantity"],
              );
            }

            ///////////////////////////////////////////////////
            /// NOTE
            ///////////////////////////////////////////////////

            if (savedMap["adminNote"] != null) {
              original["adminNote"] =
                  savedMap["adminNote"];
            }

            ///////////////////////////////////////////////////
            /// STATUS
            ///////////////////////////////////////////////////

            packingStatus =
                (
                  savedMap["status"] ??
                      savedMap["packingStatus"] ??
                      ""
                )
                    .toString()
                    .trim();

            ///////////////////////////////////////////////////
            /// CONFIRMED BY
            ///////////////////////////////////////////////////

            if (savedMap["confirmedBy"] != null) {
              original["confirmedBy"] =
                  savedMap["confirmedBy"];
            }

            ///////////////////////////////////////////////////
            /// CONFIRMED AT
            ///////////////////////////////////////////////////

            if (savedMap["confirmedAt"] != null) {
              original["confirmedAt"] =
                  savedMap["confirmedAt"];
            }

            ///////////////////////////////////////////////////
            /// UPDATED BY
            ///////////////////////////////////////////////////

            if (savedMap["updatedBy"] != null) {
              original["updatedBy"] =
                  savedMap["updatedBy"];
            }

            ///////////////////////////////////////////////////
            /// UPDATED AT
            ///////////////////////////////////////////////////

            if (savedMap["updatedAt"] != null) {
              original["updatedAt"] =
                  savedMap["updatedAt"];
            }
          }
        }

        ///////////////////////////////////////////////////////
        /// SANITIZE
        ///////////////////////////////////////////////////////

        if (received < 0) {
          received = 0;
        }

        if (missing < 0) {
          missing = 0;
        }

        if (received > ordered) {
          received = ordered;
        }

        if (missing > ordered) {
          missing = ordered;
        }

        ///////////////////////////////////////////////////////
        /// NEVER EXCEED ORDERED
        ///////////////////////////////////////////////////////

        if (received + missing > ordered) {
          missing =
              ordered - received;

          if (missing < 0) {
            missing = 0;
          }
        }

        ///////////////////////////////////////////////////////
        /// STORE
        ///////////////////////////////////////////////////////

        original["receivedQuantity"] =
            received;

        original["missingQuantity"] =
            missing;

        original["packingStatus"] =
            packingStatus;

        mergedItems.add(
          original,
        );
      }

      /////////////////////////////////////////////////////////
      /// SET STATE
      /////////////////////////////////////////////////////////

      if (!mounted) return;

      setState(() {
        _items = mergedItems;
        _currentProductIndex = 0;
        _orderData = loadedOrderData;
        _chatData = loadedChatData;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _error =
            "Failed to load packing report.";
      });
    }
  }


  double _moneyNumber(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(
          value?.toString().replaceAll(',', '').trim() ?? '',
        ) ??
        0;
  }

  String _money(dynamic value) => 'Rs. ${_moneyNumber(value).toStringAsFixed(2)}';

  double _unitPrice(Map<String, dynamic> item) {
    return _moneyNumber(
      item['priceAtTimeOfOrder'] ??
          item['unitPrice'] ??
          item['price'],
    );
  }

  double _lineTotal(Map<String, dynamic> item) {
    final savedTotal = item['totalPrice'];
    if (savedTotal != null) return _moneyNumber(savedTotal);
    return _unitPrice(item) * _orderedQuantity(item);
  }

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

  double get _itemsSubtotal =>
      _items.fold<double>(0, (sum, item) => sum + _lineTotal(item));

  Widget _buildBillingSummary() {
    final subtotal = _moneyNumber(_orderData['subtotal'] ?? _itemsSubtotal);
    final discount = _moneyNumber(_orderData['discount']);
    final gst = _moneyNumber(_orderData['gst']);
    final shipping = _moneyNumber(_orderData['shippingFee']);
    final packaging = _moneyNumber(_orderData['packagingCharges']);
    final total = _moneyNumber(
      _orderData['totalAmount'] ??
          (subtotal - discount + gst + shipping + packaging),
    );

    Widget row(String label, double value, {bool strong = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Text(label, style: TextStyle(
                color: const Color(0xff76656D),
                fontSize: 12,
                fontWeight: strong ? FontWeight.w900 : FontWeight.w600,
              )),
            ),
            Text(_money(value), style: TextStyle(
              color: const Color(0xff241B2F),
              fontSize: strong ? 15 : 12,
              fontWeight: strong ? FontWeight.w900 : FontWeight.w700,
            )),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xffECE3E7)),
        boxShadow: [BoxShadow(
          color: Colors.black.withOpacity(.035),
          blurRadius: 14,
          offset: const Offset(0, 5),
        )],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            Icon(Icons.receipt_long_rounded, color: Color(0xffE91E63), size: 19),
            SizedBox(width: 8),
            Text('ORDER BILLING SUMMARY', style: TextStyle(
              color: Color(0xff241B2F), fontSize: 12, fontWeight: FontWeight.w900,
              letterSpacing: .5,
            )),
          ]),
          const SizedBox(height: 12),
          row('Item subtotal', subtotal),
          row('Discount', -discount),
          row('GST', gst),
          row('Packaging charges', packaging),
          row('Shipping / delivery', shipping),
          const Divider(height: 18),
          row('Grand total', total, strong: true),
          const SizedBox(height: 7),
          Text(
            'Bill type: ${_pdfText(_orderData['billType'] ?? _orderData['billingType'], fallback: 'Not specified')}',
            style: const TextStyle(fontSize: 11, color: Color(0xff76656D), fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  double _pdfNumber(dynamic value) => _moneyNumber(value);
  String _pdfMoney(dynamic value) => _money(value);

  String _pdfDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<Uint8List?> _downloadPdfImage(String url) async {
    final normalizedUrl = url.trim();
    if (normalizedUrl.isEmpty) return null;
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
      final request = await client.getUrl(Uri.parse(normalizedUrl)).timeout(const Duration(seconds: 15));
      final response = await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      final bytes = await response.fold<List<int>>(<int>[], (buffer, chunk) { buffer.addAll(chunk); return buffer; }).timeout(const Duration(seconds: 20));
      return bytes.isEmpty ? null : Uint8List.fromList(bytes);
    } catch (e) {
      debugPrint('Packing PDF image download failed: $e');
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  void _updatePdfProgress(double value, String label) {
    if (!mounted) return;
    setState(() {
      _pdfProgress = value.clamp(0.0, 1.0).toDouble();
      _pdfProgressLabel = label;
    });
  }

  Future<void> _generatePackingPdf() async {
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('There are no packing items to export.')),
      );
      return;
    }
    if (_isGeneratingPdf) return;

    setState(() {
      _isGeneratingPdf = true;
      _generatedPdfBytes = null;
      _generatedPdfFilename = null;
      _pdfProgress = 0.02;
      _pdfProgressLabel = 'Preparing product details...';
    });

    try {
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
            _pdfDate(generatedAt),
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
                    _pdfSummaryCell('PRODUCT LINES', '${_items.length}'),
                    _pdfSummaryCell('TOTAL ORDERED QTY', '$_totalOrdered'),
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
                  _getProductName(item);
              final productCode =
                  _getProductCode(item);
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
                                if (_missingQuantity(item) > 0) ...[
                                  _pdfQuantityChip('Packed', _receivedQuantity(item), PdfColors.green100),
                                  _pdfQuantityChip('Missing', _missingQuantity(item), PdfColors.red100),
                                ],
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Packing PDF generated. Tap Open PDF to view it.')),
      );
    } catch (e, stackTrace) {
      debugPrint('Packing PDF generation failed: $e');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to generate packing PDF: $e')),
      );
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

  Future<void> _openGeneratedPdf() async {
    final bytes = _generatedPdfBytes;
    final filename = _generatedPdfFilename;
    if (bytes == null || filename == null) return;
    await Printing.layoutPdf(name: filename, onLayout: (_) async => bytes);
  }

  Future<void> _shareGeneratedPdf() async {
    final bytes = _generatedPdfBytes;
    final filename = _generatedPdfFilename;
    if (bytes == null || filename == null) return;
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }

  Widget _buildPdfActions() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xffEEE7EA))),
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
                  valueColor: const AlwaysStoppedAnimation(Color(0xffE91E63)),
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
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _currentProductIndex < _filteredItems.length - 1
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
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
              ],
            ),
          ],
        ),
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// INTEGER
  ///////////////////////////////////////////////////////////

  int _toInt(dynamic value) {
    return int.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  ///////////////////////////////////////////////////////////
  /// ORDERED
  ///////////////////////////////////////////////////////////

  int _orderedQuantity(
    Map<String, dynamic> item,
  ) {
    return _toInt(
      item["orderedQuantity"] ??
          item["quantity"],
    );
  }

  ///////////////////////////////////////////////////////////
  /// RECEIVED
  ///////////////////////////////////////////////////////////

  int _receivedQuantity(
    Map<String, dynamic> item,
  ) {
    return _toInt(
      item["receivedQuantity"],
    );
  }

  ///////////////////////////////////////////////////////////
  /// MISSING
  ///////////////////////////////////////////////////////////

  int _missingQuantity(
    Map<String, dynamic> item,
  ) {
    return _toInt(
      item["missingQuantity"],
    );
  }

  ///////////////////////////////////////////////////////////
  /// CONFIRMED
  ///////////////////////////////////////////////////////////

  bool _isConfirmed(
    Map<String, dynamic> item,
  ) {
    final status =
        (item["packingStatus"] ?? "")
            .toString()
            .trim()
            .toLowerCase();

    return status == "confirmed";
  }

  ///////////////////////////////////////////////////////////
  /// VARIANT
  ///////////////////////////////////////////////////////////

  String _getVariant(Map<String, dynamic> item) {
    // Only show Size and Color. Quantity / initial quantity and other
    // inventory fields are deliberately excluded from the customer report.
    final values = <String, String>{};

    void addValue(String key, dynamic value) {
      final normalizedKey = key.toLowerCase().replaceAll(
        RegExp(r'[^a-z]'),
        '',
      );
      if (normalizedKey != 'size' && normalizedKey != 'color' &&
          normalizedKey != 'colour') {
        return;
      }
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty && text.toLowerCase() != 'null') {
        values[normalizedKey == 'colour' ? 'Color' :
            normalizedKey[0].toUpperCase() + normalizedKey.substring(1)] = text;
      }
    }

    // Prefer structured variation data when available.
    final variation = item['variation'];
    if (variation is Map) {
      for (final entry in variation.entries) {
        addValue(entry.key.toString(), entry.value);
      }
    }

    final variantMap = item['variant'];
    if (variantMap is Map) {
      for (final entry in variantMap.entries) {
        addValue(entry.key.toString(), entry.value);
      }
    }

    // Also support saved labels such as "Size: M / Color: Black".
    final rawLabels = [
      item['packingVariant'],
      item['variationLabel'],
      if (item['variant'] is String) item['variant'],
    ];
    for (final raw in rawLabels) {
      final label = raw?.toString().trim() ?? '';
      if (label.isEmpty) continue;
      final matches = RegExp(
        r'(size|color|colour)\s*[:=]\s*([^,/|;]+)',
        caseSensitive: false,
      ).allMatches(label);
      for (final match in matches) {
        addValue(match.group(1) ?? '', match.group(2)?.trim());
      }
    }

    if (values.isEmpty) return 'No size or color specified';
    return [
      if (values['Size'] != null) 'Size: ${values['Size']}',
      if (values['Color'] != null) 'Color: ${values['Color']}',
    ].join('  •  ');
  }

  ///////////////////////////////////////////////////////////
  /// PRODUCT NAME
  ///////////////////////////////////////////////////////////

  String _getProductName(
    Map<String, dynamic> item,
  ) {
    final possibleNames = [
      item["productName"],
      item["name"],
      item["title"],
      item["productTitle"],
    ];

    for (final value in possibleNames) {
      final text =
          (value ?? "")
              .toString()
              .trim();

      if (text.isNotEmpty) {
        return text;
      }
    }

    return "Product";
  }

  ///////////////////////////////////////////////////////////
  /// PRODUCT CODE
  ///////////////////////////////////////////////////////////

  String _getProductCode(
    Map<String, dynamic> item,
  ) {
    final value =
        (item["productCode"] ?? "")
            .toString()
            .trim();

    return value.isEmpty
        ? "N/A"
        : value;
  }

  ///////////////////////////////////////////////////////////
  /// IMAGES
  ///////////////////////////////////////////////////////////

  ///////////////////////////////////////////////////////////
/// GET PRODUCT IMAGES
///////////////////////////////////////////////////////////

List<String> _getImages(
  Map<String, dynamic> item,
) {
  final List<String> images = [];

  /////////////////////////////////////////////////////////
  /// MULTIPLE IMAGES
  /////////////////////////////////////////////////////////

  final rawImages = item["images"];

  if (rawImages is List) {
    for (final image in rawImages) {
      final url =
          image.toString().trim();

      if (url.isNotEmpty &&
          !images.contains(url)) {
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

  if (singleImage.isNotEmpty &&
      !images.contains(singleImage)) {
    images.add(singleImage);
  }

  /////////////////////////////////////////////////////////
  /// IMAGE URL FALLBACKS
  /////////////////////////////////////////////////////////

  final imageUrl =
      (item["imageUrl"] ?? "")
          .toString()
          .trim();

  if (imageUrl.isNotEmpty &&
      !images.contains(imageUrl)) {
    images.add(imageUrl);
  }

  return images;
}

  ///////////////////////////////////////////////////////////
  /// FILTERED ITEMS
  ///////////////////////////////////////////////////////////

  List<Map<String, dynamic>>
      get _filteredItems {
    if (_searchQuery.isEmpty) {
      return _items;
    }

    return _items.where((item) {
      final name =
          _getProductName(item)
              .toLowerCase();

      final code =
          _getProductCode(item)
              .toLowerCase();

      final variant =
          _getVariant(item)
              .toLowerCase();

      return name.contains(_searchQuery) ||
          code.contains(_searchQuery) ||
          variant.contains(_searchQuery);
    }).toList();
  }

  ///////////////////////////////////////////////////////////
  /// TOTAL ORDERED
  ///////////////////////////////////////////////////////////

  int get _totalOrdered {
    return _items.fold<int>(
      0,
      (sum, item) =>
          sum +
          _orderedQuantity(item),
    );
  }

  ///////////////////////////////////////////////////////////
  /// TOTAL RECEIVED
  ///////////////////////////////////////////////////////////

  int get _totalReceived {
    return _items.fold<int>(
      0,
      (sum, item) =>
          sum +
          _receivedQuantity(item),
    );
  }

  ///////////////////////////////////////////////////////////
  /// TOTAL MISSING
  ///////////////////////////////////////////////////////////

  int get _totalMissing {
    return _items.fold<int>(
      0,
      (sum, item) =>
          sum +
          _missingQuantity(item),
    );
  }

  ///////////////////////////////////////////////////////////
  /// CONFIRMED
  ///////////////////////////////////////////////////////////

  int get _confirmedCount {
    return _items
        .where(
          _isConfirmed,
        )
        .length;
  }

  ///////////////////////////////////////////////////////////
  /// PENDING
  ///////////////////////////////////////////////////////////

  int get _pendingCount {
    return _items.length -
        _confirmedCount;
  }

  ///////////////////////////////////////////////////////////
  /// COMPLETED
  ///////////////////////////////////////////////////////////

  bool get _isCompleted {
    return _items.isNotEmpty &&
        _confirmedCount ==
            _items.length;
  }

  ///////////////////////////////////////////////////////////
  /// FORMAT DATE TIME
  ///////////////////////////////////////////////////////////

  String _formatDateTime(
    dynamic value,
  ) {
    if (value == null) {
      return "N/A";
    }

    DateTime? dateTime;

    if (value is Timestamp) {
      dateTime =
          value.toDate();
    } else if (value is DateTime) {
      dateTime = value;
    } else if (value is String) {
      dateTime =
          DateTime.tryParse(value);
    }

    if (dateTime == null) {
      return value
          .toString();
    }

    final day =
        dateTime.day
            .toString()
            .padLeft(2, '0');

    final month =
        dateTime.month
            .toString()
            .padLeft(2, '0');

    final year =
        dateTime.year
            .toString();

    final hour =
        dateTime.hour
            .toString()
            .padLeft(2, '0');

    final minute =
        dateTime.minute
            .toString()
            .padLeft(2, '0');

    return "$day/$month/$year  $hour:$minute";
  }

  ///////////////////////////////////////////////////////////
  /// ADMIN NAME
  ///////////////////////////////////////////////////////////

  String _adminDisplayName(
    dynamic value,
  ) {
    final id =
        (value ?? "")
            .toString()
            .trim();

    if (id.isEmpty) {
      return "N/A";
    }

    return id;
  }

  ///////////////////////////////////////////////////////////
  /// REFRESH
  ///////////////////////////////////////////////////////////

  Future<void> _refresh() async {
    await _loadReport();
  }

  ///////////////////////////////////////////////////////////
  /// BUILD
  ///////////////////////////////////////////////////////////

  @override
  Widget build(
    BuildContext context,
  ) {
    final visibleItems = _filteredItems;
    if (_currentProductIndex >= visibleItems.length) {
      _currentProductIndex = visibleItems.isEmpty ? 0 : visibleItems.length - 1;
    }

    return Scaffold(
      backgroundColor: const Color(0xffF7F5F6),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xff241B2F),
        title: const Text('Packing Report',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : visibleItems.isEmpty
                  ? _buildEmpty()
                  : Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: const Color(0xffEEE7EA)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.inventory_2_outlined,
                                    color: Color(0xffE91E63), size: 21),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('PACKING ORDER',
                                          style: TextStyle(
                                            fontSize: 9,
                                            letterSpacing: 1,
                                            color: Color(0xff8A7881),
                                            fontWeight: FontWeight.w800,
                                          )),
                                      const SizedBox(height: 2),
                                      Text(widget.orderId,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                            color: Color(0xff241B2F),
                                          )),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xffFFF0F5),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text('${_currentProductIndex + 1}/${visibleItems.length}',
                                      style: const TextStyle(
                                        color: Color(0xffE91E63),
                                        fontWeight: FontWeight.w900,
                                        fontSize: 11,
                                      )),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: _buildSearch(),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
                          child: _buildResultsHeader(),
                        ),
                        Expanded(
                          child: PageView.builder(
                            controller: _productPageController,
                            itemCount: visibleItems.length,
                            onPageChanged: (index) {
                              if (!mounted) return;
                              setState(() => _currentProductIndex = index);
                            },
                            itemBuilder: (context, index) {
                              return SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                                child: Column(
                                  children: [
                                    _buildItemCard(visibleItems[index], index),
                                    if (index == visibleItems.length - 1)
                                      _buildBillingSummary(),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
      bottomNavigationBar: _isLoading || _error != null || visibleItems.isEmpty
          ? null
          : _buildPdfActions(),
    );
  }

  ///////////////////////////////////////////////////////////
  /// HEADER
  ///////////////////////////////////////////////////////////

  Widget _buildHeader() {
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(
        14,
        14,
        14,
        8,
      ),
      child:
          Container(
        width:
            double.infinity,
        padding:
            const EdgeInsets.all(18),
        decoration:
            BoxDecoration(
          color:
              const Color(0xff241B2F),
          borderRadius:
              BorderRadius.circular(22),
        ),
        child:
            Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            ///////////////////////////////////////////////////////
            /// TITLE
            ///////////////////////////////////////////////////////

            const Row(
              children: [
                Icon(
                  Icons.inventory_2_outlined,
                  color:
                      Colors.white,
                  size: 22,
                ),
                SizedBox(
                  width: 9,
                ),
                Text(
                  "Packing Report",
                  style:
                      TextStyle(
                    color:
                        Colors.white,
                    fontSize: 19,
                    fontWeight:
                        FontWeight.w900,
                  ),
                ),
              ],
            ),

            const SizedBox(
              height: 6,
            ),

            ///////////////////////////////////////////////////////
            /// ORDER
            ///////////////////////////////////////////////////////

            Text(
              "Order ID: ${widget.orderId}",
              style:
                  const TextStyle(
                color:
                    Colors.white70,
                fontSize: 11,
                fontWeight:
                    FontWeight.w600,
              ),
            ),

            const SizedBox(
              height: 18,
            ),

            ///////////////////////////////////////////////////////
            /// STATS
            ///////////////////////////////////////////////////////

            Row(
              children: [
                _summaryStat(
                  "Items",
                  "${_items.length}",
                ),
                _summaryStat(
                  "Ordered",
                  "$_totalOrdered",
                ),
                _summaryStat(
                  "Packed",
                  "$_totalReceived",
                ),
                _summaryStat(
                  "Missing",
                  "$_totalMissing",
                ),
              ],
            ),

            const SizedBox(
              height: 16,
            ),

            ///////////////////////////////////////////////////////
            /// STATUS
            ///////////////////////////////////////////////////////

            Container(
              width:
                  double.infinity,
              padding:
                  const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              decoration:
                  BoxDecoration(
                color:
                    Colors.white
                        .withOpacity(.08),
                borderRadius:
                    BorderRadius.circular(
                  12,
                ),
              ),
              child:
                  Row(
                children: [
                  Icon(
                    _isCompleted
                        ? Icons
                            .check_circle_rounded
                        : Icons
                            .pending_actions,
                    size: 18,
                    color:
                        _isCompleted
                            ? Colors.greenAccent
                            : Colors.orangeAccent,
                  ),
                  const SizedBox(
                    width: 8,
                  ),
                  Expanded(
                    child:
                        Text(
                      _isCompleted
                          ? "Packing Completed"
                          : "Packing In Progress",
                      style:
                          const TextStyle(
                        color:
                            Colors.white,
                        fontSize: 12,
                        fontWeight:
                            FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    "$_confirmedCount / ${_items.length}",
                    style:
                        const TextStyle(
                      color:
                          Colors.white,
                      fontSize: 12,
                      fontWeight:
                          FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// SUMMARY STAT
  ///////////////////////////////////////////////////////////

  Widget _summaryStat(
    String title,
    String value,
  ) {
    return Expanded(
      child:
          Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style:
                const TextStyle(
              color:
                  Colors.white,
              fontSize: 17,
              fontWeight:
                  FontWeight.w900,
            ),
          ),
          const SizedBox(
            height: 2,
          ),
          Text(
            title,
            style:
                const TextStyle(
              color:
                  Colors.white60,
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
  /// SEARCH
  ///////////////////////////////////////////////////////////

  Widget _buildSearch() {
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(
        14,
        8,
        14,
        8,
      ),
      child:
          TextField(
        controller:
            _searchController,
        decoration:
            InputDecoration(
          hintText:
              "Search product, code or variant...",
          prefixIcon:
              const Icon(
            Icons.search_rounded,
          ),
          suffixIcon:
              _searchQuery.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _searchController
                            .clear();
                      },
                      icon:
                          const Icon(
                        Icons.close_rounded,
                      ),
                    )
                  : null,
          filled:
              true,
          fillColor:
              Colors.white,
          contentPadding:
              const EdgeInsets
                  .symmetric(
            vertical: 14,
            horizontal: 14,
          ),
          border:
              OutlineInputBorder(
            borderRadius:
                BorderRadius.circular(
              15,
            ),
            borderSide:
                const BorderSide(
              color:
                  Color(0xffECE3E7),
            ),
          ),
          enabledBorder:
              OutlineInputBorder(
            borderRadius:
                BorderRadius.circular(
              15,
            ),
            borderSide:
                const BorderSide(
              color:
                  Color(0xffECE3E7),
            ),
          ),
          focusedBorder:
              OutlineInputBorder(
            borderRadius:
                BorderRadius.circular(
              15,
            ),
            borderSide:
                const BorderSide(
              color:
                  Color(0xff241B2F),
            ),
          ),
        ),
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// RESULTS HEADER
  ///////////////////////////////////////////////////////////

  Widget _buildResultsHeader() {
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(
        16,
        8,
        16,
        4,
      ),
      child:
          Row(
        children: [
          Expanded(
            child:
                Text(
              _searchQuery.isEmpty
                  ? "${_items.length} products"
                  : "${_filteredItems.length} matching products",
              style:
                  const TextStyle(
                fontSize: 12,
                fontWeight:
                    FontWeight.w800,
                color:
                    Color(0xff6A5962),
              ),
            ),
          ),

          if (_pendingCount > 0)
            Container(
              padding:
                  const EdgeInsets
                      .symmetric(
                horizontal: 9,
                vertical: 5,
              ),
              decoration:
                  BoxDecoration(
                color:
                    const Color(0xfffff4dd),
                borderRadius:
                    BorderRadius.circular(
                  20,
                ),
              ),
              child:
                  Text(
                "$_pendingCount pending",
                style:
                    TextStyle(
                  color:
                      Colors.orange.shade800,
                  fontSize: 10,
                  fontWeight:
                      FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// ITEM CARD
  ///////////////////////////////////////////////////////////

  Widget _buildItemCard(
    Map<String, dynamic> item,
    int index,
  ) {
    final ordered =
        _orderedQuantity(item);

    final received =
        _receivedQuantity(item);

    final missing =
        _missingQuantity(item);

    final confirmed =
        _isConfirmed(item);

    final images =
        _getImages(item);

    final name =
        _getProductName(item);

    final code =
        _getProductCode(item);

    final variant =
        _getVariant(item);

    final confirmedBy =
        item["confirmedBy"];

    final confirmedAt =
        item["confirmedAt"];

    final updatedBy =
        item["updatedBy"];

    final updatedAt =
        item["updatedAt"];

    final note =
        (item["adminNote"] ?? "")
            .toString()
            .trim();

    return Container(
      width:
          double.infinity,
      decoration:
          BoxDecoration(
        color:
            Colors.white,
        borderRadius:
            BorderRadius.circular(
          20,
        ),
        border:
            Border.all(
          color:
              confirmed
                  ? Colors.green.shade200
                  : const Color(
                      0xffECE3E7,
                    ),
        ),
        boxShadow: [
          BoxShadow(
            color:
                Colors.black
                    .withOpacity(.035),
            blurRadius:
                12,
            offset:
                const Offset(0, 4),
          ),
        ],
      ),
      child:
          Padding(
        padding:
            const EdgeInsets.all(12),
        child:
            Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            ///////////////////////////////////////////////////
            /// ITEM HEADER
            ///////////////////////////////////////////////////

            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment:
                      Alignment.center,
                  decoration:
                      BoxDecoration(
                    color:
                        const Color(
                      0xffF3EFF1,
                    ),
                    borderRadius:
                        BorderRadius.circular(
                      10,
                    ),
                  ),
                  child:
                      Text(
                    "${index + 1}",
                    style:
                        const TextStyle(
                      fontSize: 11,
                      fontWeight:
                          FontWeight.w900,
                    ),
                  ),
                ),

                const SizedBox(
                  width: 10,
                ),

                Expanded(
                  child:
                      Text(
                    name,
                    maxLines: 2,
                    overflow:
                        TextOverflow.ellipsis,
                    style:
                        const TextStyle(
                      fontSize: 14,
                      fontWeight:
                          FontWeight.w900,
                      color:
                          Color(0xff241B2F),
                    ),
                  ),
                ),

                const SizedBox(
                  width: 8,
                ),

                _statusBadge(
                  confirmed,
                ),
              ],
            ),

            const SizedBox(
              height: 12,
            ),

            ///////////////////////////////////////////////////
            /// IMAGE
            ///////////////////////////////////////////////////

            if (images.isNotEmpty)
              GestureDetector(
                onTap: () {
                  _showImages(
                    images,
                    0,
                  );
                },
                child:
                    ClipRRect(
                  borderRadius:
                      BorderRadius.circular(
                    16,
                  ),
                  child:
                      SizedBox(
                    height: 210,
                    width:
                        double.infinity,
                    child:
                        Stack(
                      fit:
                          StackFit.expand,
                      children: [
                        Image.network(
                          images.first,
                          fit:
                              BoxFit.cover,
                          errorBuilder:
                              (
                            _,
                            __,
                            ___,
                          ) {
                            return _imagePlaceholder();
                          },
                        ),

                        if (images.length >
                            1)
                          Positioned(
                            right: 10,
                            top: 10,
                            child:
                                Container(
                              padding:
                                  const EdgeInsets
                                      .symmetric(
                                horizontal: 9,
                                vertical: 6,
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
                                "1 / ${images.length}",
                                style:
                                    const TextStyle(
                                  color:
                                      Colors.white,
                                  fontSize:
                                      10,
                                  fontWeight:
                                      FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              )
            else
              _imagePlaceholder(),

            const SizedBox(
              height: 12,
            ),

            ///////////////////////////////////////////////////
            /// CODE + VARIANT
            ///////////////////////////////////////////////////

            _infoBox(
              icon:
                  Icons.qr_code_2_rounded,
              title:
                  "Product Code",
              value:
                  code,
            ),

            const SizedBox(
              height: 8,
            ),

            _infoBox(
              icon:
                  Icons.style_outlined,
              title:
                  "Size & Color",
              value:
                  variant,
            ),

            const SizedBox(height: 10),
            _buildItemPrice(item, ordered),

            const SizedBox(
              height: 12,
            ),

            ///////////////////////////////////////////////////
            /// QUANTITY
            ///////////////////////////////////////////////////

            Row(
              children: [
                Expanded(
                  child:
                      _quantityBox(
                    title:
                        "Ordered",
                    value:
                        ordered,
                    icon:
                        Icons.shopping_cart_outlined,
                    background:
                        const Color(
                      0xffF5F2F3,
                    ),
                  ),
                ),

                if (missing > 0) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _quantityBox(
                      title: "Packed",
                      value: received,
                      icon: Icons.inventory_2_outlined,
                      background: const Color(0xffEEF8F1),
                      iconColor: Colors.green.shade700,
                    ),
                  ),
                ],

                if (missing > 0) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _quantityBox(
                      title: "Missing",
                      value: missing,
                      icon: Icons.warning_amber_outlined,
                      background: const Color(0xfffff8e1),
                      iconColor: Colors.orange.shade700,
                    ),
                  ),
                ],
              ],
            ),

            const SizedBox(
              height: 12,
            ),

            ///////////////////////////////////////////////////
            /// RECEIVED + MISSING
            ///////////////////////////////////////////////////

            if (missing > 0)
              _buildProgress(
                ordered: ordered,
                received: received,
                missing: missing,
              ),

            ///////////////////////////////////////////////////
            /// CONFIRMATION
            ///////////////////////////////////////////////////

            if (confirmedBy != null ||
                confirmedAt != null ||
                updatedBy != null ||
                updatedAt != null) ...[
              const SizedBox(
                height: 12,
              ),
              _buildMeta(
                confirmed:
                    confirmed,
                confirmedBy:
                    confirmedBy,
                confirmedAt:
                    confirmedAt,
                updatedBy:
                    updatedBy,
                updatedAt:
                    updatedAt,
              ),
            ],

            ///////////////////////////////////////////////////
            /// ADMIN NOTE
            ///////////////////////////////////////////////////

            if (note.isNotEmpty) ...[
              const SizedBox(
                height: 12,
              ),
              _buildNote(
                note,
              ),
            ],
          ],
        ),
      ),
    );
  }


  Widget _buildItemPrice(Map<String, dynamic> item, int quantity) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xffFFF5F8),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xffF5D8E3)),
      ),
      child: Row(children: [
        const Icon(Icons.currency_rupee_rounded, color: Color(0xffE91E63), size: 18),
        const SizedBox(width: 7),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ITEM PRICE', style: TextStyle(
              fontSize: 9, color: Color(0xff8B6876), fontWeight: FontWeight.w800,
              letterSpacing: .5,
            )),
            Text('${_money(_unitPrice(item))} × $quantity',
              style: const TextStyle(fontSize: 11, color: Color(0xff76656D), fontWeight: FontWeight.w600)),
          ],
        )),
        Text(_money(_lineTotal(item)), style: const TextStyle(
          color: Color(0xff241B2F), fontSize: 14, fontWeight: FontWeight.w900,
        )),
      ]),
    );
  }

  ///////////////////////////////////////////////////////////
  /// STATUS BADGE
  ///////////////////////////////////////////////////////////

  Widget _statusBadge(
    bool confirmed,
  ) {
    return Container(
      padding:
          const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration:
          BoxDecoration(
        color:
            confirmed
                ? const Color(
                    0xffEAF7ED,
                  )
                : const Color(
                    0xfffff4dd,
                  ),
        borderRadius:
            BorderRadius.circular(
          20,
        ),
      ),
      child:
          Row(
        mainAxisSize:
            MainAxisSize.min,
        children: [
          Icon(
            confirmed
                ? Icons.check_circle_rounded
                : Icons.pending_actions,
            size: 13,
            color:
                confirmed
                    ? Colors.green.shade700
                    : Colors.orange.shade700,
          ),
          const SizedBox(
            width: 4,
          ),
          Text(
            confirmed
                ? "Confirmed"
                : "Pending",
            style:
                TextStyle(
              fontSize: 9,
              fontWeight:
                  FontWeight.w900,
              color:
                  confirmed
                      ? Colors.green.shade800
                      : Colors.orange.shade800,
            ),
          ),
        ],
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// IMAGE PLACEHOLDER
  ///////////////////////////////////////////////////////////

  Widget _imagePlaceholder() {
    return Container(
      height: 150,
      width:
          double.infinity,
      decoration:
          BoxDecoration(
        color:
            const Color(0xffF5F2F3),
        borderRadius:
            BorderRadius.circular(
          16,
        ),
      ),
      child:
          const Center(
        child:
            Icon(
          Icons.image_not_supported_outlined,
          size: 42,
          color:
              Colors.grey,
        ),
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// INFO BOX
  ///////////////////////////////////////////////////////////

  Widget _infoBox({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      width:
          double.infinity,
      padding:
          const EdgeInsets.all(
        11,
      ),
      decoration:
          BoxDecoration(
        color:
            const Color(0xffF8F5F6),
        borderRadius:
            BorderRadius.circular(
          12,
        ),
      ),
      child:
          Row(
        children: [
          Icon(
            icon,
            size: 18,
            color:
                const Color(0xff6A5962),
          ),
          const SizedBox(
            width: 9,
          ),
          Text(
            "$title: ",
            style:
                const TextStyle(
              fontSize: 11,
              fontWeight:
                  FontWeight.w900,
            ),
          ),
          Expanded(
            child:
                Text(
              value,
              maxLines: 2,
              overflow:
                  TextOverflow.ellipsis,
              style:
                  const TextStyle(
                fontSize: 11,
                color:
                    Color(0xff76656D),
                fontWeight:
                    FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// QUANTITY BOX
  ///////////////////////////////////////////////////////////

  Widget _quantityBox({
    required String title,
    required int value,
    required IconData icon,
    required Color background,
    Color? iconColor,
  }) {
    return Container(
      padding:
          const EdgeInsets.all(
        11,
      ),
      decoration:
          BoxDecoration(
        color:
            background,
        borderRadius:
            BorderRadius.circular(
          13,
        ),
      ),
      child:
          Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 17,
            color:
                iconColor ??
                    const Color(
                      0xff4E4348,
                    ),
          ),
          const SizedBox(
            height: 7,
          ),
          Text(
            "$value",
            style:
                const TextStyle(
              fontSize: 18,
              fontWeight:
                  FontWeight.w900,
            ),
          ),
          const SizedBox(
            height: 2,
          ),
          Text(
            title,
            style:
                const TextStyle(
              fontSize: 9,
              fontWeight:
                  FontWeight.w700,
              color:
                  Color(0xff76656D),
            ),
          ),
        ],
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// PROGRESS
  ///////////////////////////////////////////////////////////

  Widget _buildProgress({
    required int ordered,
    required int received,
    required int missing,
  }) {
    final total = received + missing;

    final progress =
        ordered <= 0
            ? 0.0
            : (total / ordered)
                .clamp(
                0.0,
                1.0,
              );

    final complete =
        total == ordered;

    return Container(
      padding:
          const EdgeInsets.all(
        12,
      ),
      decoration:
          BoxDecoration(
        color:
            complete
                ? const Color(
                    0xffF0F9F2,
                  )
                : const Color(
                    0xffF7F4F5,
                  ),
        borderRadius:
            BorderRadius.circular(
          13,
        ),
      ),
      child:
          Column(
        children: [
          Row(
            children: [
              Icon(
                complete
                    ? Icons
                        .check_circle_outline
                    : Icons
                        .pending_actions,
                size: 17,
                color:
                    complete
                        ? Colors.green.shade700
                        : const Color(
                            0xff76656D,
                          ),
              ),
              const SizedBox(
                width: 7,
              ),
              Expanded(
                child:
                    Text(
                  complete
                      ? "Packing completed"
                      : "Packed / missing progress",
                  style:
                      const TextStyle(
                    fontSize: 10,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),
              ),
              Text(
                "$total / $ordered",
                style:
                    const TextStyle(
                  fontSize: 10,
                  fontWeight:
                      FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 8,
          ),
          ClipRRect(
            borderRadius:
                BorderRadius.circular(
              20,
            ),
            child:
                LinearProgressIndicator(
              value:
                  progress,
              minHeight: 6,
              backgroundColor:
                  Colors.white,
              valueColor:
                  AlwaysStoppedAnimation<
                      Color>(
                complete
                    ? Colors.green.shade600
                    : const Color(
                        0xff241B2F,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// META
  ///////////////////////////////////////////////////////////

  Widget _buildMeta({
    required bool confirmed,
    required dynamic confirmedBy,
    required dynamic confirmedAt,
    required dynamic updatedBy,
    required dynamic updatedAt,
  }) {
    return Container(
      width:
          double.infinity,
      padding:
          const EdgeInsets.all(
        13,
      ),
      decoration:
          BoxDecoration(
        color:
            confirmed
                ? const Color(
                    0xffF0F9F2,
                  )
                : const Color(
                    0xffF7F4F5,
                  ),
        borderRadius:
            BorderRadius.circular(
          14,
        ),
        border:
            Border.all(
          color:
              confirmed
                  ? Colors.green.shade200
                  : const Color(
                      0xffECE3E7,
                    ),
        ),
      ),
      child:
          Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                confirmed
                    ? Icons
                        .verified_rounded
                    : Icons
                        .history_rounded,
                size: 18,
                color:
                    confirmed
                        ? Colors.green.shade700
                        : const Color(
                            0xff76656D,
                          ),
              ),
              const SizedBox(
                width: 8,
              ),
              Text(
                confirmed
                    ? "Confirmation Details"
                    : "Update Details",
                style:
                    const TextStyle(
                  fontSize: 12,
                  fontWeight:
                      FontWeight.w900,
                ),
              ),
            ],
          ),

          if (confirmedBy != null) ...[
            const SizedBox(
              height: 10,
            ),
            _metaRow(
              Icons.person_outline,
              "Confirmed By",
              _adminDisplayName(
                confirmedBy,
              ),
            ),
          ],

          if (confirmedAt != null) ...[
            const SizedBox(
              height: 7,
            ),
            _metaRow(
              Icons.schedule_outlined,
              "Confirmed At",
              _formatDateTime(
                confirmedAt,
              ),
            ),
          ],

          if (updatedBy != null) ...[
            const SizedBox(
              height: 7,
            ),
            _metaRow(
              Icons.edit_outlined,
              "Updated By",
              _adminDisplayName(
                updatedBy,
              ),
            ),
          ],

          if (updatedAt != null) ...[
            const SizedBox(
              height: 7,
            ),
            _metaRow(
              Icons.update_outlined,
              "Updated At",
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
  /// META ROW
  ///////////////////////////////////////////////////////////

  Widget _metaRow(
    IconData icon,
    String title,
    String value,
  ) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 16,
          color:
              const Color(0xff76656D),
        ),
        const SizedBox(
          width: 7,
        ),
        Text(
          "$title: ",
          style:
              const TextStyle(
            fontSize: 10,
            fontWeight:
                FontWeight.w900,
          ),
        ),
        Expanded(
          child:
              Text(
            value,
            style:
                const TextStyle(
              fontSize: 10,
              color:
                  Color(0xff76656D),
              fontWeight:
                  FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  ///////////////////////////////////////////////////////////
  /// NOTE
  ///////////////////////////////////////////////////////////

  Widget _buildNote(
    String note,
  ) {
    return Container(
      width:
          double.infinity,
      padding:
          const EdgeInsets.all(
        12,
      ),
      decoration:
          BoxDecoration(
        color:
            const Color(0xfffff8e1),
        borderRadius:
            BorderRadius.circular(
          13,
        ),
      ),
      child:
          Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.notes_outlined,
            size: 18,
            color:
                Colors.orange.shade700,
          ),
          const SizedBox(
            width: 8,
          ),
          Expanded(
            child:
                Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                const Text(
                  "Packing Note",
                  style:
                      TextStyle(
                    fontSize: 10,
                    fontWeight:
                        FontWeight.w900,
                  ),
                ),
                const SizedBox(
                  height: 4,
                ),
                Text(
                  note,
                  style:
                      const TextStyle(
                    fontSize: 11,
                    color:
                        Color(0xff76656D),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// SHOW ALL IMAGES
  ///////////////////////////////////////////////////////////

  void _showImages(
    List<String> images,
    int initialIndex,
  ) {
    if (images.isEmpty) {
      return;
    }

    showDialog(
      context: context,
      barrierColor:
          Colors.black.withOpacity(
        .9,
      ),
      builder:
          (_) {
        return Dialog(
          backgroundColor:
              Colors.transparent,
          insetPadding:
              const EdgeInsets.all(
            10,
          ),
          child:
              _FullScreenImageViewer(
            images:
                images,
            initialIndex:
                initialIndex,
          ),
        );
      },
    );
  }

  ///////////////////////////////////////////////////////////
  /// ERROR
  ///////////////////////////////////////////////////////////

  Widget _buildError() {
    return Center(
      child:
          Padding(
        padding:
            const EdgeInsets.all(
          24,
        ),
        child:
            Column(
          mainAxisSize:
              MainAxisSize.min,
          children: [
            const Icon(
              Icons
                  .error_outline_rounded,
              size: 52,
              color:
                  Colors.redAccent,
            ),
            const SizedBox(
              height: 14,
            ),
            const Text(
              "Unable to load packing report",
              textAlign:
                  TextAlign.center,
              style:
                  TextStyle(
                fontSize: 16,
                fontWeight:
                    FontWeight.w900,
              ),
            ),
            const SizedBox(
              height: 16,
            ),
            ElevatedButton(
              onPressed:
                  _loadReport,
              child:
                  const Text(
                "Try Again",
              ),
            ),
          ],
        ),
      ),
    );
  }

  ///////////////////////////////////////////////////////////
  /// EMPTY
  ///////////////////////////////////////////////////////////

  Widget _buildEmpty() {
    return const Center(
      child:
          Padding(
        padding:
            EdgeInsets.all(
          30,
        ),
        child:
            Column(
          mainAxisSize:
              MainAxisSize.min,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 50,
              color:
                  Colors.grey,
            ),
            SizedBox(
              height: 12,
            ),
            Text(
              "No packing items found.",
              style:
                  TextStyle(
                fontSize: 14,
                fontWeight:
                    FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

///////////////////////////////////////////////////////////////
/// FULL SCREEN IMAGE VIEWER
///////////////////////////////////////////////////////////////

class _FullScreenImageViewer
    extends StatefulWidget {
  final List<String> images;
  final int initialIndex;

  const _FullScreenImageViewer({
    required this.images,
    required this.initialIndex,
  });

  @override
  State<_FullScreenImageViewer>
      createState() =>
          _FullScreenImageViewerState();
}

class _FullScreenImageViewerState
    extends State<_FullScreenImageViewer> {
  late PageController _controller;

  late int _currentIndex;

  @override
  void initState() {
    super.initState();

    _currentIndex =
        widget.initialIndex;

    _controller =
        PageController(
      initialPage:
          widget.initialIndex,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    return Stack(
      children: [
        ///////////////////////////////////////////////////////
        /// IMAGES
        ///////////////////////////////////////////////////////

        SizedBox(
          height:
              MediaQuery.of(context)
                  .size
                  .height *
              .85,
          width:
              double.infinity,
          child:
              PageView.builder(
            controller:
                _controller,
            itemCount:
                widget.images.length,
            onPageChanged:
                (index) {
              setState(() {
                _currentIndex =
                    index;
              });
            },
            itemBuilder:
                (
              context,
              index,
            ) {
              return InteractiveViewer(
                minScale:
                    .5,
                maxScale:
                    4,
                child:
                    Image.network(
                  widget.images[index],
                  fit:
                      BoxFit.contain,
                  errorBuilder:
                      (
                    _,
                    __,
                    ___,
                  ) {
                    return const Center(
                      child:
                          Icon(
                        Icons
                            .broken_image_outlined,
                        size:
                            50,
                        color:
                            Colors.white,
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),

        ///////////////////////////////////////////////////////
        /// COUNTER
        ///////////////////////////////////////////////////////

        Positioned(
          top: 12,
          left: 0,
          right: 0,
          child:
              Center(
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
                  .65,
                ),
                borderRadius:
                    BorderRadius.circular(
                  20,
                ),
              ),
              child:
                  Text(
                "${_currentIndex + 1} / ${widget.images.length}",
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
        ),

        ///////////////////////////////////////////////////////
        /// CLOSE
        ///////////////////////////////////////////////////////

        Positioned(
          top: 8,
          right: 8,
          child:
              Material(
            color:
                Colors.black
                    .withOpacity(
              .6,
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
                Icons.close_rounded,
                color:
                    Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }
}