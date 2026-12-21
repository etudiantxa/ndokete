import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/wolof_dictionary.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/hive_service.dart';
import '../../../../core/widgets/admin_inspection_banner.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Map<String, dynamic>? _dashboardData;
  bool _loading = true;
  int _selectedTab = 0;
  int _unreadNotifications = 0;

  final _currency = NumberFormat('#,###', 'fr_FR');

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    // 1. Affichage instantané du cache local (0 ms)
    final cachedData = HiveService.getItem(HiveService.userBox, 'cached_dashboard');
    if (cachedData != null) {
      setState(() {
        _dashboardData = Map<String, dynamic>.from(cachedData);
        _loading = false;
      });
    }

    // 2. Mise à jour silencieuse en arrière-plan
    try {
      final client = getIt<ApiClient>();
      final responses = await Future.wait([
        client.get('/artisans/dashboard'),
        client.get('/notifications'),
      ]);
      final dataRaw = (responses[0].data as Map)['data'];
      final data = dataRaw is Map ? Map<String, dynamic>.from(dataRaw) : <String, dynamic>{};
      final notifsPayload = (responses[1].data as Map)['data'] as List? ?? [];
      final unread = notifsPayload.where((n) => !(n as Map)['isRead']).length;

      await HiveService.saveItem(HiveService.userBox, 'cached_dashboard', data);

      if (mounted) {
        setState(() {
          _dashboardData = data;
          _unreadNotifications = unread;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = (context.read<AuthBloc>().state is AuthAuthenticated)
        ? (context.read<AuthBloc>().state as AuthAuthenticated).user
        : null;

    return ValueListenableBuilder<String>(
      valueListenable: WolofDictionary.currentLanguage,
      builder: (context, lang, _) {
        return Scaffold(
          backgroundColor: AppColors.backgroundDark,
          body: SafeArea(
            child: Column(
              children: [
                _buildHeader(user?.businessName ?? 'Atelier'),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                      : RefreshIndicator(
                          onRefresh: _loadDashboard,
                          color: AppColors.primary,
                          child: _buildBody(),
                        ),
                ),
                _buildBottomNav(),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton(
            backgroundColor: AppColors.primary,
            onPressed: () async {
              await context.push('/orders/new');
              _loadDashboard();
            },
            child: const Icon(Icons.add, color: Colors.black, size: 28),
          ),
        );
      },
    );
  }

  Widget _buildHeader(String name) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'NDOKETE WORKSPACE',
                  style: TextStyle(color: AppColors.primary, fontSize: 10, letterSpacing: 1.5),
                ),
                Text(
                  '${WolofDictionary.tr("Salam")}, $name',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () async {
              await context.push('/notifications');
              _loadDashboard();
            },
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.cardDark,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(Icons.notifications_outlined, color: AppColors.textPrimary),
                  if (_unreadNotifications > 0)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: AppColors.error,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final data = _dashboardData;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const AdminInspectionBanner(),
        const SizedBox(height: 8),
        // KPI card principale
        _KpiCard(
          todaySales: data?['todaySales'] as int? ?? 0,
          activeOrders: data?['activeOrders'] as int? ?? 0,
          currency: _currency,
        ),
        const SizedBox(height: 24),

        // Actions rapides
        const Text(
          'Actions Rapides',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _QuickAction(
              icon: Icons.add_circle_outline,
              label: 'Ajouter\nCommande',
              color: AppColors.secondary,
              onTap: () async {
                await context.push('/orders/new');
                _loadDashboard();
              },
            ),
            const SizedBox(width: 12),
            _QuickAction(
              icon: Icons.person_add_outlined,
              label: 'Nouveau\nClient',
              color: AppColors.info,
              onTap: () => context.push('/clients'),
            ),
            const SizedBox(width: 12),
            _QuickAction(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Dépense',
              color: AppColors.warning,
              onTap: () => context.push('/finance/new'),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Graphique financier interactif
        _SalesChartCard(currency: _currency),
        const SizedBox(height: 28),

        // Commandes récentes
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Commandes Récentes',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            GestureDetector(
              onTap: () => context.push('/orders'),
              child: const Text(
                'Voir tout',
                style: TextStyle(color: AppColors.primary, fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (data?['recentOrders'] != null)
          ...((data!['recentOrders'] as List).map(
            (order) => _OrderCard(order: order as Map<String, dynamic>, currency: _currency),
          ))
        else
          _EmptyOrders(),
      ],
    );
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceDark,
        border: Border(top: BorderSide(color: AppColors.dividerDark)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _NavItem(icon: Icons.dashboard_outlined, label: WolofDictionary.tr('Accueil'), selected: _selectedTab == 0, onTap: () => setState(() => _selectedTab = 0)),
          _NavItem(icon: Icons.receipt_long_outlined, label: WolofDictionary.tr('Commandes'), selected: _selectedTab == 1, onTap: () { setState(() => _selectedTab = 1); context.push('/orders'); }),
          _NavItem(icon: Icons.account_balance_wallet_outlined, label: WolofDictionary.tr('Finance'), selected: _selectedTab == 2, onTap: () { setState(() => _selectedTab = 2); context.push('/finance'); }),
          _NavItem(icon: Icons.person_outline, label: WolofDictionary.tr('Profil'), selected: _selectedTab == 3, onTap: () { setState(() => _selectedTab = 3); context.push('/profile'); }),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final int todaySales;
  final int activeOrders;
  final NumberFormat currency;

  const _KpiCard({required this.todaySales, required this.activeOrders, required this.currency});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFF1E40AF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ventes du jour',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Text(
            '${currency.format(todaySales)} CFA',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '+12% vs hier',
            style: TextStyle(color: Color(0xFF86EFAC), fontSize: 12),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _KpiItem(
                label: 'Commandes\nActives',
                value: '$activeOrders',
                icon: Icons.receipt_long,
              ),
              const SizedBox(width: 20),
              _KpiItem(
                label: 'En\nProduction',
                value: '$activeOrders',
                icon: Icons.handyman,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KpiItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _KpiItem({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.3)),
          ],
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          decoration: BoxDecoration(
            color: AppColors.cardDark,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.dividerDark),
          ),
          child: Column(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 12, height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Map<String, dynamic> order;
  final NumberFormat currency;

  const _OrderCard({required this.order, required this.currency});

  Color get _statusColor {
    switch (order['status']) {
      case 'EN_COURS': return AppColors.info;
      case 'PRET': return AppColors.success;
      case 'LIVRE': return AppColors.textSecondary;
      case 'ANNULE': return AppColors.error;
      default: return AppColors.warning;
    }
  }

  String get _statusLabel {
    switch (order['status']) {
      case 'EN_ATTENTE': return 'EN ATTENTE';
      case 'EN_COURS': return 'EN COURS';
      case 'PRET': return 'PRÊT';
      case 'LIVRE': return 'LIVRÉ';
      default: return order['status'] as String? ?? '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final customer = order['customer'] as Map<String, dynamic>?;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.dividerDark),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.surfaceDark,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.checkroom, color: AppColors.primary, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  customer?['name'] as String? ?? 'Client',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  order['title'] as String? ?? '',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _statusColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              _statusLabel,
              style: TextStyle(
                color: _statusColor,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyOrders extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(Icons.receipt_long_outlined, color: AppColors.textDisabled, size: 64),
            SizedBox(height: 16),
            Text(
              'Pas encore de commandes',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: selected ? AppColors.primary : AppColors.textSecondary, size: 24),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.primary : AppColors.textSecondary,
                fontSize: 10,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SalesChartCard extends StatelessWidget {
  final NumberFormat currency;

  const _SalesChartCard({required this.currency});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.dividerDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.show_chart, color: AppColors.primary, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Évolution des Ventes',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Cette semaine',
                  style: TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 160,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (value) => const FlLine(color: AppColors.dividerDark, strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      getTitlesWidget: (value, meta) {
                        const days = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
                        final index = value.toInt();
                        if (index >= 0 && index < days.length) {
                          return Text(days[index], style: const TextStyle(color: AppColors.textSecondary, fontSize: 11));
                        }
                        return const Text('');
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                minX: 0,
                maxX: 6,
                minY: 0,
                maxY: 100,
                lineBarsData: [
                  LineChartBarData(
                    spots: const [
                      FlSpot(0, 25),
                      FlSpot(1, 45),
                      FlSpot(2, 30),
                      FlSpot(3, 80),
                      FlSpot(4, 65),
                      FlSpot(5, 95),
                      FlSpot(6, 85),
                    ],
                    isCurved: true,
                    color: AppColors.primary,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: AppColors.primary.withValues(alpha: 0.15),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
