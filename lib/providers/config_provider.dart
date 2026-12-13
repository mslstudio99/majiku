// [NAMA FILE: lib/providers/config_provider.dart] //
// [KATEGORI: PROVIDER / STATE MANAGEMENT] //
// [TUJUAN: Memuat config/token_settings dari Firestore dan mengatur State Bahasa] //

//No ke-1....................................................................//
//IMPORTS, DEPENDENCIES & SETUP ANTI-REGRESI                                 //
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Impor model
import '../models/app_config.dart';

// [PERBAIKAN KRITIS ANTI-REGRESI]:
// Import './user_provider.dart' DIHAPUS TOTAL dari sini.
// Tujuannya untuk memutus "Circular Dependency" yang menyebabkan error
// "Bad state: Could not find summary for library" pada Flutter Web.
//............................................................................//

//No ke-2....................................................................//
//STATE BAHASA (SMART PERSISTENT APP LANGUAGE PROVIDER - UNIVERSAL SEMUA USER)//
/// [AppLanguageNotifier]
/// Mengelola bahasa aplikasi secara universal untuk seluruh pengguna (bukan hanya seller):
/// 1. Prioritas 1: Pilihan bahasa terakhir pengguna di SharedPreferences (Abadi).
/// 2. Prioritas 2: Sinkronisasi otomatis saat login (AuthStateListener) membaca 'users/{uid}'.
/// 3. Prioritas 3 (Pengguna Baru): Deteksi domisili perangkat fisik (Indonesia -> 'id', Asing -> 'en').
class AppLanguageNotifier extends StateNotifier<Locale> {
  static const String _prefKey = 'app_language_code';
  dynamic _authSubscription;

  AppLanguageNotifier() : super(_getInitialFallbackLocale()) {
    _loadAndSyncLocale();

    // [LISTENER LOGIN UNIVERSAL]: Mendeteksi kapan pun ada user login (Seller maupun Bukan Seller)
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null && user.uid.isNotEmpty) {
        _syncOnUserLogin(user.uid);
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  // [ANTI-REGRESI MUTLAK]:
  // Getter dan Setter `.state` publik agar kompatibel 100% dengan kode lama:
  // ref.read(appLanguageProvider.notifier).state = const Locale('id');
  @override
  Locale get state => super.state;

  set state(Locale newLocale) {
    setLocale(newLocale);
  }

  /// Deteksi instan 0 ms berdasarkan sistem perangkat sebelum asynchronous selesai
  static Locale _getInitialFallbackLocale() {
    try {
      final sysLocale = ui.PlatformDispatcher.instance.locale;
      final lang = sysLocale.languageCode.toLowerCase();
      final country = (sysLocale.countryCode ?? '').toUpperCase();
      if (lang == 'id' || country == 'ID') {
        return const Locale('id');
      }
    } catch (_) {}
    return const Locale('en');
  }

  /// Memuat preferensi terakhir pengguna dari SharedPreferences / Firestore
  Future<void> _loadAndSyncLocale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? cachedLang = prefs.getString(_prefKey);

      // 1. PRIORITAS UTAMA: Gunakan pilihan bahasa terakhir yang pernah disimpan pengguna
      if (cachedLang != null && (cachedLang == 'id' || cachedLang == 'en')) {
        final resolved = Locale(cachedLang);
        if (super.state != resolved) {
          super.state = resolved;
        }
        return;
      }

      // 2. PRIORITAS KEDUA: Cek dokumen akun Firestore jika sesi user sudah aktif
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await _syncOnUserLogin(user.uid);
        return;
      }

      // 3. PRIORITAS KETIGA (User Baru Belum Ada Riwayat): Deteksi perangkat fisik
      final sysLocale = ui.PlatformDispatcher.instance.locale;
      final lang = sysLocale.languageCode.toLowerCase();
      final country = (sysLocale.countryCode ?? '').toUpperCase();
      final bool isIndonesia = (lang == 'id' || country == 'ID');

      final Locale initialLocale = isIndonesia ? const Locale('id') : const Locale('en');
      super.state = initialLocale;

      // Kunci ke memori HP agar refresh berikutnya tidak perlu kalkulasi ulang
      await prefs.setString(_prefKey, initialLocale.languageCode);
    } catch (e) {
      debugPrint('[AppLanguageNotifier] Gagal inisialisasi bahasa: $e');
    }
  }

  /// [SINKRONISASI LOGIN]: Membaca bahasa terakhir saat user login (Universal untuk SEMUA Akun)
  Future<void> _syncOnUserLogin(String uid) async {
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();

      if (userDoc.exists) {
        final data = userDoc.data() ?? {};
        final savedPref = data['preferred_language']?.toString().toLowerCase();

        // Jika user pernah memilih bahasa di masa lalu, terapkan seketika
        if (savedPref == 'id' || savedPref == 'en') {
          // [SOLUSI NULL SAFETY DART WEB]: Ekstraksi non-nullable String eksplisit
          final String validLang = savedPref!;
          final resolved = Locale(validLang);
          super.state = resolved;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_prefKey, validLang);
          return;
        }

        // Jika belum ada preferensi, periksa negara profil akun
        final country = data['country']?.toString().toLowerCase() ?? '';
        final bool isId = country.contains('indonesia') || country == 'id';
        final resolved = isId ? const Locale('id') : const Locale('en');

        super.state = resolved;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_prefKey, resolved.languageCode);
        _syncToFirestore(uid, resolved.languageCode);
      }
    } catch (e) {
      debugPrint('[AppLanguageNotifier] Gagal sinkronisasi bahasa saat login: $e');
    }
  }

  /// Mengubah bahasa, menyimpan ke SharedPreferences & menyinkronkan ke Firestore
  Future<void> setLocale(Locale newLocale) async {
    if (super.state == newLocale) return;

    super.state = newLocale;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, newLocale.languageCode);

      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        _syncToFirestore(user.uid, newLocale.languageCode);
      }
    } catch (e) {
      debugPrint('[AppLanguageNotifier] Gagal menyimpan preferensi bahasa: $e');
    }
  }

  /// Helper sinkronisasi preferensi bahasa ke dokumen 'users/{uid}'
  void _syncToFirestore(String uid, String langCode) {
    FirebaseFirestore.instance.collection('users').doc(uid).set({
      'preferred_language': langCode,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)).catchError((e) {
      debugPrint('[AppLanguageNotifier] Gagal sync ke Firestore: $e');
    });
  }
}

/// [appLanguageProvider]
/// Provider resmi bahasa aplikasi (Mendukung ref.watch & ref.read(..notifier).state)
final appLanguageProvider =
    StateNotifierProvider<AppLanguageNotifier, Locale>((ref) {
  return AppLanguageNotifier();
});
//............................................................................//

// No ke-3: CONFIG FIRESTORE (APP CONFIG PROVIDER) //
/// [appConfigProvider]
/// Provider ini adalah 'FutureProvider' yang memuat dokumen
/// 'config/token_settings' dari Firestore.
final appConfigProvider = FutureProvider.autoDispose<AppConfig>((ref) async {
  // [PERBAIKAN KRITIS]: Langsung memanggil instance Firestore bawaan Firebase.
  // Ini menghindari ketergantungan pada firestoreProvider di user_provider.dart.
  final db = FirebaseFirestore.instance;

  // Tentukan path dokumen
  final docRef = db.collection('config').doc('token_settings');

  try {
    // Ambil dokumen
    final doc = await docRef.get();

    if (doc.exists) {
      // SUKSES: Dokumen ada, parse menggunakan model
      return AppConfig.fromFirestore(doc);
    } else {
      // GAGAL (Ringan): Dokumen tidak ditemukan.
      debugPrint("[AppConfigProvider] WARNING: Dokumen 'config/token_settings' tidak ditemukan. Menggunakan nilai fallback.");
      // [MODIFIKASI] Menambahkan parameter minAppVersion & playStoreUrl pada fallback
      return AppConfig(
        costs: Costs.fallback(), 
        packages: const {},
        minAppVersion: '1.0.0',
        playStoreUrl: 'https://play.google.com/store/apps/details?id=com.mslstudio.majiku',
      );
    }
  } catch (e) {
    // GAGAL (Kritis): Error saat mengambil data
    debugPrint("[AppConfigProvider] ERROR: Gagal memuat config: $e. Menggunakan nilai fallback.");
    // [MODIFIKASI] Menambahkan parameter minAppVersion & playStoreUrl pada fallback
    return AppConfig(
      costs: Costs.fallback(), 
      packages: const {},
      minAppVersion: '1.0.0',
      playStoreUrl: 'https://play.google.com/store/apps/details?id=com.mslstudio.majiku',
    );
  }
});
//.......................................................//