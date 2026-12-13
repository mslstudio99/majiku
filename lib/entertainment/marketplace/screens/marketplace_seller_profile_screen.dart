//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: MARKETPLACE_SELLER_PROFILE_SCREEN.DART                               //
// PROFIL SELLER FLEKSIBEL (KATEGORI DINAMIS, NEGARA EDITABLE & SMART BILINGUAL//
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:cloud_firestore/cloud_firestore.dart'; // [BARU]: Firestore Query & Doc Snapshot
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart'; // Deteksi GPS Perangkat Otomatis
import 'package:image_picker/image_picker.dart'; // [BARU]: Pemilih Foto Kamera HP & Galeri

import '../../../providers/config_provider.dart';
import '../../../providers/user_provider.dart';
import '../models/marketplace_model.dart';
import '../services/firestore_marketplace_service.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP (CONTROLLERS & IMAGE PICKER STATES)       //
class MarketplaceSellerProfileScreen extends ConsumerStatefulWidget {
  const MarketplaceSellerProfileScreen({super.key});

  @override
  ConsumerState<MarketplaceSellerProfileScreen> createState() =>
      _MarketplaceSellerProfileScreenState();
}

class _MarketplaceSellerProfileScreenState
    extends ConsumerState<MarketplaceSellerProfileScreen> {
  final FirestoreMarketplaceService _service = FirestoreMarketplaceService();
  final ImagePicker _picker = ImagePicker();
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

  // State Kategori Terpilih
  String? _selectedCategory;

  MarketplaceSellerModel? _sellerProfile;
  bool _isLoading = true;
  bool _isSaving = false;
  String _savingStatusMessage = '';

  // [BARU]: State Penampung 1 Foto Profil/Logo & 1 Foto Lokasi Bisnis
  Uint8List? _avatarBytes;
  String _avatarUrl = '';

  Uint8List? _locationPhotoBytes;
  String _locationPhotoUrl = '';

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
//LIFECYCLE, DATA FETCHING, GPS DETECTOR, IMAGE PICKERS & SAVING LOGIC       //
  Future<void> _loadProfileData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    _emailController.text = user.email ?? '';

    final userCountry = ref.read(firestoreUserProvider).value?.country;
    final detectedCountry = (userCountry != null && userCountry.trim().isNotEmpty)
        ? userCountry.trim()
        : 'Indonesia 🇮🇩';
    _countryController.text = detectedCountry;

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
          _avatarUrl = profile.avatarUrl;
          _locationPhotoUrl = profile.businessPhotoUrl;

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
          _avatarUrl = user.photoURL ?? '';
        }
        _isLoading = false;
      });
    }
  }

  /// [MODAL PEMILIH SUMBER FOTO BILINGUAL: KAMERA VS GALERI]
  void _showSingleImagePickerModal({
    required bool isAvatar,
    required String Function(String, String) t,
    required bool isIndo,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 14),

                Text(
                  isAvatar
                      ? t('Upload Store Profile / Logo', 'Unggah Foto Profil / Logo Toko')
                      : t('Upload Business Location Photo', 'Unggah Foto Lokasi Tempat Usaha'),
                  style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
                ),
                const Divider(color: Colors.white12, height: 18),

                // 1. OPSI KAMERA
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.amberAccent.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.photo_camera_rounded, color: Colors.amberAccent, size: 22),
                  ),
                  title: Text(
                    t('Take Live Photo (Camera)', 'Ambil Foto Langsung (Kamera HP)'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  subtitle: Text(
                    t('Capture photo directly using device camera', 'Potret langsung dengan kamera perangkat'),
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _pickSingleImage(source: ImageSource.camera, isAvatar: isAvatar);
                  },
                ),
                const SizedBox(height: 6),

                // 2. OPSI GALERI / BERKAS
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.cyanAccent.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.photo_library_rounded, color: Colors.cyanAccent, size: 22),
                  ),
                  title: Text(
                    t('Choose from Gallery / Documents', 'Pilih dari Galeri / Dokumen'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  subtitle: Text(
                    t('Select 1 photo from device storage', 'Pilih 1 foto dari penyimpanan perangkat'),
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _pickSingleImage(source: ImageSource.gallery, isAvatar: isAvatar);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickSingleImage({
    required ImageSource source,
    required bool isAvatar,
  }) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1080,
      );

      if (file == null) return;

      final bytes = await file.readAsBytes();

      if (mounted) {
        setState(() {
          if (isAvatar) {
            _avatarBytes = bytes;
          } else {
            _locationPhotoBytes = bytes;
          }
        });
      }
    } catch (e) {
      debugPrint('[SELLER PROFILE IMAGE PICK ERROR]: $e');
    }
  }

  /// Deteksi Lokasi Terkini Perangkat & Isi Otomatis Link Google Maps
  Future<void> _detectCurrentLocationAndFillMaps(String Function(String, String) t, bool isIndo) async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(t('Location services are disabled. Please enable GPS.', 'Layanan lokasi (GPS) non-aktif. Harap aktifkan GPS.')),
              backgroundColor: Colors.orangeAccent,
            ),
          );
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(t('Location permissions are denied.', 'Izin akses lokasi ditolak.')),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(t('Location permissions are permanently denied.', 'Izin lokasi ditolak secara permanen. Atur di pengaturan.')),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                const SizedBox(width: 12),
                Text(t('Detecting your current location...', 'Mendeteksi lokasi terkini perangkat...')),
              ],
            ),
            backgroundColor: Colors.amber[800],
            duration: const Duration(seconds: 2),
          ),
        );
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );

      final mapsUrl = 'https://www.google.com/maps/search/?api=1&query=${position.latitude},${position.longitude}';

      setState(() {
        _mapsController.text = mapsUrl;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t('Showroom location successfully detected!', 'Lokasi showroom berhasil dideteksi otomatis!')),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('[GPS LOCATION ERROR]: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${t("Failed to detect location", "Gagal mendeteksi lokasi")}: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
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

    setState(() {
      _isSaving = true;
      _savingStatusMessage = t('Saving business profile...', 'Menyimpan profil bisnis...');
    });

    try {
      final cleanPhone = _sanitizePhoneNumber(_phoneController.text.trim());
      String finalAvatarUrl = _avatarUrl;
      String finalLocationUrl = _locationPhotoUrl;

      // Ambil / Tentukan Seller ID Toko
      String effectiveSellerId = _sellerProfile?.sellerId ?? '';
      if (effectiveSellerId.isEmpty) {
        final uDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        effectiveSellerId = uDoc.data()?['seller_id']?.toString() ?? user.uid;
      }

      // 1. Upload Foto Profil / Logo Jika Ada Pilihan Baru
      if (_avatarBytes != null) {
        setState(() {
          _savingStatusMessage = t('Uploading profile photo...', 'Mengunggah foto profil toko...');
        });
        finalAvatarUrl = await _service.uploadSellerSingleImage(
          sellerId: effectiveSellerId,
          folderName: 'avatar',
          imageBytes: _avatarBytes!,
        );
      }

      // 2. Upload Foto Lokasi Tempat Usaha Jika Ada Pilihan Baru
      if (_locationPhotoBytes != null) {
        setState(() {
          _savingStatusMessage = t('Uploading location photo...', 'Mengunggah foto lokasi usaha...');
        });
        finalLocationUrl = await _service.uploadSellerSingleImage(
          sellerId: effectiveSellerId,
          folderName: 'business_location',
          imageBytes: _locationPhotoBytes!,
        );
      }

      setState(() {
        _savingStatusMessage = t('Locking business niche...', 'Mengunci profil toko...');
      });

      // 3. Simpan Seluruh Data Profil ke Firestore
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
        avatarUrl: finalAvatarUrl,
        businessPhotoUrl: finalLocationUrl, // [SINKRONISASI FOTO TEMPAT USAHA]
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
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${t("An error occurred", "Terjadi kesalahan")}: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }
//............................................................................//

//No ke-4....................................................................//
//MAIN BUILD, APPBAR, STORE CARD & FORMULIR LENGKAP (WITH PHOTO UPLOADERS)    //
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

                    // 1. Nama Bisnis (Pengaman Maks 40 Karakter)
                    _buildTextField(
                      controller: _storeNameController,
                      label: t('Business Name', 'Nama Bisnis / Showroom'),
                      hint: t('e.g. Berkah Auto Gallery / Prime Property', 'Contoh: Berkah Auto Gallery / Properti Sejahtera'),
                      icon: Icons.storefront_rounded,
                      maxLength: 40,
                      validator: (v) => (v == null || v.trim().isEmpty) ? t('Business name required', 'Nama bisnis wajib diisi') : null,
                    ),
                    const SizedBox(height: 14),

                    // 2. Kategori Bisnis (21 Kategori Tunggal - Bebas Diubah Kapan Saja)
                    _buildCategoryDropdown(t),
                    const SizedBox(height: 14),

                    // 3. Negara (Pemilih 100 Negara Standar MyTube + Pengaman Maks 35 Karakter)
                    GestureDetector(
                      onTap: () => _showCountryPickerModalSheet(t, isIndo),
                      child: AbsorbPointer(
                        child: _buildTextField(
                          controller: _countryController,
                          label: t('Country (Select from 100 Countries)', 'Negara (Pilih dari 100 Negara)'),
                          hint: 'Indonesia 🇮🇩',
                          icon: Icons.public_rounded,
                          maxLength: 35,
                          readOnly: false,
                          suffixIcon: const Icon(Icons.arrow_drop_down_circle_rounded, color: Colors.amberAccent, size: 20),
                          validator: (v) => (v == null || v.trim().isEmpty) ? t('Country required', 'Negara wajib diisi') : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 4. Provinsi (Pengaman Maks 35 Karakter)
                    _buildTextField(
                      controller: _provinceController,
                      label: t('Province', 'Provinsi'),
                      hint: t('e.g. East Java / DKI Jakarta', 'Contoh: Jawa Timur / DKI Jakarta'),
                      icon: Icons.map_rounded,
                      maxLength: 35,
                      validator: (v) => (v == null || v.trim().isEmpty) ? t('Province required', 'Provinsi wajib diisi') : null,
                    ),
                    const SizedBox(height: 14),

                    // 5. Kota (Pengaman Maks 35 Karakter)
                    _buildTextField(
                      controller: _cityController,
                      label: t('City', 'Kota'),
                      hint: t('e.g. Surabaya / South Jakarta', 'Contoh: Surabaya / Jakarta Selatan'),
                      icon: Icons.location_city_rounded,
                      maxLength: 35,
                      validator: (v) => (v == null || v.trim().isEmpty) ? t('City required', 'Kota wajib diisi') : null,
                    ),
                    const SizedBox(height: 14),

                    // 6. Kecamatan (Pengaman Maks 35 Karakter)
                    _buildTextField(
                      controller: _districtController,
                      label: t('District', 'Kecamatan'),
                      hint: t('e.g. Sukolilo / Kebayoran Baru', 'Contoh: Sukolilo / Kebayoran Baru'),
                      icon: Icons.near_me_rounded,
                      maxLength: 35,
                      validator: (v) => (v == null || v.trim().isEmpty) ? t('District required', 'Kecamatan wajib diisi') : null,
                    ),
                    const SizedBox(height: 14),

                    // 7. Alamat Lengkap (Pengaman Maks 120 Karakter)
                    _buildTextField(
                      controller: _addressController,
                      label: t('Full Address', 'Alamat Lengkap'),
                      hint: t('e.g. Jl. Raya Mulyosari No. 45', 'Contoh: Jl. Raya Mulyosari No. 45'),
                      icon: Icons.home_rounded,
                      maxLines: 2,
                      maxLength: 120,
                      validator: (v) => (v == null || v.trim().isEmpty) ? t('Full address required', 'Alamat lengkap wajib diisi') : null,
                    ),
                    const SizedBox(height: 14),

                    // 8. Link Google Map (Dilengkapi Tombol Deteksi GPS Otomatis)
                    _buildTextField(
                      controller: _mapsController,
                      label: t('Google Maps Link', 'Link Google Map'),
                      hint: 'Contoh: https://maps.app.goo.gl/...',
                      icon: Icons.pin_drop_rounded,
                      keyboardType: TextInputType.url,
                      maxLength: 250,
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.my_location_rounded, color: Colors.amberAccent, size: 22),
                        tooltip: t('Auto-detect current GPS location', 'Deteksi otomatis lokasi GPS terkini'),
                        onPressed: () => _detectCurrentLocationAndFillMaps(t, isIndo),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 9. No WA (WhatsApp) (Pengaman Maks 16 Karakter Digit Angka)
                    _buildTextField(
                      controller: _phoneController,
                      label: t('WhatsApp Number', 'No WA (WhatsApp Jualan)'),
                      hint: t('e.g. 081234567890 (Auto 628xxx format)', 'Contoh: 081234567890 (Format otomatis 628xxx)'),
                      icon: Icons.chat_rounded,
                      keyboardType: TextInputType.phone,
                      maxLength: 16,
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
                    const SizedBox(height: 24),

                    // [BARU]: 11. SEKSI UNGGAH 1 FOTO PROFIL/LOGO & 1 FOTO LOKASI TEMPAT USAHA
                    _buildSectionTitle(t('Store & Location Photos', 'Foto Profil Toko & Lokasi Usaha')),
                    const SizedBox(height: 12),
                    _buildSellerPhotosUploader(t, isIndo),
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

  // --- KOTAK UPLOAD 1 FOTO PROFIL & 1 FOTO LOKASI BISNIS ---
  Widget _buildSellerPhotosUploader(String Function(String, String) t, bool isIndo) {
    return Column(
      children: [
        // 1. SLOT FOTO PROFIL / LOGO BISNIS (1 FOTO)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E24),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.account_box_rounded, color: Colors.amberAccent, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        t('Store Profile / Logo (1 Photo)', 'Foto Profil / Logo Toko (1 Foto)'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                      ),
                    ],
                  ),
                  TextButton.icon(
                    onPressed: () => _showSingleImagePickerModal(isAvatar: true, t: t, isIndo: isIndo),
                    icon: const Icon(Icons.add_a_photo_rounded, color: Colors.amberAccent, size: 16),
                    label: Text(
                      (_avatarBytes != null || _avatarUrl.isNotEmpty)
                          ? t('Change', 'Ganti')
                          : t('Upload', 'Unggah'),
                      style: const TextStyle(color: Colors.amberAccent, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Preview Foto Profil / Logo
              Center(
                child: GestureDetector(
                  onTap: () => _showSingleImagePickerModal(isAvatar: true, t: t, isIndo: isIndo),
                  child: Stack(
                    children: [
                      Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          color: const Color(0xFF141418),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.amberAccent.withOpacity(0.5), width: 1.5),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: _avatarBytes != null
                              ? Image.memory(_avatarBytes!, fit: BoxFit.cover)
                              : _avatarUrl.isNotEmpty
                                  ? Image.network(_avatarUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.store, color: Colors.white30, size: 36))
                                  : const Icon(Icons.storefront_rounded, color: Colors.white24, size: 36),
                        ),
                      ),
                      if (_avatarBytes != null || _avatarUrl.isNotEmpty)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _avatarBytes = null;
                                _avatarUrl = '';
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(color: Colors.black87, shape: BoxShape.circle),
                              child: const Icon(Icons.close, color: Colors.white, size: 14),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. SLOT FOTO TEMPAT / LOKASI BISNIS FISIK (1 FOTO)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E24),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.store_rounded, color: Colors.cyanAccent, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        t('Business Location / Showroom (1 Photo)', 'Foto Tempat / Lokasi Usaha (1 Foto)'),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                      ),
                    ],
                  ),
                  TextButton.icon(
                    onPressed: () => _showSingleImagePickerModal(isAvatar: false, t: t, isIndo: isIndo),
                    icon: const Icon(Icons.add_a_photo_rounded, color: Colors.cyanAccent, size: 16),
                    label: Text(
                      (_locationPhotoBytes != null || _locationPhotoUrl.isNotEmpty)
                          ? t('Change', 'Ganti')
                          : t('Upload', 'Unggah'),
                      style: const TextStyle(color: Colors.cyanAccent, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Preview Foto Lokasi Bisnis (16:9 Lanskap)
              Center(
                child: GestureDetector(
                  onTap: () => _showSingleImagePickerModal(isAvatar: false, t: t, isIndo: isIndo),
                  child: Stack(
                    children: [
                      Container(
                        width: double.infinity,
                        height: 150,
                        decoration: BoxDecoration(
                          color: const Color(0xFF141418),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.cyanAccent.withOpacity(0.4), width: 1.2),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: _locationPhotoBytes != null
                              ? Image.memory(_locationPhotoBytes!, fit: BoxFit.cover)
                              : _locationPhotoUrl.isNotEmpty
                                  ? Image.network(_locationPhotoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.business, color: Colors.white30, size: 40))
                                  : Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.add_business_rounded, color: Colors.white24, size: 38),
                                        const SizedBox(height: 6),
                                        Text(
                                          t('Tap to upload showroom / store facade photo', 'Ketuk untuk mengunggah foto fisik toko / showroom'),
                                          style: const TextStyle(color: Colors.white38, fontSize: 11),
                                        ),
                                      ],
                                    ),
                        ),
                      ),
                      if (_locationPhotoBytes != null || _locationPhotoUrl.isNotEmpty)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _locationPhotoBytes = null;
                                _locationPhotoUrl = '';
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(color: Colors.black87, shape: BoxShape.circle),
                              child: const Icon(Icons.close, color: Colors.white, size: 15),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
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
    final photoUrl = _avatarUrl.isNotEmpty ? _avatarUrl : (user?.photoURL ?? '');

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
            backgroundImage: _avatarBytes != null
                ? MemoryImage(_avatarBytes!)
                : (photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null) as ImageProvider?,
            child: (_avatarBytes == null && photoUrl.isEmpty)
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
//INPUT FIELDS, 21 CATEGORIES, 100 COUNTRIES MODAL & ACTION SUBMIT           //
  Widget _buildCategoryDropdown(String Function(String, String) t) {
    final categories = MarketplaceCategoryRegistry.categories;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t('Business Category (21 Official Categories)', 'Kategori Bisnis (21 Kategori Resmi)'),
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

  // --- MODAL LEMBAR PEMILIH 100 NEGARA (KONSISTEN DATABASE RESMI MYTUBE) ---
  void _showCountryPickerModalSheet(String Function(String, String) t, bool isIndo) {
    // Database 100 Negara Berdasarkan 6 Benua Resmi MyTube
    const Map<String, List<String>> continentCountries = {
      'Asia': [
        'Indonesia 🇮🇩', 'Malaysia 🇲🇾', 'Singapore 🇸🇬', 'Philippines 🇵🇭', 'Thailand 🇹🇭',
        'Vietnam 🇻🇳', 'Cambodia 🇰🇭', 'Laos 🇱🇦', 'India 🇮🇳', 'Pakistan 🇵🇰',
        'Bangladesh 🇧🇩', 'Sri Lanka 🇱🇰', 'Nepal 🇳🇵', 'Japan 🇯🇵', 'South Korea 🇰🇷',
        'Taiwan 🇹🇼', 'Kazakhstan 🇰🇿', 'Azerbaijan 🇦🇿', 'Georgia 🇬🇪', 'Saudi Arabia 🇸🇦',
        'United Arab Emirates 🇦🇪', 'Qatar 🇶🇦', 'Bahrain 🇧🇭', 'Kuwait 🇰🇼', 'Oman 🇴🇲',
        'Jordan 🇯🇴', 'Lebanon 🇱🇧', 'Iraq 🇮🇶', 'Yemen 🇾🇪',
      ],
      'Europe': [
        'United Kingdom 🇬🇧', 'Germany 🇩🇪', 'France 🇫🇷', 'Netherlands 🇳🇱', 'Belgium 🇧🇪',
        'Switzerland 🇨🇭', 'Austria 🇦🇹', 'Ireland 🇮🇪', 'Luxembourg 🇱🇺', 'Liechtenstein 🇱🇮',
        'Sweden 🇸🇪', 'Norway 🇳🇴', 'Denmark 🇩🇰', 'Finland 🇫🇮', 'Iceland 🇮🇸',
        'Italy 🇮🇹', 'Spain 🇪🇸', 'Portugal 🇵🇹', 'Greece 🇬🇷', 'Cyprus 🇨🇾',
        'Malta 🇲🇹', 'Poland 🇵🇱', 'Czechia 🇨🇿', 'Slovakia 🇸🇰', 'Hungary 🇭🇺',
        'Romania 🇷🇴', 'Bulgaria 🇧🇬', 'Croatia 🇭🇷', 'Serbia 🇷🇸', 'Slovenia 🇸🇮',
        'Bosnia and Herzegovina 🇧🇦', 'North Macedonia 🇲🇰', 'Montenegro 🇲🇪', 'Estonia 🇪🇪', 'Latvia 🇱🇻',
        'Lithuania 🇱🇹', 'Ukraine 🇺🇦', 'Belarus 🇧🇾', 'Turkey 🇹🇷',
      ],
      'North America': [
        'United States 🇺🇸', 'Canada 🇨🇦', 'Mexico 🇲🇽', 'Costa Rica 🇨🇷', 'Guatemala 🇬🇹',
        'Honduras 🇭🇳', 'Nicaragua 🇳🇮', 'Panama 🇵🇦', 'El Salvador 🇸🇻', 'Dominican Republic 🇩🇴',
        'Jamaica 🇯🇲',
      ],
      'South America': [
        'Brazil 🇧🇷', 'Argentina 🇦🇷', 'Colombia 🇨🇴', 'Chile 🇨🇱', 'Peru 🇵🇪',
        'Ecuador 🇪🇨', 'Bolivia 🇧🇴', 'Paraguay 🇵🇾', 'Uruguay 🇺🇾', 'Venezuela 🇻🇪',
      ],
      'Africa': [
        'Egypt 🇪🇬', 'Morocco 🇲🇦', 'Algeria 🇩🇿', 'Tunisia 🇹🇳', 'Libya 🇱🇾',
        'South Africa 🇿🇦', 'Nigeria 🇳🇬', 'Kenya 🇰🇪',
      ],
      'Australia & Oceania': [
        'Australia 🇦🇺', 'New Zealand 🇳🇿', 'Papua New Guinea 🇵🇬',
      ],
    };

    final List<String> all100Countries = [];
    continentCountries.values.forEach(all100Countries.addAll);
    all100Countries.sort((a, b) => a.compareTo(b));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF1E1E24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        String searchQuery = '';
        String selectedContinent = 'Asia';

        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            List<String> displayedList = [];
            if (searchQuery.trim().isNotEmpty) {
              final q = searchQuery.trim().toLowerCase();
              displayedList = all100Countries.where((c) => c.toLowerCase().contains(q)).toList();
            } else {
              displayedList = continentCountries[selectedContinent] ?? [];
            }

            return Container(
              height: MediaQuery.of(context).size.height * 0.82,
              padding: EdgeInsets.fromLTRB(18, 14, 18, MediaQuery.of(context).viewInsets.bottom + 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 14),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.public_rounded, color: Colors.amberAccent, size: 22),
                          const SizedBox(width: 8),
                          Text(
                            t('Select Business Country', 'Pilih Negara Bisnis'),
                            style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                        onPressed: () => Navigator.of(modalCtx).pop(),
                      ),
                    ],
                  ),
                  const Divider(color: Colors.white12, height: 16),

                  // Kotak Pencarian Cepat
                  TextField(
                    autofocus: false,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search_rounded, color: Colors.white54, size: 20),
                      hintText: t('Search country (e.g. Indonesia, Japan)...', 'Cari negara (cth: Indonesia, Japan)...'),
                      hintStyle: const TextStyle(color: Colors.white30, fontSize: 12.5),
                      filled: true,
                      fillColor: const Color(0xFF141418),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      isDense: true,
                    ),
                    onChanged: (val) {
                      setModalState(() => searchQuery = val);
                    },
                  ),
                  const SizedBox(height: 12),

                  // Tab 6 Benua Jika Tidak Sedang Mengetik Pencarian
                  if (searchQuery.trim().isEmpty) ...[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: continentCountries.keys.map((continent) {
                          final isSelected = selectedContinent == continent;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(continent),
                              selected: isSelected,
                              selectedColor: Colors.amberAccent,
                              backgroundColor: const Color(0xFF141418),
                              labelStyle: TextStyle(
                                color: isSelected ? Colors.black : Colors.white70,
                                fontWeight: FontWeight.bold,
                                fontSize: 11.5,
                              ),
                              onSelected: (sel) {
                                if (sel) setModalState(() => selectedContinent = continent);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Daftar Hasil Negara yang Dapat Dipilih
                  Expanded(
                    child: displayedList.isEmpty
                        ? Center(
                            child: Text(
                              t('Country not found.', 'Negara tidak ditemukan.'),
                              style: const TextStyle(color: Colors.white38, fontSize: 13),
                            ),
                          )
                        : ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            itemCount: displayedList.length,
                            separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 1),
                            itemBuilder: (context, idx) {
                              final countryName = displayedList[idx];
                              final isSelected = _countryController.text.trim() == countryName.trim();

                              return ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                leading: const Icon(Icons.location_on_outlined, color: Colors.amberAccent, size: 18),
                                title: Text(
                                  countryName,
                                  style: TextStyle(
                                    color: isSelected ? Colors.amberAccent : Colors.white,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                    fontSize: 14,
                                  ),
                                ),
                                trailing: isSelected
                                    ? const Icon(Icons.check_circle_rounded, color: Colors.amberAccent, size: 20)
                                    : null,
                                onTap: () {
                                  setState(() {
                                    _countryController.text = countryName;
                                  });
                                  Navigator.of(modalCtx).pop();
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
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
    Widget? suffixIcon,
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
        suffixIcon: suffixIcon,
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