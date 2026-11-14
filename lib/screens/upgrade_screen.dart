//.......................................................//
// LIB/SCREENS/UPGRADE_SCREEN.DART                       //
//.......................................................//
// KATEGORI_UX_IMPROVEMENT NO_URUT_13
// Perbaikan Teks Tombol menjadi Hitam Mutlak

// No ke-1: IMPORT & SETUP                               //
//.......................................................//
import 'dart:io'; 
import 'package:flutter/foundation.dart' show kIsWeb; 
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // [BARU]: Mendukung fitur Clipboard / Copy Text
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

import '../models/app_config.dart';
import '../providers/config_provider.dart';
import '../providers/user_provider.dart'; 
import '../services/payment_hybrid_service.dart';
import '../services/firestore_service.dart';
//.......................................................//

// No ke-2: STATEFUL WIDGET & INITIALIZATION             //
//.......................................................//
class UpgradeScreen extends ConsumerStatefulWidget {
  const UpgradeScreen({super.key});

  @override
  ConsumerState<UpgradeScreen> createState() => _UpgradeScreenState();
}

class _UpgradeScreenState extends ConsumerState<UpgradeScreen> {
  bool _isLoading = false;
  bool _priceLoaded = false;
  
  final Map<String, String> paymentOptionsWeb = {
    'M2': 'Mandiri Virtual Account (HP)',
    'I1': 'BNI Virtual Account',
    'BR': 'BRIVA (BRI)',
    'BV': 'BSI Virtual Account',
  };

  bool get _isAndroidNative => !kIsWeb && Platform.isAndroid;

  @override
  void initState() {
    super.initState();
    if (_isAndroidNative) {
      _fetchGooglePrices();
    }
  }

  Future<void> _fetchGooglePrices() async {
    final Set<String> productIds = {
      'basic_monthly',
      'standard_monthly',
      'pro_monthly',
    };

    await PaymentHybridService().fetchProductDetails(productIds);

    if (mounted) {
      setState(() {
        _priceLoaded = true;
      });
    }
  }
//.......................................................//

// No ke-3: LOGIKA PEMBAYARAN & BOTTOM SHEET             //
//.......................................................//
  // --- [HELPER: DIALOG PELACAK ERROR RINCI & TOMBOL COPY] ---
  void _showDetailedErrorDialog({
    required String title,
    required dynamic error,
  }) {
    String errorCode = 'UNKNOWN';
    String errorMessage = error.toString();
    String? errorDetails;

    if (error is FirebaseFunctionsException) {
      errorCode = error.code;
      errorMessage = error.message ?? 'Tidak ada pesan deskripsi dari server.';
      if (error.details != null) {
        errorDetails = error.details.toString();
      }
    }

    final String fullReport = """
=== LAPORAN ERROR PEMBAYARAN MAJIKU ===
Judul: $title
Waktu: ${DateTime.now().toIso8601String()}
Error Code: $errorCode
Pesan Server: $errorMessage
Detail Tambahan: ${errorDetails ?? 'Tidak ada'}
Raw Error: $error
========================================
""";

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.redAccent, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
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
                  errorMessage,
                  style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Code: $errorCode", style: const TextStyle(color: Colors.amberAccent, fontSize: 12, fontFamily: 'monospace')),
                      if (errorDetails != null) ...[
                        const SizedBox(height: 6),
                        Text("Details: $errorDetails", style: const TextStyle(color: Colors.grey, fontSize: 11, fontFamily: 'monospace')),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            ElevatedButton.icon(
              icon: const Icon(Icons.copy, size: 16),
              label: const Text("Salin Log Error"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueGrey.shade800,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: fullReport));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Log error berhasil disalin ke clipboard!'),
                    backgroundColor: Colors.green,
                    duration: Duration(seconds: 2),
                  ),
                );
              },
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text("Tutup", style: TextStyle(color: Colors.grey)),
            ),
          ],
        );
      },
    );
  }

  // --- [LOGIKA BACKEND: WEB (DUITKU BANK VA) - CLOUD RUN GEN 2 DIRECT] ---
  Future<void> _handlePaymentWeb(String packageId, String paymentMethod) async {
    if (_isLoading) return; 

    setState(() => _isLoading = true);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      // Jalur resmi Cloud Run Gen 2 langsung (Bebas dari TLS reset router lama)
      final callable = FirebaseFunctions.instance.httpsCallableFromUrl(
        'https://createduitkutransaction-l2jn5d37pa-et.a.run.app',
      );
      
      final result = await callable.call<Map<String, dynamic>>({
        'packageId': packageId, 
        'paymentMethod': paymentMethod, 
      });

      final paymentUrl = result.data['paymentUrl'] as String?;
      final merchantOrderId = result.data['merchantOrderId'] as String?;

      if (paymentUrl == null) {
        throw Exception("Payment URL tidak diterima dari server.");
      }
      
      if (mounted) Navigator.of(context).pop(); 
      
      final uri = Uri.parse(paymentUrl);

      if (!await launchUrl(
          uri, 
          webOnlyWindowName: '_blank', 
        )) {
        throw Exception('Tidak dapat membuka URL: $paymentUrl');
      }

      // [PELACAKAN TRANSAKSI SENTRAL REAL-TIME]
      if (merchantOrderId != null && mounted) {
        _showWaitingPaymentDialog(merchantOrderId);
      }
      
    } catch (e) {
      if (mounted) {
        if (Navigator.of(context).canPop()) Navigator.of(context).pop();
        _showDetailedErrorDialog(title: 'Kendala Transaksi Duitku', error: e);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- [LOGIKA BACKEND: WEB (NOWPAYMENTS CRYPTO USDT)] ---
  Future<void> _handlePaymentNowPayments(String packageId) async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final merchantOrderId = await PaymentHybridService().payWithNowPayments(
        packageId: packageId,
        quantity: 1,
      );

      if (mounted) Navigator.of(context).pop();

      // [PELACAKAN TRANSAKSI SENTRAL REAL-TIME]
      if (merchantOrderId != null && mounted) {
        _showWaitingPaymentDialog(merchantOrderId);
      }
    } catch (e) {
      if (mounted) {
        if (Navigator.of(context).canPop()) Navigator.of(context).pop();
        _showDetailedErrorDialog(
          title: 'Kendala Transaksi Crypto (NOWPayments)',
          error: e,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- [LOGIKA BACKEND: WEB (PAYPAL REST API V2)] ---
  Future<void> _handlePaymentPayPal(String packageId) async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final merchantOrderId = await PaymentHybridService().payWithPayPal(
        packageId: packageId,
        quantity: 1,
      );

      if (mounted) Navigator.of(context).pop();

      // [PELACAKAN TRANSAKSI SENTRAL REAL-TIME]
      if (merchantOrderId != null && mounted) {
        _showWaitingPaymentDialog(merchantOrderId);
      }
    } catch (e) {
      if (mounted) {
        if (Navigator.of(context).canPop()) Navigator.of(context).pop();
        _showDetailedErrorDialog(
          title: 'Kendala Transaksi PayPal',
          error: e,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Dialog Realtime Pelacakan Koleksi 'transactions' di Firestore
  void _showWaitingPaymentDialog(String orderId) {
    final currentLocale = ref.read(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) {
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirestoreService().streamTransactionStatus(orderId),
          builder: (context, snapshot) {
            final data = snapshot.data?.data();
            final status = data?['status'] as String? ?? 'PENDING';

            // 1. Status SUKSES
            if (status == 'SUCCESS') {
              return AlertDialog(
                backgroundColor: const Color(0xFF1E1E1E),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    const Icon(Icons.check_circle_outline, color: Colors.greenAccent, size: 64),
                    const SizedBox(height: 16),
                    Text(
                      t('Payment Successful!', 'Pembayaran Berhasil!'),
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      t('Your account tier and tokens have been updated.', 'Tier akun dan token Anda telah berhasil diperbarui.'),
                      style: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.greenAccent,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      child: Text(t('Done', 'Selesai'), style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              );
            }

            // 2. Status GAGAL
            if (status == 'FAILED') {
              return AlertDialog(
                backgroundColor: const Color(0xFF1E1E1E),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    const Icon(Icons.error_outline, color: Colors.redAccent, size: 64),
                    const SizedBox(height: 16),
                    Text(
                      t('Payment Failed or Cancelled', 'Pembayaran Gagal / Dibatalkan'),
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      child: Text(t('Close', 'Tutup')),
                    ),
                  ],
                ),
              );
            }

            // 3. Status PENDING (Menunggu Pelunasan)
            return AlertDialog(
              backgroundColor: const Color(0xFF1E1E1E),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  const CircularProgressIndicator(color: Colors.blueAccent),
                  const SizedBox(height: 20),
                  Text(
                    t('Waiting for Payment...', 'Menunggu Pembayaran...'),
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t('Please complete the payment in the opened browser window.', 'Silakan selesaikan pembayaran di jendela browser yang terbuka.'),
                    style: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Order ID: $orderId',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  TextButton(
                    onPressed: () => Navigator.of(dialogCtx).pop(),
                    child: Text(t('Close Window', 'Tutup Jendela Ini'), style: TextStyle(color: Colors.grey.shade400)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- [LOGIKA BACKEND: ANDROID (GOOGLE PLAY) - 100% UTUH & TERLINDUNGI] ---
  Future<void> _handlePaymentAndroid(String packageId) async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      await PaymentHybridService().payWithGooglePlay(productId: packageId);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Menghubungkan ke Google Play Store...'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        _showDetailedErrorDialog(title: 'Kendala Google Play Billing', error: e);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- [UI BOTTOM SHEET GATEWAY SELECTOR (DUITKU, NOWPAYMENTS & PAYPAL)] ---
  Future<void> _showPaymentGatewaySelectorWeb(String packageId, String packageTitle, bool isIndo) async {
    String t(String en, String id) => isIndo ? id : en;

    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext bContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Text(
                    '${t("Select Payment Gateway", "Pilih Jalur Pembayaran")} ($packageTitle)',
                    style: Theme.of(bContext).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Text(
                    t("Choose your preferred payment method type.", "Pilih jenis metode pembayaran yang Anda inginkan."),
                    style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 16),
                Divider(height: 1, thickness: 1, color: Colors.grey.shade800),
                const SizedBox(height: 8),

                // Opsi 1: Bank Transfer / Virtual Account (Duitku)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blueAccent.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.account_balance, color: Colors.blueAccent),
                  ),
                  title: Text(
                    t("Bank Virtual Account (IDR)", "Duitku (Transfer Bank / VA)"),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  subtitle: Text(
                    "Mandiri, BNI, BRI, BSI",
                    style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white38, size: 16),
                  onTap: () {
                    Navigator.of(bContext).pop();
                    _showPaymentMethodsWeb(packageId, packageTitle, isIndo);
                  },
                ),

                const SizedBox(height: 6),

                // Opsi 2: Crypto (NOWPayments USDT)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.tealAccent.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.currency_bitcoin, color: Colors.tealAccent),
                  ),
                  title: Text(
                    t("Crypto Currency (USDT)", "Nowpayment (Crypto USDT)"),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  subtitle: Text(
                    "USDT Instant Crypto Payment",
                    style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white38, size: 16),
                  onTap: () {
                    Navigator.of(bContext).pop();
                    _handlePaymentNowPayments(packageId);
                  },
                ),

                const SizedBox(height: 6),

                // Opsi 3: PayPal (Credit / Debit Cards USD)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blueAccent.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.payment, color: Colors.blueAccent),
                  ),
                  title: Text(
                    t("PayPal & Credit Cards (USD)", "PayPal & Kartu Internasional (USD)"),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  subtitle: Text(
                    t("PayPal, Visa, Mastercard", "PayPal, Visa, Mastercard"),
                    style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white38, size: 16),
                  onTap: () {
                    Navigator.of(bContext).pop();
                    _handlePaymentPayPal(packageId);
                  },
                ),

                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  // Sub-menu Daftar Bank Duitku
  Future<void> _showPaymentMethodsWeb(String packageId, String packageTitle, bool isIndo) async {
    String t(String en, String id) => isIndo ? id : en;

    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      isScrollControlled: true,
      builder: (BuildContext bContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20.0, 24.0, 20.0, 8.0),
                child: Text(
                  '${t("Select Bank", "Pilih Bank")} ($packageTitle)', 
                  style: Theme.of(bContext).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20.0, 0, 20.0, 16.0),
                child: Text(
                  t("Please select your preferred Virtual Account bank.", "Silakan pilih Bank Virtual Account yang Anda inginkan."),
                  style: TextStyle(color: Colors.grey.shade400),
                ),
              ),
              Divider(height: 1, thickness: 1, color: Colors.grey.shade800),

              Expanded(
                child: ListView.builder(
                  itemCount: paymentOptionsWeb.length,
                  itemBuilder: (context, index) {
                    final key = paymentOptionsWeb.keys.elementAt(index);
                    final value = paymentOptionsWeb[key]!;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.blueAccent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.payment_outlined, color: Colors.blueAccent),
                      ),
                      title: Text(value, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w500)),
                      onTap: () {
                        Navigator.of(bContext).pop(); 
                        _handlePaymentWeb(packageId, key); 
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }
//.......................................................//

// No ke-4: HELPER & KARTU UI MODERN                     //
//.......................................................//
  String _getDisplayPrice({
    required String packageId, 
    required int dbAmount, 
    required bool isIndo,
    required double usdRate,
  }) {
    if (_isAndroidNative) {
      final googlePrice = PaymentHybridService().getPriceFromCache(packageId);
      if (googlePrice != null) return googlePrice;
      return isIndo ? "Memuat..." : "Loading...";
    }

    if (isIndo) {
      return NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(dbAmount);
    } else {
      final safeUsdRate = usdRate > 0 ? usdRate : 15500.0;
      double amountInUsd = dbAmount / safeUsdRate;
      return NumberFormat.currency(locale: 'en_US', symbol: '\$', decimalDigits: 2).format(amountInUsd);
    }
  }

  Widget _buildFeatureRow(BuildContext context, {required IconData icon, required String text, required Color accentColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: accentColor),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernPlanCard(
    BuildContext context, {
    required String packageId, 
    required String title,
    required String subtitle,
    required int dbAmount, 
    required String initialTokens,
    required String topUpPrice,
    required IconData icon,
    required Color primaryColor,
    required Color secondaryColor,
    required Gradient backgroundGradient,
    required bool isIndo, 
    required double usdRate,
    String? badgeText,
  }) {
    String t(String en, String id) => isIndo ? id : en;
    
    final displayPrice = _getDisplayPrice(
      packageId: packageId, 
      dbAmount: dbAmount, 
      isIndo: isIndo,
      usdRate: usdRate,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24.0),
        gradient: backgroundGradient,
        border: Border.all(
          color: primaryColor.withOpacity(badgeText != null ? 0.6 : 0.2), 
          width: badgeText != null ? 2.0 : 1.0
        ),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withOpacity(badgeText != null ? 0.2 : 0.05),
            blurRadius: badgeText != null ? 20 : 10,
            spreadRadius: badgeText != null ? 2 : 0,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(28.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(icon, size: 32, color: primaryColor),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: primaryColor,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade400,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                
                Text(
                  displayPrice,
                  style: TextStyle(
                    fontSize: displayPrice.length > 15 ? 28 : (isIndo ? 34 : 38), 
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
                
                const SizedBox(height: 24),
                Divider(height: 1, thickness: 1, color: Colors.white.withOpacity(0.1)),
                const SizedBox(height: 24),
                
                _buildFeatureRow(
                  context,
                  icon: Icons.auto_awesome,
                  text: '${t("Initial Tokens", "Token Awal")}: $initialTokens',
                  accentColor: primaryColor,
                ),
                _buildFeatureRow(
                  context,
                  icon: Icons.shopping_bag_outlined,
                  text: '${t("Top-Up Price", "Harga Top-Up")}: $topUpPrice / 10.000 TM',
                  accentColor: primaryColor,
                ),
                const SizedBox(height: 32),
                
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor, 
                      foregroundColor: Colors.black, // Tetap hitam mutlak
                      elevation: badgeText != null ? 8 : 2,
                      shadowColor: primaryColor.withOpacity(0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16.0),
                      ),
                    ),
                    onPressed: _isLoading 
                        ? null 
                        : () {
                            if (_isAndroidNative) {
                              _handlePaymentAndroid(packageId);
                            } else {
                              // Mengarahkan ke Gateway Selector (Duitku vs NOWPayments)
                              _showPaymentGatewaySelectorWeb(packageId, title, isIndo); 
                            }
                          },
                    child: _isLoading
                        ? const SizedBox( 
                            height: 24, width: 24,
                            child: CircularProgressIndicator(color: Colors.black, strokeWidth: 3),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _isAndroidNative ? Icons.shop : Icons.verified_rounded, 
                                size: 20, 
                                color: Colors.black 
                              ),
                              const SizedBox(width: 10),
                              Text( 
                                _isAndroidNative 
                                   ? t("Upgrade via Play Store", "Upgrade via Play Store")
                                   : '${t("Choose", "Pilih")} $title',
                                style: const TextStyle(
                                  fontSize: 16, 
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
          
          if (badgeText != null)
            Positioned(
              top: 0,
              right: 24,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(12),
                    bottomRight: Radius.circular(12),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withOpacity(0.4),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    color: title == 'Professional' ? Colors.black87 : Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
//.......................................................//

// No ke-5: MAIN BUILDER                                 //
//.......................................................//
  @override
  Widget build(BuildContext context) {
    final appConfigAsync = ref.watch(appConfigProvider);
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';

    String t(String en, String id) => isIndo ? id : en;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A), 
      appBar: AppBar(
        title: Text(t("Membership", "Upgrade"), style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
      body: appConfigAsync.when(
        data: (config) {
          final numberFormat = NumberFormat.decimalPattern(isIndo ? 'id_ID' : 'en_US');
          final double liveUsdRate = config.usdRate > 0 ? config.usdRate : 15500.0;

          final basic = config.getPackage('basic_monthly');
          final standard = config.getPackage('standard_monthly');
          final pro = config.getPackage('pro_monthly');
          
          final topupBasic = config.getPackage('topup_basic');
          final topupStandard = config.getPackage('topup_standard');
          final topupPro = config.getPackage('topup_pro');

          // PERBAIKAN: Fallback amount disesuaikan mutlak dengan Firestore terbaru
          int basicAmount = basic?.amount ?? 55000;
          int stdAmount = standard?.amount ?? 194000;
          int proAmount = pro?.amount ?? 475000;

          int basicTopup = topupBasic?.amount ?? 95000;
          int stdTopup = topupStandard?.amount ?? 93000;
          int proTopup = topupPro?.amount ?? 90000;

          String fmt(int val) {
             if(isIndo) return NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(val);
             return NumberFormat.currency(locale: 'en_US', symbol: '\$', decimalDigits: 2).format(val / liveUsdRate);
          }

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                
                Padding(
                  padding: const EdgeInsets.only(bottom: 32.0, top: 8.0),
                  child: Column(
                    children: [
                      Text(
                        t("Unlock Full Potential", "Buka Potensi Maksimal"),
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.5),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        t("Choose the best plan that fits your creative needs.", "Pilih paket terbaik yang sesuai dengan kebutuhan kreatif Anda."),
                        style: TextStyle(fontSize: 14, color: Colors.grey.shade400, height: 1.5),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),

                if (_isAndroidNative)
                  Container(
                    margin: const EdgeInsets.only(bottom: 24),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.gpp_good_rounded, color: Colors.grey.shade400, size: 24),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            t("Secure payment via Google Play Store.", "Pembayaran aman melalui Google Play Store."),
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                          ),
                        ),
                      ],
                    ),
                  ),

                _buildModernPlanCard(
                  context,
                  packageId: 'basic_monthly',
                  title: 'Basic',
                  subtitle: t('Essential features for beginners', 'Fitur esensial untuk pemula'),
                  dbAmount: basicAmount, 
                  // PERBAIKAN: Fallback tokens disesuaikan
                  initialTokens: '${numberFormat.format(basic?.tokens ?? 5000)} TM',
                  topUpPrice: fmt(basicTopup), 
                  icon: Icons.rocket_launch_outlined,
                  primaryColor: const Color(0xFFB0BEC5), 
                  secondaryColor: const Color(0xFF78909C),
                  backgroundGradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF1E1E1E), 
                      Color(0xFF121212), 
                    ],
                  ),
                  isIndo: isIndo,
                  usdRate: liveUsdRate,
                ),

                _buildModernPlanCard(
                  context,
                  packageId: 'standard_monthly',
                  title: 'Standard',
                  subtitle: t('Perfect balance for active creators', 'Keseimbangan sempurna kreator aktif'),
                  dbAmount: stdAmount, 
                  // PERBAIKAN: Fallback tokens disesuaikan
                  initialTokens: '${numberFormat.format(standard?.tokens ?? 20000)} TM',
                  topUpPrice: fmt(stdTopup),
                  icon: Icons.bolt_rounded,
                  primaryColor: const Color(0xFF00E5FF), 
                  secondaryColor: const Color(0xFF0083B0), 
                  badgeText: t('MOST POPULAR', 'PALING DIMINATI'),
                  backgroundGradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF00333A), 
                      Color(0xFF0A0A0A), 
                    ],
                  ),
                  isIndo: isIndo,
                  usdRate: liveUsdRate,
                ),

                _buildModernPlanCard(
                  context,
                  packageId: 'pro_monthly',
                  title: 'Professional',
                  subtitle: t('Ultimate power for professionals', 'Kekuatan penuh untuk profesional'),
                  dbAmount: proAmount, 
                  // PERBAIKAN: Fallback tokens disesuaikan
                  initialTokens: '${numberFormat.format(pro?.tokens ?? 50000)} TM',
                  topUpPrice: fmt(proTopup),
                  icon: Icons.diamond_outlined,
                  primaryColor: const Color(0xFFFFD700), 
                  secondaryColor: const Color(0xFFFFA000), 
                  badgeText: t('BEST VALUE', 'PILIHAN SULTAN'),
                  backgroundGradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF2A0845), 
                      Color(0xFF0F0518), 
                    ],
                  ),
                  isIndo: isIndo,
                  usdRate: liveUsdRate,
                ),
                
                const SizedBox(height: 24),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        
        error: (err, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              t(
                'Failed to load pricing data.\nError: ${err.toString()}',
                'Gagal memuat data harga.\nError: ${err.toString()}',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.red.shade700),
            ),
          ),
        ),
      ),
    );
  }
}
//.......................................................//