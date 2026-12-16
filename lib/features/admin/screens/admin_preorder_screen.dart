import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

/// Native Flutter implementation of the website's AdminPreorderPage.
///
/// Firestore collections:
/// - preorderCollections
/// - preorderProducts
///
/// Storage paths:
/// - preorder-collections/<id>/...
/// - preorder-products/optimized/<productKey>/<role>/<uploadId>/...
class AdminPreorderScreen extends StatefulWidget {
  const AdminPreorderScreen({super.key});

  @override
  State<AdminPreorderScreen> createState() => _AdminPreorderScreenState();
}

class _AdminPreorderScreenState extends State<AdminPreorderScreen> {
  static const _pink = Color(0xffE91E63);
  static const _dark = Color(0xff241B2F);
  static const _muted = Color(0xff887985);
  static const _canvas = Color(0xffFAF7F9);
  static const _line = Color(0xffF0E6EC);
  static const _publicUrl = 'https://kiyuziyuofficial.com/preorder';

  final _db = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;
  final _picker = ImagePicker();
  final _categoryNameController = TextEditingController();
  final _bulkQuantityController = TextEditingController();
  final _scrollController = ScrollController();

  List<_PreorderCategory> _categories = [];
  List<_PreorderProduct> _products = [];
  List<_ProductDraft> _drafts = [];

  String _categoryId = '';
  int _activeDraftIndex = 0;
  DocumentSnapshot<Map<String, dynamic>>? _savedCursor;

  bool _loadingCategories = true;
  bool _loadingProducts = true;
  bool _loadingMore = false;
  bool _savingBatch = false;
  bool _working = false;
  bool _hasMore = true;

  int _saveCompleted = 0;
  int _saveTotal = 0;
  String _error = '';
  String _success = '';

  _PreorderCategory? _editingCategory;
  _PreorderProduct? _editingProduct;
  Uint8List? _editMainBytes;
  List<Uint8List> _editAdditionalBytes = [];
  final _editNameController = TextEditingController();
  final _editQuantityController = TextEditingController();
  final _editDescriptionController = TextEditingController();
  String _editCategoryId = '';
  String _editQuantityType = 'boxes';
  List<_VariantDraft> _editVariants = [];

  _PreorderCategory? get _selectedCategory {
    for (final item in _categories) {
      if (item.id == _categoryId) return item;
    }
    return null;
  }

  _ProductDraft? get _activeDraft =>
      _drafts.isEmpty || _activeDraftIndex >= _drafts.length
          ? null
          : _drafts[_activeDraftIndex];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _categoryNameController.dispose();
    _bulkQuantityController.dispose();
    _scrollController.dispose();
    _editNameController.dispose();
    _editQuantityController.dispose();
    _editDescriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await Future.wait([_loadCategories(), _loadProducts(reset: true)]);
  }

  void _message(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      if (isError) {
        _error = message;
        _success = '';
      } else {
        _success = message;
        _error = '';
      }
    });
  }

  Future<void> _loadCategories() async {
    setState(() => _loadingCategories = true);
    try {
      final snapshot = await _db.collection('preorderCollections').get();
      final rows = snapshot.docs
          .map((doc) => _PreorderCategory(id: doc.id, data: doc.data()))
          .toList()
        ..sort((a, b) =>
            (a.showNumber).compareTo(b.showNumber));
      if (!mounted) return;
      setState(() {
        _categories = rows;
        if (_categoryId.isNotEmpty &&
            !rows.any((element) => element.id == _categoryId)) {
          _categoryId = '';
        }
      });
    } catch (e) {
      _message('Could not load pre-order collections: $e', isError: true);
    } finally {
      if (mounted) setState(() => _loadingCategories = false);
    }
  }

  Future<void> _loadProducts({bool reset = false}) async {
    if (reset) {
      setState(() {
        _loadingProducts = true;
        _savedCursor = null;
        _hasMore = true;
      });
    } else {
      if (!_hasMore || _loadingMore) return;
      setState(() => _loadingMore = true);
    }
    try {
      Query<Map<String, dynamic>> query = _db
          .collection('preorderProducts')
          .orderBy('createdAt', descending: true)
          .limit(20);
      if (!reset && _savedCursor != null) {
        query = query.startAfterDocument(_savedCursor!);
      }
      final snapshot = await query.get();
      final rows = snapshot.docs
          .map((doc) => _PreorderProduct(id: doc.id, data: doc.data()))
          .toList();
      if (!mounted) return;
      setState(() {
        _products = reset ? rows : [..._products, ...rows];
        if (snapshot.docs.isNotEmpty) _savedCursor = snapshot.docs.last;
        _hasMore = snapshot.docs.length == 20;
      });
    } catch (e) {
      _message('Could not load saved pre-order products: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _loadingProducts = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<Uint8List> _compressImage(
    Uint8List source, {
    required int maxWidth,
    required int maxHeight,
    required int maxBytes,
    required int initialQuality,
  }) async {
    var width = maxWidth;
    var height = maxHeight;
    var quality = initialQuality;
    Uint8List? result;
    for (var attempt = 0; attempt < 16; attempt++) {
      result = await FlutterImageCompress.compressWithList(
        source,
        minWidth: width,
        minHeight: height,
        quality: quality,
        format: CompressFormat.webp,
        keepExif: false,
      );
      if (result.length <= maxBytes) return result;
      if (quality > 40) {
        quality = math.max(40, quality - 7).toInt();
      } else {
        width = math.max(160, (width * .82).round()).toInt();
        height = math.max(160, (height * .82).round()).toInt();
        quality = math.max(28, quality - 2).toInt();
      }
    }
    if (result == null || result.length > maxBytes) {
      throw Exception('Could not optimize image below ${maxBytes ~/ 1024} KB.');
    }
    return result;
  }

  Future<Map<String, dynamic>> _uploadOptimizedImage(
    Uint8List bytes,
    String productKey,
    String role,
  ) async {
    const variants = [
      _ImageVariant('image', 'image.webp', 1000, 1000, 80 * 1024, 78),
      _ImageVariant('thumbnail', 'thumbnail.webp', 350, 350, 50 * 1024, 62),
      _ImageVariant('medium', 'medium.webp', 700, 700, 80 * 1024, 72),
    ];
    final uploadId =
        '${DateTime.now().millisecondsSinceEpoch}-${_randomSuffix()}';
    final result = <String, dynamic>{};
    for (final variant in variants) {
      final compressed = await _compressImage(
        bytes,
        maxWidth: variant.width,
        maxHeight: variant.height,
        maxBytes: variant.maxBytes,
        initialQuality: variant.quality,
      );
      final ref = _storage.ref(
        'preorder-products/optimized/$productKey/$role/$uploadId/${variant.filename}',
      );
      final snapshot = await ref.putData(
        compressed,
        SettableMetadata(
          contentType: 'image/webp',
          cacheControl: 'public,max-age=31536000,immutable',
          customMetadata: {'variant': variant.key},
        ),
      );
      result[variant.key] = await snapshot.ref.getDownloadURL();
      result['${variant.key}Bytes'] = compressed.length;
    }
    return result;
  }

  String _randomSuffix() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  Future<String> _uploadCollectionImage(Uint8List bytes, String id) async {
    final compressed = await _compressImage(
      bytes,
      maxWidth: 1200,
      maxHeight: 1200,
      maxBytes: 200 * 1024,
      initialQuality: 78,
    );
    final ref = _storage.ref(
      'preorder-collections/$id/cover-${DateTime.now().millisecondsSinceEpoch}.webp',
    );
    final snapshot = await ref.putData(
      compressed,
      SettableMetadata(
        contentType: 'image/webp',
        cacheControl: 'public,max-age=31536000,immutable',
      ),
    );
    return snapshot.ref.getDownloadURL();
  }

  Future<void> _pickCategoryImage({required bool editing}) async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (editing) {
      if (_editingCategory == null) return;
      setState(() => _editingCategory =
          _editingCategory!.copyWith(pendingImage: bytes));
    } else {
      setState(() => _newCategoryImage = bytes);
    }
  }

  Uint8List? _newCategoryImage;

  Future<void> _createCategory() async {
    final name = _categoryNameController.text.trim();
    if (name.isEmpty) {
      _message('Enter a pre-order collection name.', isError: true);
      return;
    }
    if (_newCategoryImage == null) {
      _message('Please choose a collection cover image.', isError: true);
      return;
    }
    if (_categories.any((c) => c.name.toLowerCase() == name.toLowerCase())) {
      _message('A pre-order collection with this name already exists.',
          isError: true);
      return;
    }
    setState(() => _working = true);
    try {
      final ref = _db.collection('preorderCollections').doc();
      final image = await _uploadCollectionImage(_newCategoryImage!, ref.id);
      await ref.set({
        'title': name,
        'name': name,
        'slug': _slugify(name),
        'image': image,
        'imageUrl': image,
        'showNumber': _categories.length + 1,
        'type': 'preorder',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _categoryNameController.clear();
      setState(() {
        _newCategoryImage = null;
        _categoryId = ref.id;
      });
      await _loadCategories();
      _message('Pre-order collection "$name" created.');
    } catch (e) {
      _message('Could not create collection: $e', isError: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  String _slugify(String value) => value
      .toLowerCase()
      .trim()
      .replaceAll(RegExp(r'[^a-z0-9_-]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  Future<void> _editCategory(_PreorderCategory category) async {
    final name = TextEditingController(text: category.name);
    Uint8List? replacement;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => _SheetFrame(
          title: 'Edit collection',
          subtitle: 'Update the collection name or cover image.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FieldLabel(
                label: 'Collection name',
                child: TextField(
                  controller: name,
                  decoration: _inputDecoration('Collection name'),
                ),
              ),
              const SizedBox(height: 14),
              _imagePickerTile(
                title: 'Collection cover',
                subtitle: replacement == null
                    ? 'Tap to replace the current cover'
                    : 'New cover selected',
                image: replacement,
                url: category.image,
                onTap: () async {
                  final picked =
                      await _picker.pickImage(source: ImageSource.gallery);
                  if (picked != null) {
                    replacement = await picked.readAsBytes();
                    setSheetState(() {});
                  }
                },
              ),
              const SizedBox(height: 20),
              _PrimaryButton(
                label: _working ? 'Saving...' : 'Save collection',
                busy: _working,
                onTap: () async {
                  final title = name.text.trim();
                  if (title.isEmpty) {
                    _message('Collection name is required.', isError: true);
                    return;
                  }
                  if (_categories.any((item) =>
                      item.id != category.id &&
                      item.name.toLowerCase() == title.toLowerCase())) {
                    _message('Another collection already uses this name.',
                        isError: true);
                    return;
                  }
                  Navigator.pop(sheetContext);
                  await _saveCategoryEdit(category, title, replacement);
                },
              ),
            ],
          ),
        ),
      ),
    );
    name.dispose();
  }

  Future<void> _saveCategoryEdit(
    _PreorderCategory category,
    String title,
    Uint8List? replacement,
  ) async {
    setState(() => _working = true);
    try {
      var image = category.image;
      if (replacement != null) {
        image = await _uploadCollectionImage(replacement, category.id);
      }
      await _db.collection('preorderCollections').doc(category.id).update({
        'title': title,
        'name': title,
        'slug': _slugify(title),
        'image': image,
        'imageUrl': image,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (replacement != null &&
          category.image.isNotEmpty &&
          category.image != image) {
        await _removeStorageUrl(category.image);
      }
      await _loadCategories();
      _message('Collection "$title" updated.');
    } catch (e) {
      _message('Could not update collection: $e', isError: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _deleteCategory(_PreorderCategory category) async {
    final linked = await _db
        .collection('preorderProducts')
        .where('categoryId', isEqualTo: category.id)
        .get();
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete collection?'),
        content: Text(
          '"${category.name}" contains ${linked.docs.length} product(s).\n\n'
          'The collection, all linked products and their stored images will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _working = true);
    try {
      final urls = <String>{};
      for (final product in linked.docs) {
        final data = product.data();
        urls.addAll(_productImageUrls(data));
      }
      for (var offset = 0; offset < linked.docs.length; offset += 450) {
        final batch = _db.batch();
        for (final item in linked.docs.skip(offset).take(450)) {
          batch.delete(item.reference);
        }
        await batch.commit();
      }
      for (final url in urls) {
        await _removeStorageUrl(url);
      }
      await _removeStorageUrl(category.image);
      await _db.collection('preorderCollections').doc(category.id).delete();
      if (_categoryId == category.id) _categoryId = '';
      await _loadCategories();
      await _loadProducts(reset: true);
      _message('Collection and ${linked.docs.length} linked products deleted.');
    } catch (e) {
      _message('Could not completely delete collection: $e', isError: true);
      await _loadCategories();
      await _loadProducts(reset: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _pickMainImages() async {
    final picked = await _picker.pickMultiImage(imageQuality: 100);
    if (picked.isEmpty) return;
    final additions = <_ProductDraft>[];
    for (final file in picked) {
      additions.add(_ProductDraft(
        id: '${file.name}-${DateTime.now().microsecondsSinceEpoch}',
        name: '',
        mainBytes: await file.readAsBytes(),
        fileName: file.name,
      ));
    }
    setState(() {
      _drafts = [..._drafts, ...additions];
      _activeDraftIndex = _drafts.length - additions.length;
    });
    _message('${additions.length} product image(s) added to upload queue.');
  }

  Future<void> _pickAdditionalImages() async {
    final draft = _activeDraft;
    if (draft == null) return;
    final picked = await _picker.pickMultiImage(imageQuality: 100);
    if (picked.isEmpty) return;
    final images = <Uint8List>[];
    for (final file in picked) {
      images.add(await file.readAsBytes());
    }
    setState(() => draft.additionalBytes.addAll(images));
  }

  void _applyBulkQuantity() {
    final value = int.tryParse(_bulkQuantityController.text.trim());
    if (value == null || value < 0) {
      _message('Enter a valid whole-number box quantity.', isError: true);
      return;
    }
    setState(() {
      for (final draft in _drafts) {
        draft.quantityType = 'boxes';
        draft.boxQuantity = value;
        draft.quantityController.text = value.toString();
        draft.variants.clear();
      }
    });
    _message('Applied $value boxes to all ${_drafts.length} queued products.');
  }

  void _addVariant(_ProductDraft draft) {
    final name = draft.variantNameController.text.trim();
    final quantity = int.tryParse(draft.variantQuantityController.text.trim());
    if (name.isEmpty || quantity == null || quantity < 0) {
      _message('Enter a variant name and valid box quantity.', isError: true);
      return;
    }
    setState(() {
      draft.variants.add(_VariantDraft(name: name, boxQuantity: quantity));
      draft.variantNameController.clear();
      draft.variantQuantityController.clear();
    });
  }

  Future<void> _saveAllProducts() async {
    if (_categoryId.isEmpty) {
      _message('Select a pre-order collection first.', isError: true);
      return;
    }
    if (_drafts.isEmpty) {
      _message('Upload product images first.', isError: true);
      return;
    }
    for (var i = 0; i < _drafts.length; i++) {
      final draft = _drafts[i];
      if (draft.name.trim().isEmpty) {
        setState(() => _activeDraftIndex = i);
        _message('Add a product name to image ${draft.fileName}.',
            isError: true);
        return;
      }
      if (draft.quantityType == 'boxes' && draft.boxQuantity == null) {
        setState(() => _activeDraftIndex = i);
        _message('Enter the box quantity for ${draft.name}.', isError: true);
        return;
      }
      if (draft.quantityType == 'variants' && draft.variants.isEmpty) {
        setState(() => _activeDraftIndex = i);
        _message('Add at least one variant for ${draft.name}.', isError: true);
        return;
      }
    }

    setState(() {
      _savingBatch = true;
      _saveCompleted = 0;
      _saveTotal = _drafts.length;
      _error = '';
      _success = '';
    });
    try {
      final prepared = <Map<String, dynamic>>[];
      for (var i = 0; i < _drafts.length; i++) {
        final draft = _drafts[i];
        final productKey =
            '${_slugify(draft.name)}-${DateTime.now().millisecondsSinceEpoch}-$i-${_randomSuffix()}';
        final main = await _uploadOptimizedImage(
            draft.mainBytes, productKey, 'main');
        final additional = <Map<String, dynamic>>[];
        for (var j = 0; j < draft.additionalBytes.length; j++) {
          additional.add(await _uploadOptimizedImage(
            draft.additionalBytes[j],
            productKey,
            'additional-${j + 1}',
          ));
        }
        final totalBoxes = draft.quantityType == 'boxes'
            ? draft.boxQuantity!
            : draft.variants.fold<int>(
                0, (sum, item) => sum + item.boxQuantity);
        prepared.add({
          'productName': draft.name.trim(),
          'categoryId': _categoryId,
          'categoryName': _selectedCategory?.name ?? '',
          'mainImage': main['image'],
          'image': main['image'],
          'thumbnail': main['thumbnail'],
          'medium': main['medium'],
          'imageBytes': {
            'image': main['imageBytes'],
            'thumbnail': main['thumbnailBytes'],
            'medium': main['mediumBytes'],
          },
          'additionalImages': additional.map((e) => e['image']).toList(),
          'additionalThumbnails':
              additional.map((e) => e['thumbnail']).toList(),
          'additionalMediumImages':
              additional.map((e) => e['medium']).toList(),
          'quantityType': draft.quantityType,
          'boxQuantity':
              draft.quantityType == 'boxes' ? draft.boxQuantity : null,
          'variants': draft.quantityType == 'variants'
              ? draft.variants
                  .map((v) => {
                        'name': v.name,
                        'boxQuantity': v.boxQuantity,
                      })
                  .toList()
              : [],
          'totalBoxes': totalBoxes,
          'description': draft.descriptionController.text.trim(),
          'imageFormat': 'webp',
          'status': 'preorder',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (mounted) setState(() => _saveCompleted++);
      }

      for (var offset = 0; offset < prepared.length; offset += 20) {
        final batch = _db.batch();
        for (final product in prepared.skip(offset).take(20)) {
          batch.set(_db.collection('preorderProducts').doc(), product);
        }
        await batch.commit();
      }
      final count = _drafts.length;
      for (final draft in _drafts) {
        draft.dispose();
      }
      setState(() {
        _drafts = [];
        _activeDraftIndex = 0;
        _bulkQuantityController.clear();
      });
      await _loadProducts(reset: true);
      _message('Successfully saved $count pre-order product(s) with optimized WebP images.');
    } catch (e) {
      _message('Pre-order save failed: $e', isError: true);
      await _loadProducts(reset: true);
    } finally {
      if (mounted) {
        setState(() {
          _savingBatch = false;
          _saveCompleted = 0;
          _saveTotal = 0;
        });
      }
    }
  }

  void _removeDraft(_ProductDraft draft) {
    setState(() {
      final index = _drafts.indexOf(draft);
      _drafts.remove(draft);
      draft.dispose();
      if (_drafts.isEmpty) {
        _activeDraftIndex = 0;
      } else if (_activeDraftIndex >= _drafts.length) {
        _activeDraftIndex = _drafts.length - 1;
      } else if (index < _activeDraftIndex) {
        _activeDraftIndex--;
      }
    });
  }

  Set<String> _productImageUrls(Map<String, dynamic> data) {
    return <String>{
      data['image']?.toString() ?? '',
      data['mainImage']?.toString() ?? '',
      data['thumbnail']?.toString() ?? '',
      data['medium']?.toString() ?? '',
      ...((data['additionalImages'] as List?) ?? [])
          .map((e) => e.toString()),
      ...((data['additionalThumbnails'] as List?) ?? [])
          .map((e) => e.toString()),
      ...((data['additionalMediumImages'] as List?) ?? [])
          .map((e) => e.toString()),
    }..removeWhere((element) => element.isEmpty);
  }

  Future<void> _removeStorageUrl(String url) async {
    if (url.isEmpty) return;
    try {
      await _storage.refFromURL(url).delete();
    } catch (_) {
      // Keep the website's best-effort storage cleanup behavior.
    }
  }

  Future<void> _deleteProduct(_PreorderProduct product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete product?'),
        content: Text('Permanently delete "${product.name}" and its images?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _db.collection('preorderProducts').doc(product.id).delete();
      for (final url in _productImageUrls(product.data)) {
        await _removeStorageUrl(url);
      }
      if (mounted) {
        setState(() => _products.removeWhere((item) => item.id == product.id));
      }
      _message('"${product.name}" deleted.');
    } catch (e) {
      _message('Could not delete product: $e', isError: true);
    }
  }

  void _openEditProduct(_PreorderProduct product) {
    _editingProduct = product;
    _editNameController.text = product.name;
    _editCategoryId = product.categoryId;
    _editQuantityType =
        product.data['quantityType'] == 'variants' ? 'variants' : 'boxes';
    _editQuantityController.text =
        product.data['boxQuantity']?.toString() ?? '';
    _editDescriptionController.text =
        product.data['description']?.toString() ?? '';
    _editVariants = ((product.data['variants'] as List?) ?? [])
        .map((item) => _VariantDraft(
              name: (item as Map)['name']?.toString() ?? '',
              boxQuantity: int.tryParse(item['boxQuantity'].toString()) ?? 0,
            ))
        .toList();
    _editMainBytes = null;
    _editAdditionalBytes = [];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (context, setSheetState) => _SheetFrame(
          title: 'Edit pre-order product',
          subtitle: 'Update product details, quantity and images.',
          child: _editProductForm(context, setSheetState),
        ),
      ),
    );
  }

  Widget _editProductForm(
      BuildContext context, StateSetter setSheetState) {
    final product = _editingProduct!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FieldLabel(
          label: 'Product name',
          child: TextField(
            controller: _editNameController,
            decoration: _inputDecoration('Product name'),
          ),
        ),
        const SizedBox(height: 12),
        _FieldLabel(
          label: 'Pre-order collection',
          child: DropdownButtonFormField<String>(
            value: _categories.any((c) => c.id == _editCategoryId)
                ? _editCategoryId
                : null,
            decoration: _inputDecoration('Select collection'),
            items: _categories
                .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                .toList(),
            onChanged: (value) =>
                setSheetState(() => _editCategoryId = value ?? ''),
          ),
        ),
        const SizedBox(height: 12),
        _FieldLabel(
          label: 'Quantity setup',
          child: _quantityToggle(
            _editQuantityType,
            (value) => setSheetState(() => _editQuantityType = value),
          ),
        ),
        const SizedBox(height: 12),
        if (_editQuantityType == 'boxes')
          _FieldLabel(
            label: 'Number of boxes',
            child: TextField(
              controller: _editQuantityController,
              keyboardType: TextInputType.number,
              decoration: _inputDecoration('e.g. 50'),
            ),
          )
        else
          _editVariantEditor(setSheetState),
        const SizedBox(height: 12),
        _FieldLabel(
          label: 'Description / note',
          child: TextField(
            controller: _editDescriptionController,
            maxLines: 3,
            decoration: _inputDecoration('Product details...'),
          ),
        ),
        const SizedBox(height: 14),
        _imagePickerTile(
          title: 'Replace main image',
          subtitle: _editMainBytes == null
              ? 'Current image retained unless replaced'
              : 'New main image selected',
          image: _editMainBytes,
          url: product.image,
          onTap: () async {
            final picked = await _picker.pickImage(source: ImageSource.gallery);
            if (picked != null) {
              _editMainBytes = await picked.readAsBytes();
              setSheetState(() {});
            }
          },
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await _picker.pickMultiImage();
            if (picked.isEmpty) return;
            for (final file in picked) {
              _editAdditionalBytes.add(await file.readAsBytes());
            }
            setSheetState(() {});
          },
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: Text('Add additional images (${_editAdditionalBytes.length})'),
        ),
        const SizedBox(height: 18),
        _PrimaryButton(
          label: _working ? 'Saving changes...' : 'Save changes',
          busy: _working,
          onTap: () async {
            final name = _editNameController.text.trim();
            if (name.isEmpty || _editCategoryId.isEmpty) {
              _message('Product name and collection are required.', isError: true);
              return;
            }
            if (_editQuantityType == 'boxes') {
              final qty = int.tryParse(_editQuantityController.text.trim());
              if (qty == null || qty < 0) {
                _message('Enter a valid box quantity.', isError: true);
                return;
              }
            } else if (_editVariants.isEmpty ||
                _editVariants.any((v) => v.name.trim().isEmpty || v.boxQuantity < 0)) {
              _message('Add valid variant names and box quantities.', isError: true);
              return;
            }
            Navigator.pop(context);
            await _saveProductEdit();
          },
        ),
      ],
    );
  }

  Widget _editVariantEditor(StateSetter setSheetState) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ..._editVariants.asMap().entries.map((entry) {
          final index = entry.key;
          final variant = entry.value;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    initialValue: variant.name,
                    decoration: _inputDecoration('Variant name'),
                    onChanged: (value) => variant.name = value,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    initialValue: variant.boxQuantity.toString(),
                    keyboardType: TextInputType.number,
                    decoration: _inputDecoration('Boxes'),
                    onChanged: (value) =>
                        variant.boxQuantity = int.tryParse(value) ?? 0,
                  ),
                ),
                IconButton(
                  onPressed: () =>
                      setSheetState(() => _editVariants.removeAt(index)),
                  icon: const Icon(Icons.close_rounded, color: Colors.red),
                ),
              ],
            ),
          );
        }),
        TextButton.icon(
          onPressed: () => setSheetState(() => _editVariants.add(
                _VariantDraft(name: '', boxQuantity: 0),
              )),
          icon: const Icon(Icons.add),
          label: const Text('Add variant'),
        ),
      ],
    );
  }

  Future<void> _saveProductEdit() async {
    final product = _editingProduct;
    if (product == null) return;
    final name = _editNameController.text.trim();
    if (name.isEmpty || _editCategoryId.isEmpty) {
      _message('Product name and collection are required.', isError: true);
      return;
    }
    int? quantity;
    if (_editQuantityType == 'boxes') {
      quantity = int.tryParse(_editQuantityController.text.trim());
      if (quantity == null || quantity < 0) {
        _message('Enter a valid box quantity.', isError: true);
        return;
      }
    } else if (_editVariants.isEmpty ||
        _editVariants.any((v) =>
            v.name.trim().isEmpty || v.boxQuantity < 0)) {
      _message('Add valid variant names and box quantities.', isError: true);
      return;
    }

    setState(() => _working = true);
    try {
      final category = _categories.firstWhere((c) => c.id == _editCategoryId);
      final patch = <String, dynamic>{
        'productName': name,
        'categoryId': _editCategoryId,
        'categoryName': category.name,
        'quantityType': _editQuantityType,
        'boxQuantity': _editQuantityType == 'boxes' ? quantity : null,
        'variants': _editQuantityType == 'variants'
            ? _editVariants
                .map((v) => {
                      'name': v.name.trim(),
                      'boxQuantity': v.boxQuantity,
                    })
                .toList()
            : [],
        'totalBoxes': _editQuantityType == 'boxes'
            ? quantity
            : _editVariants.fold<int>(0, (sum, v) => sum + v.boxQuantity),
        'description': _editDescriptionController.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      final oldUrls = <String>[];
      final productKey = '${_slugify(name)}-${product.id}';
      if (_editMainBytes != null) {
        final uploaded =
            await _uploadOptimizedImage(_editMainBytes!, productKey, 'main-edited');
        oldUrls.addAll([
          product.data['image']?.toString() ?? '',
          product.data['mainImage']?.toString() ?? '',
          product.data['thumbnail']?.toString() ?? '',
          product.data['medium']?.toString() ?? '',
        ]);
        patch.addAll({
          'image': uploaded['image'],
          'mainImage': uploaded['image'],
          'thumbnail': uploaded['thumbnail'],
          'medium': uploaded['medium'],
          'imageBytes': {
            'image': uploaded['imageBytes'],
            'thumbnail': uploaded['thumbnailBytes'],
            'medium': uploaded['mediumBytes'],
          },
        });
      }
      if (_editAdditionalBytes.isNotEmpty) {
        final additions = <Map<String, dynamic>>[];
        for (var i = 0; i < _editAdditionalBytes.length; i++) {
          additions.add(await _uploadOptimizedImage(
            _editAdditionalBytes[i],
            productKey,
            'additional-edited-${i + 1}',
          ));
        }
        patch['additionalImages'] = [
          ...((product.data['additionalImages'] as List?) ?? []),
          ...additions.map((e) => e['image']),
        ];
        patch['additionalThumbnails'] = [
          ...((product.data['additionalThumbnails'] as List?) ?? []),
          ...additions.map((e) => e['thumbnail']),
        ];
        patch['additionalMediumImages'] = [
          ...((product.data['additionalMediumImages'] as List?) ?? []),
          ...additions.map((e) => e['medium']),
        ];
      }
      await _db.collection('preorderProducts').doc(product.id).update(patch);
      for (final url in oldUrls.where((e) => e.isNotEmpty)) {
        await _removeStorageUrl(url);
      }
      await _loadProducts(reset: true);
      _message('"$name" updated successfully.');
    } catch (e) {
      _message('Could not update product: $e', isError: true);
    } finally {
      if (mounted) setState(() => _working = false);
      _editingProduct = null;
    }
  }

  Future<void> _copyPublicUrl() async {
    await Clipboard.setData(const ClipboardData(text: _publicUrl));
    _message('Pre-order link copied.');
  }

  Future<void> _showImage(Uint8List? bytes, String? url, String title) async {
    if ((bytes == null || bytes.isEmpty) && (url == null || url.isEmpty)) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              child: Center(
                child: bytes != null
                    ? Image.memory(bytes, fit: BoxFit.contain)
                    : Image.network(url!, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              right: 4,
              top: 4,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ),
            Positioned(
              left: 12,
              bottom: 12,
              child: Text(title,
                  style: const TextStyle(color: Colors.white, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = _activeDraft;
    return Scaffold(
      backgroundColor: _canvas,
      body: SafeArea(
        child: RefreshIndicator(
          color: _pink,
          onRefresh: _loadAll,
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(child: _buildHeader()),
              SliverToBoxAdapter(child: _buildAlerts()),
              SliverToBoxAdapter(child: _buildCollectionPanel()),
              if (_drafts.isNotEmpty && draft != null)
                SliverToBoxAdapter(child: _buildUploadWorkspace(draft)),
              SliverToBoxAdapter(child: _buildSavedProducts()),
              const SliverToBoxAdapter(child: SizedBox(height: 36)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 44,
                width: 44,
                decoration: BoxDecoration(
                  color: const Color(0xffFCE8F0),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.inventory_2_rounded,
                    color: _pink, size: 23),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('CATALOG MANAGEMENT',
                        style: TextStyle(
                          color: _pink,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.3,
                        )),
                    SizedBox(height: 3),
                    Text('Pre-order products',
                        style: TextStyle(
                          color: _dark,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -.6,
                        )),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _loadAll,
                icon: const Icon(Icons.refresh_rounded, color: _dark),
              ),
            ],
          ),
          const SizedBox(height: 7),
          const Text(
            'Manage pre-order collections, product images and box quantities.',
            style: TextStyle(color: _muted, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 13),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff30233A), Color(0xff5A3049)],
              ),
              borderRadius: BorderRadius.circular(17),
            ),
            child: Row(
              children: [
                const Icon(Icons.cloud_upload_outlined,
                    color: Colors.white70, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${_drafts.length} images in upload queue',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          )),
                      const SizedBox(height: 2),
                      const Text('Images are optimized to WebP before upload.',
                          style: TextStyle(
                              color: Colors.white70, fontSize: 10)),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _copyPublicUrl,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withOpacity(.13),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.link_rounded, size: 19),
                  tooltip: 'Copy public pre-order URL',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlerts() {
    if (_error.isEmpty && _success.isEmpty) {
      return const SizedBox.shrink();
    }
    final isError = _error.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isError ? const Color(0xffFFF0F0) : const Color(0xffECF8F0),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isError ? const Color(0xffF5CACA) : const Color(0xffCDEBD6),
          ),
        ),
        child: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              size: 18,
              color: isError ? Colors.red.shade700 : Colors.green.shade700,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(isError ? _error : _success,
                  style: TextStyle(
                    color: isError ? Colors.red.shade800 : Colors.green.shade800,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  )),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() {
                _error = '';
                _success = '';
              }),
              icon: const Icon(Icons.close, size: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCollectionPanel() {
    return _Panel(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _StepHeading(
            number: '01',
            title: 'Pre-order collections',
            subtitle: 'Create or select a separate pre-order collection.',
          ),
          const SizedBox(height: 15),
          _FieldLabel(
            label: 'Select collection',
            child: _loadingCategories
                ? const LinearProgressIndicator(color: _pink)
                : DropdownButtonFormField<String>(
                    value: _categoryId.isEmpty ? null : _categoryId,
                    isExpanded: true,
                    decoration: _inputDecoration('Choose a collection'),
                    items: _categories
                        .map((item) => DropdownMenuItem(
                              value: item.id,
                              child: Text(item.name,
                                  overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _categoryId = value ?? ''),
                  ),
          ),
          const SizedBox(height: 13),
          _FieldLabel(
            label: 'Create new collection',
            child: TextField(
              controller: _categoryNameController,
              textCapitalization: TextCapitalization.words,
              decoration: _inputDecoration('e.g. Diwali Pre-order'),
            ),
          ),
          const SizedBox(height: 10),
          _imagePickerTile(
            title: 'Collection cover image',
            subtitle: _newCategoryImage == null
                ? 'Choose an image for this collection'
                : 'Cover image selected',
            image: _newCategoryImage,
            onTap: () => _pickCategoryImage(editing: false),
          ),
          const SizedBox(height: 11),
          _PrimaryButton(
            label: 'Create collection',
            icon: Icons.add_rounded,
            busy: _working,
            onTap: _createCategory,
          ),
          const SizedBox(height: 19),
          Row(
            children: [
              const Expanded(
                child: Text('Manage collections',
                    style: TextStyle(
                      color: _dark,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    )),
              ),
              _CountPill('${_categories.length} collections'),
            ],
          ),
          const SizedBox(height: 10),
          if (_loadingCategories)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(15),
                child: CircularProgressIndicator(color: _pink),
              ),
            )
          else if (_categories.isEmpty)
            const _EmptyHint(
              icon: Icons.collections_outlined,
              title: 'No pre-order collections yet',
              subtitle: 'Create your first collection above.',
            )
          else
            SizedBox(
              height: 152,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final category = _categories[index];
                  final selected = category.id == _categoryId;
                  return Container(
                    width: 142,
                    decoration: BoxDecoration(
                      color: selected ? const Color(0xffFFF4F8) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? _pink.withOpacity(.45) : _line,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _showImage(
                                null, category.image, category.name),
                            child: _NetworkPhoto(
                              url: category.image,
                              radius: 0,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 7, 5, 5),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(category.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: _dark,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    )),
                              ),
                              PopupMenuButton<String>(
                                padding: EdgeInsets.zero,
                                iconSize: 18,
                                onSelected: (value) {
                                  if (value == 'select') {
                                    setState(() => _categoryId = category.id);
                                  } else if (value == 'edit') {
                                    _editCategory(category);
                                  } else {
                                    _deleteCategory(category);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                      value: 'select', child: Text('Select')),
                                  PopupMenuItem(
                                      value: 'edit', child: Text('Edit')),
                                  PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Delete collection')),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 18),
          const Divider(color: _line, height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Upload product images',
                        style: TextStyle(
                          color: _dark,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        )),
                    SizedBox(height: 3),
                    Text('Select multiple product photos together.',
                        style: TextStyle(color: _muted, fontSize: 10)),
                  ],
                ),
              ),
              _PrimaryButton(
                label: 'Upload images',
                icon: Icons.add_photo_alternate_outlined,
                compact: true,
                onTap: _pickMainImages,
              ),
            ],
          ),
          if (_drafts.isNotEmpty) ...[
            const SizedBox(height: 9),
            Text('${_drafts.length} image(s) ready to complete',
                style: const TextStyle(
                  color: _pink,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                )),
          ],
        ],
      ),
    );
  }

  Widget _buildUploadWorkspace(_ProductDraft draft) {
    return _Panel(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StepHeading(
            number: '02',
            title: 'Complete product details',
            subtitle:
                'Finish each uploaded image, then save the complete batch.',
            trailing: _CountPill('${_drafts.length} queued'),
          ),
          const SizedBox(height: 13),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xffFFF5F8),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xffF7DCE7)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('BULK BOX QUANTITY',
                    style: TextStyle(
                      color: _pink,
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    )),
                const SizedBox(height: 5),
                const Text(
                  'Apply the same box quantity to every product in this upload.',
                  style: TextStyle(color: _muted, fontSize: 10),
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _bulkQuantityController,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration('Boxes per product'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _applyBulkQuantity,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _pink,
                        side: const BorderSide(color: _pink),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 13),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11)),
                      ),
                      child: const Text('Apply to all',
                          style: TextStyle(
                              fontSize: 10, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 82,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _drafts.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final item = _drafts[index];
                final selected = index == _activeDraftIndex;
                return GestureDetector(
                  onTap: () => setState(() => _activeDraftIndex = index),
                  child: Container(
                    width: 75,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: selected ? const Color(0xffFFF0F5) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? _pink : _line,
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(item.mainBytes,
                                width: double.infinity, fit: BoxFit.cover),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text('${index + 1}. ${item.name.isEmpty ? "Product" : item.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 8,
                                color: _dark,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: AspectRatio(
                    aspectRatio: .92,
                    child: GestureDetector(
                      onTap: () => _showImage(
                          draft.mainBytes, null, draft.name.isEmpty ? 'Product image' : draft.name),
                      child: Image.memory(draft.mainBytes, fit: BoxFit.cover),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _FieldLabel(
                      label: 'Product name',
                      child: TextField(
                        controller: draft.nameController,
                        textCapitalization: TextCapitalization.words,
                        onChanged: (value) => draft.name = value,
                        decoration: _inputDecoration('Enter product name'),
                      ),
                    ),
                    const SizedBox(height: 11),
                    _FieldLabel(
                      label: 'Quantity setup',
                      child: _quantityToggle(
                        draft.quantityType,
                        (value) => setState(() => draft.quantityType = value),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (draft.quantityType == 'boxes')
                      _FieldLabel(
                        label: 'Number of boxes',
                        child: TextField(
                          keyboardType: TextInputType.number,
                          controller: draft.quantityController,
                          decoration: _inputDecoration('e.g. 50'),
                          onChanged: (value) =>
                              draft.boxQuantity = int.tryParse(value),
                        ),
                      )
                    else
                      _variantEditor(draft),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          _FieldLabel(
            label: 'Additional product images (optional)',
            child: OutlinedButton.icon(
              onPressed: _pickAdditionalImages,
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 17),
              label: Text('Add images (${draft.additionalBytes.length})'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _pink,
                side: const BorderSide(color: _line),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11)),
              ),
            ),
          ),
          if (draft.additionalBytes.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 65,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: draft.additionalBytes.length,
                separatorBuilder: (_, __) => const SizedBox(width: 7),
                itemBuilder: (_, index) => Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Image.memory(draft.additionalBytes[index],
                          width: 65, height: 65, fit: BoxFit.cover),
                    ),
                    Positioned(
                      right: 1,
                      top: 1,
                      child: GestureDetector(
                        onTap: () => setState(
                            () => draft.additionalBytes.removeAt(index)),
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                              color: Colors.black54, shape: BoxShape.circle),
                          child: const Icon(Icons.close,
                              size: 12, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          _FieldLabel(
            label: 'Description / note (optional)',
            child: TextField(
              controller: draft.descriptionController,
              maxLines: 3,
              decoration: _inputDecoration(
                  'Material, sizes, product details or delivery note...'),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              TextButton(
                onPressed: _activeDraftIndex == 0
                    ? null
                    : () => setState(() => _activeDraftIndex--),
                child: const Text('Previous'),
              ),
              const Spacer(),
              Text('${_activeDraftIndex + 1} / ${_drafts.length}',
                  style: const TextStyle(
                      color: _muted,
                      fontSize: 10,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              TextButton(
                onPressed: _activeDraftIndex >= _drafts.length - 1
                    ? null
                    : () => setState(() => _activeDraftIndex++),
                child: const Text('Next'),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _removeDraft(draft),
              icon: const Icon(Icons.delete_outline, size: 16),
              label: const Text('Remove this image'),
              style: TextButton.styleFrom(foregroundColor: Colors.red.shade600),
            ),
          ),
          const Divider(color: _line, height: 22),
          if (_savingBatch) ...[
            LinearProgressIndicator(
              value: _saveTotal == 0 ? null : _saveCompleted / _saveTotal,
              color: _pink,
              backgroundColor: const Color(0xffF8DCE7),
              borderRadius: BorderRadius.circular(10),
            ),
            const SizedBox(height: 8),
            Text('Optimizing and saving $_saveCompleted / $_saveTotal products...',
                style: const TextStyle(color: _muted, fontSize: 10)),
            const SizedBox(height: 10),
          ],
          _PrimaryButton(
            label: _savingBatch
                ? 'Optimizing & saving...'
                : 'Save all ${_drafts.length} products',
            icon: Icons.cloud_upload_rounded,
            busy: _savingBatch,
            onTap: _saveAllProducts,
          ),
        ],
      ),
    );
  }

  Widget _variantEditor(_ProductDraft draft) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Variants & box quantity',
            style: TextStyle(
                color: _muted, fontSize: 10, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: TextField(
                controller: draft.variantNameController,
                decoration: _inputDecoration('Variant name'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                controller: draft.variantQuantityController,
                keyboardType: TextInputType.number,
                decoration: _inputDecoration('Boxes'),
              ),
            ),
            IconButton(
              onPressed: () => _addVariant(draft),
              icon: const Icon(Icons.add_circle, color: _pink),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        ...draft.variants.asMap().entries.map((entry) => Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Text(entry.value.name,
                        style: const TextStyle(
                            color: _dark,
                            fontSize: 10,
                            fontWeight: FontWeight.w700)),
                  ),
                  Text('${entry.value.boxQuantity} boxes',
                      style: const TextStyle(color: _muted, fontSize: 10)),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(
                        () => draft.variants.removeAt(entry.key)),
                    icon: const Icon(Icons.close, size: 15),
                  ),
                ],
              ),
            )),
      ],
    );
  }

  Widget _buildSavedProducts() {
    return _Panel(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StepHeading(
            number: '03',
            title: 'Saved pre-order products',
            subtitle: 'Edit or remove products already saved in Firebase.',
            trailing: _CountPill('${_products.length} loaded'),
          ),
          const SizedBox(height: 13),
          if (_loadingProducts && _products.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(25),
                child: CircularProgressIndicator(color: _pink),
              ),
            )
          else if (_products.isEmpty)
            const _EmptyHint(
              icon: Icons.inventory_2_outlined,
              title: 'No pre-order products yet',
              subtitle: 'Uploaded products will appear here.',
            )
          else
            ..._products.map(_savedProductCard),
          if (_hasMore && !_loadingProducts)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _loadingMore ? null : () => _loadProducts(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _pink,
                  side: const BorderSide(color: _line),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: _loadingMore
                    ? const SizedBox(
                        height: 17,
                        width: 17,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: _pink),
                      )
                    : const Text('Load next 20 products',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w800)),
              ),
            ),
          if (_products.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Center(
                child: Text(
                  'Showing ${_products.length} products${_hasMore ? ' · More available' : ' · All products loaded'}',
                  style: const TextStyle(color: _muted, fontSize: 9),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _savedProductCard(_PreorderProduct product) {
    final variants = (product.data['variants'] as List?) ?? [];
    final quantityText = product.data['quantityType'] == 'variants'
        ? variants
            .map((v) => '${v['name']}: ${v['boxQuantity']} boxes')
            .join(' · ')
        : '${product.data['boxQuantity'] ?? 0} boxes';
    final additional =
        ((product.data['additionalImages'] as List?) ?? []).length;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _showImage(null, product.image, product.name),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: _NetworkPhoto(url: product.thumbnail, size: 72),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.categoryName.isEmpty
                    ? 'Uncategorized'
                    : product.categoryName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _pink,
                        fontSize: 9,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _dark,
                        fontSize: 12,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(quantityText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _muted, fontSize: 9)),
                Text('$additional additional image(s)',
                    style: const TextStyle(color: _muted, fontSize: 9)),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: _muted),
            onSelected: (value) {
              if (value == 'edit') {
                _openEditProduct(product);
              } else {
                _deleteProduct(product);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit product')),
              PopupMenuItem(value: 'delete', child: Text('Delete product')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quantityToggle(String value, ValueChanged<String> onChanged) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xffF6F0F3),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ToggleChoice(
              label: 'Single box quantity',
              selected: value == 'boxes',
              onTap: () => onChanged('boxes'),
            ),
          ),
          Expanded(
            child: _ToggleChoice(
              label: 'Variants',
              selected: value == 'variants',
              onTap: () => onChanged('variants'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _imagePickerTile({
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Uint8List? image,
    String? url,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: _line),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: SizedBox(
                height: 48,
                width: 48,
                child: image != null
                    ? Image.memory(image, fit: BoxFit.cover)
                    : (url != null && url.isNotEmpty
                        ? _NetworkPhoto(url: url, radius: 0)
                        : Container(
                            color: const Color(0xffFCEBF2),
                            child: const Icon(Icons.add_photo_alternate_outlined,
                                color: _pink),
                          )),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: _dark,
                          fontSize: 11,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(subtitle,
                      style: const TextStyle(color: _muted, fontSize: 9)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: _muted),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Models and reusable UI
// -----------------------------------------------------------------------------

class _PreorderCategory {
  const _PreorderCategory({required this.id, required this.data});
  final String id;
  final Map<String, dynamic> data;
  String get name =>
      (data['title'] ?? data['name'] ?? 'Untitled collection').toString();
  String get image =>
      (data['image'] ?? data['imageUrl'] ?? '').toString();
  int get showNumber => int.tryParse('${data['showNumber'] ?? 0}') ?? 0;
  _PreorderCategory copyWith({Uint8List? pendingImage}) => this;
}

class _PreorderProduct {
  const _PreorderProduct({required this.id, required this.data});
  final String id;
  final Map<String, dynamic> data;
  String get name => (data['productName'] ?? 'Untitled product').toString();
  String get image =>
      (data['image'] ?? data['mainImage'] ?? data['thumbnail'] ?? '').toString();
  String get thumbnail =>
      (data['thumbnail'] ?? data['image'] ?? data['mainImage'] ?? '').toString();
  String get categoryId => (data['categoryId'] ?? '').toString();
  String get categoryName => (data['categoryName'] ?? '').toString();
}

class _ProductDraft {
  _ProductDraft({
    required this.id,
    required this.name,
    required this.mainBytes,
    required this.fileName,
  }) {
    nameController.text = name;
  }

  final String id;
  String name;
  final Uint8List mainBytes;
  final String fileName;
  String quantityType = 'boxes';
  int? boxQuantity;
  final List<_VariantDraft> variants = [];
  final List<Uint8List> additionalBytes = [];
  final nameController = TextEditingController();
  final quantityController = TextEditingController();
  final descriptionController = TextEditingController();
  final variantNameController = TextEditingController();
  final variantQuantityController = TextEditingController();

  void dispose() {
    nameController.dispose();
    quantityController.dispose();
    descriptionController.dispose();
    variantNameController.dispose();
    variantQuantityController.dispose();
  }
}

class _VariantDraft {
  _VariantDraft({required this.name, required this.boxQuantity});
  String name;
  int boxQuantity;
}

class _ImageVariant {
  const _ImageVariant(
      this.key, this.filename, this.width, this.height, this.maxBytes, this.quality);
  final String key;
  final String filename;
  final int width;
  final int height;
  final int maxBytes;
  final int quality;
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, required this.margin});
  final Widget child;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: const Color(0xffF0E6EC)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xff241B2F).withOpacity(.035),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: child,
      );
}

class _StepHeading extends StatelessWidget {
  const _StepHeading({
    required this.number,
    required this.title,
    required this.subtitle,
    this.trailing,
  });
  final String number;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xffFCEBF2),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(number,
                style: const TextStyle(
                    color: Color(0xffE91E63),
                    fontSize: 11,
                    fontWeight: FontWeight.w900)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: Color(0xff241B2F),
                        fontSize: 14,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 3),
                Text(subtitle,
                    style: const TextStyle(
                        color: Color(0xff887985), fontSize: 10, height: 1.4)),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  color: Color(0xff4A3D4B),
                  fontSize: 10,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          child,
        ],
      );
}

class _CountPill extends StatelessWidget {
  const _CountPill(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xffFCEBF2),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Text(label,
            style: const TextStyle(
                color: Color(0xffE91E63),
                fontSize: 9,
                fontWeight: FontWeight.w800)),
      );
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 15),
        decoration: BoxDecoration(
          color: const Color(0xffFCF9FB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xffF0E6EC)),
        ),
        child: Column(
          children: [
            Icon(icon, color: const Color(0xffD99AB4), size: 28),
            const SizedBox(height: 8),
            Text(title,
                style: const TextStyle(
                    color: Color(0xff241B2F),
                    fontSize: 12,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Color(0xff887985), fontSize: 10)),
          ],
        ),
      );
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.busy = false,
    this.compact = false,
  });
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool busy;
  final bool compact;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: compact ? 39 : 47,
        child: ElevatedButton.icon(
          onPressed: busy ? null : onTap,
          icon: busy
              ? const SizedBox(
                  height: 15,
                  width: 15,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : Icon(icon ?? Icons.check_rounded, size: 17),
          label: Text(label,
              style: TextStyle(
                  fontSize: compact ? 10 : 12,
                  fontWeight: FontWeight.w800)),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xffE91E63),
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xffE7A7BE),
            elevation: 0,
            padding: EdgeInsets.symmetric(horizontal: compact ? 11 : 15),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
        ),
      );
}

class _ToggleChoice extends StatelessWidget {
  const _ToggleChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(.045),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    )
                  ]
                : [],
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected
                  ? const Color(0xffE91E63)
                  : const Color(0xff887985),
              fontSize: 9,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );
}

class _NetworkPhoto extends StatelessWidget {
  const _NetworkPhoto({required this.url, this.size, this.radius = 8});
  final String url;
  final double? size;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: size,
          height: size,
          child: url.isEmpty
              ? Container(
                  color: const Color(0xffFCEBF2),
                  child: const Icon(Icons.image_outlined,
                      color: Color(0xffD99AB4)),
                )
              : Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: const Color(0xffFCEBF2),
                    child: const Icon(Icons.broken_image_outlined,
                        color: Color(0xffD99AB4)),
                  ),
                  loadingBuilder: (context, child, progress) =>
                      progress == null
                          ? child
                          : Container(
                              color: const Color(0xffFCF5F8),
                              alignment: Alignment.center,
                              child: const SizedBox(
                                height: 16,
                                width: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  color: Color(0xffE91E63),
                                ),
                              ),
                            ),
                ),
        ),
      );
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.title,
    required this.subtitle,
    required this.child,
  });
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(
            top: 35, bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * .9),
          decoration: const BoxDecoration(
            color: Color(0xffFFFCFE),
            borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 25),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xffE9DDE4),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(title,
                    style: const TextStyle(
                        color: Color(0xff241B2F),
                        fontSize: 18,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(subtitle,
                    style: const TextStyle(
                        color: Color(0xff887985), fontSize: 11)),
                const SizedBox(height: 20),
                child,
              ],
            ),
          ),
        ),
      );
}

InputDecoration _inputDecoration(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xffB5A8B1), fontSize: 11),
      filled: true,
      fillColor: const Color(0xffFCFAFB),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: Color(0xffEEE5EB)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: Color(0xffEEE5EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: Color(0xffE91E63), width: 1.2),
      ),
    );
