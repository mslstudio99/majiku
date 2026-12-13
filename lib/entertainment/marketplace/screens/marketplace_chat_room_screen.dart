//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: MARKETPLACE_CHAT_ROOM_SCREEN.DART                                    //
// LAYAR RUANG OBROLAN 2 ARAH MARKETPLACE (BERJANGKAR PRODUK & REALTIME CHAT)//
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:cloud_firestore/cloud_firestore.dart';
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
  late String _effectiveBuyerName;
  bool _isSending = false;

  // [PENJAGA FRAME WEB]: Mencegah infinite loop rendering & error disposed view
  int _lastMessageCount = 0;
  bool _isMarkingRead = false;

  @override
  void initState() {
    super.initState();
    _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    _effectiveBuyerName = widget.buyerName;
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
//LIFECYCLE, SCROLL, READ RESOLVER & CENTRAL USER PROFILE GATEKEEPER        //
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

  /// [PINTU VALIDASI PUSAT]: Memastikan Pembeli Memiliki Username & Kota Sebelum Memulai Chat
  Future<bool> _ensureUserProfileComplete() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    final isIndo = ref.read(appLanguageProvider).languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    try {
      // 1. Cek data di dokumen induk users/{uid}
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final userData = userDoc.data() ?? {};

      final existingName = (userData['displayName'] ?? user.displayName ?? '').toString().trim();
      final existingCity = (userData['city'] ?? '').toString().trim();

      final bool isNameValid = existingName.isNotEmpty &&
          existingName.toLowerCase() != 'pengguna' &&
          existingName.toLowerCase() != 'user';
      final bool isCityValid = existingCity.isNotEmpty &&
          existingCity.toLowerCase() != 'unknown';

      // Jika identitas sudah lengkap di data pusat, lolos seketika!
      if (isNameValid && isCityValid) {
        if (mounted && _effectiveBuyerName != existingName) {
          setState(() => _effectiveBuyerName = existingName);
        }
        return true;
      }

      // 2. Jika belum lengkap, tampilkan dialog modal elegan pelengkap profil
      if (!mounted) return false;

      final nameController = TextEditingController(text: isNameValid ? existingName : '');
      final cityController = TextEditingController(text: isCityValid ? existingCity : '');
      String? dialogError;

      final result = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogCtx) {
          return StatefulBuilder(
            builder: (ctx, setDialogState) {
              return AlertDialog(
                backgroundColor: const Color(0xFF1E1E24),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                title: Row(
                  children: [
                    const Icon(Icons.verified_user_rounded, color: Colors.amberAccent, size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        t('Complete Buyer Profile', 'Lengkapi Identitas Pembeli'),
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t(
                          'To send a message to the seller, please provide your username and city of origin.',
                          'Untuk kirim pesan ke penjual, silakan lengkapi nama pengguna dan kota asal Anda.',
                        ),
                        style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4),
                      ),
                      const SizedBox(height: 14),

                      if (dialogError != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.redAccent, width: 0.8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 16),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  dialogError!,
                                  style: const TextStyle(color: Colors.redAccent, fontSize: 11.5, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Input 1: Nama Pengguna (Username)
                      Text(
                        t('Username / Full Name', 'Nama Pengguna (Username)'),
                        style: const TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: nameController,
                        style: const TextStyle(color: Colors.white, fontSize: 13.5),
                        decoration: InputDecoration(
                          hintText: t('e.g. Budi Santoso', 'Contoh: Budi Santoso'),
                          hintStyle: const TextStyle(color: Colors.white30, fontSize: 12.5),
                          prefixIcon: const Icon(Icons.person_rounded, color: Colors.amberAccent, size: 18),
                          filled: true,
                          fillColor: const Color(0xFF141418),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Input 2: Asal Kota / Kabupaten
                      Text(
                        t('City / Regency of Origin', 'Asal Kota / Kabupaten'),
                        style: const TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: cityController,
                        style: const TextStyle(color: Colors.white, fontSize: 13.5),
                        decoration: InputDecoration(
                          hintText: t('e.g. Surabaya / South Jakarta', 'Contoh: Surabaya / Jakarta Selatan'),
                          hintStyle: const TextStyle(color: Colors.white30, fontSize: 12.5),
                          prefixIcon: const Icon(Icons.location_city_rounded, color: Colors.amberAccent, size: 18),
                          filled: true,
                          fillColor: const Color(0xFF141418),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogCtx).pop(false),
                    child: Text(t('Cancel', 'Batal'), style: const TextStyle(color: Colors.white54)),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amberAccent,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () async {
                      final cleanName = nameController.text.trim();
                      final cleanCity = cityController.text.trim();

                      if (cleanName.length < 3) {
                        setDialogState(() {
                          dialogError = t('Name must be at least 3 characters', 'Nama minimal 3 karakter');
                        });
                        return;
                      }

                      if (cleanCity.length < 3) {
                        setDialogState(() {
                          dialogError = t('City must be at least 3 characters', 'Kota minimal 3 karakter');
                        });
                        return;
                      }

                      try {
                        // [SINKRONISASI PUSAT]: Tulis ke master users/{uid} Firestore & FirebaseAuth
                        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
                          'displayName': cleanName,
                          'city': cleanCity,
                          'updatedAt': FieldValue.serverTimestamp(),
                        }, SetOptions(merge: true));

                        try {
                          await user.updateDisplayName(cleanName);
                        } catch (_) {}

                        if (mounted) {
                          setState(() {
                            _effectiveBuyerName = cleanName;
                          });
                        }

                        Navigator.of(dialogCtx).pop(true);
                      } catch (e) {
                        setDialogState(() {
                          dialogError = 'Gagal menyimpan data: $e';
                        });
                      }
                    },
                    child: Text(
                      t('Save & Continue', 'Simpan & Lanjutkan Chat'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              );
            },
          );
        },
      );

      return result == true;
    } catch (e) {
      debugPrint('[CHECK BUYER PROFILE ERROR]: $e');
      return true;
    }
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
        buyerName: _effectiveBuyerName.isNotEmpty ? _effectiveBuyerName : widget.buyerName,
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
        title: StreamBuilder<DocumentSnapshot>(
          stream: widget.isSellerPerspective && widget.buyerId.isNotEmpty
              ? FirebaseFirestore.instance.collection('users').doc(widget.buyerId).snapshots()
              : null,
          builder: (context, userSnapshot) {
            String dynamicBuyerName = _effectiveBuyerName.isNotEmpty ? _effectiveBuyerName : widget.buyerName;
            String dynamicBuyerCity = '';

            if (userSnapshot.hasData && userSnapshot.data != null && userSnapshot.data!.exists) {
              final uData = userSnapshot.data!.data() as Map<String, dynamic>? ?? {};
              final fetchedName = (uData['displayName'] ?? '').toString().trim();
              final fetchedCity = (uData['city'] ?? '').toString().trim();
              if (fetchedName.isNotEmpty && fetchedName.toLowerCase() != 'pengguna') {
                dynamicBuyerName = fetchedName;
              }
              if (fetchedCity.isNotEmpty && fetchedCity.toLowerCase() != 'unknown') {
                dynamicBuyerCity = fetchedCity;
              }
            }

            final targetAvatar = widget.isSellerPerspective
                ? (widget.buyerAvatarUrl ?? '')
                : widget.product.sellerAvatarUrl;

            final titleWidget = widget.isSellerPerspective
                ? Row(
                    children: [
                      Flexible(
                        child: Text(
                          dynamicBuyerName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (dynamicBuyerCity.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.location_on_rounded, color: Colors.amberAccent, size: 10.5),
                              const SizedBox(width: 2),
                              Text(
                                dynamicBuyerCity,
                                style: const TextStyle(
                                  color: Colors.amberAccent,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  )
                : Text(
                    widget.product.sellerName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  );

            final subtitleText = widget.isSellerPerspective
                ? t('Verified Buyer', 'Pembeli Terverifikasi')
                : '📍 ${widget.product.sellerCity}';

            return Row(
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
                      titleWidget,
                      const SizedBox(height: 1),
                      Text(
                        subtitleText,
                        style: const TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
      body: StreamBuilder<MarketplaceChatRoomModel?>(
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

          if (messages.length != _lastMessageCount) {
            _lastMessageCount = messages.length;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _scrollToBottom();
            });
          }

          return StreamBuilder<DocumentSnapshot>(
            stream: widget.isSellerPerspective && widget.buyerId.isNotEmpty
                ? FirebaseFirestore.instance.collection('users').doc(widget.buyerId).snapshots()
                : null,
            builder: (context, liveUserSnap) {
              String liveName = _effectiveBuyerName.isNotEmpty ? _effectiveBuyerName : widget.buyerName;
              String liveCity = '';

              if (liveUserSnap.hasData && liveUserSnap.data != null && liveUserSnap.data!.exists) {
                final dMap = liveUserSnap.data!.data() as Map<String, dynamic>? ?? {};
                final fName = (dMap['displayName'] ?? '').toString().trim();
                final fCity = (dMap['city'] ?? '').toString().trim();
                if (fName.isNotEmpty && fName.toLowerCase() != 'pengguna') liveName = fName;
                if (fCity.isNotEmpty && fCity.toLowerCase() != 'unknown') liveCity = fCity;
              }

              final formattedBuyerLabel = liveCity.isNotEmpty ? '$liveName • $liveCity' : liveName;

              return Column(
                children: [
                  _buildStickyProductCard(t),
                  Expanded(
                    child: _buildMessagesList(messages, formattedBuyerLabel, t, isIndo),
                  ),
                  _buildGuidedBottomBar(messages, t, isIndo),
                ],
              );
            },
          );
        },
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
                      child: const Icon(Icons.inventory_2_rounded, color: Colors.white38),
                    ),
                  )
                : Container(
                    width: 52,
                    height: 52,
                    color: Colors.white12,
                    child: const Icon(Icons.inventory_2_rounded, color: Colors.white38),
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
//MESSAGES LIST, GUIDED CHIPS, STATE-MACHINE CONTROLS & INPUT COMPOSER       //
  Widget _buildMessagesList(
    List<MarketplaceChatMessageItem> messages,
    String formattedBuyerLabel,
    String Function(String, String) t,
    bool isIndo,
  ) {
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
                    ? t('Waiting for prospective buyer to initiate inquiry.', 'Menunggu calon pembeli mengirimkan pertanyaan ketersediaan.')
                    : t('Tap the inquiry prompt below to check product availability.', 'Pilih opsi pertanyaan di atas kolom chat untuk menanyakan produk.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final msg = messages[index];

        final bool isSenderSeller = msg.senderRole.isNotEmpty
            ? msg.senderRole.toLowerCase() == 'seller'
            : msg.senderId == widget.product.sellerId;

        final bool isMe = widget.isSellerPerspective
            ? isSenderSeller
            : !isSenderSeller;

        const Color textColor = Colors.white;
        final Color bubbleBgColor = isSenderSeller ? const Color(0xFF262014) : const Color(0xFF1E1E24);
        final Color bubbleBorderColor = isSenderSeller
            ? Colors.amberAccent.withOpacity(0.55)
            : Colors.white24;

        final senderBadgeLabel = isSenderSeller
            ? (isIndo ? 'Penjual' : 'Seller')
            : formattedBuyerLabel;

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
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isSenderSeller ? Icons.storefront_rounded : Icons.person_rounded,
                      color: isSenderSeller ? Colors.amberAccent : Colors.white70,
                      size: 11,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        senderBadgeLabel,
                        style: TextStyle(
                          color: isSenderSeller ? Colors.amberAccent : Colors.white70,
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  msg.text,
                  style: const TextStyle(
                    color: textColor,
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatTime(msg.createdAt),
                      style: TextStyle(
                        color: isSenderSeller
                            ? Colors.amberAccent.withOpacity(0.75)
                            : Colors.white60,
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
  }

  // --- [KONTROL BAWAH TERPADU: TETAP BERBENTUK CHAT ROOM, DENGAN CHIPS MELAYANG] ---
  Widget _buildGuidedBottomBar(
    List<MarketplaceChatMessageItem> messages,
    String Function(String, String) t,
    bool isIndo,
  ) {
    final bool hasBuyerInquired = messages.any(
      (m) => m.senderRole.toLowerCase() == 'buyer',
    );

    MarketplaceChatMessageItem? sellerFirstReply;
    for (final m in messages) {
      if (m.senderRole.toLowerCase() == 'seller') {
        sellerFirstReply = m;
        break;
      }
    }

    // STATE 1: Pembeli belum mengirim pertanyaan awal
    if (!hasBuyerInquired) {
      if (!widget.isSellerPerspective) {
        return _buildComposerWithOverlay(
          topContent: _buildBuyerQuickChipBar(isIndo),
          hintText: isIndo
              ? 'Pilih opsi pertanyaan di atas...'
              : 'Select the inquiry option above...',
          isLocked: true,
          lockIcon: Icons.touch_app_rounded,
        );
      } else {
        return _buildComposerWithOverlay(
          topContent: null,
          hintText: isIndo
              ? 'Menunggu calon pembeli mengirim pertanyaan...'
              : 'Waiting for buyer inquiry...',
          isLocked: true,
          lockIcon: Icons.hourglass_empty_rounded,
        );
      }
    }

    // STATE 2: Pembeli sudah tanya, Penjual belum merespons
    if (sellerFirstReply == null) {
      if (widget.isSellerPerspective) {
        return _buildComposerWithOverlay(
          topContent: _buildSellerQuickChipsBar(isIndo),
          hintText: isIndo
              ? 'Pilih salah satu jawaban ketersediaan di atas...'
              : 'Select availability response above...',
          isLocked: true,
          lockIcon: Icons.touch_app_rounded,
        );
      } else {
        return _buildComposerWithOverlay(
          topContent: null,
          hintText: isIndo
              ? 'Menunggu jawaban ketersediaan dari penjual...'
              : 'Waiting for seller confirmation...',
          isLocked: true,
          lockIcon: Icons.hourglass_top_rounded,
        );
      }
    }

    // STATE 3 & 4: Penjual sudah menjawab
    final lowerReply = sellerFirstReply.text.toLowerCase();
    final bool isSoldOut = lowerReply.contains('sudah laku') || lowerReply.contains('already sold');

    if (isSoldOut) {
      return _buildComposerWithOverlay(
        topContent: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          color: const Color(0xFF261214),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.remove_shopping_cart_rounded, color: Colors.redAccent, size: 16),
              const SizedBox(width: 8),
              Text(
                isIndo
                    ? 'Penjual mengonfirmasi produk telah laku.'
                    : 'Seller confirmed product is sold out.',
                style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        hintText: isIndo
            ? 'Obrolan ditutup (Produk telah terjual)'
            : 'Chat closed (Product sold out)',
        isLocked: true,
        lockIcon: Icons.lock_outline_rounded,
      );
    }

    return _buildComposerWithOverlay(
      topContent: null,
      hintText: isIndo ? 'Ketik pesan...' : 'Type message...',
      isLocked: false,
    );
  }

  // --- WADAH INPUT BAR DENGAN CHIPS/BANNER DI ATASNYA ---
  Widget _buildComposerWithOverlay({
    Widget? topContent,
    required String hintText,
    required bool isLocked,
    IconData lockIcon = Icons.lock_outline_rounded,
  }) {
    return SafeArea(
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF18181F),
          border: Border(top: BorderSide(color: Colors.white12, width: 0.8)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (topContent != null) topContent,

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: isLocked ? const Color(0xFF141418) : const Color(0xFF101014),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: isLocked ? Colors.white10 : Colors.white24,
                        ),
                      ),
                      child: Row(
                        children: [
                          if (isLocked) ...[
                            Icon(lockIcon, color: Colors.white30, size: 17),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: TextField(
                              controller: _messageController,
                              enabled: !isLocked && !_isSending,
                              readOnly: isLocked,
                              style: TextStyle(
                                color: isLocked ? Colors.white60 : Colors.white,
                                fontSize: 13.5,
                              ),
                              decoration: InputDecoration(
                                hintText: hintText,
                                hintStyle: TextStyle(
                                  color: isLocked ? Colors.white30 : Colors.white.withOpacity(0.35),
                                  fontSize: 12.5,
                                  fontStyle: isLocked ? FontStyle.italic : FontStyle.normal,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onSubmitted: isLocked ? null : (_) => _handleSendMessage(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  InkWell(
                    onTap: (isLocked || _isSending) ? null : () => _handleSendMessage(),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isLocked ? const Color(0xFF24242A) : Colors.amberAccent,
                        shape: BoxShape.circle,
                      ),
                      child: _isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                            )
                          : Icon(
                              Icons.send_rounded,
                              color: isLocked ? Colors.white24 : Colors.black,
                              size: 20,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Gelembung Chip Pembeli Melayang di Atas Kolom Input (Tahap 1)
  Widget _buildBuyerQuickChipBar(bool isIndo) {
    final promptText = isIndo ? 'Apa produk ini masih ada?' : 'Is this product still available?';

    return Container(
      width: double.infinity,
      color: const Color(0xFF141418),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      child: Row(
        children: [
          InkWell(
            onTap: _isSending
                ? null
                : () async {
                    final isReady = await _ensureUserProfileComplete();
                    if (isReady) {
                      _handleSendMessage(prefillText: promptText);
                    }
                  },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.amberAccent.withOpacity(0.15),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.amberAccent.withOpacity(0.6), width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.help_outline_rounded, color: Colors.amberAccent, size: 15),
                  const SizedBox(width: 6),
                  Text(
                    promptText,
                    style: const TextStyle(
                      color: Colors.amberAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Gelembung 2 Chip Penjual Melayang di Atas Kolom Input (Tahap 2)
  Widget _buildSellerQuickChipsBar(bool isIndo) {
    final yesText = isIndo ? 'Ya, masih ada.' : 'Yes, still available.';
    final noText = isIndo ? 'Maaf, sudah laku.' : 'Sorry, already sold.';

    return Container(
      width: double.infinity,
      color: const Color(0xFF141418),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: _isSending ? null : () => _handleSendMessage(prefillText: yesText),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF10B981), width: 1),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF34D399), size: 15),
                    const SizedBox(width: 6),
                    Text(
                      yesText,
                      style: const TextStyle(
                        color: Color(0xFF34D399),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),

          Expanded(
            child: InkWell(
              onTap: _isSending ? null : () => _handleSendMessage(prefillText: noText),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.redAccent, width: 1),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.cancel_outlined, color: Colors.redAccent, size: 15),
                    const SizedBox(width: 6),
                    Text(
                      noText,
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
//............................................................................//