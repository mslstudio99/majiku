//============================================================================//
// DIREKTORI: lib/models/                                                     //
// FILE: APP_USER.DART                                                        //
// MODEL PENGGUNA DAN DATA PROFIL FIRESTORE (ROLE & TIER DECOUPLED)           //
//============================================================================//

//No ke-1....................................................................//
//MODEL PENGGUNA DAN KONVERSI FIRESTORE (MULTI-ROLE: SUPERADMIN, SUB-ADMIN, CREATOR, SELLER)//
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;

class AppUser {
  final String uid;
  final String email;
  final String? displayName;
  
  // [TIER MURNI]: Paket Langganan / Kuota Token AI Majiku (free, basic, pro, dll)
  final String userTier;
  
  // [ROLE MURNI]: Wewenang & Hak Akses Sistem
  final String role;
  final bool isMytubeAdmin;
  final bool isSubAdminRole; // [BARU]: Flag resmi Sub-Admin
  final bool isSeller; // Flag resmi Seller Marketplace
  final String? sellerId; // ID Toko Marketplace

  final int tokenBalance;
  
  // --- Status Verifikasi & Bonus ---
  final bool isEmailVerified;
  final bool hasReceivedWelcomeBonus;

  // --- Data User Center (Profil & Pelacak) ---
  final String country;
  final String city;
  final String acquisitionSource;
  final Map<String, dynamic>? deviceInfo;

  const AppUser({
    required this.uid,
    required this.email,
    this.displayName,
    required this.userTier,
    this.role = 'user',
    this.isMytubeAdmin = false,
    this.isSubAdminRole = false,
    this.isSeller = false,
    this.sellerId,
    required this.tokenBalance,
    this.isEmailVerified = true,
    this.hasReceivedWelcomeBonus = true,
    this.country = 'Unknown',
    this.city = 'Unknown',
    this.acquisitionSource = 'Organic',
    this.deviceInfo,
  });

  // --- GETTER CERDAS OTORISASI BERJENJANG (SUPERADMIN VS SUB-ADMIN) ---
  
  /// [SUPERADMIN]: Pemegang otoritas tertinggi mutlak (Pusat Majiku)
  bool get isSuperAdmin =>
      email.toLowerCase().trim() == 'mohsyahiral@gmail.com' ||
      role.toLowerCase().trim() == 'admin' ||
      userTier.toLowerCase().trim() == 'admin';

  /// [SUB-ADMIN]: Staf pembantu Admin Utama (Bisa kelola tugas admin, kecuali angkat sub-admin)
  bool get isSubAdmin =>
      role.toLowerCase().contains('sub-admin') || isSubAdminRole;

  /// [HAK KELOLA ADMIN]: Superadmin ATAU Sub-Admin
  bool get hasAdminPrivileges => isSuperAdmin || isSubAdmin;

  /// Kompatibilitas mundur getter isAdmin (Superadmin)
  bool get isAdmin => isSuperAdmin;

  /// Memeriksa apakah pengguna memiliki hak akses Kreator MyTube (atau Admin Privileges)
  bool get isCreator =>
      role.toLowerCase().contains('creator') ||
      userTier.toLowerCase() == 'creator' ||
      hasAdminPrivileges;

  /// Memeriksa apakah pengguna memiliki hak akses Seller Marketplace (atau Admin Privileges)
  bool get isSellerRole =>
      role.toLowerCase().contains('seller') ||
      isSeller ||
      (sellerId != null && sellerId!.trim().isNotEmpty) ||
      hasAdminPrivileges;

  /// Helper: Membuat instance 'kosong' atau default (Initial State)
  static AppUser get empty {
    return const AppUser(
      uid: '',
      email: '',
      userTier: 'free',
      role: 'user',
      isMytubeAdmin: false,
      isSubAdminRole: false,
      isSeller: false,
      sellerId: null,
      tokenBalance: 0,
      isEmailVerified: false,
      hasReceivedWelcomeBonus: false,
    );
  }

  /// Helper: Mengkonversi dari dokumen Firestore ke model AppUser
  factory AppUser.fromFirestore(
    firebase_auth.User authUser,
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final Map<String, dynamic> data = doc.data() ?? {}; 
    final int balance = (data['tokenBalance'] ?? 0).toInt();
    final String tier = data['userTier'] as String? ?? 'free';

    final String userRole = data['role'] as String? ?? 'user';
    final bool adminFlag = (data['is_mytube_admin'] as bool?) ?? (userRole.toLowerCase().contains('admin'));
    final bool subAdminFlag = (data['is_sub_admin'] as bool?) ?? userRole.toLowerCase().contains('sub-admin');
    final bool sellerFlag = (data['is_seller'] as bool?) ?? userRole.toLowerCase().contains('seller');
    final String? mappedSellerId = data['seller_id']?.toString();

    final bool emailVerified = data['isEmailVerified'] as bool? ?? true;
    final bool welcomeBonus = data['hasReceivedWelcomeBonus'] as bool? ?? true;

    return AppUser(
      uid: authUser.uid,
      email: authUser.email ?? '',
      displayName: data['displayName'] as String? ?? authUser.displayName,
      userTier: tier,
      role: userRole,
      isMytubeAdmin: adminFlag,
      isSubAdminRole: subAdminFlag,
      isSeller: sellerFlag,
      sellerId: mappedSellerId,
      tokenBalance: balance,
      isEmailVerified: emailVerified,
      hasReceivedWelcomeBonus: welcomeBonus,
      country: data['country'] as String? ?? 'Unknown',
      city: data['city'] as String? ?? 'Unknown',
      acquisitionSource: data['acquisitionSource'] as String? ?? 'Organic',
      deviceInfo: data['deviceInfo'] as Map<String, dynamic>?,
    );
  }

  /// Helper: Mengkonversi model AppUser ke Map untuk Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'userTier': userTier,
      'role': role,
      'is_mytube_admin': isMytubeAdmin,
      'is_sub_admin': isSubAdminRole,
      'is_seller': isSeller,
      'seller_id': sellerId,
      'tokenBalance': tokenBalance,
      'isEmailVerified': isEmailVerified,
      'hasReceivedWelcomeBonus': hasReceivedWelcomeBonus,
      'country': country,
      'city': city,
      'acquisitionSource': acquisitionSource,
      'deviceInfo': deviceInfo,
    };
  }
}
//............................................................................//