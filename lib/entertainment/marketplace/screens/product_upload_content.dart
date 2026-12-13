//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: PRODUCT_UPLOAD_CONTENT.DART                                          //
// LAYAR UPLOAD PRODUK MARKETPLACE (DYNAMIC CATEGORY DISPATCHER & FORM)       //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/config_provider.dart';
import '../models/marketplace_model.dart';
import '../services/firestore_marketplace_service.dart';
import 'forms/form_barang_umum.dart'; // [FORM 1]: Form Produk Barang Umum
import 'forms/form_jasa.dart'; // [FORM 2]: Form Penawaran Layanan Jasa
import 'forms/form_kendaraan.dart'; // [FORM 3]: Form Kendaraan (Mobil, Motor, dll)
import 'forms/form_property.dart'; // [FORM 4]: Form Properti (Rumah, Tanah, Ruko, dll)
import 'marketplace_seller_profile_screen.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP                                           //
class ProductUploadContentScreen extends ConsumerStatefulWidget {
  const ProductUploadContentScreen({super.key});

  @override
  ConsumerState<ProductUploadContentScreen> createState() =>
      _ProductUploadContentScreenState();
}

class _ProductUploadContentScreenState
    extends ConsumerState<ProductUploadContentScreen> {
  final FirestoreMarketplaceService _service = FirestoreMarketplaceService();

  User? _currentUser;
  bool _isLoading = true;
  MarketplaceSellerModel? _sellerProfile;

  // [STATE SAKELAR FORM DINAMIS]: 'KENDARAAN', 'PROPERTI', 'BARANG_UMUM', atau 'JASA'
  String _selectedFormType = 'BARANG_UMUM';
//............................................................................//

//No ke-3....................................................................//
//LIFECYCLE, SELLER PROFILE LOADING & SMART FORM AUTO-DETECT                 //
  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    _loadSellerProfile();
  }

  Future<void> _loadSellerProfile() async {
    final uid = _currentUser?.uid ?? '';
    final email = _currentUser?.email ?? '';

    if (uid.isNotEmpty) {
      final profile = await _service.getSellerProfile(email, userId: uid);
      if (mounted) {
        // [AUTO-DETECT CERDAS FORM TERDEKAT BERDASARKAN NICHE TOKO]:
        String defaultForm = 'BARANG_UMUM';
        if (profile != null) {
          final cat = profile.businessCategory.toLowerCase();
          if (cat.contains('kendaraan') ||
              cat.contains('roda 4') ||
              cat.contains('roda 2') ||
              cat.contains('mobil') ||
              cat.contains('motor')) {
            defaultForm = 'KENDARAAN';
          } else if (cat.contains('properti') ||
              cat.contains('property') ||
              cat.contains('real estate') ||
              cat.contains('tanah') ||
              cat.contains('rumah') ||
              cat.contains('ruko') ||
              cat.contains('villa')) {
            defaultForm = 'PROPERTI';
          } else if (cat.contains('jasa') || cat.contains('service')) {
            defaultForm = 'JASA';
          }
        }

        setState(() {
          _sellerProfile = profile;
          _selectedFormType = defaultForm;
          _isLoading = false;
        });
        return;
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }
//............................................................................//

//No ke-4....................................................................//
//MAIN BUILD, APPBAR, FORM SELECTOR TABS & DYNAMIC FORM DISPATCHER           //
  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    return Scaffold(
      backgroundColor: const Color(0xFF121214),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E24),
        elevation: 0,
        title: Text(
          t('Upload Product Unit', 'Upload Unit Produk'),
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.amberAccent))
          : _sellerProfile == null || !_sellerProfile!.hasConfiguredNiche
              ? _buildNeedNicheSetup(t)
              : SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Banner Identitas Showroom & Kategori Niche
                      _buildNicheBanner(t),
                      const SizedBox(height: 18),

                      // [BILAH SAKELAR 4 PILIHAN FORM]: Kendaraan, Properti, Barang Umum, dan Jasa
                      _buildFormSelectorBar(t),
                      const SizedBox(height: 18),

                      // Pemuatan Formulir Sesuai Pilihan Tombol
                      _buildSelectedFormView(),
                    ],
                  ),
                ),
    );
  }

  Widget _buildNicheBanner(String Function(String, String) t) {
    final storeName = _sellerProfile!.storeName.toUpperCase();
    final catName = _sellerProfile!.businessCategory.toUpperCase();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF261E14),
            Color(0xFF1A1A22),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.amberAccent.withOpacity(0.55), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.amberAccent.withOpacity(0.18),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.amberAccent.withOpacity(0.4), width: 1),
            ),
            child: const Icon(Icons.verified_rounded, color: Colors.amberAccent, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  storeName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Text(
                      t('STORE FOCUS: ', 'FOKUS TOKO: '),
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        catName,
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- [KAPSUL SAKELAR 4 PILIHAN FORMULIR (KENDARAAN, PROPERTI, BARANG UMUM, JASA)] ---
  Widget _buildFormSelectorBar(String Function(String, String) t) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          // 1. Tombol Form Kendaraan
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedFormType = 'KENDARAAN'),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: _selectedFormType == 'KENDARAAN'
                      ? Colors.amberAccent
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.directions_car_rounded,
                      color: _selectedFormType == 'KENDARAAN' ? Colors.black : Colors.white60,
                      size: 15,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        t('Vehicles', 'Kendaraan'),
                        style: TextStyle(
                          color: _selectedFormType == 'KENDARAAN' ? Colors.black : Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 3),

          // 2. Tombol Form Properti
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedFormType = 'PROPERTI'),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: _selectedFormType == 'PROPERTI'
                      ? Colors.amberAccent
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.home_work_rounded,
                      color: _selectedFormType == 'PROPERTI' ? Colors.black : Colors.white60,
                      size: 15,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        t('Property', 'Properti'),
                        style: TextStyle(
                          color: _selectedFormType == 'PROPERTI' ? Colors.black : Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 3),

          // 3. Tombol Form Barang Umum
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedFormType = 'BARANG_UMUM'),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: _selectedFormType == 'BARANG_UMUM'
                      ? Colors.amberAccent
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.inventory_2_rounded,
                      color: _selectedFormType == 'BARANG_UMUM' ? Colors.black : Colors.white60,
                      size: 15,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        t('Goods', 'Barang'),
                        style: TextStyle(
                          color: _selectedFormType == 'BARANG_UMUM' ? Colors.black : Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 3),

          // 4. Tombol Form Jasa
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedFormType = 'JASA'),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: _selectedFormType == 'JASA'
                      ? Colors.amberAccent
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.handyman_rounded,
                      color: _selectedFormType == 'JASA' ? Colors.black : Colors.white60,
                      size: 15,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        t('Services', 'Jasa'),
                        style: TextStyle(
                          color: _selectedFormType == 'JASA' ? Colors.black : Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                        overflow: TextOverflow.ellipsis,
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

  // --- RENDER FORM AKTIF SESUAI PILIHAN ---
  Widget _buildSelectedFormView() {
    if (_selectedFormType == 'KENDARAAN') {
      return FormKendaraan(seller: _sellerProfile!);
    } else if (_selectedFormType == 'PROPERTI') {
      return FormProperty(seller: _sellerProfile!);
    } else if (_selectedFormType == 'JASA') {
      return FormJasa(seller: _sellerProfile!);
    } else {
      return FormBarangUmum(seller: _sellerProfile!);
    }
  }
//............................................................................//

//No ke-5....................................................................//
//HELPER STATE VIEW (PANDUAN PENGUNCIAN NICHE TOKO)                          //
  Widget _buildNeedNicheSetup(String Function(String, String) t) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.amberAccent.withOpacity(0.12),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.amberAccent.withOpacity(0.5), width: 1.5),
              ),
              child: const Icon(Icons.tune_rounded, color: Colors.amberAccent, size: 48),
            ),
            const SizedBox(height: 20),
            Text(
              t('Configure Store Niche First', 'Atur Kategori Bisnis Toko Anda'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t(
                'Before creating product promotions, you must configure and lock your business focus category (e.g. Otomotif > Mobil) in your seller profile.',
                'Sebelum mulai membuat konten promosi produk, Anda wajib menentukan dan mengunci kategori bisnis toko (misal: Otomotif > Mobil) di halaman profil seller.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amberAccent,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
              ),
              icon: const Icon(Icons.lock_person_rounded, size: 20),
              label: Text(
                t('Configure Niche Now', 'Atur Kategori Sekarang'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
              ),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const MarketplaceSellerProfileScreen(),
                  ),
                );
                _loadSellerProfile();
              },
            ),
          ],
        ),
      ),
    );
  }
}
//............................................................................//