//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/models/                           //
// FILE: MARKETPLACE_CHAT_MODEL.DART                                         //
// MODEL RUANG CHAT & PESAN MARKETPLACE (POLA ARRAY BUCKET HEMAT FIRESTORE)  //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:cloud_firestore/cloud_firestore.dart';
//............................................................................//

//No ke-2....................................................................//
//CHAT MESSAGE ITEM MODEL (STRUKTUR BALON PESAN TUNGGAL DALAM ARRAY)         //
class MarketplaceChatMessageItem {
  final String senderId;
  final String senderRole; // 'buyer' atau 'seller'
  final String text;
  final DateTime createdAt;
  final bool isRead;

  MarketplaceChatMessageItem({
    required this.senderId,
    required this.senderRole,
    required this.text,
    required this.createdAt,
    this.isRead = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'sender_id': senderId,
      'sender_role': senderRole,
      'text': text,
      'created_at': Timestamp.fromDate(createdAt),
      'is_read': isRead,
    };
  }

  factory MarketplaceChatMessageItem.fromMap(Map<String, dynamic> map) {
    DateTime parseDate(dynamic date) {
      if (date is Timestamp) return date.toDate();
      if (date is String) return DateTime.tryParse(date) ?? DateTime.now();
      return DateTime.now();
    }

    return MarketplaceChatMessageItem(
      senderId: map['sender_id']?.toString() ?? '',
      senderRole: map['sender_role']?.toString() ?? 'buyer',
      text: map['text']?.toString() ?? '',
      createdAt: parseDate(map['created_at']),
      isRead: map['is_read'] == true,
    );
  }

  MarketplaceChatMessageItem copyWith({
    String? senderId,
    String? senderRole,
    String? text,
    DateTime? createdAt,
    bool? isRead,
  }) {
    return MarketplaceChatMessageItem(
      senderId: senderId ?? this.senderId,
      senderRole: senderRole ?? this.senderRole,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
    );
  }
}
//............................................................................//

//No ke-3....................................................................//
//CHAT ROOM MODEL (DOKUMEN INDUK RUANG OBROLAN BERJANGKAR UNIT PRODUK)       //
class MarketplaceChatRoomModel {
  final String id;
  final String productId;
  final String productTitle;
  final double productPrice;
  final String productImageUrl;
  final String sellerId;
  final String sellerName;
  final String sellerCity;
  final String sellerAvatarUrl;
  final String buyerId;
  final String buyerName;
  final String buyerEmail;
  final String buyerAvatarUrl;
  final String lastMessage;
  final String? inquiryStatus; // [BARU]: Status ketersediaan resmi ('AVAILABLE' / 'SOLD_OUT')
  final int unreadBySeller;
  final int unreadByBuyer;
  final DateTime updatedAt;
  final DateTime createdAt;
  final List<MarketplaceChatMessageItem> messages;

  MarketplaceChatRoomModel({
    required this.id,
    required this.productId,
    required this.productTitle,
    required this.productPrice,
    required this.productImageUrl,
    required this.sellerId,
    required this.sellerName,
    required this.sellerCity,
    required this.sellerAvatarUrl,
    required this.buyerId,
    required this.buyerName,
    required this.buyerEmail,
    required this.buyerAvatarUrl,
    required this.lastMessage,
    this.inquiryStatus,
    this.unreadBySeller = 0,
    this.unreadByBuyer = 0,
    required this.updatedAt,
    required this.createdAt,
    this.messages = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'product_id': productId,
      'product_title': productTitle,
      'product_price': productPrice,
      'product_image_url': productImageUrl,
      'seller_id': sellerId,
      'seller_name': sellerName,
      'seller_city': sellerCity,
      'seller_avatar_url': sellerAvatarUrl,
      'buyer_id': buyerId,
      'buyer_name': buyerName,
      'buyer_email': buyerEmail,
      'buyer_avatar_url': buyerAvatarUrl,
      'last_message': lastMessage,
      if (inquiryStatus != null) 'inquiry_status': inquiryStatus,
      'unread_by_seller': unreadBySeller,
      'unread_by_buyer': unreadByBuyer,
      'updated_at': Timestamp.fromDate(updatedAt),
      'created_at': Timestamp.fromDate(createdAt),
      'messages': messages.map((m) => m.toMap()).toList(),
    };
  }

  factory MarketplaceChatRoomModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    DateTime parseDate(dynamic date) {
      if (date is Timestamp) return date.toDate();
      if (date is String) return DateTime.tryParse(date) ?? DateTime.now();
      return DateTime.now();
    }

    // [KEBAL WEB & ANDROID/IOS]: Parsing aman array pesan kebal TypeError
    final rawMessages = data['messages'] as List<dynamic>? ?? [];
    final List<MarketplaceChatMessageItem> parsedMessages = [];
    for (final m in rawMessages) {
      if (m is Map) {
        try {
          parsedMessages.add(
            MarketplaceChatMessageItem.fromMap(Map<String, dynamic>.from(m)),
          );
        } catch (_) {}
      }
    }

    return MarketplaceChatRoomModel(
      id: doc.id,
      productId: data['product_id']?.toString() ?? '',
      productTitle: data['product_title']?.toString() ?? 'Unit Produk',
      productPrice: (data['product_price'] as num?)?.toDouble() ?? 0.0,
      productImageUrl: data['product_image_url']?.toString() ?? '',
      sellerId: data['seller_id']?.toString() ?? '',
      sellerName: data['seller_name']?.toString() ?? 'Toko',
      sellerCity: data['seller_city']?.toString() ?? '',
      sellerAvatarUrl: data['seller_avatar_url']?.toString() ?? '',
      buyerId: data['buyer_id']?.toString() ?? '',
      buyerName: data['buyer_name']?.toString() ?? 'Calon Pembeli',
      buyerEmail: data['buyer_email']?.toString() ?? '',
      buyerAvatarUrl: data['buyer_avatar_url']?.toString() ?? '',
      lastMessage: data['last_message']?.toString() ?? '',
      inquiryStatus: data['inquiry_status']?.toString(),
      unreadBySeller: (data['unread_by_seller'] as num?)?.toInt() ?? 0,
      unreadByBuyer: (data['unread_by_buyer'] as num?)?.toInt() ?? 0,
      updatedAt: parseDate(data['updated_at']),
      createdAt: parseDate(data['created_at']),
      messages: parsedMessages,
    );
  }

  MarketplaceChatRoomModel copyWith({
    String? id,
    String? productId,
    String? productTitle,
    double? productPrice,
    String? productImageUrl,
    String? sellerId,
    String? sellerName,
    String? sellerCity,
    String? sellerAvatarUrl,
    String? buyerId,
    String? buyerName,
    String? buyerEmail,
    String? buyerAvatarUrl,
    String? lastMessage,
    String? inquiryStatus,
    int? unreadBySeller,
    int? unreadByBuyer,
    DateTime? updatedAt,
    DateTime? createdAt,
    List<MarketplaceChatMessageItem>? messages,
  }) {
    return MarketplaceChatRoomModel(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productTitle: productTitle ?? this.productTitle,
      productPrice: productPrice ?? this.productPrice,
      productImageUrl: productImageUrl ?? this.productImageUrl,
      sellerId: sellerId ?? this.sellerId,
      sellerName: sellerName ?? this.sellerName,
      sellerCity: sellerCity ?? this.sellerCity,
      sellerAvatarUrl: sellerAvatarUrl ?? this.sellerAvatarUrl,
      buyerId: buyerId ?? this.buyerId,
      buyerName: buyerName ?? this.buyerName,
      buyerEmail: buyerEmail ?? this.buyerEmail,
      buyerAvatarUrl: buyerAvatarUrl ?? this.buyerAvatarUrl,
      lastMessage: lastMessage ?? this.lastMessage,
      inquiryStatus: inquiryStatus ?? this.inquiryStatus,
      unreadBySeller: unreadBySeller ?? this.unreadBySeller,
      unreadByBuyer: unreadByBuyer ?? this.unreadByBuyer,
      updatedAt: updatedAt ?? this.updatedAt,
      createdAt: createdAt ?? this.createdAt,
      messages: messages ?? this.messages,
    );
  }
}
//............................................................................//