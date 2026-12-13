//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: SELLER_STUDIO_SCREEN.DART                                            //
// DASHBOARD HUB UTAMA STUDIO SELLER (INBOX CHAT, UPLOAD, INVENTORI & PROFIL) //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/config_provider.dart';
import '../models/marketplace_chat_model.dart';
import '../models/marketplace_model.dart';
import '../services/firestore_marketplace_service.dart';
import '../services/marketplace_chat_service.dart';
import 'marketplace_chat_room_screen.dart';
import 'marketplace_inventory_screen.dart';
import 'marketplace_sales_report_screen.dart'; // [BARU]: Navigasi Layar Laporan Penjualan Studio
import 'marketplace_seller_profile_screen.dart';
import 'product_upload_content.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP                                           //
class SellerStudioScreen extends ConsumerStatefulWidget {
  const SellerStudioScreen({super.key});

  @override
  ConsumerState<SellerStudioScreen> createState() => _SellerStudioScreenState();
}

class _SellerStudioScreenState extends ConsumerState<SellerStudioScreen> {
  final FirestoreMarketplaceService _service = FirestoreMarketplaceService();
  final MarketplaceChatService _chatService = MarketplaceChatService();

  User? _currentUser;
  bool _isLoading = true;
  bool _isAuthorizedSeller = false;
  MarketplaceSellerModel? _sellerProfile;
//............................................................................//

//No ke-3....................................................................//
//LIFECYCLE & AUTHORIZATION GATEWAY                                          //
  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    _verifyAccessAndLoadProfile();
  }

  Future<void> _verifyAccessAndLoadProfile() async {
    setState(() => _isLoading = true);
    final uid = _currentUser?.uid ?? '';
    final email = _currentUser?.email ?? '';

    if (uid.isNotEmpty) {
      final hasAccess = await _service.checkIsAuthorizedSeller(uid);
      if (hasAccess) {
        final profile = await _service.getSellerProfile(email, userId: uid);

        if (mounted) {
          setState(() {
            _isAuthorizedSeller = true;
            _sellerProfile = profile ??
                MarketplaceSellerModel.empty(
                  uid,
                  ownerUid: uid,
                  defaultEmail: email,
                  defaultName: _currentUser?.displayName ?? 'Toko Saya',
                  defaultAvatar: _currentUser?.photoURL ?? '',
                );
            _isLoading = false;
          });
          return;
        }
      }
    }

    if (mounted) {
      setState(() {
        _isAuthorizedSeller = false;
        _isLoading = false;
      });
    }
  }
//............................................................................//

//No ke-4....................................................................//
//MAIN BUILD & ACCESS GATEWAY                                                //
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
          t('Seller Studio Hub', 'Studio Seller Marketplace'),
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            tooltip: t('Refresh', 'Segarkan'),
            onPressed: _verifyAccessAndLoadProfile,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.amberAccent))
          : !_isAuthorizedSeller
              ? _buildAccessDenied(t)
              : _buildStudioDashboard(t, isIndo),
    );
  }

  Widget _buildAccessDenied(String Function(String, String) t) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, color: Colors.redAccent, size: 64),
            const SizedBox(height: 16),
            Text(
              t('Seller Access Required', 'Akses Seller Diperlukan'),
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              t(
                'Only designated sellers approved by Admin can access the Marketplace Seller Studio.',
                'Hanya akun yang telah disetujui atau ditunjuk resmi oleh Admin sebagai Seller yang dapat mengakses Studio Seller ini.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amberAccent,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t('Back to Account', 'Kembali ke Akun')),
            ),
          ],
        ),
      ),
    );
  }
//............................................................................//

//No ke-5....................................................................//
//STUDIO DASHBOARD, ROLE AWARE HEADER & ACTION MENU (DENGAN TAMBAH SUB-SELLER)//
  Widget _buildStudioDashboard(String Function(String, String) t, bool isIndo) {
    final seller = _sellerProfile;
    final sellerKey = seller?.sellerId.isNotEmpty == true
        ? seller!.sellerId
        : (seller?.id ?? '');
    final catName = seller?.businessCategory ?? '';
    final currentUid = _currentUser?.uid ?? '';
    final currentEmail = _currentUser?.email ?? '';

    // [DETEKSI IDENTITAS PERAN]: Pemilik Toko vs Sub-Seller
    final bool isOwner = seller?.isOwner(currentUid) ?? false;
    final bool isSubSeller = !isOwner && (seller?.isSubSeller(currentEmail) ?? false);

    return RefreshIndicator(
      color: Colors.amberAccent,
      backgroundColor: const Color(0xFF1E1E24),
      onRefresh: _verifyAccessAndLoadProfile,
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          // 1. Kartu Header Identitas Showroom
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF262013), Color(0xFF1E1E24)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.amberAccent.withOpacity(0.4), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.4),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.amberAccent.withOpacity(0.2),
                  backgroundImage: (seller?.avatarUrl != null && seller!.avatarUrl.isNotEmpty)
                      ? NetworkImage(seller.avatarUrl)
                      : null,
                  child: (seller?.avatarUrl == null || seller!.avatarUrl.isEmpty)
                      ? const Icon(Icons.storefront_rounded, color: Colors.amberAccent, size: 30)
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              seller?.storeName.isNotEmpty == true
                                  ? seller!.storeName
                                  : (_currentUser?.displayName ?? 'Nama Bisnis'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.verified, color: Colors.blueAccent, size: 16),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Text(
                            seller?.handle.isNotEmpty == true ? seller!.handle : '@bisnis',
                            style: const TextStyle(color: Colors.amberAccent, fontSize: 12),
                          ),
                          const SizedBox(width: 8),
                          // [BADGE PERAN USER DI TOKO]: OWNER vs SUB SELLER
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isOwner
                                  ? Colors.blueAccent.withOpacity(0.2)
                                  : Colors.tealAccent.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: isOwner ? Colors.blueAccent : Colors.tealAccent,
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              isOwner ? 'OWNER' : (isSubSeller ? 'SUB SELLER' : 'SELLER'),
                              style: TextStyle(
                                color: isOwner ? Colors.blueAccent : Colors.tealAccent,
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        seller?.hasConfiguredNiche == true
                            ? 'Kategori: $catName ${seller!.city.isNotEmpty ? "• 📍 ${seller.city}" : ""}'
                            : t('Business category not locked yet', 'Kategori bisnis belum dikunci'),
                        style: const TextStyle(color: Colors.white54, fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 2. Judul Seksi Menu Aksi Studio
          Text(
            t('SELLER STUDIO ACTIONS', 'MENU AKSI STUDIO SELLER'),
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 12),

          // [MENU 1]: Profil Seller (KHUSUS PEMILIK TOKO / OWNER)
          if (isOwner) ...[
            _buildMenuCard(
              icon: Icons.storefront_rounded,
              iconColor: Colors.cyanAccent,
              title: t('Seller Profile', 'Profil Seller'),
              subtitle: t(
                'Manage business name, WhatsApp, full address, Google Maps link, and category',
                'Kelola nama bisnis, WhatsApp, alamat lengkap, link Google Maps, dan kategori',
              ),
              badgeText: t('Profile', 'Profil'),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const MarketplaceSellerProfileScreen(),
                  ),
                );
                _verifyAccessAndLoadProfile();
              },
            ),
            const SizedBox(height: 14),
          ],

          // [MENU 2]: Pesan Inbox (Dapat Diakses Owner & Sub-Seller)
          StreamBuilder<int>(
            stream: _chatService.streamSellerUnreadCount(sellerKey),
            builder: (context, unreadSnapshot) {
              final unreadCount = unreadSnapshot.data ?? 0;
              final bool hasUnread = unreadCount > 0;

              return _buildMenuCard(
                icon: Icons.forum_rounded,
                iconColor: Colors.amberAccent,
                title: t('Inbox Messages', 'Pesan Inbox'),
                subtitle: t(
                  'Review buyer questions, vehicle negotiations, and reply directly in realtime',
                  'Tinjau pertanyaan pembeli, negosiasi harga unit, dan balas langsung di sini',
                ),
                badgeText: hasUnread ? '🔴 $unreadCount ${t("New", "Baru")}' : t('Inbox', 'Inbox'),
                badgeBgColor: hasUnread ? Colors.redAccent.withOpacity(0.25) : Colors.white10,
                badgeTextColor: hasUnread ? Colors.redAccent : Colors.amberAccent,
                onTap: () {
                  _showSellerInboxSheet(context, sellerKey, t, isIndo);
                },
              );
            },
          ),
          const SizedBox(height: 14),

          // [MENU 3]: Upload Produk Baru (Dapat Diakses Owner & Sub-Seller)
          _buildMenuCard(
            icon: Icons.add_to_photos_rounded,
            iconColor: Colors.amberAccent,
            title: t('Upload New Product', 'Upload Produk Baru'),
            subtitle: t(
              'Smart product form, 9:16 portrait photos, Gemini AI persuasive script & promo audio',
              'Form produk pintar, foto portrait 9:16, naskah promosi & audio suara AI Gemini',
            ),
            badgeText: '9:16 AI Promo',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ProductUploadContentScreen(),
                ),
              );
            },
          ),
          const SizedBox(height: 14),

          // [MENU 4]: Manajemen Stok Produk (Dapat Diakses Owner & Sub-Seller)
          _buildMenuCard(
            icon: Icons.inventory_2_rounded,
            iconColor: Colors.purpleAccent,
            title: t('Product Stock Management', 'Manajemen Stok Produk'),
            subtitle: t(
              'Manage published units, views, toggle Sold Out status, or remove units',
              'Pantau unit terbit, views, tandai Terjual (Sold Out), atau hapus postingan',
            ),
            badgeText: t('Stock', 'Stok'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MarketplaceInventoryScreen(
                    sellerId: sellerKey,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),

          // [MENU 5 - RESMI]: Tambah & Kelola Sub-Seller (DITARUH DI BAWAH STOK PRODUK, KHUSUS OWNER)
          if (isOwner) ...[
            StreamBuilder<MarketplaceSellerModel?>(
              stream: _service.streamSellerProfile(sellerKey),
              builder: (context, snapshot) {
                final currentSeller = snapshot.data ?? seller;
                final subCount = currentSeller?.subSellerEmails.length ?? 0;

                return _buildMenuCard(
                  icon: Icons.group_add_rounded,
                  iconColor: Colors.tealAccent,
                  title: t('Manage Sub-Sellers', 'Tambah Sub-Seller'),
                  subtitle: t(
                    'Add up to 5 email accounts to assist with uploads, chats, and inventory',
                    'Tambah hingga 5 email staf untuk upload produk, balas chat & kelola stok',
                  ),
                  badgeText: '$subCount / 5 Sub-Seller',
                  badgeBgColor: Colors.tealAccent.withOpacity(0.18),
                  badgeTextColor: Colors.tealAccent,
                  onTap: () {
                    _showManageSubSellersSheet(context, sellerKey, t, isIndo);
                  },
                );
              },
            ),
            const SizedBox(height: 14),
          ],

          // [MENU 6 - RESMI]: Laporan Penjualan (DITARUH DI BAWAH SUB-SELLER)
          _buildMenuCard(
            icon: Icons.analytics_rounded,
            iconColor: Colors.greenAccent,
            title: t('Sales Report & Analytics', 'Laporan Penjualan'),
            subtitle: t(
              'Track sold units, estimated revenue, conversion rate, buyer leads, and total views',
              'Pantau unit terjual, perkiraan pendapatan, rasio konversi, prospek chat & total views',
            ),
            badgeText: t('Report', 'Laporan'),
            badgeBgColor: Colors.greenAccent.withOpacity(0.18),
            badgeTextColor: Colors.greenAccent,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MarketplaceSalesReportScreen(
                    sellerId: sellerKey,
                    storeName: seller?.storeName ?? (_currentUser?.displayName ?? 'Toko Saya'),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
//............................................................................//

//No ke-6....................................................................//
//CUSTOM UI MENU CARDS, INBOX MODAL SHEET & SUB-SELLER MANAGEMENT MODAL     //
  Widget _buildMenuCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String badgeText,
    Color? badgeBgColor,
    Color? badgeTextColor,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: iconColor, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: badgeBgColor ?? Colors.white10,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              badgeText,
                              style: TextStyle(
                                color: badgeTextColor ?? iconColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(color: Colors.white54, fontSize: 12, height: 1.3),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios, color: Colors.white24, size: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- [LEMBAR INBOX PESAN PEMBELI] ---
  void _showSellerInboxSheet(
    BuildContext context,
    String sellerId,
    String Function(String, String) t,
    bool isIndo,
  ) {
    if (sellerId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('Seller Store ID is invalid.', 'ID Toko Seller tidak valid.')),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF16161A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.85,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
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
                      const Icon(Icons.forum_rounded, color: Colors.amberAccent, size: 24),
                      const SizedBox(width: 8),
                      Text(
                        t('Buyer Inquiries (Inbox)', 'Inbox Pesan Calon Pembeli'),
                        style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const Divider(color: Colors.white12, height: 16),

              Expanded(
                child: StreamBuilder<List<MarketplaceChatRoomModel>>(
                  stream: _chatService.streamSellerInbox(sellerId),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator(color: Colors.amberAccent));
                    }

                    final rooms = snapshot.data ?? [];

                    if (rooms.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.mark_chat_unread_outlined, color: Colors.white24, size: 56),
                            const SizedBox(height: 14),
                            Text(
                              t('No buyer inquiries yet.', 'Belum ada pesan dari calon pembeli.'),
                              style: const TextStyle(color: Colors.white60, fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              t(
                                'When buyers ask questions from your product feed, they will appear here.',
                                'Ketika calon pembeli bertanya melalui feed produk Anda, pesan akan terkumpul rapi di sini.',
                              ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white38, fontSize: 12),
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.separated(
                      itemCount: rooms.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final room = rooms[index];
                        final bool hasUnread = room.unreadBySeller > 0;

                        return Container(
                          decoration: BoxDecoration(
                            color: hasUnread ? const Color(0xFF231E15) : const Color(0xFF1E1E24),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: hasUnread ? Colors.amberAccent.withOpacity(0.5) : Colors.white12,
                              width: hasUnread ? 1.2 : 0.8,
                            ),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                final productForChat = MarketplaceProductModel(
                                  id: room.productId,
                                  sellerId: room.sellerId,
                                  sellerName: room.sellerName,
                                  sellerPhone: '',
                                  sellerAvatarUrl: room.sellerAvatarUrl,
                                  sellerCity: room.sellerCity,
                                  category: '',
                                  subCategory: '',
                                  title: room.productTitle,
                                  price: room.productPrice,
                                  imageUrls: room.productImageUrl.isNotEmpty ? [room.productImageUrl] : [],
                                  vocalType: VocalType.pria,
                                  attributes: {},
                                  status: 'READY',
                                  createdAt: room.createdAt,
                                );

                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => MarketplaceChatRoomScreen(
                                      product: productForChat,
                                      buyerId: room.buyerId,
                                      buyerName: room.buyerName,
                                      buyerEmail: room.buyerEmail,
                                      buyerAvatarUrl: room.buyerAvatarUrl,
                                      isSellerPerspective: true,
                                    ),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: room.productImageUrl.isNotEmpty
                                          ? Image.network(
                                              room.productImageUrl,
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
                                            room.productTitle.toUpperCase(),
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
                                            '${room.buyerName}: ${room.lastMessage}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: hasUnread ? Colors.amberAccent : Colors.white60,
                                              fontSize: 12,
                                              fontWeight: hasUnread ? FontWeight.bold : FontWeight.normal,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            _formatRupiah(room.productPrice),
                                            style: const TextStyle(
                                              color: Colors.white38,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          _formatTime(room.updatedAt),
                                          style: const TextStyle(color: Colors.white38, fontSize: 10.5),
                                        ),
                                        const SizedBox(height: 4),
                                        if (hasUnread)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.redAccent,
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '${room.unreadBySeller}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- [RESMI & PARIPURNA: LEMBAR KELOLA SUB-SELLER (MAKS 5 EMAIL)] ---
  void _showManageSubSellersSheet(
    BuildContext context,
    String sellerId,
    String Function(String, String) t,
    bool isIndo,
  ) {
    final emailController = TextEditingController();
    bool isAdding = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF16161A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setSheetState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.78,
              padding: EdgeInsets.only(
                top: 14,
                left: 20,
                right: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 18,
              ),
              child: Column(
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
                          const Icon(Icons.group_add_rounded, color: Colors.tealAccent, size: 24),
                          const SizedBox(width: 8),
                          Text(
                            t('Sub-Sellers (Max 5)', 'Sub-Seller (Maks 5)'),
                            style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t(
                      'Sub-Sellers can assist with product uploads, live inbox chats, and inventory management for this store.',
                      'Sub-Seller dapat membantu upload produk baru, membalas chat inbox, dan mengelola stok unit toko ini.',
                    ),
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  const Divider(color: Colors.white12, height: 18),

                  // Stream Realtime Data Toko untuk List Sub-Seller
                  Expanded(
                    child: StreamBuilder<MarketplaceSellerModel?>(
                      stream: _service.streamSellerProfile(sellerId),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator(color: Colors.tealAccent));
                        }

                        final currentSeller = snapshot.data;
                        final subEmails = currentSeller?.subSellerEmails ?? [];

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. FORM INPUT TAMBAH EMAIL SUB-SELLER
                            if (subEmails.length < 5) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: emailController,
                                      keyboardType: TextInputType.emailAddress,
                                      style: const TextStyle(color: Colors.white, fontSize: 13.5),
                                      decoration: InputDecoration(
                                        hintText: t('Enter registered user email...', 'Ketik email pengguna terdaftar...'),
                                        hintStyle: const TextStyle(color: Colors.white24, fontSize: 12.5),
                                        prefixIcon: const Icon(Icons.email_outlined, color: Colors.tealAccent, size: 18),
                                        filled: true,
                                        fillColor: const Color(0xFF1E1E24),
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.tealAccent,
                                      foregroundColor: Colors.black,
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    onPressed: isAdding
                                        ? null
                                        : () async {
                                            final inputEmail = emailController.text.trim().toLowerCase();
                                            if (inputEmail.isEmpty || !inputEmail.contains('@')) {
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(
                                                  content: Text(t('Enter a valid email address.', 'Masukkan alamat email yang valid.')),
                                                  backgroundColor: Colors.redAccent,
                                                ),
                                              );
                                              return;
                                            }

                                            setSheetState(() => isAdding = true);
                                            final res = await _service.addSubSeller(
                                              sellerId: sellerId,
                                              targetEmail: inputEmail,
                                            );
                                            setSheetState(() => isAdding = false);

                                            if (res['success'] == true) {
                                              emailController.clear();
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text(res['message'] ?? 'Sub-Seller berhasil ditambahkan.'),
                                                    backgroundColor: const Color(0xFF10B981),
                                                  ),
                                                );
                                              }
                                            } else {
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text(res['message'] ?? 'Gagal menambahkan sub-seller.'),
                                                    backgroundColor: Colors.redAccent,
                                                  ),
                                                );
                                              }
                                            }
                                          },
                                    child: isAdding
                                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                                        : Text(t('Add', 'Tambah'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                            ] else ...[
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.amberAccent.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.amberAccent.withOpacity(0.4)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.info_outline, color: Colors.amberAccent, size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        t('Maximum limit reached (5/5 Sub-Sellers).', 'Batas maksimal 5 Sub-Seller telah penuh.'),
                                        style: const TextStyle(color: Colors.amberAccent, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],

                            // 2. DAFTAR EMAIL SUB-SELLER AKTIF
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  t('ACTIVE SUB-SELLERS', 'DAFTAR SUB-SELLER AKTIF'),
                                  style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8),
                                ),
                                Text(
                                  '${subEmails.length} / 5',
                                  style: TextStyle(
                                    color: subEmails.length >= 5 ? Colors.redAccent : Colors.tealAccent,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            if (subEmails.isEmpty)
                              Expanded(
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.group_off_outlined, color: Colors.white24, size: 48),
                                      const SizedBox(height: 10),
                                      Text(
                                        t('No Sub-Sellers added yet.', 'Belum ada Sub-Seller yang ditambahkan.'),
                                        style: const TextStyle(color: Colors.white54, fontSize: 13),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        t('Invite assistants to help manage your store.', 'Undang staf untuk membantu operasional toko Anda.'),
                                        style: const TextStyle(color: Colors.white30, fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              Expanded(
                                child: ListView.separated(
                                  itemCount: subEmails.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                                  itemBuilder: (context, idx) {
                                    final subEmail = subEmails[idx];

                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1E1E24),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: Colors.white12),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.verified_user_rounded, color: Colors.tealAccent, size: 20),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              subEmail,
                                              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                                            tooltip: t('Revoke Access', 'Cabut Akses'),
                                            onPressed: () async {
                                              final confirmed = await showDialog<bool>(
                                                context: context,
                                                builder: (dialogContext) => AlertDialog(
                                                  backgroundColor: const Color(0xFF1E1E24),
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                                  title: Text(
                                                    t('Revoke Sub-Seller Access?', 'Cabut Akses Sub-Seller?'),
                                                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                                                  ),
                                                  content: Text(
                                                    isIndo
                                                        ? 'Apakah Anda yakin ingin mencabut akses Sub-Seller dari "$subEmail"?'
                                                        : 'Are you sure you want to revoke Sub-Seller access for "$subEmail"?',
                                                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      child: Text(t('Cancel', 'Batal'), style: const TextStyle(color: Colors.white54)),
                                                      onPressed: () => Navigator.of(dialogContext).pop(false),
                                                    ),
                                                    ElevatedButton(
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor: Colors.redAccent,
                                                        foregroundColor: Colors.white,
                                                      ),
                                                      child: Text(t('Revoke', 'Ya, Cabut'), style: const TextStyle(fontWeight: FontWeight.bold)),
                                                      onPressed: () => Navigator.of(dialogContext).pop(true),
                                                    ),
                                                  ],
                                                ),
                                              );

                                              if (confirmed == true) {
                                                final res = await _service.removeSubSeller(
                                                  sellerId: sellerId,
                                                  targetEmail: subEmail,
                                                );

                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    SnackBar(
                                                      content: Text(res['message'] ?? 'Akses dicabut.'),
                                                      backgroundColor: res['success'] == true ? const Color(0xFF10B981) : Colors.redAccent,
                                                    ),
                                                  );
                                                }
                                              }
                                            },
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                          ],
                        );
                      },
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

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
//............................................................................//