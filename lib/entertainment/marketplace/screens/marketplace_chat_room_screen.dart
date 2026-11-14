//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: MARKETPLACE_CHAT_ROOM_SCREEN.DART                                    //
// LAYAR RUANG OBROLAN 2 ARAH MARKETPLACE (BERJANGKAR PRODUK & REALTIME CHAT)//
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/config_provider.dart';
import '../models/marketplace_chat_model.dart';
import '../models/marketplace_model.dart';
import '../services/marketplace_chat_service.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP (DENGAN PENJAGA MUTEX FRAME WEB)          //
class MarketplaceChatRoomScreen extends ConsumerStatefulWidget {
  final MarketplaceProductModel product;
  final String buyerId;
  final String buyerName;
  final String? buyerEmail;
  final String? buyerAvatarUrl;
  final bool isSellerPerspective;

  const MarketplaceChatRoomScreen({
    super.key,
    required this.product,
    required this.buyerId,
    required this.buyerName,
    this.buyerEmail,
    this.buyerAvatarUrl,
    this.isSellerPerspective = false,
  });

  @override
  ConsumerState<MarketplaceChatRoomScreen> createState() =>
      _MarketplaceChatRoomScreenState();
}

class _MarketplaceChatRoomScreenState
    extends ConsumerState<MarketplaceChatRoomScreen> {
  final MarketplaceChatService _chatService = MarketplaceChatService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String _currentUserId = '';
  bool _isSending = false;

  // [PENJAGA FRAME WEB]: Mencegah infinite loop rendering & error disposed view
  int _lastMessageCount = 0;
  bool _isMarkingRead = false;

  @override
  void initState() {
    super.initState();
    _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    _markRoomAsRead();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
//............................................................................//

//No ke-3....................................................................//
//LIFECYCLE, SCROLL CONTROLLER & READ RESOLVER                               //
  void _markRoomAsRead() {
    if (_isMarkingRead || !mounted) return;
    _isMarkingRead = true;

    if (widget.isSellerPerspective) {
      _chatService.markRoomAsReadBySeller(
        sellerId: widget.product.sellerId,
        productId: widget.product.id,
        buyerId: widget.buyerId,
      ).then((_) {
        if (mounted) _isMarkingRead = false;
      }).catchError((_) {
        if (mounted) _isMarkingRead = false;
      });
    } else {
      _chatService.markRoomAsReadByBuyer(
        sellerId: widget.product.sellerId,
        productId: widget.product.id,
        buyerId: widget.buyerId,
      ).then((_) {
        if (mounted) _isMarkingRead = false;
      }).catchError((_) {
        if (mounted) _isMarkingRead = false;
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _handleSendMessage({String? prefillText}) async {
    final text = (prefillText ?? _messageController.text).trim();
    if (text.isEmpty || _isSending) return;

    setState(() => _isSending = true);
    _messageController.clear();

    final isIndo = ref.read(appLanguageProvider).languageCode == 'id';

    try {
      await _chatService.sendMessage(
        product: widget.product,
        text: text,
        senderId: _currentUserId,
        senderRole: widget.isSellerPerspective ? 'seller' : 'buyer',
        buyerId: widget.buyerId,
        buyerName: widget.buyerName,
        buyerEmail: widget.buyerEmail,
        buyerAvatarUrl: widget.buyerAvatarUrl,
      );

      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isIndo ? 'Gagal mengirim pesan: $e' : 'Failed to send message: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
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
//MAIN BUILD, APPBAR & STICKY MINI PRODUCT BANNER                            //
  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    final targetName = widget.isSellerPerspective
        ? widget.buyerName
        : widget.product.sellerName;
    final targetAvatar = widget.isSellerPerspective
        ? (widget.buyerAvatarUrl ?? '')
        : widget.product.sellerAvatarUrl;

    return Scaffold(
      backgroundColor: const Color(0xFF101014),
      appBar: AppBar(
        backgroundColor: const Color(0xFF18181F),
        elevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () {
            _markRoomAsRead();
            Navigator.of(context).pop();
          },
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: Colors.white12,
              backgroundImage: targetAvatar.isNotEmpty ? NetworkImage(targetAvatar) : null,
              child: targetAvatar.isEmpty
                  ? Icon(
                      widget.isSellerPerspective ? Icons.person : Icons.storefront_rounded,
                      color: Colors.amberAccent,
                      size: 18,
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          targetName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (!widget.isSellerPerspective) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.verified, color: Colors.blueAccent, size: 14),
                      ],
                    ],
                  ),
                  Text(
                    widget.isSellerPerspective
                        ? t('Potential Buyer', 'Calon Pembeli')
                        : '📍 ${widget.product.sellerCity}',
                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // STICKY MINI PRODUCT CARD (JANGKAR KONSISTEN UNIT KENDARAAN)
          _buildStickyProductCard(t),

          // STREAM BALON PESAN REALTIME
          Expanded(
            child: _buildMessagesStream(t, isIndo),
          ),

          // QUICK PROMPTS: PEMBELI (1 PILIHAN TUNGGAL) VS SELLER (2 PILIHAN JAWABAN KILAT)
          if (!widget.isSellerPerspective)
            _buildBuyerQuickInquiryBar(isIndo)
          else
            _buildSellerQuickReplyBar(isIndo),

          // INPUT COMPOSER
          _buildMessageInputBar(t),
        ],
      ),
    );
  }

  Widget _buildStickyProductCard(String Function(String, String) t) {
    final firstPhoto = widget.product.imageUrls.isNotEmpty
        ? widget.product.imageUrls.first
        : '';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        border: const Border(bottom: BorderSide(color: Colors.white12, width: 0.8)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.35), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: firstPhoto.isNotEmpty
                ? Image.network(
                    firstPhoto,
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
                  widget.product.title.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  _formatRupiah(widget.product.price),
                  style: const TextStyle(
                    color: Colors.amberAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
                Text(
                  '${widget.product.category} • 📍 ${widget.product.sellerCity}',
                  style: const TextStyle(color: Colors.white38, fontSize: 10.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
//............................................................................//

//No ke-5....................................................................//
//MESSAGES STREAM (ANTI-LOOP WEB), BUBBLES, QUICK CHIPS & COMPOSER INPUT     //
  Widget _buildMessagesStream(String Function(String, String) t, bool isIndo) {
    return StreamBuilder<MarketplaceChatRoomModel?>(
      stream: _chatService.streamChatRoom(
        sellerId: widget.product.sellerId,
        productId: widget.product.id,
        buyerId: widget.buyerId,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Colors.amberAccent));
        }

        final room = snapshot.data;
        final messages = room?.messages ?? [];

        // [PENJAGA WEB 1]: Hanya panggil mark as read jika ada pesan belum dibaca
        if (room != null) {
          final unread = widget.isSellerPerspective
              ? room.unreadBySeller
              : room.unreadByBuyer;

          if (unread > 0 && !_isMarkingRead) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _markRoomAsRead();
            });
          }
        }

        if (messages.isEmpty) {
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
                    child: const Icon(Icons.forum_outlined, color: Colors.amberAccent, size: 36),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    t('No messages yet', 'Belum ada pesan'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.isSellerPerspective
                        ? t('Buyer has not written anything yet.', 'Calon pembeli belum menuliskan pesan.')
                        : t('Start inquiry by sending a message below.', 'Mulai pertanyaan dengan mengirimkan pesan di bawah.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
          );
        }

        // [PENJAGA WEB 2]: Hanya scroll ke bawah jika jumlah pesan berubah
        if (messages.length != _lastMessageCount) {
          _lastMessageCount = messages.length;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _scrollToBottom();
          });
        }

        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          itemCount: messages.length,
          itemBuilder: (context, index) {
            final msg = messages[index];

            // 1. Identifikasi Peran Pengirim Secara Absolut (Seller vs Buyer)
            final bool isSenderSeller = msg.senderRole.isNotEmpty
                ? msg.senderRole.toLowerCase() == 'seller'
                : msg.senderId == widget.product.sellerId;

            // 2. Tentukan Posisi Sisi: Milik Kita Sendiri (Kanan) vs Lawan Bicara (Kiri)
            final bool isMe = widget.isSellerPerspective
                ? isSenderSeller
                : !isSenderSeller;

            // 3. Konfigurasi Warna Sesuai Permintaan:
            // - Pesan Seller: Teks KUNING EMAS (Amber)
            // - Pesan Pembeli: Teks PUTIH BERSIH
            final Color textColor = isSenderSeller ? Colors.amberAccent : Colors.white;
            final Color bubbleBgColor = isSenderSeller ? const Color(0xFF2E2612) : const Color(0xFF1E1E24);
            final Color bubbleBorderColor = isSenderSeller
                ? Colors.amberAccent.withOpacity(0.55)
                : Colors.white24;

            return Align(
              alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.78,
                ),
                decoration: BoxDecoration(
                  color: bubbleBgColor,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(14),
                    topRight: const Radius.circular(14),
                    bottomLeft: Radius.circular(isMe ? 14 : 2),
                    bottomRight: Radius.circular(isMe ? 2 : 14),
                  ),
                  border: Border.all(color: bubbleBorderColor, width: 0.8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.25),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment:
                      isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    // Penanda Pengenal Peran Kecil di Atas Balon
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSenderSeller ? Icons.storefront_rounded : Icons.person_rounded,
                          color: isSenderSeller ? Colors.amberAccent : Colors.white60,
                          size: 11,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          isSenderSeller
                              ? (isIndo ? 'Penjual' : 'Seller')
                              : (isIndo ? 'Calon Pembeli' : 'Buyer'),
                          style: TextStyle(
                            color: isSenderSeller ? Colors.amberAccent : Colors.white60,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Teks Pesan (Seller: Kuning | Pembeli: Putih)
                    Text(
                      msg.text,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 13,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Jam Pengiriman & Status Centang
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _formatTime(msg.createdAt),
                          style: TextStyle(
                            color: isSenderSeller
                                ? Colors.amberAccent.withOpacity(0.65)
                                : Colors.white38,
                            fontSize: 9.5,
                          ),
                        ),
                        if (isMe) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.done_all_rounded,
                            size: 13,
                            color: isSenderSeller ? Colors.amberAccent : Colors.white70,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // --- QUICK CHIP CALON PEMBELI (HANYA 1 PILIHAN TUNGGAL: "Apa masih ada?") ---
  Widget _buildBuyerQuickInquiryBar(bool isIndo) {
    final promptText = isIndo ? 'Apa masih ada?' : 'Is this available?';

    return Container(
      color: const Color(0xFF141418),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: Row(
        children: [
          _buildQuickChip(
            label: promptText,
            textColor: Colors.amberAccent,
            borderColor: Colors.amberAccent.withOpacity(0.5),
            bgColor: Colors.amberAccent.withOpacity(0.12),
            icon: Icons.help_outline_rounded,
            onTap: () => _handleSendMessage(prefillText: promptText),
          ),
        ],
      ),
    );
  }

  // --- QUICK CHIP SELLER (2 PILIHAN JAWABAN KILAT: "Ya, masih ada." & "Tidak, Sudah Laku.") ---
  Widget _buildSellerQuickReplyBar(bool isIndo) {
    final yesText = isIndo ? 'Ya, masih ada.' : 'Yes, still available.';
    final noText = isIndo ? 'Tidak, Sudah Laku.' : 'No, already sold.';

    return Container(
      color: const Color(0xFF141418),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: Row(
        children: [
          // Opsi 1: Tersedia (Aksen Emerald Green)
          _buildQuickChip(
            label: yesText,
            textColor: const Color(0xFF34D399),
            borderColor: const Color(0xFF34D399).withOpacity(0.55),
            bgColor: const Color(0xFF34D399).withOpacity(0.12),
            icon: Icons.check_circle_outline_rounded,
            onTap: () => _handleSendMessage(prefillText: yesText),
          ),
          const SizedBox(width: 8),

          // Opsi 2: Terjual (Aksen Coral Red)
          _buildQuickChip(
            label: noText,
            textColor: const Color(0xFFF87171),
            borderColor: const Color(0xFFF87171).withOpacity(0.55),
            bgColor: const Color(0xFFF87171).withOpacity(0.12),
            icon: Icons.cancel_outlined,
            onTap: () => _handleSendMessage(prefillText: noText),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickChip({
    required String label,
    required VoidCallback onTap,
    Color textColor = Colors.amberAccent,
    Color? borderColor,
    Color? bgColor,
    IconData? icon,
  }) {
    return InkWell(
      onTap: _isSending ? null : onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: bgColor ?? Colors.white12,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor ?? Colors.white24, width: 0.8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, color: textColor, size: 14),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                color: textColor,
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageInputBar(String Function(String, String) t) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: const BoxDecoration(
          color: Color(0xFF18181F),
          border: Border(top: BorderSide(color: Colors.white12, width: 0.8)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF101014),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white12),
                ),
                child: TextField(
                  controller: _messageController,
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: t('Type message...', 'Ketik pesan...'),
                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.35), fontSize: 13),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onSubmitted: (_) => _handleSendMessage(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: _isSending ? null : () => _handleSendMessage(),
              borderRadius: BorderRadius.circular(24),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  color: Colors.amberAccent,
                  shape: BoxShape.circle,
                ),
                child: _isSending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded, color: Colors.black, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
//............................................................................//