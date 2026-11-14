//============================================================================//
// DIREKTORI: lib/models/                                                     //
// FILE: APP_USER.DART                                                        //
// MODEL PENGGUNA DAN DATA PROFIL FIRESTORE (ROLE & TIER DECOUPLED)           //
//============================================================================//

//No ke-1....................................................................//
//MODEL PENGGUNA DAN KONVERSI FIRESTORE                                      //
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;

class AppUser {
  final String uid;
  final String email;
  final String? displayName;
  
  // [TIER MURNI]: Paket Langganan / Kuota Token AI Majiku (free, basic, pro, dll)
  final String userTier;
  
  // [ROLE MURNI]: Wewenang & Hak Akses Sistem MyTube (admin, creator, user)
  final String role;
  final bool isMytubeAdmin;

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
    this.role = 'user', // Default aman untuk ribuan akun penonton lama
    this.isMytubeAdmin = false,
    required this.tokenBalance,
    this.isEmailVerified = true,
    this.hasReceivedWelcomeBonus = true,
    this.country = 'Unknown',
    this.city = 'Unknown',
    this.acquisitionSource = 'Organic',
    this.deviceInfo,
  });

  // --- GETTER CERDAS OTORISASI (ANTI-REGRESI) ---
  /// Memeriksa apakah pengguna memiliki hak akses Admin Pusat MyTube
  bool get isAdmin =>
      role.toLowerCase() == 'admin' ||
      role.toLowerCase() == 'mytube_admin' ||
      isMytubeAdmin ||
      userTier.toLowerCase() == 'admin'; // Jembatan akun admin lama

  /// Memeriksa apakah pengguna memiliki hak akses Kreator (atau Admin)
  bool get isCreator =>
      role.toLowerCase() == 'creator' ||
      userTier.toLowerCase() == 'creator' ||
      isAdmin;

  /// Helper: Membuat instance 'kosong' atau default (Initial State)
  static AppUser get empty {
    return const AppUser(
      uid: '',
      email: '',
      userTier: 'free',
      role: 'user',
      isMytubeAdmin: false,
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
    // 1. Ambil data mentah dari dokumen
    final Map<String, dynamic> data = doc.data() ?? {}; 

    // 2. Saldo token mutlak dari database
    final int balance = (data['tokenBalance'] ?? 0).toInt();

    // 3. Fallback untuk userTier paket langganan
    final String tier = data['userTier'] as String? ?? 'free';

    // 4. [PIPA ROLE MURNI]: Tarik role dan flag admin secara mandiri
    final String userRole = data['role'] as String? ?? 'user';
    final bool adminFlag = (data['is_mytube_admin'] as bool?) ?? (userRole.toLowerCase() == 'admin');

    // 5. [ANTI-REGRESI AKUN LAMA]: Status verifikasi email & bonus
    final bool emailVerified = data['isEmailVerified'] as bool? ?? true;
    final bool welcomeBonus = data['hasReceivedWelcomeBonus'] as bool? ?? true;

    return AppUser(
      uid: authUser.uid,
      email: authUser.email ?? '',
      displayName: data['displayName'] as String? ?? authUser.displayName,
      userTier: tier,
      role: userRole,
      isMytubeAdmin: adminFlag,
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