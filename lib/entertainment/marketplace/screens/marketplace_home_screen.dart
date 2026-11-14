//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: MARKETPLACE_HOME_SCREEN.DART                                         //
// BERANDA MARKETPLACE (3 MENU BOTTOM NAV: MP, FEED & LIBRARY KOLEKSI 2 TAB)  //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/config_provider.dart';
import '../models/marketplace_model.dart';
import '../services/firestore_marketplace_service.dart';
import 'marketplace_feed_screen.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP                                           //
class MarketplaceHomeScreen extends ConsumerStatefulWidget {
  const MarketplaceHomeScreen({super.key});

  @override
  ConsumerState<MarketplaceHomeScreen> createState() => _MarketplaceHomeScreenState();
}

class _MarketplaceHomeScreenState extends ConsumerState<MarketplaceHomeScreen> {
  final FirestoreMarketplaceService _service = FirestoreMarketplaceService();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  // State Kontrol Pencarian & Filter Mandiri
  bool _isSearchOpen = false;
  String _searchQuery = '';
  String? _selectedCategory;
  String? _selectedTransmisi;
  String? _selectedLocation;

  bool get _isFilterActive =>
      _searchQuery.trim().isNotEmpty ||
      _selectedCategory != null ||
      _selectedTransmisi != null ||
      _selectedLocation != null;

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }
//............................................................................//

//No ke-3....................................................................//
//LIFECYCLE, STATUS CHECK & FILTER CLEARER                                   //
  void _clearAllFilters() {
    setState(() {
      _searchQuery = '';
      _searchController.clear();
      _selectedCategory = null;
      _selectedTransmisi = null;
      _selectedLocation = null;
    });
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

  // Filter Kategori, Transmisi, Pencarian & Lokasi Universal
  List<MarketplaceProductModel> _applyFilters(List<MarketplaceProductModel> list) {
    if (!_isFilterActive) return list;
    return list.where((p) {
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        final matchTitle = p.title.toLowerCase().contains(q);
        final matchCity = p.sellerCity.toLowerCase().contains(q);
        final matchSeller = p.sellerName.toLowerCase().contains(q);
        final carAttrs = p.carAttributes;
        final matchMerk = carAttrs.merkMobil.toLowerCase().contains(q);
        final matchPabrikan = carAttrs.pabrikan.toLowerCase().contains(q);
        if (!matchTitle && !matchCity && !matchSeller && !matchMerk && !matchPabrikan) {
          return false;
        }
      }

      if (_selectedCategory != null && _selectedCategory!.isNotEmpty) {
        if (p.category.trim().toLowerCase() != _selectedCategory!.trim().toLowerCase()) {
          return false;
        }
      }

      if (_selectedTransmisi != null && _selectedTransmisi!.isNotEmpty) {
        if (p.carAttributes.transmisi.trim().toLowerCase() != _selectedTransmisi!.trim().toLowerCase()) {
          return false;
        }
      }

      if (_selectedLocation != null && _selectedLocation!.isNotEmpty) {
        if (!p.sellerCity.trim().toLowerCase().contains(_selectedLocation!.trim().toLowerCase())) {
          return false;
        }
      }

      return true;
    }).toList();
  }
//............................................................................//

//No ke-4....................................................................//
//MAIN BUILD, APPBAR & 3-ITEM BOTTOM NAV (MP, FEED, LIBRARY)                 //
  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    return Scaffold(
      backgroundColor: const Color(0xFF101014),
      appBar: AppBar(
        backgroundColor: const Color(0xFF18181F),
        elevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.home_rounded, color: Colors.white, size: 24),
          tooltip: t('Main Dashboard', 'Dashboard Utama'),
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).popUntil((route) => route.isFirst);
            } else {
              Navigator.of(context).pushReplacementNamed('/');
            }
          },
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E24),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white24, width: 0.8),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.storefront_rounded, color: Colors.amberAccent, size: 18),
                  SizedBox(width: 6),
                  Text(
                    'MARKETPLACE',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // 1. TOMBOL PENCARIAN
          IconButton(
            icon: Icon(
              _isSearchOpen ? Icons.search_off_rounded : Icons.search_rounded,
              color: _searchQuery.isNotEmpty ? Colors.amberAccent : Colors.white70,
              size: 22,
            ),
            tooltip: t('Search Unit', 'Cari Kendaraan'),
            onPressed: () {
              setState(() {
                _isSearchOpen = !_isSearchOpen;
                if (!_isSearchOpen && _searchQuery.isNotEmpty) {
                  _searchController.clear();
                  _searchQuery = '';
                }
              });
            },
          ),

          // 2. TOMBOL FILTER KATALOG
          Stack(
            alignment: Alignment.topRight,
            children: [
              IconButton(
                icon: Icon(
                  Icons.tune_rounded,
                  color: (_selectedCategory != null || _selectedTransmisi != null || _selectedLocation != null)
                      ? Colors.amberAccent
                      : Colors.white70,
                  size: 22,
                ),
                tooltip: t('Filter Catalog', 'Filter Katalog'),
                onPressed: () => _showFilterSheet(t, isIndo),
              ),
              if (_selectedCategory != null || _selectedTransmisi != null || _selectedLocation != null)
                Positioned(
                  top: 9,
                  right: 9,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Colors.amberAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),

          // 3. TOMBOL SEGARKAN (REFRESH)
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
            tooltip: t('Refresh Catalog', 'Segarkan Etalase'),
            onPressed: () => setState(() {}),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bool isWideScreen = constraints.maxWidth >= 800;
          final int crossAxisCount = isWideScreen ? 5 : 2;
          final double horizontalPadding = isWideScreen ? 28.0 : 14.0;

          const int newAndPopCount = 10;
          const int othersMaxCount = 10;

          return RefreshIndicator(
            color: Colors.amberAccent,
            backgroundColor: const Color(0xFF1E1E24),
            onRefresh: () async => setState(() {}),
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                16,
                horizontalPadding,
                30,
              ),
              child: _buildHomeSectionsBody(
                crossAxisCount: crossAxisCount,
                newAndPopCount: newAndPopCount,
                othersMaxCount: othersMaxCount,
                t: t,
              ),
            ),
          );
        },
      ),
      // [BOTTOM NAVIGATION BAR BARU: 3 MENU SIMETRIS (MP, FEED, LIBRARY)]
      bottomNavigationBar: _buildBottomNavigationBar(t, isIndo),
    );
  }

  Widget _buildBottomNavigationBar(String Function(String, String) t, bool isIndo) {
    return Container(
      padding: EdgeInsets.only(
        top: 6,
        bottom: MediaQuery.of(context).padding.bottom > 0 ? MediaQuery.of(context).padding.bottom : 6,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F12).withOpacity(0.96),
        border: const Border(top: BorderSide(color: Colors.white12, width: 0.8)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          // 1. KATALOG BERANDA AKTIF (MP)
          InkWell(
            onTap: () {
              if (_scrollController.hasClients) {
                _scrollController.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
              }
            },
            borderRadius: BorderRadius.circular(12),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.grid_view_rounded, color: Colors.amberAccent, size: 24),
                  SizedBox(height: 2),
                  Text('MP', style: TextStyle(color: Colors.amberAccent, fontSize: 11.5, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),

          // 2. TOMBOL TAYANGAN FEED REELS PORTRAIT 9:16
          InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const MarketplaceFeedScreen()),
              );
            },
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bolt, color: Colors.white70, size: 24),
                  const SizedBox(height: 2),
                  Text(t('Feed 9:16', 'Feed'), style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),

          // 3. [BARU]: TOMBOL LIBRARY KOLEKSI (MENGGANTIKAN STUDIO & STORE)
          InkWell(
            onTap: () => _showLibraryModalSheet(t, isIndo),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bookmarks_rounded, color: Colors.white70, size: 23),
                  const SizedBox(height: 2),
                  Text(
                    t('Library', 'Koleksi'),
                    style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: iconColor.withOpacity(0.35), width: 1),
          ),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16.5,
                letterSpacing: 0.5,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(color: Colors.white54, fontSize: 11.5),
            ),
          ],
        ),
      ],
    );
  }
//............................................................................//

//No ke-5....................................................................//
//3 SECTIONS BODY WITH DEDUPLICATION (NEW 10, POPULER 10, OTHERS 10)         //
  Widget _buildHomeSectionsBody({
    required int crossAxisCount,
    required int newAndPopCount,
    required int othersMaxCount,
    required String Function(String, String) t,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isSearchOpen) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E24),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amberAccent.withOpacity(0.5)),
            ),
            child: Row(
              children: [
                const Icon(Icons.search, color: Colors.amberAccent, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    autofocus: true,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: t('Search model, brand, showroom...', 'Cari merk mobil, model, showroom...'),
                      hintStyle: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 13),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onChanged: (val) {
                      setState(() => _searchQuery = val);
                    },
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70, size: 18),
                    onPressed: () {
                      setState(() {
                        _searchController.clear();
                        _searchQuery = '';
                      });
                    },
                  ),
              ],
            ),
          ),
        ],

        if (_isFilterActive) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              children: [
                Text(
                  t('Filter Active:', 'Filter Aktif:'),
                  style: const TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (_selectedCategory != null)
                        Chip(
                          label: Text(_selectedCategory!),
                          labelStyle: const TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold),
                          backgroundColor: Colors.amberAccent,
                          deleteIconColor: Colors.black,
                          onDeleted: () => setState(() => _selectedCategory = null),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                        ),
                      if (_selectedTransmisi != null)
                        Chip(
                          label: Text(_selectedTransmisi!),
                          labelStyle: const TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold),
                          backgroundColor: Colors.cyanAccent,
                          deleteIconColor: Colors.black,
                          onDeleted: () => setState(() => _selectedTransmisi = null),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                        ),
                      if (_selectedLocation != null)
                        Chip(
                          label: Text('📍 $_selectedLocation'),
                          labelStyle: const TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold),
                          backgroundColor: Colors.lightGreenAccent,
                          deleteIconColor: Colors.black,
                          onDeleted: () => setState(() => _selectedLocation = null),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                        ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _clearAllFilters,
                  child: Text(t('Reset', 'Reset'), style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                ),
              ],
            ),
          ),
        ],

        FutureBuilder<List<MarketplaceProductModel>>(
          future: _service.fetchHomeProducts(limit: 60),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(48),
                  child: CircularProgressIndicator(color: Colors.amberAccent),
                ),
              );
            }

            final allProducts = snapshot.data ?? [];
            final filteredList = _applyFilters(allProducts);

            if (filteredList.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E24),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Center(
                  child: Column(
                    children: [
                      const Icon(Icons.directions_car_filled_outlined, color: Colors.white24, size: 54),
                      const SizedBox(height: 12),
                      Text(
                        t('No vehicles found matching your criteria.', 'Belum ada kendaraan yang cocok dengan filter Anda.'),
                        style: const TextStyle(color: Colors.white54, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              );
            }

            final Set<String> displayedProductIds = {};

            final newProducts = filteredList.take(newAndPopCount).toList();
            displayedProductIds.addAll(newProducts.map((p) => p.id));

            final popularCandidates = filteredList.where((p) => !displayedProductIds.contains(p.id)).toList();
            popularCandidates.sort((a, b) => b.viewsCount.compareTo(a.viewsCount));
            final popularProducts = popularCandidates.take(newAndPopCount).toList();
            displayedProductIds.addAll(popularProducts.map((p) => p.id));

            final othersPool = filteredList.where((p) => !displayedProductIds.contains(p.id)).toList();
            othersPool.sort((a, b) => b.viewsCount.compareTo(a.viewsCount));
            final othersProducts = othersPool.take(othersMaxCount).toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionHeader(
                  title: 'Market New',
                  subtitle: t('Latest freshly listed vehicles', 'Unit kendaraan paling baru masuk etalase'),
                  icon: Icons.fiber_new_rounded,
                  iconColor: Colors.amberAccent,
                ),
                const SizedBox(height: 14),
                _buildProductGrid(
                  products: newProducts,
                  crossAxisCount: crossAxisCount,
                  t: t,
                ),
                const SizedBox(height: 36),

                _buildSectionHeader(
                  title: 'Market Populer',
                  subtitle: t('Most viewed trending vehicles', 'Unit terpopuler paling banyak diminati'),
                  icon: Icons.local_fire_department_rounded,
                  iconColor: Colors.deepOrangeAccent,
                ),
                const SizedBox(height: 14),
                _buildProductGrid(
                  products: popularProducts,
                  crossAxisCount: crossAxisCount,
                  t: t,
                ),
                const SizedBox(height: 36),

                if (othersProducts.isNotEmpty) ...[
                  _buildSectionHeader(
                    title: 'Market Others',
                    subtitle: t('Curated recommendations for you', 'Pilihan unit rekomendasi terbaik lainnya'),
                    icon: Icons.auto_awesome_motion_rounded,
                    iconColor: Colors.cyanAccent,
                  ),
                  const SizedBox(height: 14),
                  _buildProductGrid(
                    products: othersProducts,
                    crossAxisCount: crossAxisCount,
                    t: t,
                  ),
                  const SizedBox(height: 30),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildProductGrid({
    required List<MarketplaceProductModel> products,
    required int crossAxisCount,
    required String Function(String, String) t,
  }) {
    if (products.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A22),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white12),
        ),
        child: Center(
          child: Text(
            t('No units available in this section.', 'Belum ada unit tersedia di bagian ini.'),
            style: const TextStyle(color: Colors.white54, fontSize: 12.5),
          ),
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 14,
        mainAxisSpacing: 18,
        childAspectRatio: 0.52,
      ),
      itemCount: products.length,
      itemBuilder: (context, index) {
        final product = products[index];
        return _buildProductCard(product, t);
      },
    );
  }
//............................................................................//

//No ke-6....................................................................//
//PRODUCT CARD, MODAL FILTER & MODAL LIBRARY KOLEKSI (2 TAB PERSIS MYTUBE)   //
  Widget _buildProductCard(MarketplaceProductModel product, String Function(String, String) t) {
    final firstPhoto = product.imageUrls.isNotEmpty ? product.imageUrls.first : '';

    // [SAFE PROVINCE RESOLVER]: Mengambil data provinsi secara dinamis dan aman
    String provinceText = '';
    try {
      provinceText = (product as dynamic).sellerProvince?.toString() ?? '';
    } catch (_) {}
    if (provinceText.isEmpty) {
      provinceText = (product.attributes['province'] ??
              product.attributes['seller_province'] ??
              product.attributes['provinsi'] ??
              product.attributes['sellerProvince'] ??
              '')
          .toString()
          .trim();
    }

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => MarketplaceFeedScreen(initialProductId: product.id),
          ),
        );
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A22),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12, width: 0.8),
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
            SizedBox(
              height: 36,
              child: Text(
                product.title.toUpperCase(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  height: 1.25,
                ),
              ),
            ),
            const SizedBox(height: 6),

            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(color: const Color(0xFF141418)),
                        if (firstPhoto.isNotEmpty)
                          Image.network(
                            firstPhoto,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _buildFallbackPoster(),
                          )
                        else
                          _buildFallbackPoster(),

                        // Indikator Audio
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.7),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.volume_up_rounded, color: Colors.amberAccent, size: 13),
                          ),
                        ),

                        // [FONT HARGA DIPERBESAR 2X LIPAT]: Dari 10.5 menjadi 21
                        Positioned(
                          bottom: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.85),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _formatRupiah(product.price),
                              style: const TextStyle(
                                color: Colors.amberAccent,
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),

            // [BARIS 1 BARU]: TAYANGAN (VIEWS) MENGGANTIKAN POSISI TRANSMISI & TAHUN
            Row(
              children: [
                const Icon(Icons.remove_red_eye_rounded, color: Colors.white38, size: 12),
                const SizedBox(width: 4),
                Text(
                  _formatCompact(product.viewsCount),
                  style: const TextStyle(color: Colors.white38, fontSize: 10.5),
                ),
              ],
            ),
            const SizedBox(height: 4),

            // [BARIS 2 BARU]: PROVINSI (KIRI) SEJAJAR DENGAN KOTA (KANAN)
            Row(
              children: [
                // Sisi Kiri: Provinsi
                if (provinceText.isNotEmpty)
                  Expanded(
                    child: Text(
                      provinceText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white54, fontSize: 10),
                    ),
                  )
                else
                  const Spacer(),
                const SizedBox(width: 6),

                // Sisi Kanan: Kota Showroom
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      product.sellerCity.isNotEmpty ? '📍 ${product.sellerCity}' : product.sellerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white54, fontSize: 10),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(String text, Color bgColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildFallbackPoster() {
    return Container(
      color: const Color(0xFF141418),
      child: const Center(
        child: Icon(Icons.directions_car_filled_rounded, color: Colors.white24, size: 36),
      ),
    );
  }

  void _showFilterSheet(String Function(String, String) t, bool isIndo) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        String? tempCategory = _selectedCategory;
        String? tempTransmisi = _selectedTransmisi;
        final cityCtrl = TextEditingController(text: _selectedLocation ?? '');

        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.tune_rounded, color: Colors.amberAccent, size: 22),
                          const SizedBox(width: 8),
                          Text(
                            t('Filter Vehicles', 'Filter Kendaraan'),
                            style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () {
                          setModalState(() {
                            tempCategory = null;
                            tempTransmisi = null;
                            cityCtrl.clear();
                          });
                        },
                        child: Text(t('Reset', 'Reset'), style: const TextStyle(color: Colors.redAccent, fontSize: 12.5)),
                      ),
                    ],
                  ),
                  const Divider(color: Colors.white12, height: 18),

                  Text(
                    t('Transmission', 'Transmisi'),
                    style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      ChoiceChip(
                        label: Text(t('All', 'Semua')),
                        selected: tempTransmisi == null,
                        selectedColor: Colors.amberAccent,
                        backgroundColor: const Color(0xFF141418),
                        labelStyle: TextStyle(
                          color: tempTransmisi == null ? Colors.black : Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                        onSelected: (sel) {
                          if (sel) setModalState(() => tempTransmisi = null);
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text(t('Automatic', 'Matic')),
                        selected: tempTransmisi == 'Matic',
                        selectedColor: Colors.amberAccent,
                        backgroundColor: const Color(0xFF141418),
                        labelStyle: TextStyle(
                          color: tempTransmisi == 'Matic' ? Colors.black : Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                        onSelected: (sel) {
                          setModalState(() => tempTransmisi = sel ? 'Matic' : null);
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Manual'),
                        selected: tempTransmisi == 'Manual',
                        selectedColor: Colors.amberAccent,
                        backgroundColor: const Color(0xFF141418),
                        labelStyle: TextStyle(
                          color: tempTransmisi == 'Manual' ? Colors.black : Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                        onSelected: (sel) {
                          setModalState(() => tempTransmisi = sel ? 'Manual' : null);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  Text(
                    t('City / Location', 'Kota / Lokasi Unit'),
                    style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: cityCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.location_on_rounded, color: Colors.amberAccent, size: 20),
                      hintText: t('Filter by city (e.g. Jakarta)', 'Filter kota (cth: Jakarta, Surabaya)'),
                      hintStyle: TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 12.5),
                      filled: true,
                      fillColor: const Color(0xFF141418),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 24),

                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amberAccent,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () {
                        setState(() {
                          _selectedCategory = tempCategory;
                          _selectedTransmisi = tempTransmisi;
                          _selectedLocation = cityCtrl.text.trim().isNotEmpty ? cityCtrl.text.trim() : null;
                        });
                        Navigator.of(ctx).pop();
                      },
                      child: Text(
                        t('Apply Filters', 'Terapkan Filter'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showLibraryModalSheet(String Function(String, String) t, bool isIndo) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('Please log in first to open your collection.', 'Silakan login terlebih dahulu untuk membuka koleksi Anda.')),
          backgroundColor: Colors.amberAccent,
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF16161A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DefaultTabController(
          length: 2,
          child: Container(
            height: MediaQuery.of(context).size.height * 0.78,
            padding: const EdgeInsets.only(top: 14),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 12),
                TabBar(
                  indicatorColor: Colors.amberAccent,
                  labelColor: Colors.amberAccent,
                  unselectedLabelColor: Colors.white60,
                  labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  tabs: [
                    Tab(
                      icon: const Icon(Icons.bookmark_outline, size: 20),
                      text: t('Saved Products', 'Unit Tersimpan'),
                    ),
                    Tab(
                      icon: const Icon(Icons.storefront_outlined, size: 20),
                      text: t('Following Stores', 'Toko Diikuti'),
                    ),
                  ],
                ),
                const Divider(color: Colors.white12, height: 1),

                Expanded(
                  child: TabBarView(
                    children: [
                      // TAB 1: DAFTAR PRODUK YANG DISIMPAN
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('users')
                            .doc(uid)
                            .collection('marketplace_saves')
                            .orderBy('saved_at', descending: true)
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator(color: Colors.amberAccent));
                          }

                          final docs = snapshot.data?.docs ?? [];
                          if (docs.isEmpty) {
                            return Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.bookmark_border_rounded, color: Colors.white24, size: 54),
                                  const SizedBox(height: 12),
                                  Text(
                                    t('No saved products yet.', 'Belum ada produk yang disimpan.'),
                                    style: const TextStyle(color: Colors.white54, fontSize: 13.5),
                                  ),
                                ],
                              ),
                            );
                          }

                          return ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: docs.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, idx) {
                              final data = docs[idx].data() as Map<String, dynamic>;
                              final productId = data['product_id'] ?? docs[idx].id;
                              final title = data['title'] ?? t('Vehicle Unit', 'Unit Kendaraan');
                              final price = (data['price'] as num?)?.toDouble() ?? 0.0;
                              final imageUrl = data['image_url'] ?? '';
                              final sellerCity = data['seller_city'] ?? '';

                              return InkWell(
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => MarketplaceFeedScreen(initialProductId: productId),
                                    ),
                                  );
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E1E24),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: imageUrl.isNotEmpty
                                            ? Image.network(
                                                imageUrl,
                                                width: 52,
                                                height: 52,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) => Container(
                                                  width: 52,
                                                  height: 52,
                                                  color: Colors.white12,
                                                  child: const Icon(Icons.directions_car, color: Colors.white38),
                                                ),
                                              )
                                            : Container(
                                                width: 52,
                                                height: 52,
                                                color: Colors.white12,
                                                child: const Icon(Icons.directions_car, color: Colors.white38),
                                              ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title.toUpperCase(),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              _formatRupiah(price),
                                              style: const TextStyle(
                                                color: Colors.amberAccent,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                            if (sellerCity.isNotEmpty)
                                              Text(
                                                '📍 $sellerCity',
                                                style: const TextStyle(color: Colors.white38, fontSize: 10.5),
                                              ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                                        onPressed: () async {
                                          await docs[idx].reference.delete();
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),

                      // TAB 2: DAFTAR TOKO SHOWROOM YANG DIIKUTI
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('users')
                            .doc(uid)
                            .collection('marketplace_following')
                            .orderBy('followed_at', descending: true)
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator(color: Colors.amberAccent));
                          }

                          final docs = snapshot.data?.docs ?? [];
                          if (docs.isEmpty) {
                            return Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.storefront_outlined, color: Colors.white24, size: 54),
                                  const SizedBox(height: 12),
                                  Text(
                                    t('Not following any stores yet.', 'Belum mengikuti toko mana pun.'),
                                    style: const TextStyle(color: Colors.white54, fontSize: 13.5),
                                  ),
                                ],
                              ),
                            );
                          }

                          return ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: docs.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, idx) {
                              final data = docs[idx].data() as Map<String, dynamic>;
                              final sellerId = data['seller_id'] ?? docs[idx].id;
                              final storeName = data['store_name'] ?? t('Showroom', 'Showroom');
                              final avatarUrl = data['avatar_url'] ?? '';
                              final sellerCity = data['seller_city'] ?? '';

                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1E1E24),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor: Colors.white12,
                                      backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                                      child: avatarUrl.isEmpty ? const Icon(Icons.store, color: Colors.white54) : null,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '@$storeName',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                          if (sellerCity.isNotEmpty)
                                            Text(
                                              '📍 $sellerCity',
                                              style: const TextStyle(color: Colors.white38, fontSize: 11),
                                            ),
                                        ],
                                      ),
                                    ),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.white60,
                                        backgroundColor: Colors.white10,
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                      ),
                                      onPressed: () async {
                                        await docs[idx].reference.delete();
                                      },
                                      child: Text(
                                        t('Unfollow', 'Berhenti'),
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
//............................................................................//