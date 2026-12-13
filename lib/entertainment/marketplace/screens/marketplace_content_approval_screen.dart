//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: MARKETPLACE_CONTENT_APPROVAL_SCREEN.DART                             //
// MODERASI & PERSETUJUAN HAPUS PRODUK MARKETPLACE (ADMIN & SUB-ADMIN ONLY)   //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/config_provider.dart';
import '../../../providers/user_provider.dart';
import '../models/marketplace_model.dart';
import '../services/firestore_marketplace_service.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP                                           //
class MarketplaceContentApprovalScreen extends ConsumerStatefulWidget {
  const MarketplaceContentApprovalScreen({super.key});

  @override
  ConsumerState<MarketplaceContentApprovalScreen> createState() =>
      _MarketplaceContentApprovalScreenState();
}

class _MarketplaceContentApprovalScreenState
    extends ConsumerState<MarketplaceContentApprovalScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreMarketplaceService _service = FirestoreMarketplaceService();
  late final TabController _tabController;
  User? _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
//............................................................................//

//No ke-3....................................................................//
//ACTION HANDLERS: APPROVE & REJECT (KHUSUS ADMIN & SUB-ADMIN)               //
  Future<void> _handleApprove(
    MarketplaceDeleteRequestModel request,
    String Function(String, String) t,
    bool isIndo,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.greenAccent, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isIndo ? 'Setujui Hapus Produk?' : 'Approve Product Deletion?',
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Text(
          isIndo
              ? 'Produk "${request.productTitle}" akan dihapus permanen dari etalase toko seller dan database Majiku.'
              : 'Product "${request.productTitle}" will be permanently removed from the seller storefront and database.',
          style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            child: Text(isIndo ? 'Batal' : 'Cancel', style: const TextStyle(color: Colors.white54)),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: Text(isIndo ? 'Ya, Setujui Hapus' : 'Yes, Approve Delete', style: const TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final adminEmail = _currentUser?.email ?? 'admin@majiku.net';
        await _service.approveDeleteRequest(request, adminEmail: adminEmail);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isIndo ? 'Permohonan disetujui. Produk telah dihapus permanen.' : 'Request approved. Product permanently deleted.',
              ),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal menyetujui permohonan: $e'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    }
  }

  Future<void> _handleReject(
    MarketplaceDeleteRequestModel request,
    String Function(String, String) t,
    bool isIndo,
  ) async {
    final reasonController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.cancel_rounded, color: Colors.redAccent, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isIndo ? 'Tolak Permohonan Hapus?' : 'Reject Deletion Request?',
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
                  ? 'Permohonan akan ditolak dan produk akan dikembalikan aktif (READY) di etalase toko seller.'
                  : 'The request will be rejected and the product will be restored to READY status in the seller storefront.',
              style: const TextStyle(color: Colors.white70, fontSize: 13.5),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: reasonController,
              style: const TextStyle(color: Colors.white, fontSize: 13.5),
              decoration: InputDecoration(
                hintText: isIndo ? 'Alasan penolakan (opsional)...' : 'Reason for rejection (optional)...',
                hintStyle: const TextStyle(color: Colors.white30, fontSize: 13),
                filled: true,
                fillColor: const Color(0xFF141418),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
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
            child: Text(isIndo ? 'Tolak Permohonan' : 'Reject Request', style: const TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final adminEmail = _currentUser?.email ?? 'admin@majiku.net';
        await _service.rejectDeleteRequest(
          request.id,
          adminEmail: adminEmail,
          rejectReason: reasonController.text.trim(),
          productId: request.productId,
          sellerId: request.sellerId,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isIndo ? 'Permohonan ditolak. Produk kembali aktif di etalase.' : 'Request rejected. Product restored to storefront.',
              ),
              backgroundColor: Colors.blueGrey,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal menolak permohonan: $e'),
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
//............................................................................//

//No ke-4....................................................................//
//MAIN BUILD, RBAC LOCK (ADMIN/SUB-ADMIN ONLY) & TABBAR HEADER               //
  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(firestoreUserProvider);
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    return userAsync.when(
      loading: () => const Scaffold(
        backgroundColor: Color(0xFF121214),
        body: Center(child: CircularProgressIndicator(color: Colors.amberAccent)),
      ),
      error: (e, _) => Scaffold(
        backgroundColor: const Color(0xFF121214),
        body: Center(child: Text('Error: $e', style: const TextStyle(color: Colors.red))),
      ),
      data: (user) {
        // [PROTEKSI KETAT RBAC]: Hanya Admin (Superadmin) dan Sub-Admin
        if (!user.hasAdminPrivileges) {
          return Scaffold(
            backgroundColor: const Color(0xFF121214),
            appBar: AppBar(
              backgroundColor: const Color(0xFF1E1E24),
              title: Text(t('Access Denied', 'Akses Ditolak')),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.gavel_rounded, color: Colors.redAccent, size: 64),
                    const SizedBox(height: 16),
                    Text(
                      t('ADMIN & SUB-ADMIN PRIVILEGES REQUIRED', 'MEMBUTUHKAN OTORISASI ADMIN ATAU SUB-ADMIN'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      t(
                        'You do not have administrative permission to review or approve marketplace content deletions.',
                        'Anda tidak memiliki izin administratif untuk meninjau atau menyetujui penghapusan konten marketplace.',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: const Color(0xFF121214),
          appBar: AppBar(
            backgroundColor: const Color(0xFF1E1E24),
            elevation: 0,
            title: Text(
              t('Marketplace Delete Approval', 'Persetujuan Hapus Konten Marketplace'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
              onPressed: () => Navigator.of(context).pop(),
            ),
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: Colors.amberAccent,
              indicatorWeight: 3,
              labelColor: Colors.amberAccent,
              unselectedLabelColor: Colors.white60,
              labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              tabs: [
                Tab(
                  icon: const Icon(Icons.pending_actions_rounded, size: 19),
                  text: t('Pending Requests', 'Menunggu Persetujuan'),
                ),
                Tab(
                  icon: const Icon(Icons.history_toggle_off_rounded, size: 19),
                  text: t('Reviewed History', 'Riwayat Selesai'),
                ),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              _buildRequestListStream(statusFilter: 'PENDING', isHistoryTab: false, t: t, isIndo: isIndo),
              _buildRequestListStream(statusFilter: null, isHistoryTab: true, t: t, isIndo: isIndo),
            ],
          ),
        );
      },
    );
  }
//............................................................................//

//No ke-5....................................................................//
//REQUEST LIST VIEW STREAMBUILDER & EMPTY STATE                              //
  Widget _buildRequestListStream({
    String? statusFilter,
    bool isHistoryTab = false,
    required String Function(String, String) t,
    required bool isIndo,
  }) {
    return StreamBuilder<List<MarketplaceDeleteRequestModel>>(
      stream: _service.streamDeleteRequests(statusFilter: statusFilter),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Colors.amberAccent));
        }

        var list = snapshot.data ?? [];

        // Tab Riwayat: Tampilkan tiket yang sudah selesai ditinjau
        if (isHistoryTab) {
          list = list.where((r) => r.status != 'PENDING').toList();
        }

        if (list.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isHistoryTab ? Icons.check_circle_outline_rounded : Icons.inbox_rounded,
                    color: Colors.white24,
                    size: 60,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isHistoryTab
                        ? t('No Reviewed Requests Yet', 'Belum Ada Riwayat Ditinjau')
                        : t('No Pending Delete Requests', 'Tidak Ada Permohonan Hapus Tertunda'),
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isHistoryTab
                        ? t('Approved and rejected deletion requests will appear here.', 'Permohonan hapus yang telah disetujui atau ditolak akan tersimpan di sini.')
                        : t('All seller product deletion requests will appear here for Admin and Sub-Admin review.', 'Seluruh permohonan hapus produk dari seller akan masuk ke sini untuk ditinjau oleh Admin & Sub-Admin.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(height: 14),
          itemBuilder: (context, index) {
            final request = list[index];
            return _buildRequestCard(request, t, isIndo);
          },
        );
      },
    );
  }
//............................................................................//

//No ke-6....................................................................//
//REQUEST CARD COMPONENT (SELLER REASON, PRODUCT INFO, APPROVE & REJECT)     //
  Widget _buildRequestCard(
    MarketplaceDeleteRequestModel req,
    String Function(String, String) t,
    bool isIndo,
  ) {
    final isPending = req.isPending;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isPending ? Colors.redAccent.withOpacity(0.5) : Colors.white12,
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Kartu: Tipe Permohonan Hapus & Status
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.redAccent, width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        t('DELETE REQUEST', 'PERMOHONAN HAPUS'),
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                if (req.category.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white10,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      req.category,
                      style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                const Spacer(),

                _buildStatusBadge(req.status),
              ],
            ),
          ),
          const Divider(color: Colors.white10, height: 1),

          // Detail Produk & Toko Seller
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 70,
                    height: 100,
                    color: Colors.black38,
                    child: req.productImageUrl.isNotEmpty
                        ? Image.network(req.productImageUrl, fit: BoxFit.cover)
                        : const Icon(Icons.inventory_2_rounded, color: Colors.white24, size: 28),
                  ),
                ),
                const SizedBox(width: 14),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        req.productTitle.toUpperCase(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatRupiah(req.productPrice),
                        style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.storefront_rounded, color: Colors.white60, size: 14),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${req.sellerName} ${req.sellerCity.isNotEmpty ? "• ${req.sellerCity}" : ""}',
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                              overflow: TextOverflow.ellipsis,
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

          // Alasan Penghapusan dari Penjual
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF141418),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.redAccent.withOpacity(0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('SELLER DELETION REASON', 'ALASAN PENGHAPUSAN OLEH SELLER'),
                  style: const TextStyle(color: Colors.redAccent, fontSize: 11, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  req.deleteReason.isNotEmpty ? req.deleteReason : (isIndo ? '(Tidak ada alasan spesifik)' : '(No specific reason)'),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),

          // Alasan Penolakan dari Admin (Jika Ditolak)
          if (req.isRejected && req.rejectReason != null && req.rejectReason!.isNotEmpty) ...[
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF141418),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.blueGrey.withOpacity(0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('ADMIN REJECTION NOTE', 'CATATAN PENOLAKAN ADMIN'),
                    style: const TextStyle(color: Colors.orangeAccent, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    req.rejectReason!,
                    style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ],

          // Tombol Tindakan Admin & Sub-Admin (Pending Only)
          if (isPending) ...[
            const Divider(color: Colors.white10, height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        side: const BorderSide(color: Colors.redAccent, width: 1),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: Text(t('Reject', 'Tolak'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      onPressed: () => _handleReject(req, t, isIndo),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(t('Approve', 'Setujui'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      onPressed: () => _handleApprove(req, t, isIndo),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '${t('Reviewed by', 'Ditinjau oleh')}: ${req.reviewedBy ?? 'Admin'}',
                style: const TextStyle(color: Colors.white38, fontSize: 11.5, fontStyle: FontStyle.italic),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bg = Colors.orangeAccent;
    if (status == 'APPROVED') bg = Colors.green;
    if (status == 'REJECTED') bg = Colors.redAccent;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg.withOpacity(0.2), borderRadius: BorderRadius.circular(6)),
      child: Text(
        status,
        style: TextStyle(color: bg, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }
}
//............................................................................//