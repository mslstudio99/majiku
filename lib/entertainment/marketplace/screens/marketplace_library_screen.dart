//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: MARKETPLACE_LIBRARY_SCREEN.DART                                      //
// LAYAR KOLEKSI MARKETPLACE SAYA (GENERAL: PRODUK TERSIMPAN & TOKO DIIKUTI)  //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/config_provider.dart';
import '../services/firestore_marketplace_service.dart';
import 'marketplace_feed_screen.dart';
import 'seller_profile_foruser_screen.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP                                           //
class MarketplaceLibraryScreen extends ConsumerStatefulWidget {
  final int initialTabIndex; // 0 untuk Produk Tersimpan, 1 untuk Toko Diikuti

  const MarketplaceLibraryScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  @override
  ConsumerState<MarketplaceLibraryScreen> createState() =>
      _MarketplaceLibraryScreenState();
}

class _MarketplaceLibraryScreenState extends ConsumerState<MarketplaceLibraryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final FirestoreMarketplaceService _service = FirestoreMarketplaceService();
  User? _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
//............................................................................//

//No ke-3....................................................................//
//MAIN BUILD, APPBAR & TABBAR                                                //
  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    final uid = _currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFF101014),
      appBar: AppBar(
        backgroundColor: const Color(0xFF18181F),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          t('Marketplace Library', 'Koleksi Marketplace'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.amberAccent,
          indicatorWeight: 2.5,
          labelColor: Colors.amberAccent,
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: [
            Tab(
              icon: const Icon(Icons.bookmark_rounded, size: 19),
              text: t('Saved Products', 'Produk Disimpan'),
            ),
            Tab(
              icon: const Icon(Icons.storefront_rounded, size: 19),
              text: t('Following Stores', 'Toko Diikuti'),
            ),
          ],
        ),
      ),
      body: uid.isEmpty
          ? _buildGuestState(t)
          : TabBarView(
              controller: _tabController,
              children: [
                _buildSavedProductsTab(uid, t, isIndo),
                _buildFollowingStoresTab(uid, t, isIndo),
              ],
            ),
    );
  }

  Widget _buildGuestState(String Function(String, String) t) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline_rounded, color: Colors.white24, size: 56),
          const SizedBox(height: 14),
          Text(
            t('Please sign in to view your marketplace library.', 'Silakan masuk akun untuk melihat koleksi Anda.'),
            style: const TextStyle(color: Colors.white60, fontSize: 13.5),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
//............................................................................//

//No ke-4....................................................................//
//TAB 1: SAVED PRODUCTS (GENERAL BOOKMARK UNTUK BERBAGAI KATEGORI)          //
  Widget _buildSavedProductsTab(
    String uid,
    String Function(String, String) t,
    bool isIndo,
  ) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('marketplace_saves')
          .orderBy('saved_at', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.amberAccent),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.bookmark_border_rounded, color: Colors.white24, size: 64),
                const SizedBox(height: 14),
                Text(
                  t('No saved products yet.', 'Belum ada produk yang disimpan.'),
                  style: const TextStyle(color: Colors.white54, fontSize: 14),
                ),
                const SizedBox(height: 6),
                Text(
                  t(
                    'Bookmark products from the feed or catalog to review them later.',
                    'Tandai produk dari feed atau katalog untuk ditinjau kembali nanti.',
                  ),
                  style: const TextStyle(color: Colors.white30, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, idx) {
            final data = docs[idx].data() as Map<String, dynamic>;
            final productId = data['product_id']?.toString() ?? docs[idx].id;
            final productTitle = data['product_title']?.toString() ?? productId;
            final productCategory = data['category']?.toString() ?? 'Umum';
            final sellerId = data['seller_id']?.toString() ?? '';

            return Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  // Membuka unit produk langsung di Feed Player Portrait 9:16
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => MarketplaceFeedScreen(
                        initialProductId: productId,
                      ),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E24),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white10, width: 0.8),
                  ),
                  child: Row(
                    children: [
                      // Icon Kategori / Produk Universal
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.amberAccent.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.amberAccent.withOpacity(0.4),
                            width: 1,
                          ),
                        ),
                        child: const Icon(
                          Icons.shopping_bag_rounded,
                          color: Colors.amberAccent,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Informasi Produk
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              productTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.white10,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    productCategory.toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.amberAccent,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  t('Tap to view', 'Ketuk untuk lihat'),
                                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Tombol Hapus Bookmark Tersimpan
                      IconButton(
                        tooltip: t('Remove from saved', 'Hapus dari simpanan'),
                        icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 22),
                        onPressed: () async {
                          await FirebaseFirestore.instance
                              .collection('users')
                              .doc(uid)
                              .collection('marketplace_saves')
                              .doc(productId)
                              .delete();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
//............................................................................//

//No ke-5....................................................................//
//TAB 2: FOLLOWING STORES (DAFTAR TOKO / SHOWROOM YANG DIIKUTI)              //
  Widget _buildFollowingStoresTab(
    String uid,
    String Function(String, String) t,
    bool isIndo,
  ) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('marketplace_following')
          .orderBy('followed_at', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.amberAccent),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.storefront_rounded, color: Colors.white24, size: 64),
                const SizedBox(height: 14),
                Text(
                  t('Not following any stores yet.', 'Belum mengikuti toko atau showroom apa pun.'),
                  style: const TextStyle(color: Colors.white54, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  t(
                    'Follow sellers in the marketplace to get updates on their newest vehicles.',
                    'Ikuti penjual di marketplace untuk mendapatkan pembaruan unit kendaraan terbaru mereka.',
                  ),
                  style: const TextStyle(color: Colors.white30, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, idx) {
            final data = docs[idx].data() as Map<String, dynamic>;
            final sellerId = docs[idx].id;
            final storeName = data['store_name']?.toString() ?? 'Showroom';
            final avatarUrl = data['avatar_url']?.toString() ?? '';

            return Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  // Navigasi ke Etalase Publik Showroom Penjual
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
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E24),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white10, width: 0.8),
                  ),
                  child: Row(
                    children: [
                      // Avatar Showroom / Toko
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: Colors.white12,
                        backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                        child: avatarUrl.isEmpty
                            ? const Icon(Icons.storefront_rounded, color: Colors.white54, size: 22)
                            : null,
                      ),
                      const SizedBox(width: 14),

                      // Nama Showroom
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              storeName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              t('View Showroom', 'Lihat Showroom'),
                              style: const TextStyle(color: Colors.white38, fontSize: 11),
                            ),
                          ],
                        ),
                      ),

                      // Tombol Unfollow Toko
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white70,
                          backgroundColor: Colors.white10,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: Colors.white24, width: 0.8),
                          ),
                        ),
                        onPressed: () async {
                          await FirebaseFirestore.instance
                              .collection('users')
                              .doc(uid)
                              .collection('marketplace_following')
                              .doc(sellerId)
                              .delete();
                        },
                        child: Text(
                          t('Unfollow', 'Berhenti'),
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
//............................................................................//