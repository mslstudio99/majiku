//============================================================================//
// DIREKTORI: LIB/ENTERTAINMENT/MARKETPLACE/SCREENS/                          //
// FILE: MARKETPLACE_INVENTORY_SCREEN.DART                                   //
// MANAJEMEN STOK UNIT & RIWAYAT KATALOG SELLER (READY, SOLD OUT, DELETE)     //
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
import 'product_upload_content.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP                                           //
class MarketplaceInventoryScreen extends ConsumerStatefulWidget {
  final int initialTabIndex; // 0 untuk Ready, 1 untuk Sold Out
  final String sellerId;

  const MarketplaceInventoryScreen({
    super.key,
    this.initialTabIndex = 0,
    required this.sellerId,
  });

  @override
  ConsumerState<MarketplaceInventoryScreen> createState() =>
      _MarketplaceInventoryScreenState();
}

class _MarketplaceInventoryScreenState
    extends ConsumerState<MarketplaceInventoryScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreMarketplaceService _service = FirestoreMarketplaceService();
  late final TabController _tabController;
  User? _currentUser;
  String _resolvedSellerId = '';

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    _resolvedSellerId = widget.sellerId.trim();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    _resolveSellerIdIfEmpty();
  }

  Future<void> _resolveSellerIdIfEmpty() async {
    if (_resolvedSellerId.isNotEmpty) return;
    final uid = _currentUser?.uid ?? '';
    final email = _currentUser?.email ?? '';
    if (uid.isEmpty) return;

    final profile = await _service.getSellerProfile(email, userId: uid);
    if (profile != null && mounted) {
      setState(() {
        _resolvedSellerId = profile.sellerId;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
//............................................................................//

//No ke-3....................................................................//
//LIFECYCLE, TOGGLE SOLD OUT & DELETE ACTION HANDLERS                        //
  Future<void> _toggleSoldStatus(MarketplaceProductModel product, bool markSold, String Function(String, String) t) async {
    try {
      await _service.toggleProductSoldStatus(
        product.id,
        markSold,
        sellerId: product.sellerId.isNotEmpty ? product.sellerId : _resolvedSellerId,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              markSold
                  ? t('Unit marked as Sold Out!', 'Unit ditandai Terjual (Sold Out)!')
                  : t('Unit is now Ready for sale!', 'Unit kembali Tersedia (Ready)!'),
            ),
            backgroundColor: markSold ? Colors.orangeAccent : const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengubah status unit: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _deleteProduct(MarketplaceProductModel product, String Function(String, String) t, bool isIndo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.delete_forever_rounded, color: Colors.redAccent, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isIndo ? 'Hapus Unit Ini?' : 'Delete This Unit?',
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Text(
          isIndo
              ? 'Unit "${product.title}" akan dihapus permanen dari etalase showroom. Tindakan ini tidak dapat dibatalkan.'
              : 'Unit "${product.title}" will be permanently removed from your showroom. This action cannot be undone.',
          style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            child: Text(isIndo ? 'Batal' : 'Cancel', style: const TextStyle(color: Colors.white54)),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            child: Text(isIndo ? 'Ya, Hapus' : 'Yes, Delete', style: const TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final effectiveSellerKey = product.sellerId.isNotEmpty ? product.sellerId : _resolvedSellerId;
      await _service.deleteProduct(product.id, sellerId: effectiveSellerKey);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isIndo ? 'Unit berhasil dihapus dari inventori.' : 'Unit successfully deleted.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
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

//No ke-4....................................................................//
//MAIN BUILD, APPBAR & TABBAR HEADER                                         //
  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    return Scaffold(
      backgroundColor: const Color(0xFF121214),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E24),
        elevation: 0,
        title: Text(
          t('Vehicle Inventory & Stock', 'Inventori Stok Unit Mobil'),
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_to_photos_rounded, color: Colors.amberAccent, size: 22),
            tooltip: t('Upload New Unit', 'Upload Unit Baru'),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const ProductUploadContentScreen()),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.amberAccent,
          indicatorWeight: 3,
          labelColor: Colors.amberAccent,
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          tabs: [
            Tab(
              icon: const Icon(Icons.directions_car_rounded, size: 19),
              text: t('Ready Stock', 'Tersedia (Ready)'),
            ),
            Tab(
              icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
              text: t('Sold Out', 'Terjual (Sold Out)'),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // TAB 1: UNIT TERSEDIA (READY / PROCESSING)
          _buildInventoryList(isSoldTab: false, t: t, isIndo: isIndo),

          // TAB 2: UNIT TERJUAL (SOLD OUT)
          _buildInventoryList(isSoldTab: true, t: t, isIndo: isIndo),
        ],
      ),
    );
  }
//............................................................................//

//No ke-5....................................................................//
//INVENTORY LIST VIEW BUILDER (STREAM REALTIME & EMPTY STATE)                //
  Widget _buildInventoryList({
    required bool isSoldTab,
    required String Function(String, String) t,
    required bool isIndo,
  }) {
    if (_resolvedSellerId.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: Colors.amberAccent));
    }

    return StreamBuilder<List<MarketplaceProductModel>>(
      stream: _service.streamSellerProducts(_resolvedSellerId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Colors.amberAccent));
        }

        final allUnits = snapshot.data ?? [];
        final filteredUnits = allUnits.where((p) {
          return isSoldTab ? p.isSoldOut : !p.isSoldOut;
        }).toList();

        if (filteredUnits.isEmpty) {
          return _buildEmptyState(isSoldTab, t, isIndo);
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: filteredUnits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 14),
          itemBuilder: (context, idx) {
            final product = filteredUnits[idx];
            return _buildProductInventoryCard(product, t, isIndo);
          },
        );
      },
    );
  }

  Widget _buildEmptyState(bool isSoldTab, String Function(String, String) t, bool isIndo) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSoldTab ? Icons.check_circle_outline_rounded : Icons.directions_car_filled_outlined,
              color: Colors.white24,
              size: 64,
            ),
            const SizedBox(height: 16),
            Text(
              isSoldTab
                  ? t('No Sold Out Units Yet', 'Belum Ada Unit yang Terjual')
                  : t('No Ready Stock Units', 'Belum Ada Stok Mobil Tersedia'),
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              isSoldTab
                  ? t(
                      'Cars marked as Sold Out will appear here as your showroom success track record.',
                      'Mobil yang Anda tandai Terjual akan muncul di sini sebagai portofolio keberhasilan showroom Anda.',
                    )
                  : t(
                      'Upload your vehicle inventory to start generating AI promotions and receiving WhatsApp inquiries.',
                      'Upload unit kendaraan Anda untuk mulai meracik narasi AI dan menerima chat peminat via WhatsApp.',
                    ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 13, height: 1.4),
            ),
            if (!isSoldTab) ...[
              const SizedBox(height: 22),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amberAccent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.add_to_photos_rounded, size: 20),
                label: Text(
                  t('Upload First Vehicle', 'Upload Mobil Pertama'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (context) => const ProductUploadContentScreen()),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
//............................................................................//

//No ke-6....................................................................//
//INVENTORY CARD COMPONENT, METRICS ROW & STOCK STATUS TOGGLE                //
  Widget _buildProductInventoryCard(
    MarketplaceProductModel product,
    String Function(String, String) t,
    bool isIndo,
  ) {
    final firstPhoto = product.imageUrls.isNotEmpty ? product.imageUrls.first : '';
    final carAttrs = product.carAttributes;
    final isProcessing = product.status == 'PROCESSING';

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: product.isSoldOut
              ? Colors.white12
              : (isProcessing ? Colors.orangeAccent.withOpacity(0.5) : Colors.white24),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Baris Atas: Thumbnail Portrait 9:16, Judul & Harga
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Thumbnail Portrait 9:16
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 72,
                    height: 110,
                    color: const Color(0xFF141418),
                    child: firstPhoto.isNotEmpty
                        ? Image.network(firstPhoto, fit: BoxFit.cover)
                        : const Icon(Icons.directions_car_rounded, color: Colors.white24, size: 30),
                  ),
                ),
                const SizedBox(width: 14),

                // Detail Informasi Unit
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Judul Mobil
                      Text(
                        product.title.toUpperCase(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),

                      // Harga Jual Rupiah
                      Text(
                        _formatRupiah(product.price),
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Barisan Badge (Tahun, Transmisi, Pajak, Surat)
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _buildBadge(carAttrs.transmisi, Colors.cyanAccent),
                          _buildBadge('Th ${carAttrs.tahun}', Colors.white70),
                          _buildBadge(
                            carAttrs.pajakOn ? 'Pajak ON' : 'Pajak OFF',
                            carAttrs.pajakOn ? const Color(0xFF10B981) : Colors.redAccent,
                          ),
                          _buildBadge('Surat ${carAttrs.suratSurat}', Colors.amberAccent),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Indikator Status AI / Tayang
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: isProcessing
                                  ? Colors.orangeAccent
                                  : (product.isSoldOut ? Colors.redAccent : Colors.lightGreenAccent),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isProcessing
                                ? t('PROCESSING AI NARRATION', 'MERACIK NARASI AI...')
                                : (product.isSoldOut
                                    ? t('SOLD OUT (TERJUAL)', 'TERJUAL (SOLD OUT)')
                                    : t('ACTIVE / READY', 'AKTIF TAYANG')),
                            style: TextStyle(
                              color: isProcessing
                                  ? Colors.orangeAccent
                                  : (product.isSoldOut ? Colors.redAccent : Colors.lightGreenAccent),
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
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
          const Divider(color: Colors.white10, height: 1),

          // Baris Bawah: Metrik Views & Tombol Aksi (Play, Toggle Sold Out, Delete)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                // Views Count
                Row(
                  children: [
                    const Icon(Icons.remove_red_eye_rounded, color: Colors.white54, size: 16),
                    const SizedBox(width: 5),
                    Text(
                      _formatCompact(product.viewsCount),
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(width: 14),

                // Foto Count
                Row(
                  children: [
                    const Icon(Icons.photo_library_rounded, color: Colors.white54, size: 15),
                    const SizedBox(width: 5),
                    Text(
                      '${product.imageUrls.length} Foto',
                      style: const TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
                const Spacer(),

                // Tombol 1: Putar di Feed Player (Jika Ready)
                if (product.isReady)
                  IconButton(
                    icon: const Icon(Icons.play_circle_fill_rounded, color: Colors.amberAccent, size: 26),
                    tooltip: t('View in Feed Player', 'Lihat di Pemutar Feed'),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => MarketplaceFeedScreen(initialProductId: product.id),
                        ),
                      );
                    },
                  ),

                // Tombol 2: Sakelar Tandai Terjual / Aktifkan Kembali
                IconButton(
                  icon: Icon(
                    product.isSoldOut ? Icons.replay_rounded : Icons.check_circle_outline_rounded,
                    color: product.isSoldOut ? Colors.lightGreenAccent : Colors.orangeAccent,
                    size: 24,
                  ),
                  tooltip: product.isSoldOut
                      ? t('Reactivate Unit', 'Aktifkan Kembali')
                      : t('Mark as Sold Out', 'Tandai Terjual (Sold Out)'),
                  onPressed: () => _toggleSoldStatus(product, !product.isSoldOut, t),
                ),

                // Tombol 3: Hapus Unit
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 22),
                  tooltip: t('Delete Unit', 'Hapus Unit'),
                  onPressed: () => _deleteProduct(product, t, isIndo),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }
}
//............................................................................//