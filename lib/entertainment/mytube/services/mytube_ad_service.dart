//============================================================================//
// DIREKTORI: lib/entertainment/mytube/services/                             //
// FILE: MYTUBE_AD_SERVICE.DART                                              //
// ORKESTRATOR IKLAN MYTUBE (NATURAL BREAK 1 MENIT AWAL & 7 MENIT BERKALA)   //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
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

  // Syarat pelengkap kompatibilitas (dipertahankan agar anti-regresi)
  bool _hasPlayedAtLeastOneVideo = false;

  // Mutex flag untuk mencegah penayangan ganda serentak
  bool _isAdShowing = false;

  /// Memulai preload iklan interstitial di latar belakang
  void startSessionTimerIfNeeded() {
    if (!kIsWeb) {
      AdService().loadInterstitial();
    }
    if (_nextAdEligibleTime == null) {
      _nextAdEligibleTime = DateTime.now().add(const Duration(minutes: 7));
    }
  }

  /// Menandai video terputar (dipertahankan agar kompatibel 100% dengan feed)
  void recordVideoPlayed() {
    _hasPlayedAtLeastOneVideo = true;
  }

  /// [SKENARIO BARU 1: IKLAN PEMBUKA AWAL SEBELUM MASUK MYTUBE]
  /// Muncul begitu pengguna menekan tombol MyTube dari Dashboard, lalu lanjut ke Beranda
  void showInitialOpeningAd({required VoidCallback onProceed}) {
    if (kIsWeb || _isAdShowing) {
      onProceed();
      return;
    }

    // Jika iklan interstitial sudah ready, langsung tayangkan diawal
    if (AdService().isAdReady) {
      _isAdShowing = true;
      debugPrint('[MYTUBE AD] Menayangkan iklan pembuka awal MyTube...');

      // Pelacakan konversi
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

            if (!kIsWeb) {
              AdService().loadInterstitial();
            }
            proceedSafely();
          },
        );
      } catch (e) {
        debugPrint('[MYTUBE AD ERROR] Kendala penayangan iklan pembuka: $e');
        _isAdShowing = false;
        _nextAdEligibleTime = DateTime.now().add(const Duration(minutes: 2));
        if (!kIsWeb) {
          AdService().loadInterstitial();
        }
        proceedSafely();
      }
    } else {
      // Jika iklan belum ready di detik pertama, langsung arahkan ke Home & siapkan siklus 7 menit
      _nextAdEligibleTime = DateTime.now().add(const Duration(minutes: 7));
      if (!kIsWeb) {
        AdService().loadInterstitial();
      }
      onProceed();
    }
  }

  /// [SKENARIO BARU 2: EVALUASI KELAYAKAN IKLAN 7 MENIT SEKALI]
  bool get isAdEligible {
    if (kIsWeb) return false;
    if (_isAdShowing) return false;
    if (_nextAdEligibleTime == null) return false;

    final now = DateTime.now();
    final bool isTimePassed = now.isAfter(_nextAdEligibleTime!);

    // Preload otomatis jika waktu sudah tiba namun aset iklan belum siap
    if (isTimePassed && !AdService().isAdReady) {
      AdService().loadInterstitial();
      return false;
    }

    return isTimePassed && AdService().isAdReady;
  }

  /// [EKSEKUTOR IKLAN BERKALA 7 MENIT]:
  /// Muncul pada pergantian scroll video di Feed atau saat memilih video di Home
  void showAdIfEligible({
    VoidCallback? onBeforeAd,
    required VoidCallback onActionProceed,
  }) {
    if (isAdEligible) {
      _isAdShowing = true;
      debugPrint('[MYTUBE AD] Menayangkan iklan berkala 7 menit...');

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

            if (!kIsWeb) {
              AdService().loadInterstitial();
            }

            proceedSafely();
          },
        );
      } catch (e) {
        debugPrint('[MYTUBE AD ERROR] Kendala penayangan iklan AdMob: $e');
        _isAdShowing = false;
        _nextAdEligibleTime = DateTime.now().add(const Duration(minutes: 2));
        if (!kIsWeb) {
          AdService().loadInterstitial();
        }
        proceedSafely();
      }
    } else {
      // Jika belum mencapai 7 menit, langsung lanjutkan aksi pengguna
      onActionProceed();
    }
  }
}
//............................................................................//