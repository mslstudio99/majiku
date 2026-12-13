//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: MARKETPLACE_HOME_SCREEN.DART                                         //
// BERANDA MARKETPLACE (KATALOG PRODUK, FILTER 100 NEGARA & 21 KATEGORI)      //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/config_provider.dart';
import '../../../providers/user_provider.dart';
import '../models/marketplace_model.dart';
import '../services/firestore_marketplace_service.dart';
import '../services/marketplace_chat_service.dart';
import 'marketplace_feed_screen.dart';
import 'marketplace_filter_sheet.dart'; // [BARU]: Integrasi Lembar Filter 100 Negara & 21 Kategori
import 'marketplace_user_messages_screen.dart'; // [BARU]: Navigasi Layar Pusat Pesan Marketplace
import 'seller_profile_foruser_screen.dart';
import 'seller_studio_screen.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP (WITH AUTO-DETECT DEVICE LOCATION)        //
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
  String? _selectedLocation; // [BARU]: Menampung Negara Terpilih (100 Negara)

  bool get _isFilterActive =>
      _searchQuery.trim().isNotEmpty ||
      _selectedCategory != null ||
      (_selectedLocation != null && _selectedLocation != 'Global');

  @override
  void initState() {
    super.initState();
    // [AUTO-DETECT AWAL]: Otomatis mengarahkan ke negara sesuai lokasi perangkat pengguna
    _selectedLocation = MarketplaceLocationDatabase.detectDeviceCountry();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }
//............................................................................//

//No ke-3....................................................................//
//LIFECYCLE, STATUS CHECK & DYNAMIC FILTER QUERY LOGIC (STRICT COUNTRY)      //
  void _clearAllFilters() {
    setState(() {
      _searchQuery = '';
      _searchController.clear();
      _selectedCategory = null;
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

  // [CERDAS & PENYARINGAN KETAT NEGARA]: Memastikan produk non-target langsung disembunyikan
  List<MarketplaceProductModel> _applyFilters(List<MarketplaceProductModel> list) {
    if (!_isFilterActive) return list;
    return list.where((p) {
      // 1. Filter Pencarian Teks Bebas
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

      // 2. Filter Kategori Bisnis Seller (21 Kategori Resmi)
      if (_selectedCategory != null && _selectedCategory!.isNotEmpty) {
        if (p.category.trim().toLowerCase() != _selectedCategory!.trim().toLowerCase()) {
          return false;
        }
      }

      // 3. [PENYARINGAN KETAT 100 NEGARA]:
      if (_selectedLocation != null &&
          _selectedLocation!.isNotEmpty &&
          _selectedLocation != 'Global') {
        final cleanTarget = _selectedLocation!
            .replaceAll(RegExp(r'[^a-zA-Z]'), '')
            .toLowerCase();

        // Cari negara produk dari attributes produk -> cache memori toko seller
        String prodCountry = (p.attributes['seller_country'] ??
                p.attributes['country'] ??
                p.attributes['negara'] ??
                _sellerCountryCache[p.sellerId] ??
                '')
            .toString()
            .trim();

        // Jika produk lama belum punya atribut negara, ambil dari toko seller & simpan di cache
        if (prodCountry.isEmpty && p.sellerId.isNotEmpty) {
          if (!_sellerCountryCache.containsKey(p.sellerId)) {
            _service.getSellerCountry(p.sellerId).then((country) {
              _sellerCountryCache[p.sellerId] = country;
              if (mounted) setState(() {});
            });
          }
          prodCountry = _sellerCountryCache[p.sellerId] ?? 'Indonesia 🇮🇩';
        }

        // Asumsi data toko yang ada di database saat ini adalah milik toko Indonesia
        if (prodCountry.isEmpty) {
          prodCountry = 'Indonesia 🇮🇩';
        }

        final cleanProdCountry = prodCountry
            .replaceAll(RegExp(r'[^a-zA-Z]'), '')
            .toLowerCase();

        // JIKA BUKAN DARI NEGARA PILIHAN (cth: Indonesia vs Malaysia), SEMBUNYIKAN!
        if (!cleanProdCountry.contains(cleanTarget) && !cleanTarget.contains(cleanProdCountry)) {
          return false;
        }
      }

      return true;
    }).toList();
  }
//............................................................................//

//No ke-4....................................................................//
//MAIN BUILD, APPBAR & CONDITIONAL BOTTOM NAV (3/4 MENU DENGAN TOMBOL '+')   //
  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    final userAsync = ref.watch(firestoreUserProvider);
    final currentUser = userAsync.value;
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final isHardcodedAdmin = currentUser?.email.trim().toLowerCase() == 'mohsyahiral@gmail.com';
    
    final bool isSellerOrAdmin = currentUser != null &&
        (isHardcodedAdmin ||
            currentUser.isAdmin ||
            currentUser.isSellerRole ||
            currentUser.isSeller ||
            currentUser.role.toLowerCase().contains('seller') ||
            (currentUser.sellerId != null && currentUser.sellerId!.trim().isNotEmpty));

    final String sellerKey = currentUser?.sellerId?.isNotEmpty == true
        ? currentUser!.sellerId!
        : currentUid;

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
            tooltip: t('Search Unit', 'Cari Produk'),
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

          // 2. [TOMBOL INBOX SAYA (DENGAN LENCANA UNREAD REALTIME)]:
          StreamBuilder<int>(
            stream: isSellerOrAdmin && sellerKey.isNotEmpty
                ? MarketplaceChatService().streamSellerUnreadCount(sellerKey)
                : const Stream.empty(),
            builder: (context, unreadSnap) {
              final unreadCount = unreadSnap.data ?? 0;
              final bool hasUnread = unreadCount > 0;

              return Stack(
                alignment: Alignment.topRight,
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.forum_outlined,
                      color: Colors.white70,
                      size: 22,
                    ),
                    tooltip: t('My Inbox', 'Inbox Saya'),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const MarketplaceUserMessagesScreen(),
                        ),
                      );
                    },
                  ),
                  if (hasUnread)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(3.5),
                        decoration: const BoxDecoration(
                          color: Colors.redAccent,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(minWidth: 8, minHeight: 8),
                      ),
                    ),
                ],
              );
            },
          ),

          // 3. TOMBOL FILTER KATALOG (100 NEGARA & 21 KATEGORI)
          Stack(
            alignment: Alignment.topRight,
            children: [
              IconButton(
                icon: Icon(
                  Icons.tune_rounded,
                  color: _isFilterActive ? Colors.amberAccent : Colors.white70,
                  size: 22,
                ),
                tooltip: t('Filter Catalog', 'Filter Katalog'),
                onPressed: () => _showFilterSheet(t, isIndo),
              ),
              if (_isFilterActive)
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

          // 4. TOMBOL SEGARKAN (REFRESH)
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
      bottomNavigationBar: _buildBottomNavigationBar(t, isIndo, isSellerOrAdmin: isSellerOrAdmin),
    );
  }

  Widget _buildBottomNavigationBar(
    String Function(String, String) t,
    bool isIndo, {
    required bool isSellerOrAdmin,
  }) {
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
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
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

          // 3. [TOMBOL CREATE '+' KHUSUS SELLER / ADMIN]: Langsung membuka Seller Studio
          if (isSellerOrAdmin)
            InkWell(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (context) => const SellerStudioScreen()),
                );
              },
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.amberAccent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.add, color: Colors.black, size: 20),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t('Create', 'Buat'),
                      style: const TextStyle(color: Colors.amberAccent, fontSize: 10.5, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),

          // 4. TOMBOL LIBRARY KOLEKSI
          InkWell(
            onTap: () => _showLibraryModalSheet(t, isIndo),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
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
//3 SECTIONS BODY (AVAILABLE, TERJUAL & MARKET OTHERS)                       //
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
                      hintText: t('Search product, brand, seller...', 'Cari produk, merk, toko...'),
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

        // [BARIS CHIP FILTER AKTIF]: Menampilkan Kategori & Negara Terpilih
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
                      if (_selectedLocation != null && _selectedLocation != 'Global')
                        Chip(
                          label: Text(_selectedLocation!),
                          labelStyle: const TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold),
                          backgroundColor: Colors.cyanAccent,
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

        // REALTIME STREAM: Mendukung Unit READY & SOLD OUT
        StreamBuilder<List<MarketplaceProductModel>>(
          stream: _service.streamReadyProducts(limit: 60),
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
                      const Icon(Icons.inventory_2_outlined, color: Colors.white24, size: 54),
                      const SizedBox(height: 12),
                      Text(
                        t('No products found matching your criteria.', 'Belum ada produk yang cocok dengan filter Anda.'),
                        style: const TextStyle(color: Colors.white54, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              );
            }

            final activeProducts = filteredList.where((p) => !p.isSoldOut).toList();
            final soldOutProducts = filteredList.where((p) => p.isSoldOut).toList();

            final Set<String> displayedActiveIds = {};

            // 1. Seksi Unit Tersedia / Available
            final newProducts = activeProducts.take(newAndPopCount).toList();
            displayedActiveIds.addAll(newProducts.map((p) => p.id));

            // 2. Seksi Unit Terjual / Sold Out
            final soldOutList = soldOutProducts.take(newAndPopCount).toList();

            // 3. Seksi Market Others
            final othersProducts = activeProducts
                .where((p) => !displayedActiveIds.contains(p.id))
                .take(othersMaxCount)
                .toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // SEKSI 1: TERSEDIA (AVAILABLE)
                _buildSectionHeader(
                  title: t('Available', 'Tersedia'),
                  subtitle: t('Latest freshly listed products ready for you', 'Daftar produk tersedia yang siap dipesan'),
                  icon: Icons.inventory_2_rounded,
                  iconColor: Colors.amberAccent,
                ),
                const SizedBox(height: 14),
                _buildProductGrid(
                  products: newProducts,
                  crossAxisCount: crossAxisCount,
                  t: t,
                ),
                const SizedBox(height: 36),

                // SEKSI 2: TERJUAL (SOLD OUT)
                if (soldOutList.isNotEmpty) ...[
                  _buildSectionHeader(
                    title: t('Sold Out', 'Terjual'),
                    subtitle: t('Products successfully sold', 'Daftar produk yang telah berhasil terjual'),
                    icon: Icons.check_circle_outline_rounded,
                    iconColor: Colors.redAccent,
                  ),
                  const SizedBox(height: 14),
                  _buildProductGrid(
                    products: soldOutList,
                    crossAxisCount: crossAxisCount,
                    t: t,
                  ),
                  const SizedBox(height: 36),
                ],

                // SEKSI 3: MARKET OTHERS
                if (othersProducts.isNotEmpty) ...[
                  _buildSectionHeader(
                    title: t('Market Others', 'Market Pilihan Lainnya'),
                    subtitle: t('Curated recommendations for you', 'Pilihan produk rekomendasi terbaik lainnya'),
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
            t('No products available in this section.', 'Belum ada produk tersedia di bagian ini.'),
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
//PRODUCT CARD, LAZY CACHE NEGARA/PROVINSI & MODAL FILTER 100 NEGARA         //
  // [SMART LAZY CACHE RAM]: Menyimpan data wilayah toko seller di memori (0 read berulang)
  static final Map<String, String> _sellerProvinceCache = {};
  static final Map<String, String> _sellerCountryCache = {}; // [BARU]: Cache memori negara toko

  Widget _buildProductCard(MarketplaceProductModel product, String Function(String, String) t) {
    final firstPhoto = product.imageUrls.isNotEmpty ? product.imageUrls.first : '';

    String provinceText = product.sellerProvince.trim();
    if (provinceText.isEmpty) {
      provinceText = (product.attributes['province'] ??
              product.attributes['seller_province'] ??
              product.attributes['provinsi'] ??
              product.attributes['sellerProvince'] ??
              '')
          .toString()
          .trim();
    }

    if (provinceText.isEmpty && product.sellerId.isNotEmpty) {
      if (_sellerProvinceCache.containsKey(product.sellerId)) {
        provinceText = _sellerProvinceCache[product.sellerId]!;
      } else {
        _service.getSellerProvince(product.sellerId).then((prov) {
          if (prov.isNotEmpty) {
            _sellerProvinceCache[product.sellerId] = prov;
            if (mounted) setState(() {});
          }
        });
      }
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
          border: Border.all(
            color: product.isSoldOut ? Colors.redAccent.withOpacity(0.35) : Colors.white12,
            width: 0.8,
          ),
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
                style: TextStyle(
                  color: product.isSoldOut ? Colors.white60 : Colors.white,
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

                        Positioned(
                          bottom: 6,
                          right: 6,
                          left: 6,
                          child: Align(
                            alignment: Alignment.bottomRight,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.85),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  _formatRupiah(product.price),
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: product.isSoldOut ? Colors.white70 : Colors.amberAccent,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        if (product.isSoldOut)
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.55),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Transform.rotate(
                                  angle: -0.22,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.redAccent, width: 2),
                                      borderRadius: BorderRadius.circular(6),
                                      color: Colors.black.withOpacity(0.7),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.redAccent.withOpacity(0.4),
                                          blurRadius: 8,
                                          spreadRadius: 1,
                                        ),
                                      ],
                                    ),
                                    child: const Text(
                                      'SOLD OUT',
                                      style: TextStyle(
                                        color: Colors.redAccent,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.5,
                                      ),
                                    ),
                                  ),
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

            Row(
              children: [
                Expanded(
                  child: Text(
                    provinceText.isNotEmpty ? provinceText : '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),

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

  Widget _buildFallbackPoster() {
    return Container(
      color: const Color(0xFF141418),
      child: const Center(
        child: Icon(Icons.inventory_2_outlined, color: Colors.white24, size: 36),
      ),
    );
  }

  // [BARU]: Membuka Lembar Filter Modern 100 Negara & 21 Kategori Bisnis
  void _showFilterSheet(String Function(String, String) t, bool isIndo) {
    MarketplaceFilterSheet.show(
      context: context,
      initialCategory: _selectedCategory,
      initialLocation: _selectedLocation,
      t: t,
      isIndo: isIndo,
      onApplyFilter: (category, location) {
        setState(() {
          _selectedCategory = category;
          _selectedLocation = location;
        });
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
                              final title = data['title'] ?? t('Product Unit', 'Unit Produk');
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
                                                  child: const Icon(Icons.inventory_2, color: Colors.white38),
                                                ),
                                              )
                                            : Container(
                                                width: 52,
                                                height: 52,
                                                color: Colors.white12,
                                                child: const Icon(Icons.inventory_2, color: Colors.white38),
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
                              final storeName = data['store_name'] ?? t('Store', 'Toko');
                              final avatarUrl = data['avatar_url'] ?? '';
                              final sellerCity = data['seller_city'] ?? '';

                              return InkWell(
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => SellerProfileForuserScreen(
                                        sellerKey: sellerId,
                                        initialStoreName: storeName,
                                        initialAvatarUrl: avatarUrl,
                                      ),
                                    ),
                                  );
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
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