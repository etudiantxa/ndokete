import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/hive_service.dart';

class StockPage extends StatefulWidget {
  const StockPage({super.key});

  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  List<dynamic> _items = [];
  bool _loading = true;
  String _selectedCategory = 'Tout';
  final List<String> _categories = ['Tout', 'Tissus', 'Fils', 'Cuir', 'Perles'];

  @override
  void initState() {
    super.initState();
    _loadStock();
  }

  void _showAddStockDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final quantityCtrl = TextEditingController();
    final unitCtrl = TextEditingController(text: 'm');
    final thresholdCtrl = TextEditingController(text: '5');
    final costPerUnitCtrl = TextEditingController();
    final supplierCtrl = TextEditingController();
    final Map<String, String> categoryPhotos = {
      'Tissus': 'https://images.unsplash.com/photo-1584917865442-de89df76afd3?w=800',
      'Fils': 'https://images.unsplash.com/photo-1606760227091-3dd870d97f1d?w=800',
      'Cuir': 'https://images.unsplash.com/photo-1599839575945-a9e5af0c3fae?w=800',
      'Perles': 'https://images.unsplash.com/photo-1535632066927-ab7c9ab60908?w=800',
    };
    String? selectedCategory = _categories.firstWhere((c) => c != 'Tout');
    String? photoUrl = categoryPhotos[selectedCategory];
    bool loading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardDark,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Ajouter au Stock',
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              TextFormField(
                controller: nameCtrl,
                autofocus: true,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: const InputDecoration(labelText: 'Nom de la matière'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: selectedCategory,
                dropdownColor: AppColors.cardDark,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: const InputDecoration(labelText: 'Catégorie'),
                items: _categories.where((c) => c != 'Tout').map((c) =>
                    DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setSheetState(() {
                  selectedCategory = v;
                  if (v != null && categoryPhotos.containsKey(v)) {
                    photoUrl = categoryPhotos[v];
                  }
                }),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextFormField(
                    controller: quantityCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Quantité'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: unitCtrl,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Unité (m, u, kg...)'),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextFormField(
                    controller: thresholdCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Seuil d\'alerte'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: costPerUnitCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Prix d\'achat/unité (FCFA)'),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              TextFormField(
                controller: supplierCtrl,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: const InputDecoration(labelText: 'Fournisseur / Emplacement (ex: Marché HLM)'),
              ),
              const SizedBox(height: 12),
              const Text('Photo de l’article par catégorie', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              const SizedBox(height: 6),
              Row(
                children: [
                  if (photoUrl != null && photoUrl!.isNotEmpty)
                    Container(
                      width: 50,
                      height: 50,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        image: DecorationImage(image: NetworkImage(photoUrl!), fit: BoxFit.cover),
                      ),
                    ),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.primary),
                      onPressed: () {
                        showModalBottomSheet(
                          context: ctx,
                          backgroundColor: AppColors.surfaceDark,
                          builder: (sheetCtx) => Container(
                            padding: const EdgeInsets.all(20),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: categoryPhotos.entries.map((entry) => GestureDetector(
                                onTap: () {
                                  setSheetState(() => photoUrl = entry.value);
                                  Navigator.pop(sheetCtx);
                                },
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.network(entry.value, width: 70, height: 70, fit: BoxFit.cover),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(entry.key, style: const TextStyle(color: AppColors.textPrimary, fontSize: 11)),
                                  ],
                                ),
                              )).toList(),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Choisir parmi les 4 photos types'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: loading ? null : () async {
                  setSheetState(() => loading = true);
                  try {
                    final client = getIt<ApiClient>();
                    await client.post('/artisans/stock', data: {
                      'name': nameCtrl.text,
                      'category': selectedCategory,
                      'quantity': double.tryParse(quantityCtrl.text) ?? 0,
                      'unit': unitCtrl.text,
                      'alertThreshold': double.tryParse(thresholdCtrl.text) ?? 5,
                      'costPerUnit': int.tryParse(costPerUnitCtrl.text) ?? 0,
                      if (supplierCtrl.text.isNotEmpty) 'supplier': supplierCtrl.text,
                      if (photoUrl != null) 'photo': photoUrl,
                    });
                    _loadStock();
                    if (ctx.mounted) Navigator.pop(ctx);
                  } catch (_) {
                    setSheetState(() => loading = false);
                  }
                },
                child: loading
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                    : const Text('Ajouter'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteItem(String itemId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardDark,
        title: const Text('Supprimer cet article', style: TextStyle(color: AppColors.textPrimary)),
        content: const Text('Voulez-vous vraiment supprimer cet article de l’inventaire ?', style: TextStyle(color: AppColors.textSecondary)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      final client = getIt<ApiClient>();
      await client.delete('/artisans/stock/$itemId');
      _loadStock();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Article supprimé du stock'), backgroundColor: AppColors.success),
        );
      }
    } catch (_) {}
  }

  Future<void> _loadStock([String? category]) async {
    if (!mounted) return;

    final targetCategory = category ?? _selectedCategory;

    // 1. Filtrage instantané du cache local par catégorie (0 ms)
    final cachedAll = HiveService.getAllItems(HiveService.stockBox);
    if (cachedAll.isNotEmpty) {
      var filtered = cachedAll;
      if (targetCategory != 'Tout') {
        filtered = filtered.where((item) => item['category'] == targetCategory).toList();
      }
      setState(() {
        _items = filtered;
        _loading = false;
      });
    } else {
      setState(() => _loading = true);
    }

    try {
      final client = getIt<ApiClient>();
      final params = <String, dynamic>{};
      if (targetCategory != 'Tout') params['category'] = targetCategory;
      final response = await client.get('/artisans/stock', params: params);
      final fetchedItems = (response.data as Map)['data'] as List? ?? [];

      for (final item in fetchedItems) {
        if (item is Map && item['id'] != null) {
          await HiveService.saveItem(HiveService.stockBox, item['id'].toString(), Map<String, dynamic>.from(item as Map));
        }
      }

      if (mounted) {
        setState(() {
          _items = fetchedItems;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        title: const Text('Inventaire des Matières Premières'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () {},
          ),
        ],
      ),
      body: Column(
        children: [
          // Filtres de catégories
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: _categories.map((cat) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () {
                    setState(() => _selectedCategory = cat);
                    _loadStock(cat == 'Tout' ? null : cat);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: _selectedCategory == cat ? AppColors.primary : AppColors.cardDark,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      cat,
                      style: TextStyle(
                        color: _selectedCategory == cat ? Colors.black : AppColors.textSecondary,
                        fontWeight: _selectedCategory == cat ? FontWeight.w600 : FontWeight.normal,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              )).toList(),
            ),
          ),

          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                : RefreshIndicator(
                    onRefresh: () => _loadStock(_selectedCategory == 'Tout' ? null : _selectedCategory),
                    color: AppColors.primary,
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _items.length,
                      itemBuilder: (_, i) {
                        final itemMap = _items[i] as Map<String, dynamic>;
                        return _StockItemCard(
                          item: itemMap,
                          onTap: () => context.push('/stock/${itemMap['id']}'),
                          onDelete: () => _deleteItem(itemMap['id'] as String),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surfaceDark,
          border: Border(top: BorderSide(color: AppColors.dividerDark)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _NavTab(
              icon: Icons.inventory_2_outlined,
              label: 'Stock',
              selected: true,
              onTap: () => _loadStock(
                  _selectedCategory == 'Tout' ? null : _selectedCategory),
            ),
            _NavTab(icon: Icons.receipt_long_outlined, label: 'Commandes', selected: false, onTap: () => context.push('/orders')),
            _NavTab(icon: Icons.people_outline, label: 'Clients', selected: false, onTap: () => context.push('/clients')),
            _NavTab(icon: Icons.person_outline, label: 'Profil', selected: false, onTap: () => context.push('/profile')),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        onPressed: () => _showAddStockDialog(context),
        child: const Icon(Icons.add, color: Colors.black),
      ),
    );
  }
}

class _StockItemCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _StockItemCard({
    required this.item,
    required this.onTap,
    required this.onDelete,
  });

  bool get _isLow {
    final qty = (item['quantity'] as num).toDouble();
    final threshold = (item['alertThreshold'] as num).toDouble();
    return qty <= threshold;
  }

  bool get _isCritical {
    final qty = (item['quantity'] as num).toDouble();
    final threshold = (item['alertThreshold'] as num).toDouble();
    return qty <= threshold * 0.5;
  }

  double get _stockPercentage {
    final qty = (item['quantity'] as num).toDouble();
    final threshold = (item['alertThreshold'] as num).toDouble();
    return (qty / (threshold * 2)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final qty = item['quantity'];
    final unit = item['unit'] as String;
    final category = item['category'] as String;
    final createdAt = DateTime.tryParse(item['createdAt'] as String? ?? '');
    final dateStr = createdAt != null ? DateFormat('dd MMM yyyy à HH:mm', 'fr_FR').format(createdAt) : '';
    final author = item['authorName'] as String?;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardDark,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isCritical ? AppColors.error.withValues(alpha: 0.4) : AppColors.dividerDark,
          ),
        ),
        child: Row(
          children: [
            // Image / Icone matière
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: AppColors.surfaceDark,
                borderRadius: BorderRadius.circular(12),
                image: item['photo'] != null && item['photo'].toString().isNotEmpty
                    ? DecorationImage(image: NetworkImage(item['photo']), fit: BoxFit.cover)
                    : null,
              ),
              child: item['photo'] == null || item['photo'].toString().isEmpty
                  ? Icon(
                      _categoryIcon(category),
                      color: AppColors.primary,
                      size: 28,
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['name'] as String,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item['category'] as String? ?? 'Matière'}${item['costPerUnit'] != null && (item['costPerUnit'] as num) > 0 ? ' · ${NumberFormat('#,###', 'fr_FR').format(item['costPerUnit'])} F/$unit' : ''}${item['supplier'] != null && item['supplier'].toString().isNotEmpty ? ' · 📍 ${item['supplier']}' : ''}',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '$qty $unit',
                        style: TextStyle(
                          color: _isCritical ? AppColors.error : AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 20),
                        tooltip: 'Supprimer cet article',
                        onPressed: onDelete,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Barre de stock
                  if (!_isLow)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'NIVEAU DE STOCK',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 10, letterSpacing: 0.5),
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _stockPercentage,
                            backgroundColor: AppColors.dividerDark,
                            color: AppColors.success,
                            minHeight: 6,
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: (_isCritical ? AppColors.error : AppColors.warning).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _isCritical ? 'CRITIQUE' : 'RÉAPPROVISIONNEMENT REQUIS',
                            style: TextStyle(
                              color: _isCritical ? AppColors.error : AppColors.warning,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _categoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'tissus': return Icons.texture;
      case 'fils': return Icons.linear_scale;
      case 'cuir': return Icons.wallet;
      case 'perles': return Icons.circle_outlined;
      default: return Icons.inventory_2;
    }
  }
}

class _NavTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: selected ? AppColors.primary : AppColors.textSecondary,
              size: 22,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.primary : AppColors.textSecondary,
                fontSize: 10,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
