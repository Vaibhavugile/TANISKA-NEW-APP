import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Future Customers CRM
///
/// Mirrors the website FutureCustomers screen:
/// - Reads `collections` and sorts by `showNumber`.
/// - Reads/writes/deletes `futureCustomers`.
/// - Stores the same Firestore field names and value types.
/// - Supports search, status/collection/role filters, sorting and pagination.
/// - Supports add, edit, call and WhatsApp actions.
class FutureCustomersScreen extends StatefulWidget {
  const FutureCustomersScreen({super.key});

  @override
  State<FutureCustomersScreen> createState() =>
      _FutureCustomersScreenState();
}

class _FutureCustomersScreenState extends State<FutureCustomersScreen> {
  static const Color _pink = Color(0xffE91E63);
  static const Color _dark = Color(0xff241B2F);
  static const Color _muted = Color(0xff887985);
  static const Color _canvas = Color(0xffFAF7F9);

  static const List<String> _statuses = [
    'New',
    'Contacted',
    'Interested',
    'Follow-up',
    'Converted',
    'Not Interested',
  ];

  // Same role keys and fallback labels as the website ROLE_CONFIG.
  static const Map<String, String> _fallbackRoles = {
    'retailer': 'Retail Customer',
    'wholesaler': 'Wholesaler',
    'distributor': 'Distributor',
    'dealer': 'Dealer',
    'vip': 'VIP Customer',
    'dropshipping': 'Dropshipping',
  };

  final _searchController = TextEditingController();

  List<_CollectionOption> _collections = [];
  List<_RoleOption> _roles = [];
  List<_Lead> _leads = [];

  bool _loadingCollections = true;
  bool _loadingLeads = true;
  bool _saving = false;

  String _collectionError = '';
  String _leadError = '';
  String _success = '';

  String _search = '';
  String _statusFilter = 'All';
  String _collectionFilter = 'All';
  String _roleFilter = 'All';
  String _sort = 'newest';

  int _page = 1;
  int _pageSize = 25;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _loadInitialData();
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final value = _searchController.text.trim();
    if (value == _search) return;
    setState(() {
      _search = value;
      _page = 1;
    });
  }

  Future<void> _loadInitialData() async {
    await Future.wait([
      _loadCollections(),
      _loadRoles(),
      _loadLeads(),
    ]);
  }

  Future<void> _loadCollections() async {
    setState(() {
      _loadingCollections = true;
      _collectionError = '';
    });

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('collections')
          .get();

      final rows = snapshot.docs
          .map((doc) => _CollectionOption(
                id: doc.id,
                name: (doc.data()['title'] ??
                        doc.data()['name'] ??
                        'Untitled collection')
                    .toString(),
                showNumber: _asInt(doc.data()['showNumber']),
              ))
          .toList()
        ..sort((a, b) => a.showNumber.compareTo(b.showNumber));

      if (!mounted) return;
      setState(() {
        _collections = rows;
        _loadingCollections = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _collectionError =
            'Could not load collections. Please refresh and try again.';
        _loadingCollections = false;
      });
    }
  }

  Future<void> _loadRoles() async {
    final fallback = _fallbackRoles.entries
        .map((entry) => _RoleOption(key: entry.key, label: entry.value))
        .toList();

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('appConfig')
          .doc('roles')
          .get();

      final data = snapshot.data() ?? {};
      final remote = data['roles'] is Map
          ? Map<String, dynamic>.from(data['roles'] as Map)
          : data;

      final configured = <_RoleOption>[];
      for (final entry in _fallbackRoles.entries) {
        final config = remote[entry.key];
        final label = config is Map
            ? (config['label'] ?? entry.value).toString()
            : entry.value;
        configured.add(_RoleOption(key: entry.key, label: label));
      }

      if (!mounted) return;
      setState(() => _roles = configured);
    } catch (_) {
      if (!mounted) return;
      setState(() => _roles = fallback);
    }
  }

  Future<void> _loadLeads() async {
    setState(() {
      _loadingLeads = true;
      _leadError = '';
    });

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('futureCustomers')
          .get();

      final rows = snapshot.docs
          .map((doc) => _Lead(id: doc.id, data: doc.data()))
          .toList()
        ..sort((a, b) => _dateMillis(b.data['createdAt'])
            .compareTo(_dateMillis(a.data['createdAt'])));

      if (!mounted) return;
      setState(() {
        _leads = rows;
        _loadingLeads = false;
        _page = 1;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _leadError =
            'Could not load future customers. Check Firestore permissions and try again.';
        _loadingLeads = false;
      });
    }
  }

  List<_Lead> get _filteredLeads {
    final query = _search.toLowerCase();

    final rows = _leads.where((lead) {
      final data = lead.data;
      final collections = _stringList(data['interestedCollectionNames'])
          .map((item) => item['name']?.toString() ?? '')
          .join(' ');
      final roles = _stringList(data['roleNames'])
          .map((item) => item['label']?.toString() ?? '')
          .join(' ');

      final searchText = [
        data['name'],
        data['phone'],
        data['notes'],
        collections,
        roles,
      ].join(' ').toLowerCase();

      final matchesSearch = query.isEmpty || searchText.contains(query);
      final matchesStatus = _statusFilter == 'All' ||
          (data['status'] ?? 'New').toString() == _statusFilter;
      final selectedCollections =
          (data['interestedCollections'] as List?)?.cast<String>() ?? [];
      final matchesCollection = _collectionFilter == 'All' ||
          selectedCollections.contains(_collectionFilter);
      final selectedRoles = (data['roles'] as List?)?.cast<String>() ?? [];
      final matchesRole =
          _roleFilter == 'All' || selectedRoles.contains(_roleFilter);

      return matchesSearch &&
          matchesStatus &&
          matchesCollection &&
          matchesRole;
    }).toList();

    rows.sort((a, b) {
      if (_sort == 'name') {
        return (a.data['name'] ?? '')
            .toString()
            .toLowerCase()
            .compareTo((b.data['name'] ?? '').toString().toLowerCase());
      }
      final comparison = _dateMillis(a.data['createdAt'])
          .compareTo(_dateMillis(b.data['createdAt']));
      return _sort == 'oldest' ? comparison : -comparison;
    });

    return rows;
  }

  int get _totalPages {
    final pages = (_filteredLeads.length / _pageSize).ceil();
    return pages < 1 ? 1 : pages;
  }

  List<_Lead> get _visibleLeads {
    final start = (_page - 1) * _pageSize;
    return _filteredLeads.skip(start).take(_pageSize).toList();
  }

  bool get _hasFilters =>
      _search.isNotEmpty ||
      _statusFilter != 'All' ||
      _collectionFilter != 'All' ||
      _roleFilter != 'All';

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _statusFilter = 'All';
      _collectionFilter = 'All';
      _roleFilter = 'All';
      _sort = 'newest';
      _page = 1;
    });
  }

  Future<void> _openLeadForm({_Lead? lead}) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LeadFormSheet(
        collections: _collections,
        roles: _roles,
        lead: lead,
      ),
    );

    if (result == true) {
      await _loadLeads();
      if (!mounted) return;
      setState(() {
        _success = lead == null
            ? 'Future customer saved successfully.'
            : 'Future customer updated successfully.';
      });
    }
  }

  Future<void> _deleteLead(_Lead lead) async {
    final name = (lead.data['name'] ?? 'this customer').toString();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text(
          'Delete customer?',
          style: TextStyle(
            color: _dark,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Delete "$name"? This action cannot be undone.',
          style: const TextStyle(color: _muted, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xffD6455D),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await FirebaseFirestore.instance
          .collection('futureCustomers')
          .doc(lead.id)
          .delete();

      if (!mounted) return;
      setState(() {
        _leads.removeWhere((item) => item.id == lead.id);
        _success = 'Future customer deleted.';
        if (_page > _totalPages) _page = _totalPages;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _leadError =
            'Could not delete this customer. Check Firestore permissions.';
      });
    }
  }

  Future<void> _updateLeadStatus(_Lead lead, String status) async {
    try {
      final now = Timestamp.now();
      final updates = <String, dynamic>{
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (status == 'Contacted') {
        updates['lastContactedAt'] = FieldValue.serverTimestamp();
      }
      await FirebaseFirestore.instance
          .collection('futureCustomers')
          .doc(lead.id)
          .update(updates);
      if (!mounted) return;
      setState(() {
        final index = _leads.indexWhere((item) => item.id == lead.id);
        if (index >= 0) {
          _leads[index] = _Lead(
            id: lead.id,
            data: {...lead.data, ...updates, 'updatedAt': now,
              if (status == 'Contacted') 'lastContactedAt': now},
          );
        }
        _success = 'Status updated to $status.';
      });
    } catch (_) {
      _showMessage('Could not update customer status.');
    }
  }

  Future<void> _scheduleLeadFollowUp(_Lead lead) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
      helpText: 'SELECT FOLLOW-UP DATE',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: _pink,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: _dark,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;

    final date = DateTime(picked.year, picked.month, picked.day, 10);
    final followUpAt = Timestamp.fromDate(date);
    try {
      await FirebaseFirestore.instance
          .collection('futureCustomers')
          .doc(lead.id)
          .update({
        'status': 'Follow-up',
        'followUpAt': followUpAt,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      setState(() {
        final index = _leads.indexWhere((item) => item.id == lead.id);
        if (index >= 0) {
          _leads[index] = _Lead(
            id: lead.id,
            data: {
              ...lead.data,
              'status': 'Follow-up',
              'followUpAt': followUpAt,
              'updatedAt': Timestamp.now(),
            },
          );
        }
        _success = 'Follow-up scheduled for ${picked.day}/${picked.month}/${picked.year}.';
      });
    } catch (_) {
      _showMessage('Could not schedule follow-up.');
    }
  }

  void _showLeadDetails(_Lead lead) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LeadDetailsSheet(
        lead: lead,
        collections: _collections,
        roles: _roles,
      ),
    );
  }

  Future<void> _launchPhone(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (!await launchUrl(uri)) _showMessage('Unable to open the phone app.');
  }

  Future<void> _launchWhatsApp(String phone) async {
    var digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) digits = '91$digits';
    if (digits.isEmpty) {
      _showMessage('This customer has no valid phone number.');
      return;
    }

    final uri = Uri.parse('https://wa.me/$digits');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      _showMessage('Unable to open WhatsApp.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: _dark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredLeads;
    final visible = _visibleLeads;

    return Scaffold(
      backgroundColor: _canvas,
      body: SafeArea(
        child: RefreshIndicator(
          color: _pink,
          onRefresh: _loadInitialData,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(child: _buildHeader()),
              SliverToBoxAdapter(child: _buildOverview()),
              SliverToBoxAdapter(child: _buildSearchAndFilters()),
              SliverToBoxAdapter(child: _buildListHeading(filtered.length)),
              if (_collectionError.isNotEmpty)
                SliverToBoxAdapter(
                  child: _inlineMessage(_collectionError, isError: true),
                ),
              if (_leadError.isNotEmpty)
                SliverToBoxAdapter(
                  child: _inlineMessage(_leadError, isError: true),
                ),
              if (_success.isNotEmpty)
                SliverToBoxAdapter(
                  child: _inlineMessage(_success, isError: false),
                ),
              if (_loadingCollections || _loadingLeads)
                SliverToBoxAdapter(child: _buildLoading()),
              if (!_loadingLeads && filtered.isEmpty)
                SliverToBoxAdapter(child: _buildEmpty()),
              if (!_loadingLeads && visible.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _LeadCard(
                          lead: visible[index],
                          collections: _collections,
                          roles: _roles,
                          onCall: () => _launchPhone(
                            (visible[index].data['phone'] ?? '').toString(),
                          ),
                          onWhatsApp: () => _launchWhatsApp(
                            (visible[index].data['phone'] ?? '').toString(),
                          ),
                          onEdit: () => _openLeadForm(lead: visible[index]),
                          onDelete: () => _deleteLead(visible[index]),
                          onFollowUp: () => _scheduleLeadFollowUp(visible[index]),
                          onMarkContacted: () =>
                              _updateLeadStatus(visible[index], 'Contacted'),
                          onDetails: () => _showLeadDetails(visible[index]),
                        ),
                      ),
                      childCount: visible.length,
                    ),
                  ),
                ),
              if (!_loadingLeads && filtered.isNotEmpty)
                SliverToBoxAdapter(child: _buildPagination(filtered.length)),
              const SliverToBoxAdapter(child: SizedBox(height: 105)),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loadingCollections
            ? null
            : () => _openLeadForm(),
        backgroundColor: _pink,
        foregroundColor: Colors.white,
        elevation: 4,
        icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
        label: const Text(
          'Add lead',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: Row(
        children: [
          _roundIconButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.maybePop(context),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CUSTOMER RELATIONSHIP MANAGEMENT',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Future Customers',
                  style: TextStyle(
                    color: _dark,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
          _roundIconButton(
            icon: Icons.refresh_rounded,
            onTap: _loadInitialData,
          ),
        ],
      ),
    );
  }

  Widget _buildOverview() {
    final total = _leads.length;
    final newCount = _leads.where((e) => (e.data['status'] ?? 'New') == 'New').length;
    final interested = _leads.where((e) => e.data['status'] == 'Interested').length;
    final converted = _leads.where((e) => e.data['status'] == 'Converted').length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xff302338), Color(0xff493044)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xff493044).withOpacity(.13),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.insights_rounded, color: Color(0xffF5B5CD), size: 17),
                SizedBox(width: 7),
                Text(
                  'Lead overview',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Spacer(),
                Icon(Icons.circle, color: Color(0xff7ED6A5), size: 7),
                SizedBox(width: 5),
                Text(
                  'CRM',
                  style: TextStyle(
                    color: Color(0xffE9DCE5),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _overviewMetric('All leads', total.toString()),
                _overviewDivider(),
                _overviewMetric('New', newCount.toString()),
                _overviewDivider(),
                _overviewMetric('Interested', interested.toString()),
                _overviewDivider(),
                _overviewMetric('Converted', converted.toString()),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _overviewMetric(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w900,
              letterSpacing: -.5,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xffD9C8D4),
              fontSize: 8,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _overviewDivider() => Container(
        height: 31,
        width: 1,
        margin: const EdgeInsets.symmetric(horizontal: 7),
        color: Colors.white.withOpacity(.14),
      );

  Widget _buildSearchAndFilters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        children: [
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xffF0E6EC)),
            ),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search name, phone, collection or notes',
                hintStyle: const TextStyle(
                  color: Color(0xffB3A5AD),
                  fontSize: 11,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: _pink,
                  size: 20,
                ),
                suffixIcon: _search.isEmpty
                    ? null
                    : IconButton(
                        onPressed: _searchController.clear,
                        icon: const Icon(Icons.close_rounded, size: 17),
                      ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _compactDropdown(
                  value: _statusFilter,
                  hint: 'Status',
                  items: ['All', ..._statuses],
                  onChanged: (value) => setState(() {
                    _statusFilter = value ?? 'All';
                    _page = 1;
                  }),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _compactDropdown(
                  value: _collectionFilter,
                  hint: 'Collection',
                  items: [
                    'All',
                    ..._collections.map((item) => item.id),
                  ],
                  labels: {
                    'All': 'All collections',
                    for (final item in _collections) item.id: item.name,
                  },
                  onChanged: (value) => setState(() {
                    _collectionFilter = value ?? 'All';
                    _page = 1;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: _compactDropdown(
                  value: _roleFilter,
                  hint: 'Buyer type',
                  items: ['All', ..._roles.map((item) => item.key)],
                  labels: {
                    'All': 'All buyer types',
                    for (final item in _roles) item.key: item.label,
                  },
                  onChanged: (value) => setState(() {
                    _roleFilter = value ?? 'All';
                    _page = 1;
                  }),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _compactDropdown(
                  value: _sort,
                  hint: 'Sort',
                  items: const ['newest', 'oldest', 'name'],
                  labels: const {
                    'newest': 'Recently added',
                    'oldest': 'Oldest first',
                    'name': 'Customer name',
                  },
                  onChanged: (value) => setState(() {
                    _sort = value ?? 'newest';
                    _page = 1;
                  }),
                ),
              ),
            ],
          ),
          if (_hasFilters)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _clearFilters,
                icon: const Icon(Icons.filter_alt_off_rounded, size: 14),
                label: const Text('Clear filters'),
                style: TextButton.styleFrom(
                  foregroundColor: _pink,
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                  textStyle: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _compactDropdown({
    required String value,
    required String hint,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    Map<String, String> labels = const {},
  }) {
    final safeValue = items.contains(value) ? value : 'All';
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xffF0E6EC)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: safeValue,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 17),
          style: const TextStyle(
            color: _dark,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
          items: items
              .map((item) => DropdownMenuItem(
                    value: item,
                    child: Text(
                      labels[item] ?? item,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildListHeading(int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 7),
      child: Row(
        children: [
          const Icon(Icons.people_alt_outlined, color: _pink, size: 17),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              '$count matching ${count == 1 ? 'customer' : 'customers'}',
              style: const TextStyle(
                color: _dark,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            '${_leads.length} saved',
            style: const TextStyle(
              color: _muted,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPagination(int count) {
    final start = (_page - 1) * _pageSize + 1;
    final end = (_page * _pageSize).clamp(0, count);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: const Color(0xffF0E6EC)),
        ),
        child: Row(
          children: [
            Text(
              '$start–$end of $count',
              style: const TextStyle(
                color: _muted,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            const Text('Rows', style: TextStyle(color: _muted, fontSize: 10)),
            const SizedBox(width: 5),
            DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: _pageSize,
                isDense: true,
                items: const [25, 50, 100]
                    .map((n) => DropdownMenuItem(
                          value: n,
                          child: Text('$n',
                              style: const TextStyle(fontSize: 10)),
                        ))
                    .toList(),
                onChanged: (value) => setState(() {
                  _pageSize = value ?? 25;
                  _page = 1;
                }),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: _page > 1 ? () => setState(() => _page = 1) : null,
              icon: const Icon(Icons.first_page_rounded, size: 18),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: _page > 1 ? () => setState(() => _page--) : null,
              icon: const Icon(Icons.chevron_left_rounded, size: 18),
            ),
            Text(
              '$_page/$_totalPages',
              style: const TextStyle(
                color: _dark,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: _page < _totalPages
                  ? () => setState(() => _page++)
                  : null,
              icon: const Icon(Icons.chevron_right_rounded, size: 18),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: _page < _totalPages
                  ? () => setState(() => _page = _totalPages)
                  : null,
              icon: const Icon(Icons.last_page_rounded, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: List.generate(
          4,
          (_) => Container(
            height: 116,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: const Color(0xffF0E6EC)),
            ),
            child: const Center(
              child: LinearProgressIndicator(
                minHeight: 2,
                color: _pink,
                backgroundColor: Color(0xffF9E7EF),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 34, 24, 28),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
              color: Color(0xffFCEBF2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _hasFilters
                  ? Icons.filter_alt_off_rounded
                  : Icons.person_search_rounded,
              color: _pink,
              size: 32,
            ),
          ),
          const SizedBox(height: 15),
          Text(
            _hasFilters ? 'No matching customers' : 'No future customers yet',
            style: const TextStyle(
              color: _dark,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _hasFilters
                ? 'Try changing your search or filters.'
                : 'Add a potential buyer to start building your customer pipeline.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _muted,
              fontSize: 11,
              height: 1.5,
            ),
          ),
          if (_hasFilters)
            TextButton(
              onPressed: _clearFilters,
              child: const Text(
                'Clear all filters',
                style: TextStyle(color: _pink, fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
  }

  Widget _inlineMessage(String message, {required bool isError}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 5, 16, 5),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: isError ? const Color(0xffFFF0F0) : const Color(0xffECF8F1),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          children: [
            Icon(
              isError ? Icons.error_outline_rounded : Icons.check_circle_outline,
              color: isError ? const Color(0xffC33D4B) : const Color(0xff258454),
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: isError
                      ? const Color(0xffA52D3A)
                      : const Color(0xff23764C),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (!isError)
              InkWell(
                onTap: () => setState(() => _success = ''),
                child: const Icon(Icons.close, size: 15),
              ),
          ],
        ),
      ),
    );
  }

  Widget _roundIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          width: 41,
          height: 41,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: const Color(0xffF0E6EC)),
          ),
          child: Icon(icon, color: _dark, size: 19),
        ),
      ),
    );
  }

  static int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static int _dateMillis(dynamic value) {
    if (value is Timestamp) return value.millisecondsSinceEpoch;
    if (value is DateTime) return value.millisecondsSinceEpoch;
    if (value is Map && value['seconds'] is num) {
      return (value['seconds'] as num).toInt() * 1000;
    }
    return 0;
  }

  static List<Map<String, dynamic>> _stringList(dynamic value) {
    if (value is! List) return [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}

class _CollectionOption {
  final String id;
  final String name;
  final int showNumber;

  const _CollectionOption({
    required this.id,
    required this.name,
    required this.showNumber,
  });
}

class _RoleOption {
  final String key;
  final String label;

  const _RoleOption({required this.key, required this.label});
}

class _Lead {
  final String id;
  final Map<String, dynamic> data;

  const _Lead({required this.id, required this.data});
}

class _LeadCard extends StatelessWidget {
  const _LeadCard({
    required this.lead,
    required this.collections,
    required this.roles,
    required this.onCall,
    required this.onWhatsApp,
    required this.onEdit,
    required this.onDelete,
    required this.onFollowUp,
    required this.onMarkContacted,
    required this.onDetails,
  });

  final _Lead lead;
  final List<_CollectionOption> collections;
  final List<_RoleOption> roles;
  final VoidCallback onCall;
  final VoidCallback onWhatsApp;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onFollowUp;
  final VoidCallback onMarkContacted;
  final VoidCallback onDetails;

  static const Color _pink = Color(0xffE91E63);
  static const Color _dark = Color(0xff241B2F);
  static const Color _muted = Color(0xff887985);

  @override
  Widget build(BuildContext context) {
    final data = lead.data;
    final name = (data['name'] ?? 'Unnamed customer').toString();
    final phone = (data['phone'] ?? '—').toString();
    final status = (data['status'] ?? 'New').toString();
    final price = data['estimatedBuyingPrice'];
    final note = (data['notes'] ?? '').toString();

    final storedNames = _asMapList(data['interestedCollectionNames'])
        .map((e) => (e['name'] ?? '').toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final fallbackNames = ((data['interestedCollections'] as List?) ?? [])
        .map((id) => collections.where((c) => c.id == id).map((c) => c.name).firstOrNull ?? '')
        .where((e) => e.isNotEmpty)
        .toList();
    final collectionNames = storedNames.isNotEmpty ? storedNames : fallbackNames;

    final storedRoles = _asMapList(data['roleNames']);
    final roleLabels = storedRoles.isNotEmpty
        ? storedRoles.map((e) => (e['label'] ?? '').toString()).toList()
        : ((data['roles'] as List?) ?? [])
            .map((key) => roles.where((r) => r.key == key).map((r) => r.label).firstOrNull ?? key.toString())
            .toList();

    final statusColor = _statusColor(status);

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xffF0E6EC)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xff3D2030).withOpacity(.035),
            blurRadius: 13,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 39,
                height: 39,
                decoration: BoxDecoration(
                  color: const Color(0xffFCEBF2),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.person_outline_rounded,
                    color: _pink, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _dark,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      phone,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          if (collectionNames.isNotEmpty)
            _infoLine(
              Icons.collections_bookmark_outlined,
              collectionNames.join(', '),
            ),
          if (roleLabels.isNotEmpty) ...[
            const SizedBox(height: 6),
            _infoLine(Icons.storefront_outlined, roleLabels.join(', ')),
          ],
          if (price != null && price.toString().isNotEmpty) ...[
            const SizedBox(height: 6),
            _infoLine(
              Icons.currency_rupee_rounded,
              'Estimated buying: ₹${_formatPrice(price)}',
            ),
          ],
          if (note.isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _muted,
                fontSize: 10,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 11),
          // Quick CRM actions: always visible on every customer card.
          Row(
            children: [
              Expanded(
                child: _actionButton(
                  icon: Icons.event_available_rounded,
                  label: 'Follow-up',
                  color: const Color(0xffB36B24),
                  onTap: onFollowUp,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _actionButton(
                  icon: Icons.check_circle_outline_rounded,
                  label: 'Contacted',
                  color: const Color(0xff3977C5),
                  onTap: onMarkContacted,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _actionButton(
                  icon: Icons.visibility_outlined,
                  label: 'Details',
                  color: const Color(0xff8055A5),
                  onTap: onDetails,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: Color(0xffF1EAF0)),
          const SizedBox(height: 8),
          Row(
            children: [
              _actionButton(
                icon: Icons.call_rounded,
                label: 'Call',
                color: const Color(0xff258454),
                onTap: onCall,
              ),
              const SizedBox(width: 7),
              _actionButton(
                icon: Icons.chat_rounded,
                label: 'WhatsApp',
                color: const Color(0xff159B65),
                onTap: onWhatsApp,
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Edit',
                visualDensity: VisualDensity.compact,
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18, color: _pink),
              ),
              IconButton(
                tooltip: 'Delete',
                visualDensity: VisualDensity.compact,
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 19, color: Color(0xffC65B68)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoLine(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 13, color: _pink),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xff6F626B),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color.withOpacity(.08),
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          child: Row(
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'new':
        return const Color(0xff3977C5);
      case 'contacted':
        return const Color(0xff8A63B8);
      case 'interested':
        return const Color(0xffD17A25);
      case 'follow-up':
        return const Color(0xffB36B24);
      case 'converted':
        return const Color(0xff258454);
      case 'not interested':
        return const Color(0xffB64D5B);
      default:
        return _muted;
    }
  }

  static List<Map<String, dynamic>> _asMapList(dynamic value) {
    if (value is! List) return [];
    return value
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  static String _formatPrice(dynamic value) {
    final number = value is num ? value : num.tryParse(value.toString());
    if (number == null) return '—';
    return number.toStringAsFixed(number % 1 == 0 ? 0 : 2);
  }
}

class _LeadDetailsSheet extends StatelessWidget {
  const _LeadDetailsSheet({
    required this.lead,
    required this.collections,
    required this.roles,
  });

  final _Lead lead;
  final List<_CollectionOption> collections;
  final List<_RoleOption> roles;

  static const Color _pink = Color(0xffE91E63);
  static const Color _dark = Color(0xff241B2F);
  static const Color _muted = Color(0xff887985);

  String _dateLabel(dynamic value) {
    DateTime? date;
    if (value is Timestamp) date = value.toDate();
    if (value is DateTime) date = value;
    if (date == null) return 'Not scheduled';
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final data = lead.data;
    final name = (data['name'] ?? 'Unnamed customer').toString();
    final phone = (data['phone'] ?? '—').toString();
    final status = (data['status'] ?? 'New').toString();
    final notes = (data['notes'] ?? '').toString().trim();
    final price = data['estimatedBuyingPrice'];
    final collectionIds = (data['interestedCollections'] as List? ?? [])
        .map((e) => e.toString()).toSet();
    final collectionNames = collections
        .where((item) => collectionIds.contains(item.id))
        .map((item) => item.name).toList();
    final roleKeys = (data['roles'] as List? ?? [])
        .map((e) => e.toString()).toSet();
    final roleNames = roles
        .where((item) => roleKeys.contains(item.key))
        .map((item) => item.label).toList();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * .82,
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      decoration: const BoxDecoration(
        color: Color(0xffFFFCFE),
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38, height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xffE9DDE4),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 48, height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xffFCEBF2),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(Icons.person_rounded, color: _pink, size: 25),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(
                        color: _dark, fontSize: 17, fontWeight: FontWeight.w900,
                      )),
                      const SizedBox(height: 3),
                      Text(phone, style: const TextStyle(color: _muted, fontSize: 12)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xffFCEBF2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(status, style: const TextStyle(
                    color: _pink, fontSize: 10, fontWeight: FontWeight.w800,
                  )),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Text('CUSTOMER INFORMATION', style: TextStyle(
              color: _muted, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1,
            )),
            const SizedBox(height: 10),
            _detailRow(Icons.collections_bookmark_outlined, 'Interested collections',
                collectionNames.isEmpty ? 'Not specified' : collectionNames.join(', ')),
            _detailRow(Icons.storefront_outlined, 'Buyer type',
                roleNames.isEmpty ? 'Not specified' : roleNames.join(', ')),
            _detailRow(Icons.currency_rupee_rounded, 'Estimated buying price',
                price == null || price.toString().isEmpty ? 'Not specified' : '₹$price'),
            _detailRow(Icons.event_available_outlined, 'Follow-up date',
                _dateLabel(data['followUpAt'])),
            _detailRow(Icons.phone_callback_outlined, 'Last contacted',
                _dateLabel(data['lastContactedAt'])),
            const SizedBox(height: 18),
            const Text('NOTES', style: TextStyle(
              color: _muted, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1,
            )),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: const Color(0xffF0E6EC)),
              ),
              child: Text(
                notes.isEmpty ? 'No notes added for this customer.' : notes,
                style: const TextStyle(color: _dark, fontSize: 12, height: 1.5),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _pink,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Close details'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: _pink),
          const SizedBox(width: 10),
          SizedBox(
            width: 125,
            child: Text(title, style: const TextStyle(
              color: _muted, fontSize: 11, fontWeight: FontWeight.w700,
            )),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(
              color: _dark, fontSize: 11, fontWeight: FontWeight.w600,
            )),
          ),
        ],
      ),
    );
  }
}

class _LeadFormSheet extends StatefulWidget {
  const _LeadFormSheet({
    required this.collections,
    required this.roles,
    this.lead,
  });

  final List<_CollectionOption> collections;
  final List<_RoleOption> roles;
  final _Lead? lead;

  @override
  State<_LeadFormSheet> createState() => _LeadFormSheetState();
}

class _LeadFormSheetState extends State<_LeadFormSheet> {
  static const Color _pink = Color(0xffE91E63);
  static const Color _dark = Color(0xff241B2F);
  static const Color _muted = Color(0xff887985);

  // Keep the form's status options in this State's scope.
  static const List<String> _statuses = [
    'New',
    'Contacted',
    'Interested',
    'Follow-up',
    'Converted',
    'Not Interested',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _priceController;
  late final TextEditingController _notesController;

  late Set<String> _selectedCollections;
  late Set<String> _selectedRoles;
  late String _status;

  bool _saving = false;
  String _error = '';

  bool get _editing => widget.lead != null;

  @override
  void initState() {
    super.initState();
    final data = widget.lead?.data ?? {};
    _nameController = TextEditingController(text: data['name']?.toString() ?? '');
    _phoneController = TextEditingController(text: data['phone']?.toString() ?? '');
    _priceController = TextEditingController(
      text: data['estimatedBuyingPrice']?.toString() ?? '',
    );
    _notesController = TextEditingController(text: data['notes']?.toString() ?? '');
    _selectedCollections =
        ((data['interestedCollections'] as List?) ?? []).map((e) => e.toString()).toSet();
    _selectedRoles =
        ((data['roles'] as List?) ?? []).map((e) => e.toString()).toSet();
    _status = (data['status'] ?? 'New').toString();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _priceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final normalizedPhone =
        _phoneController.text.trim().replaceAll(RegExp(r'[^\d+]'), '');
    final digitsOnly = normalizedPhone.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.length < 7 || digitsOnly.length > 15) {
      setState(() => _error = 'Enter a valid phone number (7–15 digits).');
      return;
    }
    if (_selectedCollections.isEmpty) {
      setState(() => _error = 'Select at least one interested collection.');
      return;
    }

    final priceText = _priceController.text.trim();
    final price = priceText.isEmpty ? null : double.tryParse(priceText);
    if (priceText.isNotEmpty && (price == null || price < 0)) {
      setState(() => _error = 'Enter a valid estimated buying price.');
      return;
    }

    final selectedCollectionNames = widget.collections
        .where((item) => _selectedCollections.contains(item.id))
        .map((item) => {'id': item.id, 'name': item.name})
        .toList();

    final selectedRoleNames = widget.roles
        .where((item) => _selectedRoles.contains(item.key))
        .map((item) => {'key': item.key, 'label': item.label})
        .toList();

    final payload = <String, dynamic>{
      'name': _nameController.text.trim(),
      'phone': normalizedPhone,
      'phoneDigits': digitsOnly,
      'interestedCollections': _selectedCollections.toList(),
      'interestedCollectionNames': selectedCollectionNames,
      'roles': _selectedRoles.toList(),
      'roleNames': selectedRoleNames,
      'estimatedBuyingPrice': price,
      'status': _status,
      'notes': _notesController.text.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    setState(() {
      _saving = true;
      _error = '';
    });

    try {
      final reference = FirebaseFirestore.instance.collection('futureCustomers');
      if (_editing) {
        await reference.doc(widget.lead!.id).update(payload);
      } else {
        await reference.add({
          ...payload,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error =
            'Could not save this customer. Check Firestore permissions and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * .94,
      ),
      decoration: const BoxDecoration(
        color: Color(0xffFCF9FB),
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Column(
          children: [
            Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 8),
              decoration: BoxDecoration(
                color: const Color(0xffDDCFD6),
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 7, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _editing ? 'UPDATE CUSTOMER RECORD' : 'CUSTOMER CRM',
                          style: const TextStyle(
                            color: _pink,
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _editing ? 'Edit lead' : 'Add new lead',
                          style: const TextStyle(
                            color: _dark,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'Buyer details, interests and follow-up information',
                          style: TextStyle(color: _muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xffEFE6EC)),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(17, 14, 17, 18),
                  children: [
                    _sectionLabel('CUSTOMER DETAILS', Icons.person_outline_rounded),
                    const SizedBox(height: 10),
                    _textField(
                      controller: _nameController,
                      label: 'Customer name *',
                      hint: 'Enter customer name',
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'Enter the customer name.'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    _textField(
                      controller: _phoneController,
                      label: 'Phone number *',
                      hint: '+91 98765 43210',
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 10),
                    _textField(
                      controller: _priceController,
                      label: 'Estimated buying price (₹)',
                      hint: 'Expected order value',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                    const SizedBox(height: 10),
                    _dropdownField(
                      label: 'Lead status',
                      value: _status,
                      items: _statuses,
                      onChanged: (value) => setState(() => _status = value ?? 'New'),
                    ),
                    const SizedBox(height: 18),
                    _sectionLabel('INTERESTED COLLECTIONS *', Icons.collections_bookmark_outlined),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Text(
                          '${_selectedCollections.length} of ${widget.collections.length} selected',
                          style: const TextStyle(color: _muted, fontSize: 10),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: widget.collections.isEmpty
                              ? null
                              : () => setState(() {
                                    if (_selectedCollections.length ==
                                        widget.collections.length) {
                                      _selectedCollections.clear();
                                    } else {
                                      _selectedCollections
                                        ..clear()
                                        ..addAll(widget.collections.map((e) => e.id));
                                    }
                                  }),
                          child: Text(
                            _selectedCollections.length == widget.collections.length
                                ? 'Deselect all'
                                : 'Select all',
                            style: const TextStyle(
                              color: _pink,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (widget.collections.isEmpty)
                      const Text(
                        'No collections available.',
                        style: TextStyle(color: _muted, fontSize: 11),
                      )
                    else
                      _choiceWrap(
                        options: widget.collections
                            .map((e) => _ChoiceOption(e.id, e.name))
                            .toList(),
                        selected: _selectedCollections,
                        onTap: (id) => setState(() {
                          _selectedCollections.contains(id)
                              ? _selectedCollections.remove(id)
                              : _selectedCollections.add(id);
                        }),
                      ),
                    const SizedBox(height: 18),
                    _sectionLabel('CUSTOMER ROLE / BUYER TYPE', Icons.storefront_outlined),
                    const SizedBox(height: 9),
                    _choiceWrap(
                      options: widget.roles
                          .map((e) => _ChoiceOption(e.key, e.label))
                          .toList(),
                      selected: _selectedRoles,
                      onTap: (id) => setState(() {
                        _selectedRoles.contains(id)
                            ? _selectedRoles.remove(id)
                            : _selectedRoles.add(id);
                      }),
                    ),
                    const SizedBox(height: 18),
                    _textField(
                      controller: _notesController,
                      label: 'Notes / requirements',
                      hint: 'Interested designs, quantity, preferred price, follow-up details…',
                      maxLines: 4,
                    ),
                    if (_error.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: const Color(0xffFFF0F0),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _error,
                          style: const TextStyle(
                            color: Color(0xffB42318),
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(17, 11, 17, 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xffEFE6EC))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () {
                              _nameController.clear();
                              _phoneController.clear();
                              _priceController.clear();
                              _notesController.clear();
                              setState(() {
                                _selectedCollections.clear();
                                _selectedRoles.clear();
                                _status = 'New';
                                _error = '';
                              });
                            },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _muted,
                        side: const BorderSide(color: Color(0xffE9DDE4)),
                        minimumSize: const Size(0, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Clear form'),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_rounded, size: 17),
                      label: Text(
                        _saving
                            ? 'Saving…'
                            : _editing
                                ? 'Update customer'
                                : 'Save future customer',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: _pink,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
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

  Widget _sectionLabel(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 15, color: _pink),
        const SizedBox(width: 7),
        Text(
          title,
          style: const TextStyle(
            color: _dark,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: .35,
          ),
        ),
      ],
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required String hint,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xff554651),
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          maxLength: maxLines > 1 ? 2000 : null,
          validator: validator,
          style: const TextStyle(color: _dark, fontSize: 12),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xffB6A9B1), fontSize: 11),
            counterText: '',
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: Color(0xffE9DFE5)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: Color(0xffE9DFE5)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: _pink, width: 1.2),
            ),
          ),
        ),
      ],
    );
  }

  Widget _dropdownField({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xff554651),
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: const Color(0xffE9DFE5)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              items: items
                  .map((item) => DropdownMenuItem(
                        value: item,
                        child: Text(item,
                            style: const TextStyle(fontSize: 12)),
                      ))
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _choiceWrap({
    required List<_ChoiceOption> options,
    required Set<String> selected,
    required ValueChanged<String> onTap,
  }) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: options.map((option) {
        final active = selected.contains(option.key);
        return Material(
          color: active ? const Color(0xffFCEAF1) : Colors.white,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            onTap: () => onTap(option.key),
            borderRadius: BorderRadius.circular(9),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: active ? const Color(0xffEFA9C4) : const Color(0xffE9DFE5),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    active
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    size: 13,
                    color: active ? _pink : const Color(0xffB8AAB2),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    option.label,
                    style: TextStyle(
                      color: active ? _pink : const Color(0xff665762),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _ChoiceOption {
  final String key;
  final String label;

  const _ChoiceOption(this.key, this.label);
}


extension _FirstOrNullExtension<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    return iterator.moveNext() ? iterator.current : null;
  }
}
