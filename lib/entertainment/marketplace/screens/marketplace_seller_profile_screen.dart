//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: MARKETPLACE_SELLER_PROFILE_SCREEN.DART                               //
// PROFIL SELLER FLEKSIBEL (KATEGORI DINAMIS, NEGARA EDITABLE & SMART BILINGUAL//
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/config_provider.dart';
import '../../../providers/user_provider.dart';
import '../models/marketplace_model.dart';
import '../services/firestore_marketplace_service.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP                                           //
class MarketplaceSellerProfileScreen extends ConsumerStatefulWidget {
  const MarketplaceSellerProfileScreen({super.key});

  @override
  ConsumerState<MarketplaceSellerProfileScreen> createState() =>
      _MarketplaceSellerProfileScreenState();
}

class _MarketplaceSellerProfileScreenState
    extends ConsumerState<MarketplaceSellerProfileScreen> {
  final FirestoreMarketplaceService _service = FirestoreMarketplaceService();
  final _formKey = GlobalKey<FormState>();

  // Controllers Data Profil Bisnis
  final TextEditingController _storeNameController = TextEditingController();
  final TextEditingController _provinceController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _districtController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _mapsController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _countryController = TextEditingController();

  // State Kategori Terpilih (Dinamis & Bebas Diubah Kapan Saja)
  String? _selectedCategory;

  MarketplaceSellerModel? _sellerProfile;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  @override
  void dispose() {
    _storeNameController.dispose();
    _provinceController.dispose();
    _cityController.dispose();
    _districtController.dispose();
    _addressController.dispose();
    _mapsController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _countryController.dispose();
    super.dispose();
  }
//............................................................................//

//No ke-3....................................................................//
//LIFECYCLE, DATA FETCHING, SMART LANGUAGE DETECTION & SAVING LOGIC          //
  Future<void> _loadProfileData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    // 1. Email Otomatis dari Akun Pengguna
    _emailController.text = user.email ?? '';

    // 2. Negara dari Pelacakan Perangkat (Dapat Diedit Pengguna)
    final userCountry = ref.read(firestoreUserProvider).value?.country;
    final detectedCountry = (userCountry != null && userCountry.trim().isNotEmpty)
        ? userCountry.trim()
        : 'Indonesia 🇮🇩';
    _countryController.text = detectedCountry;

    // 3. [PENGATURAN BAHASA PINTAR]: Deteksi cerdas domisili awal
    _applySmartLanguageDefault(detectedCountry);

    // 4. Muat Data Profil Toko yang Sudah Tersimpan di Firestore
    final profile = await _service.getSellerProfile(user.email ?? '', userId: user.uid);
    if (mounted) {
      setState(() {
        _sellerProfile = profile;
        if (profile != null) {
          _storeNameController.text = profile.storeName;
          _provinceController.text = profile.province;
          _cityController.text = profile.city;
          _districtController.text = profile.district;
          _addressController.text = profile.address;
          _mapsController.text = profile.googleMapsUrl;
          _phoneController.text = profile.phoneNumber;
          if (profile.country.isNotEmpty) {
            _countryController.text = profile.country;
          }
          if (profile.businessCategory.isNotEmpty &&
              MarketplaceCategoryRegistry.isValidCategory(profile.businessCategory)) {
            _selectedCategory = profile.businessCategory;
          }
        } else {
          _storeNameController.text = user.displayName ?? '';
          _phoneController.text = user.phoneNumber ?? '';
        }
        _isLoading = false;
      });
    }
  }

  /// Logika Deteksi Bahasa Pintar Berbasis Negara
  void _applySmartLanguageDefault(String countryText) {
    final lowerCountry = countryText.toLowerCase();
    final bool isIndonesia = lowerCountry.contains('indonesia') || lowerCountry.contains('id');

    // Terapkan default bahasa cerdas jika pengguna belum menyetel preferensi khusus
    final currentLocale = ref.read(appLanguageProvider);
    if (isIndonesia && currentLocale.languageCode != 'id') {
      ref.read(appLanguageProvider.notifier).state = const Locale('id');
    } else if (!isIndonesia && currentLocale.languageCode != 'en') {
      ref.read(appLanguageProvider.notifier).state = const Locale('en');
    }
  }

  String _sanitizePhoneNumber(String raw) {
    String clean = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.startsWith('0')) {
      clean = '62${clean.substring(1)}';
    } else if (clean.startsWith('8')) {
      clean = '62$clean';
    }
    return clean;
  }

  Future<void> _executeSaveProfile(String Function(String, String) t) async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCategory == null || _selectedCategory!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('Please select your business category!', 'Silakan pilih salah satu Kategori Bisnis Anda!')),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() => _isSaving = true);

    final cleanPhone = _sanitizePhoneNumber(_phoneController.text.trim());

    final success = await _service.lockSellerNiche(
      uid: user.uid,
      storeName: _storeNameController.text.trim(),
      businessCategory: _selectedCategory!,
      country: _countryController.text.trim(),
      province: _provinceController.text.trim(),
      city: _cityController.text.trim(),
      district: _districtController.text.trim(),
      address: _addressController.text.trim(),
      googleMapsUrl: _mapsController.text.trim(),
      phoneNumber: cleanPhone,
      email: _emailController.text.trim(),
      avatarUrl: user.photoURL,
    );

    if (mounted) {
      setState(() => _isSaving = false);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(t('Seller Business Profile saved successfully!', 'Profil Bisnis Seller berhasil disimpan!')),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
        _loadProfileData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t('Failed to save business profile. Try again.', 'Gagal menyimpan profil bisnis. Coba lagi.')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }
//............................................................................//

//No ke-4....................................................................//
//MAIN BUILD, APPBAR, STORE CARD & FORMULIR LENGKAP                          //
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
        title: Text(
          t('Seller Profile & Business Niche', 'Profil Bisnis Seller'),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16.5,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.amberAccent))
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Kartu Identitas Toko
                    _buildStoreHeaderCard(t),
                    const SizedBox(height: 22),

                    // Pengaturan Bahasa Aplikasi (Bilingual Cerdas Dua Arah)
                    _buildLanguageSelectorCard(t, isIndo),
                    const SizedBox(height: 22),

                    // Formulir Lengkap Profil Bisnis
                    _buildSectionTitle(t('Business Information', 'Informasi Profil Bisnis')),
                    const SizedBox(height: 14),

                    // 1. Nama Bisnis
                    _buildTextField(
                      controller: _storeNameController,
                      label: t('Business Name', 'Nama Bisnis / Showroom'),
                      hint: t('e.g. Berkah Auto Gallery / Prime Property', 'Contoh: Berkah Auto Gallery / Properti Sejahtera'),
                      icon: Icons.storefront_rounded,
                      validator: (v) => (v == null || v.trim().isEmpty) ? t('Business name required', 'Nama bisnis wajib diisi') : null,
                    ),
                    const SizedBox(height: 14),

                    // 2. Kategori Bisnis (17 Kategori Tunggal - Bebas Diubah Kapan Saja)
                    _buildCategoryDropdown(t),
                    const SizedBox(height: 14),

                    // 3. Negara (Otomatis dari Perangkat, Namun Tetap Dapat Diedit Manual)
                    _buildTextField(
                      controller: _countryController,
                      label: t('Country (Editable)', 'Negara (Dapat Disesuaikan)'),
                      hint: 'Indonesia 🇮🇩',
                      icon: Icons.public_rounded,
                      readOnly: false, // Bebas diedit jika keliru
                      validator: (v) => (v == null || v.trim().isEmpty) ? t('Country required', 'Negara wajib diisi') : null,
                    ),
                    const SizedBox(height: 14),

                    // 4. Provinsi
                    _buildTextField(
                      controller: _provinceController,
                      label: t('Province', 'Provinsi'),
                      hint: t('e.g. East Java / DKI Jakarta', 'Contoh: Jawa Timur / DKI Jakarta'),
                      icon: Icons.map_rounded,
                      validator: (v) => (v == null || v.trim().isEmpty) ? t('Province required', 'Provinsi wajib diisi') : null,
                    ),
                    const SizedBox(height: 14),

                    // 5. Kota
                    _buildTextField(
                      controller: _cityController,
                      label: t('City', 'Kota'),
                      hint: t('e.g. Surabaya / South Jakarta', 'Contoh: Surabaya / Jakarta Selatan'),
                      icon: Icons.location_city_rounded,
                      validator: (v) => (v == null || v.trim().isEmpty) ? t('City required', 'Kota wajib diisi') : null,
                    ),
                    const SizedBox(height: 14),

                    // 6. Kecamatan
                    _buildTextField(
                      controller: _districtController,
                      label: t('District', 'Kecamatan'),
                      hint: t('e.g. Sukolilo / Kebayoran Baru', 'Contoh: Sukolilo / Kebayoran Baru'),
                      icon: Icons.near_me_rounded,
                      validator: (v) => (v == null || v.trim().isEmpty) ? t('District required', 'Kecamatan wajib diisi') : null,
                    ),
                    const SizedBox(height: 14),

                    // 7. Alamat Lengkap
                    _buildTextField(
                      controller: _addressController,
                      label: t('Full Address', 'Alamat Lengkap'),
                      hint: t('e.g. Jl. Raya Mulyosari No. 45', 'Contoh: Jl. Raya Mulyosari No. 45'),
                      icon: Icons.home_rounded,
                      maxLines: 2,
                      maxLength: 100,
                      validator: (v) => (v == null || v.trim().isEmpty) ? t('Full address required', 'Alamat lengkap wajib diisi') : null,
                    ),
                    const SizedBox(height: 14),

                    // 8. Link Google Map
                    _buildTextField(
                      controller: _mapsController,
                      label: t('Google Maps Link', 'Link Google Map'),
                      hint: 'Contoh: https://maps.app.goo.gl/...',
                      icon: Icons.pin_drop_rounded,
                      keyboardType: TextInputType.url,
                    ),
                    const SizedBox(height: 14),

                    // 9. No WA (WhatsApp)
                    _buildTextField(
                      controller: _phoneController,
                      label: t('WhatsApp Number', 'No WA (WhatsApp Jualan)'),
                      hint: t('e.g. 081234567890 (Auto 628xxx format)', 'Contoh: 081234567890 (Format otomatis 628xxx)'),
                      icon: Icons.chat_rounded,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return t('WhatsApp number required', 'Nomor WhatsApp wajib diisi');
                        if (v.trim().length < 9) return t('Minimum 9 digits required', 'Nomor WhatsApp minimal 9 digit');
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),

                    // 10. Email (Otomatis dari Akun)
                    _buildTextField(
                      controller: _emailController,
                      label: t('Email (Auto-Filled from User Account)', 'Email (Otomatis dari Akun User)'),
                      hint: 'email@domain.com',
                      icon: Icons.email_rounded,
                      readOnly: true,
                    ),
                    const SizedBox(height: 32),

                    // Tombol Simpan Profil Bisnis
                    _buildSubmitButton(t),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.bold,
        fontSize: 14.5,
        letterSpacing: 0.3,
      ),
    );
  }

  // --- KARTU IDENTITAS HEADER TOKO ---
  Widget _buildStoreHeaderCard(String Function(String, String) t) {
    final user = FirebaseAuth.instance.currentUser;
    final photoUrl = user?.photoURL ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amberAccent.withOpacity(0.35), width: 1),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: Colors.white12,
            backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
            child: photoUrl.isEmpty
                ? const Icon(Icons.storefront_rounded, color: Colors.amberAccent, size: 28)
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _storeNameController.text.isNotEmpty
                      ? _storeNameController.text
                      : (user?.displayName ?? t('Business Name', 'Nama Bisnis')),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  _emailController.text.isNotEmpty ? _emailController.text : (user?.email ?? ''),
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.amberAccent.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.amberAccent, width: 0.8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.verified_rounded, color: Colors.amberAccent, size: 13),
                      const SizedBox(width: 5),
                      Text(
                        _selectedCategory != null && _selectedCategory!.isNotEmpty
                            ? '${t("Niche: ", "Kategori: ")}$_selectedCategory'
                            : t('Choose Business Category', 'Pilih Kategori Bisnis'),
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- KARTU PENGATURAN BAHASA PINTAR (BILINGUAL BRIDGE KE AKUN) ---
  Widget _buildLanguageSelectorCard(String Function(String, String) t, bool isIndo) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12, width: 0.8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.language_rounded, color: Colors.cyanAccent, size: 22),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('App Language', 'Bahasa Aplikasi'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                  Text(
                    isIndo ? 'Bahasa Indonesia 🇮🇩' : 'English (US) 🇺🇸',
                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
          Row(
            children: [
              ChoiceChip(
                label: const Text('ID 🇮🇩'),
                selected: isIndo,
                selectedColor: Colors.amberAccent,
                backgroundColor: const Color(0xFF141418),
                labelStyle: TextStyle(
                  color: isIndo ? Colors.black : Colors.white70,
                  fontWeight: FontWeight.bold,
                  fontSize: 11.5,
                ),
                onSelected: (sel) {
                  if (sel) {
                    ref.read(appLanguageProvider.notifier).state = const Locale('id');
                  }
                },
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('EN 🇺🇸'),
                selected: !isIndo,
                selectedColor: Colors.amberAccent,
                backgroundColor: const Color(0xFF141418),
                labelStyle: TextStyle(
                  color: !isIndo ? Colors.black : Colors.white70,
                  fontWeight: FontWeight.bold,
                  fontSize: 11.5,
                ),
                onSelected: (sel) {
                  if (sel) {
                    ref.read(appLanguageProvider.notifier).state = const Locale('en');
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
//............................................................................//

//No ke-5....................................................................//
//INPUT FIELDS, 17 CATEGORIES DROPDOWN (EDITABLE) & ACTION SUBMIT           //
  Widget _buildCategoryDropdown(String Function(String, String) t) {
    final categories = MarketplaceCategoryRegistry.categories;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t('Business Category (17 Official Categories)', 'Kategori Bisnis (17 Kategori Resmi)'),
          style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E24),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedCategory,
              hint: Text(
                t('Select 1 Business Category', 'Pilih 1 Kategori Bisnis'),
                style: const TextStyle(color: Colors.white30, fontSize: 13),
              ),
              isExpanded: true,
              dropdownColor: const Color(0xFF1E1E24),
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: Colors.amberAccent,
              ),
              // [KATEGORI BEBAS DIUBAH]: Dropdown selalu aktif
              items: categories.map((cat) {
                return DropdownMenuItem<String>(
                  value: cat,
                  child: Text(
                    cat,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                );
              }).toList(),
              onChanged: (val) {
                setState(() => _selectedCategory = val);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    int maxLines = 1,
    int? maxLength,
    bool readOnly = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
      maxLines: maxLines,
      maxLength: maxLength,
      readOnly: readOnly,
      buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
      style: TextStyle(
        color: readOnly ? Colors.white70 : Colors.white,
        fontSize: 13.5,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: readOnly ? Colors.amberAccent.withOpacity(0.7) : Colors.white60,
          fontSize: 13,
        ),
        hintText: hint,
        hintStyle: TextStyle(color: Colors.white.withOpacity(0.25), fontSize: 12),
        prefixIcon: Icon(
          icon,
          color: readOnly ? Colors.white38 : Colors.amberAccent,
          size: 20,
        ),
        filled: true,
        fillColor: readOnly ? const Color(0xFF16161A) : const Color(0xFF1E1E24),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.amberAccent, width: 1.2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }

  Widget _buildSubmitButton(String Function(String, String) t) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.amberAccent,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 4,
        ),
        onPressed: _isSaving ? null : () => _executeSaveProfile(t),
        child: _isSaving
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2.2),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.save_rounded, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    t('Save Business Profile', 'Simpan Profil Bisnis'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                  ),
                ],
              ),
      ),
    );
  }
}
//............................................................................//