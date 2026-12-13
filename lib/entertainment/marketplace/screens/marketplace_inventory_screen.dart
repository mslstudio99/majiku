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
//LIFECYCLE, TOGGLE SOLD OUT, EDIT PRICE & DELETE ACTION HANDLERS             //
  Future<void> _toggleSoldStatus(MarketplaceProductModel product, bool markSold, String Function(String, String) t) async {
    // [PROTEKSI KETAT]: Layanan Jasa tidak bisa diubah statusnya menjadi Sold Out
    if (product.isServiceProduct) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Service products are always available and cannot be marked as sold out.',
                'Layanan jasa selalu tersedia (Ready) dan tidak dapat ditandai terjual.',
              ),
            ),
            backgroundColor: Colors.amberAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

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
                  ? t('Product marked as Sold Out!', 'Produk ditandai Terjual (Sold Out)!')
                  : t('Product is now Ready for sale!', 'Produk kembali Tersedia (Ready)!'),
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
            content: Text('Gagal mengubah status produk: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  /// [BARU]: Dialog Interaktif Edit Nominal Harga Jual Produk
  Future<void> _editProductPrice(MarketplaceProductModel product, String Function(String, String) t, bool isIndo) async {
    final priceController = TextEditingController(text: product.price.toInt().toString());
    String currentFormattedPreview = _formatRupiah(product.price);

    final updatedPrice = await showDialog<double>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1E1E24),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  const Icon(Icons.price_change_outlined, color: Colors.amberAccent, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isIndo ? 'Ubah Harga Produk' : 'Edit Product Price',
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.title.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: priceController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      prefixText: 'Rp ',
                      prefixStyle: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold),
                      labelText: isIndo ? 'Nominal Harga Baru' : 'New Price Amount',
                      labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
                      filled: true,
                      fillColor: const Color(0xFF141418),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Colors.amberAccent, width: 1.5),
                      ),
                    ),
                    onChanged: (val) {
                      final cleanVal = double.tryParse(val.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0.0;
                      setDialogState(() {
                        currentFormattedPreview = _formatRupiah(cleanVal);
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${isIndo ? "Tampilan:" : "Preview:"} $currentFormattedPreview',
                    style: const TextStyle(color: Colors.amberAccent, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  child: Text(isIndo ? 'Batal' : 'Cancel', style: const TextStyle(color: Colors.white54)),
                  onPressed: () => Navigator.of(ctx).pop(null),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amberAccent,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Text(isIndo ? 'Simpan Harga' : 'Save Price', style: const TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: () {
                    final cleanDigits = priceController.text.replaceAll(RegExp(r'[^0-9]'), '');
                    final parsed = double.tryParse(cleanDigits);
                    if (parsed != null && parsed >= 0) {
                      Navigator.of(ctx).pop(parsed);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isIndo ? 'Masukkan nominal angka yang valid!' : 'Enter a valid price amount!'),
                          backgroundColor: Colors.redAccent,
                        ),
                      );
                    }
                  },
                ),
              ],
            );
          },
        );
      },
    );

    if (updatedPrice != null && mounted) {
      try {
        final effectiveSellerKey = product.sellerId.isNotEmpty ? product.sellerId : _resolvedSellerId;
        await _service.updateProductPrice(product.id, updatedPrice, sellerId: effectiveSellerKey);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isIndo
                    ? 'Harga berhasil diperbarui menjadi ${_formatRupiah(updatedPrice)}'
                    : 'Price successfully updated to ${_formatRupiah(updatedPrice)}',
              ),
              backgroundColor: const Color(0xFF10B981),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal memperbarui harga: $e'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    }
  }

  /// [ALUR RESMI PERSETUJUAN]: Pengajuan Permohonan Hapus Produk ke Admin & Sub-Admin
  Future<void> _deleteProduct(MarketplaceProductModel product, String Function(String, String) t, bool isIndo) async {
    // Cegah duplikasi permohonan jika sedang menunggu persetujuan
    if (product.status == 'PENDING_DELETE') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isIndo
                ? 'Produk ini sudah diajukan untuk dihapus dan sedang ditinjau oleh Admin / Sub-Admin.'
                : 'This product deletion request is already under review by Admin / Sub-Admin.',
          ),
          backgroundColor: Colors.orangeAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final reasonController = TextEditingController();
    String? validationErrorMessage; // [BARU]: State error validasi tepat di dalam dialog

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1E1E24),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  const Icon(Icons.delete_forever_rounded, color: Colors.redAccent, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isIndo ? 'Ajukan Hapus Produk?' : 'Request Product Deletion?',
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isIndo
                        ? 'Penghapusan produk "${product.title}" memerlukan persetujuan Admin atau Sub-Admin Pusat demi keamanan etalase.'
                        : 'Deletion of "${product.title}" requires Admin or Sub-Admin approval for storefront safety.',
                    style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 14),

                  // [BARU & PROFESIONAL]: Banner Pop-up Tepat di Atas Kotak Pengisian (Merah & Teks Putih Bersih)
                  if (validationErrorMessage != null) ...[
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.shade700,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.redAccent, width: 1),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.redAccent.withOpacity(0.35),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline_rounded, color: Colors.white, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              validationErrorMessage!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Kotak Pengisian Alasan Penghapusan
                  TextField(
                    controller: reasonController,
                    maxLines: 2,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: isIndo ? 'Alasan penghapusan (wajib diisi)...' : 'Reason for deletion (required)...',
                      hintStyle: const TextStyle(color: Colors.white30, fontSize: 13),
                      filled: true,
                      fillColor: const Color(0xFF141418),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    onChanged: (val) {
                      // Hilangkan banner merah seketika saat user mulai mengetik
                      if (validationErrorMessage != null && val.trim().isNotEmpty) {
                        setDialogState(() {
                          validationErrorMessage = null;
                        });
                      }
                    },
                  ),
                ],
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
                  child: Text(isIndo ? 'Kirim Pengajuan' : 'Submit Request', style: const TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: () {
                    // Validasi: Munculkan banner pop-up di atas TextField
                    if (reasonController.text.trim().isEmpty) {
                      setDialogState(() {
                        validationErrorMessage = isIndo
                            ? 'Harap cantumkan alasan penghapusan.'
                            : 'Please enter the deletion reason.';
                      });
                      return;
                    }
                    Navigator.of(ctx).pop(true);
                  },
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true && mounted) {
      try {
        final effectiveSellerKey = product.sellerId.isNotEmpty ? product.sellerId : _resolvedSellerId;
        await _service.requestDeleteProduct(
          product: product,
          deleteReason: reasonController.text.trim(),
          sellerId: effectiveSellerKey,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isIndo
                    ? 'Pengajuan hapus berhasil dikirim ke Admin / Sub-Admin untuk ditinjau.'
                    : 'Deletion request successfully submitted for Admin / Sub-Admin review.',
              ),
              backgroundColor: Colors.blueAccent,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal mengirim permohonan hapus: $e'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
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
          t('Product Inventory & Stock', 'Inventori Stok Produk'),
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_to_photos_rounded, color: Colors.amberAccent, size: 22),
            tooltip: t('Upload New Product', 'Upload Produk Baru'),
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
              icon: const Icon(Icons.inventory_2_rounded, size: 19),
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
              isSoldTab ? Icons.check_circle_outline_rounded : Icons.inventory_2_outlined,
              color: Colors.white24,
              size: 64,
            ),
            const SizedBox(height: 16),
            Text(
              isSoldTab
                  ? t('No Sold Out Products Yet', 'Belum Ada Produk Terjual')
                  : t('No Ready Stock Products', 'Belum Ada Stok Produk Tersedia'),
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              isSoldTab
                  ? t(
                      'Products marked as Sold Out will appear here as your storefront success track record.',
                      'Produk yang Anda tandai Terjual akan muncul di sini sebagai portofolio keberhasilan toko Anda.',
                    )
                  : t(
                      'Upload your product inventory to start generating AI promotions and receiving WhatsApp inquiries.',
                      'Upload stok produk Anda untuk mulai meracik narasi AI dan menerima chat peminat via WhatsApp.',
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
                  t('Upload First Product', 'Upload Produk Pertama'),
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
//INVENTORY CARD COMPONENT, METRICS ROW & ACTIONS (EDIT PRICE, TOGGLE, DEL)  //
  Widget _buildProductInventoryCard(
    MarketplaceProductModel product,
    String Function(String, String) t,
    bool isIndo,
  ) {
    final firstPhoto = product.imageUrls.isNotEmpty ? product.imageUrls.first : '';
    final isProcessing = product.status == 'PROCESSING';
    final isPendingDelete = product.status == 'PENDING_DELETE';

    // [EKSTRAKSI ATRIBUT MULTI-FORM]:
    final attrs = product.attributes;
    final dynamic rawStock = attrs['stok'];
    final String? satuan = attrs['satuan']?.toString().trim();
    final String? luasTanah = attrs['luas_tanah']?.toString().trim();
    final String? legalitas = attrs['legalitas']?.toString().trim();
    final bool isService = product.isServiceProduct;

    // [DETEKSI CERDAS NAMA FORMULIR ASAL PRODUK - WARNA SERAGAM CYAN ACCENT TERANG]:
    String formBadgeLabel = 'Barang';
    const Color formBadgeColor = Colors.cyanAccent;

    if (attrs.containsKey('jenis_properti') || attrs.containsKey('luas_tanah') || attrs.containsKey('luas_bangunan')) {
      formBadgeLabel = 'Properti';
    } else if (isService || attrs.containsKey('jenis_jasa')) {
      formBadgeLabel = 'Jasa';
    } else if (attrs.containsKey('nomor_polisi') || attrs.containsKey('jenis_kendaraan')) {
      formBadgeLabel = 'Kendaraan';
    } else if (attrs.containsKey('jenis_produk') || attrs.containsKey('stok')) {
      formBadgeLabel = 'Barang';
    }

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isPendingDelete
              ? Colors.redAccent.withOpacity(0.6)
              : (product.isSoldOut
                  ? Colors.white12
                  : (isProcessing ? Colors.orangeAccent.withOpacity(0.5) : Colors.white24)),
          width: isPendingDelete ? 1.5 : 1,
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
                        : const Icon(Icons.inventory_2_rounded, color: Colors.white24, size: 30),
                  ),
                ),
                const SizedBox(width: 14),

                // Detail Informasi Produk
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Judul Produk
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

                      // Harga Jual Rupiah + Shortcut Tombol Edit Harga
                      Row(
                        children: [
                          Text(
                            _formatRupiah(product.price),
                            style: const TextStyle(
                              color: Colors.amberAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (!isPendingDelete)
                            InkWell(
                              onTap: () => _editProductPrice(product, t, isIndo),
                              borderRadius: BorderRadius.circular(4),
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Icon(
                                  Icons.edit_note_rounded,
                                  color: Colors.amberAccent.withOpacity(0.85),
                                  size: 20,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // [SISTEM BADGE CERDAS BERBASIS NAMA FORMULIR ASLI]:
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          // 1. Badge Nama Formulir Asli (Kendaraan, Jasa, Properti, Barang) - Terang & Kontras Tinggi
                          _buildBadge(formBadgeLabel, formBadgeColor),

                          // 2. Badge Kota Lokasi Toko
                          if (product.sellerCity.isNotEmpty)
                            _buildBadge(product.sellerCity, Colors.white70),

                          // 3. Badge Satuan Tarif (Khusus Layanan Jasa)
                          if (isService && satuan != null && satuan.isNotEmpty)
                            _buildBadge('Per $satuan', Colors.amberAccent),

                          // 4. Badge Stok Barang / Unit (Untuk Form Non-Jasa jika ada data stok)
                          if (!isService && rawStock != null) ...[
                            _buildBadge(
                              'Stok: $rawStock${satuan != null && satuan.isNotEmpty ? " $satuan" : ""}',
                              Colors.amberAccent,
                            ),
                          ],

                          // 5. Badge Spesifikasi Properti (Khusus Form Properti)
                          if (luasTanah != null && luasTanah.isNotEmpty)
                            _buildBadge('LT $luasTanah m²', Colors.lightGreenAccent),
                          if (legalitas != null && legalitas.isNotEmpty)
                            _buildBadge(legalitas, Colors.tealAccent),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Indikator Status AI / Tayang / Menunggu Persetujuan Hapus
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: isPendingDelete
                                  ? Colors.redAccent
                                  : (isProcessing
                                      ? Colors.orangeAccent
                                      : (product.isSoldOut ? Colors.redAccent : Colors.lightGreenAccent)),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isPendingDelete
                                ? t('PENDING ADMIN DELETE APPROVAL', 'MENUNGGU PERSETUJUAN HAPUS')
                                : (isProcessing
                                    ? t('PROCESSING AI NARRATION', 'MERACIK NARASI AI...')
                                    : (product.isSoldOut
                                        ? t('SOLD OUT (TERJUAL)', 'TERJUAL (SOLD OUT)')
                                        : (product.isServiceProduct
                                            ? t('SERVICE ACTIVE (ALWAYS READY)', 'LAYANAN AKTIF (TERSEDIA)')
                                            : t('ACTIVE / READY', 'AKTIF TAYANG')))),
                            style: TextStyle(
                              color: isPendingDelete
                                  ? Colors.redAccent
                                  : (isProcessing
                                      ? Colors.orangeAccent
                                      : (product.isSoldOut ? Colors.redAccent : Colors.lightGreenAccent)),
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

          // Baris Bawah: Metrik Views & Tombol Aksi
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
                if (product.isReady && !isPendingDelete)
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

                // Tombol 2: Ubah Harga Cepat
                if (!isPendingDelete)
                  IconButton(
                    icon: const Icon(Icons.price_change_outlined, color: Colors.amberAccent, size: 22),
                    tooltip: t('Edit Price', 'Ubah Harga'),
                    onPressed: () => _editProductPrice(product, t, isIndo),
                  ),

                // Tombol 3: Sakelar Tandai Terjual / Aktifkan Kembali (KHUSUS PRODUK NON-JASA)
                if (!product.isServiceProduct && !isPendingDelete)
                  IconButton(
                    icon: Icon(
                      product.isSoldOut ? Icons.replay_rounded : Icons.check_circle_outline_rounded,
                      color: product.isSoldOut ? Colors.lightGreenAccent : Colors.orangeAccent,
                      size: 24,
                    ),
                    tooltip: product.isSoldOut
                        ? t('Reactivate Product', 'Aktifkan Kembali')
                        : t('Mark as Sold Out', 'Tandai Terjual (Sold Out)'),
                    onPressed: () => _toggleSoldStatus(product, !product.isSoldOut, t),
                  ),

                // Tombol 4: Hapus Produk (Kirim Pengajuan ke Admin)
                IconButton(
                  icon: Icon(
                    isPendingDelete ? Icons.hourglass_top_rounded : Icons.delete_outline_rounded,
                    color: isPendingDelete ? Colors.white38 : Colors.redAccent,
                    size: 22,
                  ),
                  tooltip: isPendingDelete
                      ? t('Under Admin Review', 'Sedang Ditinjau Admin')
                      : t('Request Deletion', 'Ajukan Hapus Produk'),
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