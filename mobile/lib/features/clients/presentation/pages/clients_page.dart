import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/hive_service.dart';

class ClientsPage extends StatefulWidget {
  const ClientsPage({super.key});

  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  List<dynamic> _customers = [];
  bool _loading = true;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load([String? search]) async {
    // 1. Affichage instantané du cache (0 ms)
    final cached = HiveService.getAllItems(HiveService.customersBox);
    if (cached.isNotEmpty) {
      setState(() {
        _customers = cached;
        _loading = false;
      });
    } else {
      setState(() => _loading = true);
    }

    try {
      final client = getIt<ApiClient>();
      final params =
          search != null && search.isNotEmpty ? {'search': search} : null;
      final response = await client.get('/artisans/customers', params: params);
      final fetchedCustomers = (response.data as Map)['data'] as List? ?? [];

      for (final item in fetchedCustomers) {
        if (item is Map && item['id'] != null) {
          await HiveService.saveItem(HiveService.customersBox, item['id'].toString(), Map<String, dynamic>.from(item as Map));
        }
      }

      if (mounted) {
        setState(() {
          _customers = fetchedCustomers;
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
      appBar: AppBar(title: const Text('Carnet Clients')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextFormField(
              controller: _searchCtrl,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: const InputDecoration(
                hintText: 'Rechercher un client...',
                prefixIcon: Icon(Icons.search, color: AppColors.textSecondary),
              ),
              onChanged: _load,
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary))
                : _customers.isEmpty
                    ? const Center(
                        child: Text('Aucun client',
                            style: TextStyle(color: AppColors.textSecondary)))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _customers.length,
                        itemBuilder: (_, i) {
                          final c = _customers[i] as Map<String, dynamic>;
                          return GestureDetector(
                            onTap: () async {
                              await context.push('/clients/${c['id']}');
                              if (mounted) _load(_searchCtrl.text);
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.cardDark,
                                borderRadius: BorderRadius.circular(14),
                                border:
                                    Border.all(color: AppColors.dividerDark),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundColor:
                                        AppColors.primary.withValues(alpha: 0.15),
                                    child: Text(
                                      (c['name'] as String? ?? '').isNotEmpty
                                          ? (c['name'] as String)[0].toUpperCase()
                                          : 'C',
                                      style: const TextStyle(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 18),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(c['name'] as String,
                                                style: const TextStyle(
                                                    color:
                                                        AppColors.textPrimary,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 14)),
                                            if (c['isVip'] == true) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2),
                                                decoration: BoxDecoration(
                                                    color: AppColors.primary
                                                        .withValues(alpha: 0.2),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            4)),
                                                child: const Text('VIP',
                                                    style: TextStyle(
                                                        color:
                                                            AppColors.primary,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w700)),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(c['phone'] as String,
                                            style: const TextStyle(
                                                color: AppColors.textSecondary,
                                                fontSize: 12)),
                                        if (c['address'] != null && c['address'].toString().isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text('📍 ${c['address']}',
                                              style: const TextStyle(
                                                  color: AppColors.textSecondary,
                                                  fontSize: 11)),
                                        ],
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text('${c['totalOrders']} cmd.',
                                          style: const TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 12)),
                                      const Icon(Icons.chevron_right,
                                          color: AppColors.textDisabled),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        onPressed: () => _showAddClientDialog(context),
        child: const Icon(Icons.person_add, color: Colors.black),
      ),
    );
  }

  void _showAddClientDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardDark,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _AddClientSheet(
        onSaved: () => _load(_searchCtrl.text),
      ),
    );
  }
}

class _AddClientSheet extends StatefulWidget {
  final VoidCallback onSaved;
  const _AddClientSheet({required this.onSaved});

  @override
  State<_AddClientSheet> createState() => _AddClientSheetState();
}

class _AddClientSheetState extends State<_AddClientSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Nouveau Client',
                style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameCtrl,
              autofocus: true,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: const InputDecoration(labelText: 'Nom complet'),
              textCapitalization: TextCapitalization.words,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Le nom du client est obligatoire'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: const InputDecoration(labelText: 'Téléphone'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Le téléphone est obligatoire'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _addressCtrl,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: const InputDecoration(labelText: 'Adresse / Quartier (Optionnel)'),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _loading
                  ? null
                  : () async {
                      if (!_formKey.currentState!.validate()) return;
                      setState(() => _loading = true);
                      try {
                        final client = getIt<ApiClient>();
                        await client.post('/artisans/customers', data: {
                          'name': _nameCtrl.text.trim(),
                          'phone': _phoneCtrl.text.trim(),
                          if (_addressCtrl.text.trim().isNotEmpty)
                            'address': _addressCtrl.text.trim(),
                        });
                        widget.onSaved();
                        if (context.mounted) Navigator.pop(context);
                      } catch (error) {
                        if (error is DioException) {
                          final localId = 'local_${DateTime.now().millisecondsSinceEpoch}';
                          await HiveService.addToSyncQueue(
                            entity: 'customer',
                            action: 'create',
                            localId: localId,
                            payload: {
                              'name': _nameCtrl.text.trim(),
                              'phone': _phoneCtrl.text.trim(),
                              if (_addressCtrl.text.trim().isNotEmpty)
                                'address': _addressCtrl.text.trim(),
                            },
                          );
                          widget.onSaved();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('✓ Client enregistré hors-ligne (En attente de synchro)'),
                                backgroundColor: AppColors.warning,
                              ),
                            );
                            Navigator.pop(context);
                          }
                          return;
                        }
                        if (!mounted) return;
                        setState(() => _loading = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content:
                                Text('Impossible d’ajouter le client : $error'),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      }
                    },
              child: _loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.black))
                  : const Text('Ajouter le client'),
            ),
          ],
        ),
      ),
    );
  }
}
