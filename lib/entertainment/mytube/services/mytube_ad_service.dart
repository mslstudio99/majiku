//============================================================================//
// DIREKTORI: lib/entertainment/mytube/services/                             //
// FILE: MYTUBE_AD_SERVICE.DART                                              //
// ORKESTRATOR IKLAN MYTUBE (NATURAL BREAK 1 MENIT AWAL & 7 MENIT BERKALA)   //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../../services/ad_service.dart';
import '../../../services/firestore_service.dart';
//............................................................................//

//No ke-2....................................................................//
//SINGLETON CLASS DECLARATION & AD TIMING LOGIC                              //
class MytubeAdService {
  MytubeAdService._privateConstructor();
  static final MytubeAdService instance = MytubeAdService._privateConstructor();

  // Waktu tayang berikutnya (dikunci 7 menit berkala setelah setiap iklan ditutup)
  DateTime? _nextAdEligibleTime;

  // Syarat pelengkap kompatibilitas (dipertahankan 100% agar anti-regresi)
  bool _hasPlayedAtLeastOneVideo = false;

  // Mutex flag untuk mencegah penayangan ganda serentak
  bool _isAdShowing = false;

  /// Preload iklan interstitial AdMob sedini mungkin di latar belakang
  void preloadAd() {
    if (!kIsWeb) {
      AdService().loadInterstitial();
    }
  }

  /// Memastikan preload iklan berjalan di latar belakang saat sesi MyTube aktif
  void startSessionTimerIfNeeded() {
    preloadAd();
  }

  /// Menandai video terputar (dipertahankan 100% kompatibel dengan feed)
  void recordVideoPlayed() {
    _hasPlayedAtLeastOneVideo = true;
  }

  /// [SKENARIO POLA 1: IKLAN PEMBUKA AWAL & COOLDOWN 7 MENIT ENTRY]
  /// Muncul saat pengguna menekan tombol MyTube dari Dashboard.
  /// - Jika pengguna baru keluar dan kembali dalam < 7 menit: Langsung masuk tanpa iklan.
  /// - Jika >= 7 menit (atau pertama kali buka): Tayangkan iklan pembuka.
  /// - Jika saat diklik iklan belum selesai download: Smart Await maks 2.5 detik.
  Future<void> showInitialOpeningAd({
    BuildContext? context,
    required VoidCallback onProceed,
  }) async {
    if (kIsWeb || _isAdShowing) {
      onProceed();
      return;
    }

    final now = DateTime.now();

    // 1. CEK COOLDOWN 7 MENIT (POLA 1):
    // Jika belum melewati 7 menit sejak iklan terakhir ditutup, langsung izinkan masuk
    if (_nextAdEligibleTime != null && now.isBefore(_nextAdEligibleTime!)) {
      debugPrint('[MYTUBE AD] Masih dalam batas jeda 7 menit. Langsung masuk MyTube tanpa iklan pembuka.');
      onProceed();
      return;
    }

    // 2. JIKA IKLAN SUDAH READY DI MEMORI: Langsung tayangkan seketika
    if (AdService().isAdReady) {
      _displayOpeningInterstitial(onProceed: onProceed);
      return;
    }

    // 3. JIKA BELUM READY: Berikan toleransi tunggu cerdas (Smart Await) maks 2.5 detik
    debugPrint('[MYTUBE AD] Iklan pembuka belum siap di memori. Memulai smart-loading toleransi maks 2.5 detik...');
    preloadAd();

    bool dialogShown = false;
    if (context != null && context.mounted) {
      dialogShown = true;
      showDialog(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black54,
        builder: (ctx) => const PopScope(
          canPop: false,
          child: Center(
            child: SizedBox(
              width: 42,
              height: 42,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.amberAccent),
              ),
            ),
          ),
        ),
      );
    }

    // Polling per 250ms hingga maksimal 2.5 detik (10 kali periksa)
    int waitAttempts = 0;
    while (!AdService().isAdReady && waitAttempts < 10) {
      await Future.delayed(const Duration(milliseconds: 250));
      waitAttempts++;
    }

    // Tutup dialog transisi jika tadi ditampilkan
    if (dialogShown && context != null && context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }

    // Cek kembali ketersediaan iklan setelah toleransi tunggu
    if (AdService().isAdReady) {
      _displayOpeningInterstitial(onProceed: onProceed);
    } else {
      // Jika AdMob belum siap (timeout sinyal/no fill), loloskan pengguna secara aman tanpa macet
      debugPrint('[MYTUBE AD] Timeout muat iklan pembuka terlewati. Lanjut ke MyTube & set interval 7 menit.');
      _nextAdEligibleTime = DateTime.now().add(const Duration(minutes: 7));
      preloadAd();
      onProceed();
    }
  }

  /// Helper Internal: Penayangan Iklan Pembuka Interstitial
  void _displayOpeningInterstitial({required VoidCallback onProceed}) {
    _isAdShowing = true;
    debugPrint('[MYTUBE AD] Menayangkan iklan pembuka awal MyTube...');

    FirestoreService().logFeatureActivity(
      featureKey: 'mytube',
      subFeatureKey: 'feed',
      eventType: 'conversion',
    );

    bool hasProceeded = false;
    void proceedSafely() {
      if (!hasProceeded) {
        hasProceeded = true;
        onProceed();
      }
    }

    try {
      AdService().showInterstitial(
        onAdClicked: () {
          debugPrint('[MYTUBE AD] Iklan pembuka diklik oleh pengguna.');
        },
        onAdDismissed: () {
          _isAdShowing = false;
          // Kunci interval berikutnya tepat 7 menit setelah iklan pembuka ditutup
          _nextAdEligibleTime = DateTime.now().add(const Duration(minutes: 7));
          debugPrint('[MYTUBE AD] Iklan pembuka ditutup. Iklan berikutnya eligible setelah 7 menit.');

          preloadAd();
          proceedSafely();
        },
      );
    } catch (e) {
      debugPrint('[MYTUBE AD ERROR] Kendala penayangan iklan pembuka: $e');
      _isAdShowing = false;
      _nextAdEligibleTime = DateTime.now().add(const Duration(minutes: 7));
      preloadAd();
      proceedSafely();
    }
  }

  /// [SKENARIO POLA 1: EVALUASI KELAYAKAN IKLAN BERKALA 7 MENIT]
  bool get isAdEligible {
    if (kIsWeb) return false;
    if (_isAdShowing) return false;
    if (_nextAdEligibleTime == null) return false;

    final now = DateTime.now();
    final bool isTimePassed = now.isAfter(_nextAdEligibleTime!);

    // Preload otomatis jika waktu sudah tiba namun aset iklan belum siap
    if (isTimePassed && !AdService().isAdReady) {
      preloadAd();
      return false;
    }

    return isTimePassed && AdService().isAdReady;
  }

  /// [EKSEKUTOR IKLAN BERKALA 7 MENIT - NATURAL BREAK]:
  /// Muncul pada pergantian scroll video di Feed atau saat memilih video di Home
  void showAdIfEligible({
    VoidCallback? onBeforeAd,
    required VoidCallback onActionProceed,
  }) {
    if (isAdEligible) {
      _isAdShowing = true;
      debugPrint('[MYTUBE AD] Menayangkan iklan berkala 7 menit (Natural Break)...');

      // Matikan suara & pause video lama sebelum iklan muncul
      onBeforeAd?.call();

      FirestoreService().logFeatureActivity(
        featureKey: 'mytube',
        subFeatureKey: 'feed',
        eventType: 'conversion',
      );

      bool hasProceeded = false;
      void proceedSafely() {
        if (!hasProceeded) {
          hasProceeded = true;
          onActionProceed();
        }
      }

      try {
        AdService().showInterstitial(
          onAdClicked: () {
            debugPrint('[MYTUBE AD] Iklan berkala diklik oleh pengguna.');
          },
          onAdDismissed: () {
            _isAdShowing = false;
            // Kunci interval berikutnya tepat 7 menit setelah iklan ditutup
            _nextAdEligibleTime = DateTime.now().add(const Duration(minutes: 7));
            debugPrint('[MYTUBE AD] Iklan berkala ditutup. Iklan berikutnya eligible setelah 7 menit.');

            preloadAd();
            proceedSafely();
          },
        );
      } catch (e) {
        debugPrint('[MYTUBE AD ERROR] Kendala penayangan iklan AdMob: $e');
        _isAdShowing = false;
        _nextAdEligibleTime = DateTime.now().add(const Duration(minutes: 7));
        preloadAd();
        proceedSafely();
      }
    } else {
      // Jika belum mencapai 7 menit, langsung lanjutkan aksi pengguna
      onActionProceed();
    }
  }
}
//............................................................................//