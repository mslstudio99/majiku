//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: MARKETPLACE_SALES_REPORT_SCREEN.DART                                 //
// LAYAR LAPORAN PENJUALAN & ANALITIK STUDIO SELLER (5 METRIK & 4 TIMEFRAME)  //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/config_provider.dart';
import '../models/marketplace_chat_model.dart';
import '../models/marketplace_model.dart';
import '../services/firestore_marketplace_service.dart';
import '../services/marketplace_chat_service.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION, ENUM TIMEFRAME & STATE SETUP                           //
enum SalesReportTimeframe {
  allTime,
  oneWeek,
  oneMonth,
  oneYear,
}

class MarketplaceSalesReportScreen extends ConsumerStatefulWidget {
  final String sellerId;
  final String storeName;

  const MarketplaceSalesReportScreen({
    super.key,
    required this.sellerId,
    required this.storeName,
  });

  @override
  ConsumerState<MarketplaceSalesReportScreen> createState() =>
      _MarketplaceSalesReportScreenState();
}

class _MarketplaceSalesReportScreenState
    extends ConsumerState<MarketplaceSalesReportScreen> {
  final FirestoreMarketplaceService _mpService = FirestoreMarketplaceService();
  final MarketplaceChatService _chatService = MarketplaceChatService();

  SalesReportTimeframe _selectedTimeframe = SalesReportTimeframe.allTime;
//............................................................................//

//No ke-3....................................................................//
//DATA FILTERING, MATHEMATICAL UTILITIES & FORMATTERS                         //
  List<MarketplaceProductModel> _filterProducts(
    List<MarketplaceProductModel> list,
    DateTime now,
  ) {
    if (_selectedTimeframe == SalesReportTimeframe.allTime) return list;

    final Duration window;
    switch (_selectedTimeframe) {
      case SalesReportTimeframe.oneWeek:
        window = const Duration(days: 7);
        break;
      case SalesReportTimeframe.oneMonth:
        window = const Duration(days: 30);
        break;
      case SalesReportTimeframe.oneYear:
        window = const Duration(days: 365);
        break;
      case SalesReportTimeframe.allTime:
        return list;
    }

    final threshold = now.subtract(window);
    return list.where((p) {
      final relevantDate = p.updatedAt ?? p.createdAt;
      return relevantDate.isAfter(threshold);
    }).toList();
  }

  List<MarketplaceChatRoomModel> _filterChats(
    List<MarketplaceChatRoomModel> list,
    DateTime now,
  ) {
    if (_selectedTimeframe == SalesReportTimeframe.allTime) return list;

    final Duration window;
    switch (_selectedTimeframe) {
      case SalesReportTimeframe.oneWeek:
        window = const Duration(days: 7);
        break;
      case SalesReportTimeframe.oneMonth:
        window = const Duration(days: 30);
        break;
      case SalesReportTimeframe.oneYear:
        window = const Duration(days: 365);
        break;
      case SalesReportTimeframe.allTime:
        return list;
    }

    final threshold = now.subtract(window);
    return list.where((c) => c.updatedAt.isAfter(threshold)).toList();
  }

  String _formatRupiah(double amount) {
    final str = amount.toInt().toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i != 0) buffer.write('.');
    }
    return 'Rp ${buffer.toString().split('').reversed.join('')}';
  }

  String _formatCompact(int count) {
    if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(1)}M';
    } else if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return '$count';
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    return '$day/$month/$year';
  }
//............................................................................//

//No ke-4....................................................................//
//MAIN BUILD, APPBAR & TIMEFRAME SELECTOR CHIPS                              //
  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    final sellerKey = widget.sellerId.trim();

    return Scaffold(
      backgroundColor: const Color(0xFF101014),
      appBar: AppBar(
        backgroundColor: const Color(0xFF18181F),
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('Sales Report & Analytics', 'Laporan Penjualan Toko'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              widget.storeName,
              style: const TextStyle(color: Colors.amberAccent, fontSize: 11.5),
            ),
          ],
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: sellerKey.isEmpty
          ? Center(
              child: Text(
                t('Store ID not valid.', 'ID Toko tidak valid.'),
                style: const TextStyle(color: Colors.white60),
              ),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                // [DETEKSI RESPONSIP CERDAS]: Web/Tablet (4 Kolom Ramping) vs HP (2 Kolom Padat)
                final bool isWide = constraints.maxWidth >= 760;
                final int gridCols = isWide ? 4 : 2;
                final double gridAspect = isWide ? 2.1 : 1.65;
                final double horizontalPadding = isWide ? 24.0 : 16.0;

                return StreamBuilder<List<MarketplaceProductModel>>(
                  stream: _mpService.streamSellerProducts(sellerKey),
                  builder: (context, productSnap) {
                    if (productSnap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator(color: Colors.amberAccent));
                    }

                    return StreamBuilder<List<MarketplaceChatRoomModel>>(
                      stream: _chatService.streamSellerInbox(sellerKey),
                      builder: (context, chatSnap) {
                        final allProducts = productSnap.data ?? [];
                        final allChats = chatSnap.data ?? [];

                        final now = DateTime.now();
                        final filteredProducts = _filterProducts(allProducts, now);
                        final filteredChats = _filterChats(allChats, now);

                        // 1. Total Produk Terjual (Sold Out)
                        final soldProducts = filteredProducts.where((p) => p.isSoldOut).toList();
                        final int totalSoldUnits = soldProducts.length;

                        // 2. Perkiraan Pendapatan
                        final double estimatedRevenue = soldProducts.fold<double>(
                          0.0,
                          (sum, p) => sum + p.price,
                        );

                        // 3. Rasio Konversi Penjualan (%)
                        final int totalListings = filteredProducts.length;
                        final double conversionRate = totalListings > 0
                            ? (totalSoldUnits / totalListings) * 100.0
                            : 0.0;

                        // 4. Total Chat / Prospek
                        final int totalBuyerLeads = filteredChats.length;

                        // 5. Total View Produk
                        final int totalViews = filteredProducts.fold<int>(
                          0,
                          (sum, p) => sum + p.viewsCount,
                        );

                        return Center(
                          child: ConstrainedBox(
                            // [PENGUNCI LEBAR MAKSIMAL WEB]: Mencegah konten melar di monitor lebar
                            constraints: const BoxConstraints(maxWidth: 1040),
                            child: RefreshIndicator(
                              color: Colors.amberAccent,
                              backgroundColor: const Color(0xFF1E1E24),
                              onRefresh: () async => setState(() {}),
                              child: ListView(
                                padding: EdgeInsets.fromLTRB(horizontalPadding, 14, horizontalPadding, 28),
                                children: [
                                  // 1. FILTER RENTANG WAKTU
                                  _buildTimeframeFilterBar(t),
                                  const SizedBox(height: 14),

                                  // 2. KARTU HERO: PERKIRAAN PENDAPATAN (LEBIH RINGKAS)
                                  _buildRevenueHeroCard(estimatedRevenue, t),
                                  const SizedBox(height: 12),

                                  // 3. GRID 4 METRIK RESPONSIF (4 KOLOM DI WEB, 2 KOLOM DI HP)
                                  _buildMetricsGrid(
                                    totalSoldUnits: totalSoldUnits,
                                    conversionRate: conversionRate,
                                    totalBuyerLeads: totalBuyerLeads,
                                    totalViews: totalViews,
                                    crossAxisCount: gridCols,
                                    childAspectRatio: gridAspect,
                                    t: t,
                                  ),
                                  const SizedBox(height: 22),

                                  // 4. RINCIAN UNIT TERJUAL
                                  _buildSoldProductsSection(soldProducts, t, isIndo),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
    );
  }

  // --- WIDGET CHIPS FILTER WAKTU ---
  Widget _buildTimeframeFilterBar(String Function(String, String) t) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _buildTimeframeChip(
            label: t('All Time', 'Semua'),
            icon: Icons.all_inclusive_rounded,
            timeframe: SalesReportTimeframe.allTime,
          ),
          const SizedBox(width: 8),
          _buildTimeframeChip(
            label: t('Last 7 Days', '7 Hari'),
            icon: Icons.timer_outlined,
            timeframe: SalesReportTimeframe.oneWeek,
          ),
          const SizedBox(width: 8),
          _buildTimeframeChip(
            label: t('Last 30 Days', '30 Hari'),
            icon: Icons.calendar_month_outlined,
            timeframe: SalesReportTimeframe.oneMonth,
          ),
          const SizedBox(width: 8),
          _buildTimeframeChip(
            label: t('Last 1 Year', '1 Tahun'),
            icon: Icons.date_range_rounded,
            timeframe: SalesReportTimeframe.oneYear,
          ),
        ],
      ),
    );
  }

  Widget _buildTimeframeChip({
    required String label,
    required IconData icon,
    required SalesReportTimeframe timeframe,
  }) {
    final bool isSelected = _selectedTimeframe == timeframe;

    return InkWell(
      onTap: () => setState(() => _selectedTimeframe = timeframe),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6.5),
        decoration: BoxDecoration(
          color: isSelected ? Colors.amberAccent : const Color(0xFF1E1E24),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? Colors.amberAccent : Colors.white12,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.black : Colors.white70,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.black : Colors.white,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
//............................................................................//

//No ke-5....................................................................//
//METRIC CARDS (HERO REVENUE & RESPONSIVE COMPACT METRICS GRID)              //
  Widget _buildRevenueHeroCard(double revenue, String Function(String, String) t) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF262013), Color(0xFF1E1E24)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.amberAccent.withOpacity(0.55), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.amberAccent.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.amberAccent,
                  size: 19,
                ),
              ),
              const SizedBox(width: 9),
              Text(
                t('ESTIMATED REVENUE', 'PERKIRAAN PENDAPATAN'),
                style: const TextStyle(
                  color: Colors.amberAccent,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _formatRupiah(revenue),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 23,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            t(
              'Accumulated transaction value from sold units in this timeframe.',
              'Total nilai transaksi dari seluruh unit yang terjual pada periode ini.',
            ),
            style: const TextStyle(color: Colors.white60, fontSize: 10.5),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsGrid({
    required int totalSoldUnits,
    required double conversionRate,
    required int totalBuyerLeads,
    required int totalViews,
    required int crossAxisCount,
    required double childAspectRatio,
    required String Function(String, String) t,
  }) {
    return GridView.count(
      crossAxisCount: crossAxisCount,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: childAspectRatio,
      children: [
        // 1. TOTAL PRODUK TERJUAL
        _buildMetricItemCard(
          title: t('Total Sold Units', 'Total Terjual'),
          value: '$totalSoldUnits Unit',
          icon: Icons.check_circle_outline_rounded,
          iconColor: Colors.greenAccent,
        ),

        // 2. RASIO KONVERSI PENJUALAN
        _buildMetricItemCard(
          title: t('Conversion Rate', 'Rasio Konversi'),
          value: '${conversionRate.toStringAsFixed(1)}%',
          icon: Icons.trending_up_rounded,
          iconColor: Colors.cyanAccent,
        ),

        // 3. TOTAL CHAT / PROSPEK
        _buildMetricItemCard(
          title: t('Buyer Leads', 'Prospek Chat'),
          value: '$totalBuyerLeads Prospek',
          icon: Icons.forum_rounded,
          iconColor: Colors.purpleAccent,
        ),

        // 4. TOTAL VIEW PRODUK
        _buildMetricItemCard(
          title: t('Product Views', 'Total Views'),
          value: _formatCompact(totalViews),
          icon: Icons.remove_red_eye_rounded,
          iconColor: Colors.blueAccent,
        ),
      ],
    );
  }

  Widget _buildMetricItemCard({
    required String title,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 14),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
//............................................................................//

//No ke-6....................................................................//
//SOLD PRODUCTS BREAKDOWN LIST & EMPTY STATE COMPONENT                       //
  Widget _buildSoldProductsSection(
    List<MarketplaceProductModel> soldProducts,
    String Function(String, String) t,
    bool isIndo,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              t('SOLD PRODUCTS BREAKDOWN', 'RINCIAN UNIT TERJUAL'),
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
            ),
            Text(
              '${soldProducts.length} Unit',
              style: const TextStyle(
                color: Colors.amberAccent,
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (soldProducts.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E24),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.inventory_2_outlined, color: Colors.white24, size: 48),
                  const SizedBox(height: 10),
                  Text(
                    t('No products sold in this period.', 'Belum ada produk terjual pada periode ini.'),
                    style: const TextStyle(color: Colors.white60, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: soldProducts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final product = soldProducts[index];
              final firstPhoto = product.imageUrls.isNotEmpty ? product.imageUrls.first : '';
              final soldDate = product.updatedAt ?? product.createdAt;

              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E24),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 50,
                        height: 50,
                        color: const Color(0xFF141418),
                        child: firstPhoto.isNotEmpty
                            ? Image.network(
                                firstPhoto,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.inventory_2_rounded,
                                  color: Colors.white38,
                                  size: 24,
                                ),
                              )
                            : const Icon(
                                Icons.inventory_2_rounded,
                                color: Colors.white38,
                                size: 24,
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.title.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatRupiah(product.price),
                            style: const TextStyle(
                              color: Colors.amberAccent,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${t("Sold on", "Terjual:")} ${_formatDate(soldDate)}',
                            style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.redAccent.withOpacity(0.5)),
                      ),
                      child: const Text(
                        'SOLD OUT',
                        style: TextStyle(
                          color: Colors.redAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
//............................................................................//