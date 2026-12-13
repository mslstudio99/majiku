//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: SELLER_PROFILE_FORUSER_SCREEN.DART                                   //
// ETALASE PUBLIK SHOWROOM PENJUAL (2 TAB: READY STOCK & SOLD OUT)            //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart'; // [BARU]: Pemicu Tautan Google Maps Eksternal

import '../../../providers/config_provider.dart';
import '../models/marketplace_model.dart';
import '../services/firestore_marketplace_service.dart';
import 'marketplace_feed_screen.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP                                           //
class SellerProfileForuserScreen extends ConsumerStatefulWidget {
  final String sellerKey; // ID Toko / Seller ID
  final String? initialStoreName;
  final String? initialAvatarUrl;

  const SellerProfileForuserScreen({
    super.key,
    required this.sellerKey,
    this.initialStoreName,
    this.initialAvatarUrl,
  });

  @override
  ConsumerState<SellerProfileForuserScreen> createState() =>
      _SellerProfileForuserScreenState();
}

class _SellerProfileForuserScreenState
    extends ConsumerState<SellerProfileForuserScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreMarketplaceService _service = FirestoreMarketplaceService();
  late final TabController _tabController;

  User? _currentUser;
  bool _isFollowing = false;
  bool _isFollowLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this); // 2 Tab: Ready & Sold Out
    _currentUser = FirebaseAuth.instance.currentUser;
    _checkInitialFollowStatus();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _checkInitialFollowStatus() async {
    final uid = _currentUser?.uid;
    if (uid == null || uid.isEmpty || widget.sellerKey.isEmpty) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('marketplace_following')
          .doc(widget.sellerKey.trim())
          .get();

      if (mounted) {
        setState(() {
          _isFollowing = doc.exists;
        });
      }
    } catch (_) {}
  }

  Future<void> _handleToggleFollow(MarketplaceSellerModel seller) async {
    final user = _currentUser;
    if (user == null || _isFollowLoading) return;

    setState(() => _isFollowLoading = true);

    final effectiveKey = seller.sellerId.isNotEmpty ? seller.sellerId : widget.sellerKey;
    final followRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('marketplace_following')
        .doc(effectiveKey);

    try {
      if (_isFollowing) {
        await followRef.delete();
        if (mounted) {
          setState(() {
            _isFollowing = false;
            _isFollowLoading = false;
          });
        }
      } else {
        await followRef.set({
          'seller_id': effectiveKey,
          'store_name': seller.storeName,
          'avatar_url': seller.avatarUrl,
          'followed_at': FieldValue.serverTimestamp(),
        });
        if (mounted) {
          setState(() {
            _isFollowing = true;
            _isFollowLoading = false;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _isFollowLoading = false);
    }
  }

  void _shareStore(MarketplaceSellerModel seller, bool isIndo) async {
    final shareUrl = 'https://app.majiku.net/?store=${seller.sellerId}';
    final shareText = isIndo
        ? '🚗 Kunjungi Showroom & Toko Mobil ${seller.storeName} di Marketplace Majiku!\n$shareUrl'
        : '🚗 Check out Showroom ${seller.storeName} on Majiku Marketplace!\n$shareUrl';

    await Clipboard.setData(ClipboardData(text: shareText));

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isIndo ? 'Tautan showroom berhasil disalin ke papan klip!' : 'Showroom link copied to clipboard!',
          ),
          backgroundColor: const Color(0xFF2563EB),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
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
//............................................................................//

//No ke-3....................................................................//
//MAIN BUILD & NESTED SCROLL VIEW (WITH REALTIME PRODUCT COUNT STREAM)       //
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
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.initialStoreName != null ? widget.initialStoreName! : (isIndo ? 'Profil Toko' : 'Store Profile'),
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: StreamBuilder<MarketplaceSellerModel?>(
        stream: _service.streamSellerProfile(widget.sellerKey),
        builder: (context, snapshot) {
          final seller = snapshot.data ??
              MarketplaceSellerModel.empty(
                widget.sellerKey,
                defaultName: widget.initialStoreName ?? 'Toko',
                defaultAvatar: widget.initialAvatarUrl ?? '',
              );

          // [SINKRONISASI REALTIME PRODUK]: Stream seluruh produk toko untuk hitung riil
          return StreamBuilder<List<MarketplaceProductModel>>(
            stream: _service.streamSellerProducts(seller.sellerId),
            builder: (context, productsSnapshot) {
              final allSellerProducts = productsSnapshot.data ?? [];
              final int realTotalProducts = allSellerProducts.isNotEmpty
                  ? allSellerProducts.length
                  : (seller.totalProducts > 0 ? seller.totalProducts : 0);

              return NestedScrollView(
                headerSliverBuilder: (context, innerBoxIsScrolled) {
                  return [
                    SliverToBoxAdapter(
                      child: _buildStoreHeader(
                        seller: seller,
                        totalProductsCount: realTotalProducts,
                        t: t,
                        isIndo: isIndo,
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _SliverAppBarDelegate(
                        TabBar(
                          controller: _tabController,
                          indicatorColor: Colors.amberAccent,
                          labelColor: Colors.amberAccent,
                          unselectedLabelColor: Colors.white60,
                          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                          tabs: [
                            Tab(
                              icon: const Icon(Icons.storefront_rounded, size: 18),
                              text: t('Ready Stock', 'Tersedia (Ready)'),
                            ),
                            Tab(
                              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                              text: t('Sold Out', 'Terjual (Sold Out)'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ];
                },
                body: TabBarView(
                  controller: _tabController,
                  children: [
                    // TAB 1: UNIT TERSEDIA (READY STOCK)
                    _buildStoreProductsTab(sellerId: seller.sellerId, isSoldTab: false, t: t),

                    // TAB 2: UNIT TERJUAL (SOLD OUT)
                    _buildStoreProductsTab(sellerId: seller.sellerId, isSoldTab: true, t: t),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
//............................................................................//

//No ke-4....................................................................//
//STORE HEADER (AVATAR, ALAMAT CENTER, TOMBOL FOTO TEMPAT & GOOGLE MAPS)     //
  Widget _buildStoreHeader({
    required MarketplaceSellerModel seller,
    required int totalProductsCount,
    required String Function(String, String) t,
    required bool isIndo,
  }) {
    final avatar = seller.avatarUrl.isNotEmpty ? seller.avatarUrl : (widget.initialAvatarUrl ?? '');
    final name = seller.storeName.isNotEmpty ? seller.storeName : (widget.initialStoreName ?? (isIndo ? 'Toko Penjual' : 'Seller Store'));
    final handle = seller.handle.isNotEmpty ? seller.handle : '@toko';

    final isSelf = _currentUser != null &&
        (_currentUser!.uid == seller.ownerUid ||
            (_currentUser!.email != null && _currentUser!.email!.toLowerCase() == seller.email.toLowerCase()));

    // Lokasi Wilayah Geografis (Kota & Provinsi)
    final String cityPart = seller.city.trim();
    final String provincePart = seller.province.trim();
    String locationText = '';
    if (cityPart.isNotEmpty && provincePart.isNotEmpty) {
      locationText = '📍 $cityPart, $provincePart';
    } else if (cityPart.isNotEmpty) {
      locationText = '📍 $cityPart';
    } else if (provincePart.isNotEmpty) {
      locationText = '📍 $provincePart';
    }

    final bool hasAddress = seller.address.trim().isNotEmpty;
    final bool hasMaps = seller.googleMapsUrl.trim().isNotEmpty;
    final bool hasBusinessPhoto = seller.businessPhotoUrl.trim().isNotEmpty;

    // Alamat lengkap toko
    final String fullAddress = seller.district.trim().isNotEmpty
        ? '${seller.address.trim()}, Kec. ${seller.district.trim()}'
        : seller.address.trim();

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      decoration: const BoxDecoration(
        color: Color(0xFF16161C),
        border: Border(bottom: BorderSide(color: Colors.white10, width: 0.8)),
      ),
      child: Column(
        children: [
          // 1. Avatar Toko Seller
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.amberAccent, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.amberAccent.withOpacity(0.25),
                  blurRadius: 12,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: CircleAvatar(
              radius: 42,
              backgroundColor: const Color(0xFF1E1E24),
              backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
              child: avatar.isEmpty
                  ? const Icon(Icons.storefront_rounded, color: Colors.white54, size: 40)
                  : null,
            ),
          ),
          const SizedBox(height: 12),

          // 2. Nama Toko + Centang Verifikasi
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (seller.isVerified) ...[
                const SizedBox(width: 6),
                const Icon(Icons.verified, color: Colors.blueAccent, size: 18),
              ],
            ],
          ),
          const SizedBox(height: 4),

          // 3. Handle Toko & Lokasi Wilayah (Kota & Provinsi)
          Text(
            locationText.isNotEmpty ? '$handle • $locationText' : handle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54, fontSize: 13),
          ),
          const SizedBox(height: 14),

          // [KOTAK IDENTITAS FISIK]: ALAMAT RATA TENGAH, FOTO TEMPAT & LINK GOOGLE MAPS
          if (hasAddress || hasBusinessPhoto || hasMaps)
            Container(
              constraints: const BoxConstraints(maxWidth: 580),
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A22),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12, width: 0.8),
              ),
              child: Column(
                children: [
                  // A. Alamat Lengkap Toko Fisik (RATA TENGAH RAPI)
                  if (hasAddress) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.location_on_rounded, color: Colors.amberAccent, size: 18),
                        const SizedBox(width: 6),
                        Text(
                          t('Store Address', 'Alamat Toko'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      fullAddress,
                      textAlign: TextAlign.center, // <-- RATA TENGAH RAPI SESUAI PERMINTAAN
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // B. Tombol Aksi: LIHAT FOTO TEMPAT USAHA (DI ATAS GOOGLE MAPS)
                  if (hasBusinessPhoto) ...[
                    InkWell(
                      onTap: () => _showBusinessPhotoDialog(
                        context: context,
                        photoUrl: seller.businessPhotoUrl,
                        storeName: name,
                        t: t,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.cyanAccent.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.cyanAccent.withOpacity(0.4), width: 0.8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.store_mall_directory_rounded, color: Colors.cyanAccent, size: 17),
                            const SizedBox(width: 8),
                            Text(
                              t('View Store / Showroom Photo', 'Lihat Foto Tempat Usaha'),
                              style: const TextStyle(
                                color: Colors.cyanAccent,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(Icons.visibility_rounded, color: Colors.cyanAccent, size: 14),
                          ],
                        ),
                      ),
                    ),
                    if (hasMaps) const SizedBox(height: 10),
                  ],

                  // C. Tombol Tautan GOOGLE MAPS INTERAKTIF (DI BAWAH FOTO TEMPAT)
                  if (hasMaps)
                    InkWell(
                      onTap: () async {
                        final uri = Uri.tryParse(seller.googleMapsUrl.trim());
                        if (uri != null && await canLaunchUrl(uri)) {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        } else {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(t('Cannot open Google Maps URL', 'Tidak dapat membuka link Google Maps')),
                                backgroundColor: Colors.redAccent,
                              ),
                            );
                          }
                        }
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.amberAccent.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.amberAccent.withOpacity(0.4), width: 0.8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.map_rounded, color: Colors.amberAccent, size: 17),
                            const SizedBox(width: 8),
                            Text(
                              t('Open in Google Maps', 'Buka di Google Maps'),
                              style: const TextStyle(
                                color: Colors.amberAccent,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(Icons.open_in_new_rounded, color: Colors.amberAccent, size: 13),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

          // 5. Baris 2 Kotak Statistik Universal (TOTAL PRODUK & TAYANGAN TOKO)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildStatBox(
                label: t('Total Products', 'Total Produk'),
                value: _formatCompact(totalProductsCount),
                icon: Icons.inventory_2_rounded,
                iconColor: Colors.amberAccent,
              ),
              _buildStatBox(
                label: t('Store Views', 'Tayangan Toko'),
                value: _formatCompact(seller.totalViews),
                icon: Icons.remove_red_eye_rounded,
                iconColor: Colors.orangeAccent,
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 6. Tombol Aksi: Follow Toko & Share
          Row(
            children: [
              if (!isSelf)
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isFollowing ? const Color(0xFF262630) : Colors.amberAccent,
                      foregroundColor: _isFollowing ? Colors.white : Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: _isFollowing ? Colors.white24 : Colors.amberAccent,
                          width: 1,
                        ),
                      ),
                    ),
                    onPressed: _isFollowLoading ? null : () => _handleToggleFollow(seller),
                    icon: _isFollowLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.amberAccent),
                          )
                        : Icon(
                            _isFollowing ? Icons.how_to_reg_rounded : Icons.storefront_rounded,
                            size: 18,
                          ),
                    label: Text(
                      _isFollowing ? t('Following Store', 'Mengikuti Toko') : t('Follow Store', 'Ikuti Toko'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                    ),
                  ),
                ),
              if (!isSelf) const SizedBox(width: 10),

              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: const Color(0xFF1E1E24),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: Colors.white24, width: 1),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => _shareStore(seller, isIndo),
                  icon: const Icon(Icons.share_rounded, size: 17, color: Colors.white70),
                  label: Text(
                    t('Share', 'Bagikan'),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// [MODAL DIALOG PRATINJAU FOTO TEMPAT USAHA FISIK]
  void _showBusinessPhotoDialog({
    required BuildContext context,
    required String photoUrl,
    required String storeName,
    required String Function(String, String) t,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Bar Judul Modal
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.store_mall_directory_rounded, color: Colors.cyanAccent, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        t('Showroom / Store Photo', 'Foto Fisik Tempat Usaha'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white12, height: 1),

            // Foto Tempat Usaha Penuh
            Container(
              constraints: const BoxConstraints(maxHeight: 380),
              color: Colors.black,
              child: InteractiveViewer(
                clipBehavior: Clip.none,
                child: Image.network(
                  photoUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return const SizedBox(
                      height: 220,
                      child: Center(child: CircularProgressIndicator(color: Colors.cyanAccent)),
                    );
                  },
                  errorBuilder: (_, __, ___) => const SizedBox(
                    height: 180,
                    child: Center(
                      child: Icon(Icons.broken_image_rounded, color: Colors.white30, size: 48),
                    ),
                  ),
                ),
              ),
            ),

            // Footer Keterangan Toko
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Text(
                storeName,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatBox({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      width: 135,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E26),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ],
      ),
    );
  }
//............................................................................//

//No ke-5....................................................................//
//TAB CONTENT STREAM (READY STOCK VS SOLD OUT GRID)                          //
  Widget _buildStoreProductsTab({
    required String sellerId,
    required bool isSoldTab,
    required String Function(String, String) t,
  }) {
    if (sellerId.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: Colors.amberAccent));
    }

    return StreamBuilder<List<MarketplaceProductModel>>(
      stream: _service.streamSellerProducts(sellerId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(40),
              child: CircularProgressIndicator(color: Colors.amberAccent),
            ),
          );
        }

        const fallbackId = '';
        final allProducts = snapshot.data ?? [];
        final filteredProducts = allProducts.where((p) {
          return isSoldTab ? p.isSoldOut : !p.isSoldOut;
        }).toList();

        if (filteredProducts.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSoldTab ? Icons.check_circle_outline_rounded : Icons.directions_car_filled_outlined,
                    color: Colors.white24,
                    size: 56,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isSoldTab
                        ? t('No Sold Out units in this showroom.', 'Belum ada unit terjual di showroom ini.')
                        : t('No Ready Stock units available.', 'Belum ada unit mobil tersedia.'),
                    style: const TextStyle(color: Colors.white54, fontSize: 13.5),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth >= 800;
            final int cols = isWide ? 4 : 2;

            return GridView.builder(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 12,
                mainAxisSpacing: 16,
                childAspectRatio: 0.55, // Poster portrait 9:16
              ),
              itemCount: filteredProducts.length,
              itemBuilder: (context, idx) {
                return _buildProductCard(filteredProducts[idx]);
              },
            );
          },
        );
      },
    );
  }
//............................................................................//

//No ke-6....................................................................//
//PRODUCT CARD (PORTRAIT 9:16, PRICE & BADGES) & DELEGATE                    //
  Widget _buildProductCard(MarketplaceProductModel product) {
    final firstPhoto = product.imageUrls.isNotEmpty ? product.imageUrls.first : '';
    final carAttrs = product.carAttributes;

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
            // 1. Judul Unit (Huruf Kapital)
            SizedBox(
              height: 36,
              child: Text(
                product.title.toUpperCase(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  height: 1.25,
                ),
              ),
            ),
            const SizedBox(height: 6),

            // 2. Poster Foto Utama Portrait 9:16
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

                        // Badge Status Jual
                        Positioned(
                          top: 6,
                          left: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: product.isSoldOut ? Colors.redAccent : const Color(0xFF10B981),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              product.isSoldOut ? 'Sold Out' : 'Ready',
                              style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),

                        // Harga Jual di Sudut Kanan Bawah
                        Positioned(
                          bottom: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.85),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _formatRupiah(product.price),
                              style: const TextStyle(
                                color: Colors.amberAccent,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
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

            // 3. Baris Spesifikasi (Transmisi & Tahun)
            Row(
              children: [
                _buildBadge(carAttrs.transmisi, Colors.cyanAccent),
                const SizedBox(width: 4),
                _buildBadge('Th ${carAttrs.tahun}', Colors.white70),
              ],
            ),
            const SizedBox(height: 4),

            // 4. Baris Tayangan (Views)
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
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(String text, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: Colors.white10,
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
        child: Icon(Icons.directions_car_filled_rounded, color: Colors.white24, size: 30),
      ),
    );
  }
}

// Delegate pembantu TabBar agar tetap menempel (pinned) saat di-scroll
class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;

  _SliverAppBarDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: const Color(0xFF18181F),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return false;
  }
}
//............................................................................//