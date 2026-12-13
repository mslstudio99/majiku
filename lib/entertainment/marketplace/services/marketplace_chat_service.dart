//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/services/                         //
// FILE: MARKETPLACE_CHAT_SERVICE.DART                                        //
// SERVICE PIPA CHAT 2 ARAH MARKETPLACE (ARRAY BUCKET & INBOX COLLECTIONGROUP)//
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/marketplace_chat_model.dart';
import '../models/marketplace_model.dart';
//............................................................................//

//No ke-2....................................................................//
//SERVICE DEFINITION & HIERARCHICAL CHAT CONSTANTS                           //
class MarketplaceChatService {
  static final MarketplaceChatService _instance =
      MarketplaceChatService._internal();

  factory MarketplaceChatService({FirebaseFirestore? firestore}) => _instance;

  MarketplaceChatService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Konstanta Jalur Koleksi
  static const String colMarketplace = 'marketplace';
  static const String subColProducts = 'products';
  static const String subColChats = 'chats'; // Sub-koleksi obrolan di bawah masing-masing produk
  static const String colUsers = 'users';
//............................................................................//

//No ke-3....................................................................//
//SEND MESSAGE & ATOMIC NOTIFICATION PIPELINE                                //
  /// Mengirim pesan ke kamar obrolan di bawah produk:
  /// marketplace/{sellerId}/products/{productId}/chats/{buyerId}
  Future<void> sendMessage({
    required MarketplaceProductModel product,
    required String text,
    required String senderId,
    required String senderRole, // 'buyer' atau 'seller'
    required String buyerId,
    required String buyerName,
    String? buyerEmail,
    String? buyerAvatarUrl,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) return;

    final sellerId = product.sellerId.trim();
    final productId = product.id.trim();
    final cleanBuyerId = buyerId.trim();

    if (sellerId.isEmpty || productId.isEmpty || cleanBuyerId.isEmpty) {
      throw Exception('Data produk, seller, atau pembeli tidak valid.');
    }

    // Referensi Dokumen Ruang Obrolan di bawah unit produk terkait
    final roomDocRef = _firestore
        .collection(colMarketplace)
        .doc(sellerId)
        .collection(subColProducts)
        .doc(productId)
        .collection(subColChats)
        .doc(cleanBuyerId);

    final now = DateTime.now();
    final newMessage = MarketplaceChatMessageItem(
      senderId: senderId,
      senderRole: senderRole,
      text: cleanText,
      createdAt: now,
      isRead: false,
    );

    try {
      final isBuyer = senderRole == 'buyer';
      final isSeller = senderRole == 'seller';
      final lowerText = cleanText.toLowerCase();

      // [EVALUASI STATUS INQUIRY]:
      String? inquiryStatus;
      if (isSeller) {
        if (lowerText.contains('sudah laku') || lowerText.contains('already sold')) {
          inquiryStatus = 'SOLD_OUT';
        } else if (lowerText.contains('masih ada') || lowerText.contains('still available')) {
          inquiryStatus = 'AVAILABLE';
        }
      }

      // 1. Simpan/Merge data ruang obrolan & sematkan balon pesan ke dalam array
      await roomDocRef.set({
        'product_id': productId,
        'product_title': product.title,
        'product_price': product.price,
        'product_image_url': product.imageUrls.isNotEmpty ? product.imageUrls.first : '',
        'seller_id': sellerId,
        'seller_name': product.sellerName,
        'seller_city': product.sellerCity,
        'seller_avatar_url': product.sellerAvatarUrl,
        'buyer_id': cleanBuyerId,
        'buyer_name': buyerName,
        'buyer_email': buyerEmail ?? '',
        'buyer_avatar_url': buyerAvatarUrl ?? '',
        'last_message': cleanText,
        'updated_at': FieldValue.serverTimestamp(),
        if (inquiryStatus != null) 'inquiry_status': inquiryStatus,
        // Increment counter unread untuk pihak lawan
        if (isBuyer) 'unread_by_seller': FieldValue.increment(1),
        if (!isBuyer) 'unread_by_buyer': FieldValue.increment(1),
        // Pola Array Bucket: Tambahkan pesan ke array list tanpa menimpa
        'messages': FieldValue.arrayUnion([newMessage.toMap()]),
      }, SetOptions(merge: true));

      // 2. Jika pembeli yang mengirim, tambah counter notifikasi toko seller secara atomik
      if (isBuyer) {
        try {
          await _firestore.collection(colMarketplace).doc(sellerId).update({
            'total_unread_inbox': FieldValue.increment(1),
          });
        } catch (_) {}
      }

      // 3. [OTOMASI INTEGRASI KE INVENTORI PRODUK]:
      // Jika Seller memilih opsi 2 ("Maaf, sudah laku."), otomatis tandai produk SOLD_OUT di database
      if (isSeller && inquiryStatus == 'SOLD_OUT') {
        try {
          await _firestore
              .collection(colMarketplace)
              .doc(sellerId)
              .collection(subColProducts)
              .doc(productId)
              .update({
            'status': 'SOLD_OUT',
            'updated_at': FieldValue.serverTimestamp(),
          });
        } catch (err) {
          debugPrint('[AUTO-MARK SOLD OUT ERROR]: $err');
        }
      }
    } catch (e) {
      debugPrint('[MARKETPLACE CHAT SEND ERROR]: $e');
      rethrow;
    }
  }
//............................................................................//

//No ke-4....................................................................//
//REALTIME STREAMS (ROOM, SELLER INBOX & BUYER INQUIRIES)                     //
  /// Stream pesan realtime di dalam satu kamar obrolan produk
  Stream<MarketplaceChatRoomModel?> streamChatRoom({
    required String sellerId,
    required String productId,
    required String buyerId,
  }) {
    final cleanSellerId = sellerId.trim();
    final cleanProductId = productId.trim();
    final cleanBuyerId = buyerId.trim();

    if (cleanSellerId.isEmpty || cleanProductId.isEmpty || cleanBuyerId.isEmpty) {
      return Stream.value(null);
    }

    return _firestore
        .collection(colMarketplace)
        .doc(cleanSellerId)
        .collection(subColProducts)
        .doc(cleanProductId)
        .collection(subColChats)
        .doc(cleanBuyerId)
        .snapshots()
        .map((doc) {
      if (doc.exists) {
        try {
          return MarketplaceChatRoomModel.fromFirestore(doc);
        } catch (e) {
          debugPrint('[MARKETPLACE CHAT ROOM PARSE ERROR]: $e');
          return null;
        }
      }
      return null;
    });
  }

  /// Stream seluruh pesan masuk ke toko Seller (Aman Multi-Listener & Broadcast)
  Stream<List<MarketplaceChatRoomModel>> streamSellerInbox(String sellerId) {
    final cleanSellerId = sellerId.trim();
    if (cleanSellerId.isEmpty) {
      return Stream.value([]);
    }

    return _firestore
        .collectionGroup(subColChats)
        .where('seller_id', isEqualTo: cleanSellerId)
        .snapshots()
        .map((snapshot) {
      final List<MarketplaceChatRoomModel> rooms = [];
      for (final doc in snapshot.docs) {
        try {
          rooms.add(MarketplaceChatRoomModel.fromFirestore(doc));
        } catch (e) {
          debugPrint('[MARKETPLACE SELLER INBOX PARSE ERROR] Doc ID ${doc.id}: $e');
        }
      }
      // Pengurutan cerdas di memori: Pesan terbaru selalu di paling atas
      rooms.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return rooms;
    });
  }

  /// Stream seluruh pertanyaan/obrolan keluar milik Calon Pembeli (Aman Multi-Listener & Broadcast)
  Stream<List<MarketplaceChatRoomModel>> streamBuyerInquiries(String buyerId) {
    final cleanBuyerId = buyerId.trim();
    if (cleanBuyerId.isEmpty) {
      return Stream.value([]);
    }

    return _firestore
        .collectionGroup(subColChats)
        .where('buyer_id', isEqualTo: cleanBuyerId)
        .snapshots()
        .map((snapshot) {
      final List<MarketplaceChatRoomModel> inquiries = [];
      for (final doc in snapshot.docs) {
        try {
          inquiries.add(MarketplaceChatRoomModel.fromFirestore(doc));
        } catch (e) {
          debugPrint('[MARKETPLACE BUYER INQUIRY PARSE ERROR] Doc ID ${doc.id}: $e');
        }
      }
      // Pengurutan cerdas di memori: Pesan terbaru selalu di paling atas
      inquiries.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return inquiries;
    });
  }
//............................................................................//

//No ke-5....................................................................//
//READ STATUS RESOLVER & UNREAD BADGE COUNTERS                               //
  /// Menandai ruang obrolan telah dibaca oleh Seller & kurangi badge notifikasi toko
  Future<void> markRoomAsReadBySeller({
    required String sellerId,
    required String productId,
    required String buyerId,
  }) async {
    final cleanSellerId = sellerId.trim();
    final cleanProductId = productId.trim();
    final cleanBuyerId = buyerId.trim();

    if (cleanSellerId.isEmpty || cleanProductId.isEmpty || cleanBuyerId.isEmpty) return;

    final roomDocRef = _firestore
        .collection(colMarketplace)
        .doc(cleanSellerId)
        .collection(subColProducts)
        .doc(cleanProductId)
        .collection(subColChats)
        .doc(cleanBuyerId);

    try {
      final docSnap = await roomDocRef.get();
      if (!docSnap.exists) return;

      final data = docSnap.data() as Map<String, dynamic>? ?? {};
      final unreadCount = (data['unread_by_seller'] as num?)?.toInt() ?? 0;

      if (unreadCount > 0) {
        // 1. Reset unread counter di ruang chat
        await roomDocRef.update({'unread_by_seller': 0});

        // 2. Kurangi total notifikasi belum dibaca di dokumen toko
        try {
          await _firestore.collection(colMarketplace).doc(cleanSellerId).update({
            'total_unread_inbox': FieldValue.increment(-unreadCount),
          });
        } catch (_) {}
      }
    } catch (_) {}
  }

  /// Menandai ruang obrolan telah dibaca oleh Calon Pembeli
  Future<void> markRoomAsReadByBuyer({
    required String sellerId,
    required String productId,
    required String buyerId,
  }) async {
    final cleanSellerId = sellerId.trim();
    final cleanProductId = productId.trim();
    final cleanBuyerId = buyerId.trim();

    if (cleanSellerId.isEmpty || cleanProductId.isEmpty || cleanBuyerId.isEmpty) return;

    try {
      await _firestore
          .collection(colMarketplace)
          .doc(cleanSellerId)
          .collection(subColProducts)
          .doc(cleanProductId)
          .collection(subColChats)
          .doc(cleanBuyerId)
          .update({'unread_by_buyer': 0});
    } catch (_) {}
  }

  /// Stream counter angka notifikasi belum dibaca milik toko seller
  Stream<int> streamSellerUnreadCount(String sellerId) {
    final cleanSellerId = sellerId.trim();
    if (cleanSellerId.isEmpty) return Stream.value(0);

    return _firestore
        .collection(colMarketplace)
        .doc(cleanSellerId)
        .snapshots()
        .map((doc) {
      if (!doc.exists) return 0;
      final data = doc.data() as Map<String, dynamic>? ?? {};
      final count = (data['total_unread_inbox'] as num?)?.toInt() ?? 0;
      return count > 0 ? count : 0;
    });
  }
}
//............................................................................//