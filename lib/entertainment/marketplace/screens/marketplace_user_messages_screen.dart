//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: MARKETPLACE_USER_MESSAGES_SCREEN.DART                                //
// LAYAR PUSAT PESAN MARKETPLACE (INBOX SAYA / PEMBELI & INBOX TOKO SELLER)   //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/config_provider.dart';
import '../../../providers/user_provider.dart';
import '../models/marketplace_chat_model.dart';
import '../models/marketplace_model.dart';
import '../services/firestore_marketplace_service.dart';
import '../services/marketplace_chat_service.dart';
import 'marketplace_chat_room_screen.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP                                           //
class MarketplaceUserMessagesScreen extends ConsumerStatefulWidget {
  const MarketplaceUserMessagesScreen({super.key});

  @override
  ConsumerState<MarketplaceUserMessagesScreen> createState() =>
      _MarketplaceUserMessagesScreenState();
}

class _MarketplaceUserMessagesScreenState
    extends ConsumerState<MarketplaceUserMessagesScreen>
    with SingleTickerProviderStateMixin {
  final MarketplaceChatService _chatService = MarketplaceChatService();
  final FirestoreMarketplaceService _mpService = FirestoreMarketplaceService();

  User? _currentUser;
  bool _isAuthorizedSeller = false;
  String _sellerId = '';
  bool _isCheckingRole = true;

  TabController? _tabController;

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    _resolveUserRoleAndTabs();
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }
//............................................................................//

//No ke-3....................................................................//
//LIFECYCLE, ROLE RESOLVER & FORMATTING UTILITIES                            //
  Future<void> _resolveUserRoleAndTabs() async {
    final uid = _currentUser?.uid ?? '';
    final email = _currentUser?.email ?? '';

    if (uid.isEmpty) {
      if (mounted) setState(() => _isCheckingRole = false);
      return;
    }

    try {
      final hasSellerAccess = await _mpService.checkIsAuthorizedSeller(uid);
      if (hasSellerAccess) {
        final profile = await _mpService.getSellerProfile(email, userId: uid);
        if (mounted) {
          _sellerId = profile?.sellerId ?? uid;
          _isAuthorizedSeller = true;
          _tabController = TabController(length: 2, vsync: this);
        }
      }
    } catch (e) {
      debugPrint('[CHECK SELLER ROLE ERROR]: $e');
    } finally {
      if (mounted) {
        setState(() => _isCheckingRole = false);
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

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
//............................................................................//

//No ke-4....................................................................//
//MAIN BUILD, APPBAR & SMART TABBAR (DUAL MODE: INBOX SAYA VS INBOX TOKO)    //
  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    final uid = _currentUser?.uid ?? '';

    if (uid.isEmpty) {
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
            t('My Inbox', 'Inbox Saya'),
            style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.mark_chat_unread_outlined, color: Colors.white24, size: 64),
                const SizedBox(height: 16),
                Text(
                  t('Please Sign In', 'Silakan Masuk Akun'),
                  style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  t(
                    'You need to sign in to access your inquiry messages and store inbox.',
                    'Anda perlu masuk ke akun Anda untuk melihat pesan produk dan inbox toko.',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_isCheckingRole) {
      return const Scaffold(
        backgroundColor: Color(0xFF101014),
        body: Center(
          child: CircularProgressIndicator(color: Colors.amberAccent),
        ),
      );
    }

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
          _isAuthorizedSeller ? t('Marketplace Messages', 'Pesan Marketplace') : t('My Inbox', 'Inbox Saya'),
          style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        bottom: _isAuthorizedSeller && _tabController != null
            ? TabBar(
                controller: _tabController,
                indicatorColor: Colors.amberAccent,
                indicatorWeight: 2.5,
                labelColor: Colors.amberAccent,
                unselectedLabelColor: Colors.white60,
                labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                tabs: [
                  Tab(
                    icon: const Icon(Icons.storefront_rounded, size: 19),
                    text: t('Store Inbox', 'Inbox Toko'),
                  ),
                  Tab(
                    icon: const Icon(Icons.chat_bubble_outline_rounded, size: 19),
                    text: t('My Inbox', 'Inbox Saya'),
                  ),
                ],
              )
            : null,
      ),
      body: _isAuthorizedSeller && _tabController != null
          ? TabBarView(
              controller: _tabController,
              children: [
                _buildSellerInboxTab(t, isIndo),
                _buildBuyerInquiriesTab(uid, t, isIndo),
              ],
            )
          : _buildBuyerInquiriesTab(uid, t, isIndo),
    );
  }
//............................................................................//

//No ke-5....................................................................//
//INBOX SAYA TAB (DAFTAR CHAT PRIBADI MILIK PENGGUNA SEBAGAI PEMBELI)         //
  Widget _buildBuyerInquiriesTab(
    String buyerId,
    String Function(String, String) t,
    bool isIndo,
  ) {
    if (buyerId.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.amberAccent.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.forum_outlined, color: Colors.amberAccent, size: 40),
              ),
              const SizedBox(height: 14),
              Text(
                t('Your inbox is empty', 'Inbox Anda masih kosong'),
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                t(
                  'When you chat or inquire about products, your conversations will be neatly organized here.',
                  'Ketika Anda mengirim pesan atau bertanya tentang produk, daftar obrolan Anda akan tersimpan rapi di sini.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60, fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    return StreamBuilder<List<MarketplaceChatRoomModel>>(
      stream: _chatService.streamBuyerInquiries(buyerId),
      builder: (context, snapshot) {
        // [ANTI-MUTER]: Jika terjadi kendala koneksi/data, langsung tampilkan notifikasi kosong
        if (snapshot.hasError) {
          debugPrint('[INBOX SAYA STREAM ERROR]: ${snapshot.error}');
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.amberAccent.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.forum_outlined, color: Colors.amberAccent, size: 40),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    t('Your inbox is empty', 'Inbox Anda masih kosong'),
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t(
                      'When you chat or inquire about products, your conversations will be neatly organized here.',
                      'Ketika Anda mengirim pesan atau bertanya tentang produk, daftar obrolan Anda akan tersimpan rapi di sini.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Colors.amberAccent));
        }

        final inquiries = snapshot.data ?? [];

        if (inquiries.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.amberAccent.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.forum_outlined, color: Colors.amberAccent, size: 40),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    t('Your inbox is empty', 'Inbox Anda masih kosong'),
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t(
                      'When you chat or inquire about products, your conversations will be neatly organized here.',
                      'Ketika Anda mengirim pesan atau bertanya tentang produk, daftar obrolan Anda akan tersimpan rapi di sini.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          itemCount: inquiries.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final room = inquiries[index];
            final bool hasUnread = room.unreadByBuyer > 0;

            return _buildChatRoomCard(
              room: room,
              hasUnread: hasUnread,
              unreadCount: room.unreadByBuyer,
              counterpartLabel: room.sellerName,
              counterpartSub: room.sellerCity.isNotEmpty ? '📍 ${room.sellerCity}' : '',
              isSellerPerspective: false,
              t: t,
            );
          },
        );
      },
    );
  }
//............................................................................//

//No ke-6....................................................................//
//SELLER INBOX TAB & CHAT ROOM CARD COMPONENT                                //
  Widget _buildSellerInboxTab(
    String Function(String, String) t,
    bool isIndo,
  ) {
    if (_sellerId.isEmpty) {
      return Center(
        child: Text(
          t('Seller Store ID not identified.', 'ID Toko Seller tidak teridentifikasi.'),
          style: const TextStyle(color: Colors.white60, fontSize: 13),
        ),
      );
    }

    return StreamBuilder<List<MarketplaceChatRoomModel>>(
      stream: _chatService.streamSellerInbox(_sellerId),
      builder: (context, snapshot) {
        // [ANTI-MUTER]: Jika terjadi kendala koneksi/data, langsung tampilkan notifikasi kosong
        if (snapshot.hasError) {
          debugPrint('[INBOX SELLER STREAM ERROR]: ${snapshot.error}');
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.mark_chat_unread_outlined, color: Colors.white24, size: 56),
                  const SizedBox(height: 14),
                  Text(
                    t('No buyer inquiries yet', 'Belum ada pesan dari calon pembeli'),
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t(
                      'When buyers ask about your listed items, their inquiries will appear here.',
                      'Ketika calon pembeli menanyakan stok unit Anda, pesan mereka akan masuk di sini.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Colors.amberAccent));
        }

        final rooms = snapshot.data ?? [];

        if (rooms.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.mark_chat_unread_outlined, color: Colors.white24, size: 56),
                  const SizedBox(height: 14),
                  Text(
                    t('No buyer inquiries yet', 'Belum ada pesan dari calon pembeli'),
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t(
                      'When buyers ask about your listed items, their inquiries will appear here.',
                      'Ketika calon pembeli menanyakan stok unit Anda, pesan mereka akan masuk di sini.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          itemCount: rooms.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final room = rooms[index];
            final bool hasUnread = room.unreadBySeller > 0;

            return _buildChatRoomCard(
              room: room,
              hasUnread: hasUnread,
              unreadCount: room.unreadBySeller,
              counterpartLabel: room.buyerName,
              counterpartSub: t('Prospective Buyer', 'Calon Pembeli'),
              isSellerPerspective: true,
              t: t,
            );
          },
        );
      },
    );
  }

  Widget _buildChatRoomCard({
    required MarketplaceChatRoomModel room,
    required bool hasUnread,
    required int unreadCount,
    required String counterpartLabel,
    required String counterpartSub,
    required bool isSellerPerspective,
    required String Function(String, String) t,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: hasUnread ? const Color(0xFF262014) : const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasUnread ? Colors.amberAccent.withOpacity(0.6) : Colors.white12,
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
                  isSellerPerspective: isSellerPerspective,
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
                            child: const Icon(Icons.inventory_2, color: Colors.white60),
                          ),
                        )
                      : Container(
                          width: 52,
                          height: 52,
                          color: Colors.white12,
                          child: const Icon(Icons.inventory_2, color: Colors.white60),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              room.productTitle.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _formatRupiah(room.productPrice),
                            style: const TextStyle(
                              color: Colors.amberAccent,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$counterpartLabel: ${room.lastMessage}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: hasUnread ? Colors.amberAccent : Colors.white70,
                          fontSize: 12,
                          fontWeight: hasUnread ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      if (counterpartSub.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          counterpartSub,
                          style: const TextStyle(color: Colors.white60, fontSize: 10.5),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _formatTime(room.updatedAt),
                      style: const TextStyle(color: Colors.white60, fontSize: 10.5),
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
                          '$unreadCount',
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
  }
}
//............................................................................//