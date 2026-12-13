//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/models/                           //
// FILE: MARKETPLACE_MODEL.DART                                              //
// MODEL DATA MASTER MARKETPLACE (IMMUTABLE SELLER ID & PRODUCTS HIERARCHY)  //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS, ENUMS & REGISTRI 21 MASTER KATEGORI (DENGAN ALIAS ANTI-REGRESI)   //
import 'package:cloud_firestore/cloud_firestore.dart';

/// Enum Karakter Vokal untuk Text-to-Speech (TTS) Narasi Promosi
enum VocalType {
  pria,
  wanita,
}

extension VocalTypeExtension on VocalType {
  String get code {
    switch (this) {
      case VocalType.pria:
        return 'pria';
      case VocalType.wanita:
        return 'wanita';
    }
  }

  String get labelIndo {
    switch (this) {
      case VocalType.pria:
        return 'Laki-laki';
      case VocalType.wanita:
        return 'Perempuan';
    }
  }

  static VocalType fromString(String? val) {
    if (val != null && val.trim().toLowerCase() == 'wanita') {
      return VocalType.wanita;
    }
    return VocalType.pria;
  }
}

/// Registri 21 Master Kategori Bisnis Marketplace (Tunggal & Flat)
class MarketplaceCategoryRegistry {
  static const String categoryKendaraanRoda4 = 'Kendaraan Roda 4';
  static const String categoryKendaraanRoda2 = 'Kendaraan Roda 2';
  static const String categoryKendaraanLainnya = 'Kendaraan Lainnya';
  static const String categoryProperti = 'Properti';
  static const String categoryMesin = 'Mesin';
  static const String categoryIndustri = 'Industri';
  static const String categoryPertanian = 'Pertanian';
  static const String categoryPerkebunan = 'Perkebunan';
  static const String categoryPeternakan = 'Peternakan';
  static const String categoryPerikanan = 'Perikanan';
  static const String categoryOlahraga = 'Olahraga';
  static const String categoryJasa = 'Jasa';
  static const String categoryPakaian = 'Pakaian';
  static const String categoryElektronik = 'Elektronik';
  static const String categoryKontruksi = 'Kontruksi';
  static const String categoryMakananMinuman = 'Makanan & Minuman';
  static const String categoryMusik = 'Musik';
  static const String categoryKerajinan = 'Kerajinan';
  static const String categoryTanamanHiasBunga = 'Tanaman Hias & Bunga';
  static const String categoryHewanPiaraan = 'Hewan Piaraan';
  static const String categoryLainnya = 'Lainnya';

  // [ANTI-REGRESI ALIAS]: Menjamin kompatibilitas mundur kode pemanggil lama
  static const String categoryOtomotif = categoryKendaraanRoda4;
  static const String subOtomotifMobil = '';

  /// Daftar Lengkap 21 Kategori Resmi untuk Dropdown & Filter
  static const List<String> categories = [
    categoryKendaraanRoda4,
    categoryKendaraanRoda2,
    categoryKendaraanLainnya,
    categoryProperti,
    categoryMesin,
    categoryIndustri,
    categoryPertanian,
    categoryPerkebunan,
    categoryPeternakan,
    categoryPerikanan,
    categoryOlahraga,
    categoryJasa,
    categoryPakaian,
    categoryElektronik,
    categoryKontruksi,
    categoryMakananMinuman,
    categoryMusik,
    categoryKerajinan,
    categoryTanamanHiasBunga,
    categoryHewanPiaraan,
    categoryLainnya,
  ];

  static bool isValidCategory(String category) {
    return categories.contains(category);
  }

  static String getCategoryName(String categoryId) {
    return isValidCategory(categoryId) ? categoryId : categoryKendaraanRoda4;
  }

  static String getSubCategoryName(String categoryId, String subCategoryId) {
    return '';
  }
}
//............................................................................//

//No ke-2....................................................................//
//MODEL PROFIL SELLER (NAMA BISNIS, KATEGORI, WILAYAH, AVATAR & SUB-SELLER)  //
class MarketplaceSellerModel {
  final String id; // [KUNCI ABADI]: Unique Seller/Store ID (Auto-ID Firestore)
  final String ownerUid; // UID Akun Pengguna Pemilik Toko (Owner)
  final String email; // Otomatis terisi saat daftar user (Read-only)
  final String storeName; // Nama Bisnis / Showroom
  final String handle; // Otomatis terisi (@nama_bisnis)
  final String sellerLegalName; // Nama KTP / Identitas Resmi Pemilik
  final String businessCategory; // 1 dari 21 Kategori Resmi

  // Rincian Wilayah Geografis & Lokasi Fisik
  final String country; // Negara
  final String province; // Provinsi
  final String city; // Kota
  final String district; // Kecamatan
  final String address; // Alamat Lengkap
  final String googleMapsUrl; // Link Google Maps Lokasi Bisnis
  final String phoneNumber; // No WA (WhatsApp aktif jualan)
  final String avatarUrl; // Foto Profil / Logo Bisnis
  final String businessPhotoUrl; // Foto Tempat / Lokasi Bisnis Fisik

  // [RESMI]: Daftar Maksimal 5 Email Sub-Seller Pendukung Operasional Toko
  final List<String> subSellerEmails;

  final bool isNicheLocked; // Status penguncian fokus kategori
  final bool isVerified;
  final int totalProducts; // Agregat Total Produk Milik Seller
  final int totalViews; // Agregat Total Views Seluruh Produk Toko
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const MarketplaceSellerModel({
    required this.id,
    this.ownerUid = '',
    this.email = '',
    required this.storeName,
    this.handle = '',
    this.sellerLegalName = '',
    this.businessCategory = '',
    this.country = 'Indonesia 🇮🇩',
    this.province = '',
    this.city = '',
    this.district = '',
    this.address = '',
    this.googleMapsUrl = '',
    this.phoneNumber = '',
    this.avatarUrl = '',
    this.businessPhotoUrl = '',
    this.subSellerEmails = const [],
    this.isNicheLocked = false,
    this.isVerified = true,
    this.totalProducts = 0,
    this.totalViews = 0,
    this.createdAt,
    this.updatedAt,
  });

  // Alias pembantu untuk konsistensi & kompatibilitas kode
  String get sellerId => id;
  String get addressCity => city;
  String get businessSubCategory => '';

  bool get hasConfiguredNiche => isNicheLocked && businessCategory.isNotEmpty;

  /// [ANTI-REGRESI ALIAS]: Menjamin pemanggil lama tetap kompatibel 100%
  List<String> get adminSellerEmails => subSellerEmails;

  /// Helper Cek Otoritas Pemilik Toko (Owner)
  bool isOwner(String? uid) => uid != null && uid.isNotEmpty && ownerUid == uid;

  /// [RESMI]: Helper Cek Otoritas Sub-Seller (Staf Pembantu Toko)
  bool isSubSeller(String? targetEmail) {
    if (targetEmail == null || targetEmail.trim().isEmpty) return false;
    final clean = targetEmail.trim().toLowerCase();
    return subSellerEmails.map((e) => e.toLowerCase().trim()).contains(clean);
  }

  /// [ANTI-REGRESI ALIAS]: Kompatibel jika ada kode lama memanggil isAdminSeller
  bool isAdminSeller(String? targetEmail) => isSubSeller(targetEmail);

  factory MarketplaceSellerModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return MarketplaceSellerModel.fromMap(data, doc.id);
  }

  factory MarketplaceSellerModel.fromMap(Map<String, dynamic> map, String docId) {
    DateTime? parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val);
      return null;
    }

    // [ANTI-REGRESI]: Toleransi membaca sub_seller_emails maupun admin_seller_emails lama
    final rawSubEmails = map['sub_seller_emails'] ?? map['admin_seller_emails'];
    List<String> parsedSubEmails = [];
    if (rawSubEmails is List) {
      parsedSubEmails = rawSubEmails
          .map((e) => e.toString().trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    return MarketplaceSellerModel(
      id: (map['seller_id'] as String?)?.isNotEmpty == true
          ? map['seller_id'] as String
          : docId,
      ownerUid: map['owner_uid'] as String? ?? map['creator_id'] as String? ?? '',
      email: map['email'] as String? ?? '',
      storeName: map['store_name'] as String? ?? map['business_name'] as String? ?? 'Nama Bisnis',
      handle: map['handle'] as String? ?? '',
      sellerLegalName: map['seller_legal_name'] as String? ?? '',
      businessCategory: map['business_category'] as String? ?? map['category'] as String? ?? '',
      country: map['country'] as String? ?? 'Indonesia 🇮🇩',
      province: map['province'] as String? ?? '',
      city: map['city'] as String? ?? map['address_city'] as String? ?? '',
      district: map['district'] as String? ?? map['kecamatan'] as String? ?? '',
      address: map['address'] as String? ?? '',
      googleMapsUrl: map['google_maps_url'] as String? ?? map['maps_url'] as String? ?? '',
      phoneNumber: map['phone_number'] as String? ?? map['whatsapp'] as String? ?? '',
      avatarUrl: map['avatar_url'] as String? ?? '',
      businessPhotoUrl: map['business_photo_url'] as String? ?? map['location_photo_url'] as String? ?? '',
      subSellerEmails: parsedSubEmails,
      isNicheLocked: map['is_niche_locked'] as bool? ?? false,
      isVerified: map['is_verified'] as bool? ?? true,
      totalProducts: (map['total_products'] as num?)?.toInt() ?? 0,
      totalViews: (map['total_views'] as num?)?.toInt() ?? 0,
      createdAt: parseDate(map['created_at']),
      updatedAt: parseDate(map['updated_at']),
    );
  }

  factory MarketplaceSellerModel.empty(
    String sellerId, {
    String ownerUid = '',
    String defaultEmail = '',
    String defaultName = '',
    String defaultAvatar = '',
    String defaultBusinessPhoto = '',
    String defaultCountry = 'Indonesia 🇮🇩',
  }) {
    final cleanHandle = defaultName
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), '_')
        .replaceAll(RegExp(r'[^a-z0-9_]'), '');

    return MarketplaceSellerModel(
      id: sellerId,
      ownerUid: ownerUid,
      email: defaultEmail,
      storeName: defaultName.isNotEmpty ? defaultName : 'Nama Bisnis',
      handle: cleanHandle.isNotEmpty ? '@$cleanHandle' : '',
      country: defaultCountry,
      avatarUrl: defaultAvatar,
      businessPhotoUrl: defaultBusinessPhoto,
      subSellerEmails: const [],
      isVerified: true,
      createdAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'seller_id': id,
      'owner_uid': ownerUid.isNotEmpty ? ownerUid : id,
      'email': email,
      'store_name': storeName,
      'handle': handle.startsWith('@') ? handle : (handle.isNotEmpty ? '@$handle' : ''),
      'seller_legal_name': sellerLegalName,
      'business_category': businessCategory,
      'country': country,
      'province': province,
      'city': city,
      'district': district,
      'address': address,
      'google_maps_url': googleMapsUrl,
      'phone_number': phoneNumber,
      'avatar_url': avatarUrl,
      'business_photo_url': businessPhotoUrl,
      'sub_seller_emails': subSellerEmails,
      'admin_seller_emails': subSellerEmails, // [DUAL-COMPAT]: Menjamin sinkronisasi database
      'is_niche_locked': isNicheLocked,
      'is_verified': isVerified,
      'total_products': totalProducts,
      'total_views': totalViews,
      'created_at': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    };
  }

  MarketplaceSellerModel copyWith({
    String? id,
    String? ownerUid,
    String? email,
    String? storeName,
    String? handle,
    String? sellerLegalName,
    String? businessCategory,
    String? country,
    String? province,
    String? city,
    String? district,
    String? address,
    String? googleMapsUrl,
    String? phoneNumber,
    String? avatarUrl,
    String? businessPhotoUrl,
    List<String>? subSellerEmails,
    bool? isNicheLocked,
    bool? isVerified,
    int? totalProducts,
    int? totalViews,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return MarketplaceSellerModel(
      id: id ?? this.id,
      ownerUid: ownerUid ?? this.ownerUid,
      email: email ?? this.email,
      storeName: storeName ?? this.storeName,
      handle: handle ?? this.handle,
      sellerLegalName: sellerLegalName ?? this.sellerLegalName,
      businessCategory: businessCategory ?? this.businessCategory,
      country: country ?? this.country,
      province: province ?? this.province,
      city: city ?? this.city,
      district: district ?? this.district,
      address: address ?? this.address,
      googleMapsUrl: googleMapsUrl ?? this.googleMapsUrl,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      businessPhotoUrl: businessPhotoUrl ?? this.businessPhotoUrl,
      subSellerEmails: subSellerEmails ?? this.subSellerEmails,
      isNicheLocked: isNicheLocked ?? this.isNicheLocked,
      isVerified: isVerified ?? this.isVerified,
      totalProducts: totalProducts ?? this.totalProducts,
      totalViews: totalViews ?? this.totalViews,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
//............................................................................//

//No ke-3....................................................................//
//MODEL SPESIFIKASI ATRIBUT MOBIL (TRANSMISI & NOMOR POLISI / PLAT NOMOR)    //
class CarAttributesModel {
  final String pabrikan; // Contoh: Toyota, Honda, Mitsubishi
  final String merkMobil; // Contoh: Innova Reborn Venturer, CR-V Turbo
  final String tahun; // Contoh: 2021
  final String warna; // Contoh: Hitam Metalik
  final String transmisi; // 'Matic' atau 'Manual' (Default: 'Matic')
  final String nomorPolisi; // Contoh: B 1234 ABC / L 1234 XX (Plat Nomor)
  final String suratSurat; // Default: 'Lengkap'
  final bool pajakOn; // Default: true (Pajak Hidup / On)
  final String keteranganLainnya; // Opsional, maks 200 karakter

  const CarAttributesModel({
    required this.pabrikan,
    required this.merkMobil,
    required this.tahun,
    required this.warna,
    this.transmisi = 'Matic',
    this.nomorPolisi = '',
    this.suratSurat = 'Lengkap',
    this.pajakOn = true,
    this.keteranganLainnya = '',
  });

  factory CarAttributesModel.fromMap(Map<String, dynamic> map) {
    return CarAttributesModel(
      pabrikan: map['pabrikan'] ?? '',
      merkMobil: map['merk_mobil'] ?? '',
      tahun: map['tahun']?.toString() ?? '',
      warna: map['warna'] ?? '',
      transmisi: map['transmisi'] ?? 'Matic',
      nomorPolisi: map['nomor_polisi'] ?? '',
      suratSurat: map['surat_surat'] ?? 'Lengkap',
      pajakOn: map['pajak_on'] ?? true,
      keteranganLainnya: map['keterangan_lainnya'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'pabrikan': pabrikan.trim(),
      'merk_mobil': merkMobil.trim(),
      'tahun': tahun.trim(),
      'warna': warna.trim(),
      'transmisi': transmisi.trim(),
      'nomor_polisi': nomorPolisi.trim().toUpperCase(),
      'surat_surat': suratSurat.trim(),
      'pajak_on': pajakOn,
      'keterangan_lainnya': keteranganLainnya.trim(),
    };
  }

  String get summaryTitle => '$pabrikan $merkMobil $transmisi $tahun $warna'.trim();
}
//............................................................................//

//No ke-4....................................................................//
//MODEL PRODUK MARKETPLACE BERHIERARKI (17 KATEGORI + SELLER PROVINCE & CC)  //
class MarketplaceProductModel {
  final String id; // Document ID Produk
  final String sellerId; // [JANGKAR INDUK]: ID Toko Resmi di marketplace/{sellerId}
  final String sellerName;
  final String sellerPhone;
  final String sellerAvatarUrl;
  final String sellerCity;
  final String sellerProvince; // [BARU]: Provinsi Toko Showroom Seller
  final String category; // 1 dari 17 Kategori Resmi
  final String subCategory; // Default string kosong
  final String title;
  final double price;
  final List<String> imageUrls; // Minimal 5 foto, Maksimal 8 foto (Portrait 9:16)
  final String narrativeScript; // Hasil racikan Gemini AI + Pantun (Maks 500 karakter)
  final String audioUrl; // File MP3 narasi hasil Text-to-Speech
  final VocalType vocalType; // VocalType.pria atau VocalType.wanita
  final double audioDurationSeconds; // Durasi audio untuk timer sinkronisasi foto
  final Map<String, dynamic> attributes; // Menampung CarAttributesModel.toMap()
  final String status; // 'PROCESSING', 'READY', 'SOLD_OUT', 'INACTIVE'
  final int viewsCount;
  final int sharesCount;
  final int likesCount;
  final Map<String, String>? subtitles; // [BARU]: Peta URL WebVTT {"id": "url...", "en": "url..."}
  final DateTime createdAt;
  final DateTime? updatedAt;

  const MarketplaceProductModel({
    required this.id,
    required this.sellerId,
    required this.sellerName,
    required this.sellerPhone,
    this.sellerAvatarUrl = '',
    this.sellerCity = '',
    this.sellerProvince = '',
    required this.category,
    this.subCategory = '',
    required this.title,
    required this.price,
    required this.imageUrls,
    this.narrativeScript = '',
    this.audioUrl = '',
    this.vocalType = VocalType.pria,
    this.audioDurationSeconds = 0.0,
    required this.attributes,
    this.status = 'PROCESSING',
    this.viewsCount = 0,
    this.sharesCount = 0,
    this.likesCount = 0,
    this.subtitles,
    required this.createdAt,
    this.updatedAt,
  });

  CarAttributesModel get carAttributes => CarAttributesModel.fromMap(attributes);

  /// [CERDAS & EKSKLUSIF]: Deteksi murni penawaran layanan JASA (Anti-Regresi Barang & Properti)
  bool get isServiceProduct {
    // 1. Jika produk barang umum (memiliki jenis_produk atau stok), PASTI BUKAN JASA!
    if (attributes.containsKey('jenis_produk') || attributes.containsKey('stok')) {
      return false;
    }

    // 2. Jika kendaraan atau properti, PASTI BUKAN JASA!
    if (attributes.containsKey('nomor_polisi') ||
        attributes.containsKey('jenis_properti') ||
        attributes.containsKey('luas_tanah')) {
      return false;
    }

    // 3. Murni kriteria layanan jasa
    final cat = category.toLowerCase().trim();
    if (cat == 'jasa' || cat.contains('jasa') || cat.contains('service')) return true;

    final jenisJasa = attributes['jenis_jasa']?.toString().trim() ?? '';
    if (jenisJasa.isNotEmpty) return true;

    return false;
  }

  bool get isReady => status == 'READY' && audioUrl.isNotEmpty && imageUrls.isNotEmpty;

  /// [PROTEKSI DUAL]: Hanya produk Jasa yang tidak bisa Sold Out, produk Barang/Kendaraan/Properti tetap bisa Sold Out
  bool get isSoldOut => !isServiceProduct && status == 'SOLD_OUT';

  bool get hasSubtitles => subtitles != null && subtitles!.isNotEmpty;

  factory MarketplaceProductModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return MarketplaceProductModel.fromMap(data, doc.id);
  }

  factory MarketplaceProductModel.fromMap(Map<String, dynamic> map, String docId) {
    DateTime parsedDate;
    if (map['created_at'] is Timestamp) {
      parsedDate = (map['created_at'] as Timestamp).toDate();
    } else if (map['created_at'] is String) {
      parsedDate = DateTime.tryParse(map['created_at']) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    final rawImages = map['image_urls'];
    List<String> parsedImages = [];
    if (rawImages is List) {
      parsedImages = rawImages.map((e) => e.toString()).toList();
    }

    // Deserialisasi Peta Subtitle (Aman dari null pointer)
    Map<String, String>? parsedSubtitles;
    if (map['subtitles'] != null && map['subtitles'] is Map) {
      parsedSubtitles = Map<String, String>.from(
        (map['subtitles'] as Map).map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        ),
      );
    }

    return MarketplaceProductModel(
      id: docId,
      sellerId: map['seller_id']?.toString() ?? '',
      sellerName: map['seller_name'] ?? 'Penjual',
      sellerPhone: map['seller_phone'] ?? '',
      sellerAvatarUrl: map['seller_avatar_url'] ?? '',
      sellerCity: map['seller_city'] ?? '',
      sellerProvince: map['seller_province'] ?? map['province'] ?? '',
      category: map['category'] ?? MarketplaceCategoryRegistry.categoryKendaraanRoda4,
      subCategory: map['sub_category'] ?? '',
      title: map['title'] ?? '',
      price: (map['price'] is num) ? (map['price'] as num).toDouble() : 0.0,
      imageUrls: parsedImages,
      narrativeScript: map['narrative_script'] ?? '',
      audioUrl: map['audio_url'] ?? '',
      vocalType: VocalTypeExtension.fromString(map['vocal_type']),
      audioDurationSeconds: (map['audio_duration_seconds'] is num)
          ? (map['audio_duration_seconds'] as num).toDouble()
          : 0.0,
      attributes: (map['attributes'] is Map) ? Map<String, dynamic>.from(map['attributes']) : {},
      status: map['status'] ?? 'PROCESSING',
      viewsCount: (map['views_count'] as num?)?.toInt() ?? 0,
      sharesCount: (map['shares_count'] as num?)?.toInt() ?? 0,
      likesCount: (map['likes_count'] as num?)?.toInt() ?? 0,
      subtitles: parsedSubtitles,
      createdAt: parsedDate,
      updatedAt: (map['updated_at'] is Timestamp) ? (map['updated_at'] as Timestamp).toDate() : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'seller_id': sellerId,
      'seller_name': sellerName,
      'seller_phone': sellerPhone,
      'seller_avatar_url': sellerAvatarUrl,
      'seller_city': sellerCity,
      'seller_province': sellerProvince,
      'category': category,
      'sub_category': subCategory,
      'title': title,
      'price': price,
      'image_urls': imageUrls,
      'narrative_script': narrativeScript,
      'audio_url': audioUrl,
      'vocal_type': vocalType.code,
      'audio_duration_seconds': audioDurationSeconds,
      'attributes': attributes,
      'status': status,
      'views_count': viewsCount,
      'shares_count': sharesCount,
      'likes_count': likesCount,
      'subtitles': subtitles,
      'created_at': Timestamp.fromDate(createdAt),
      'updated_at': FieldValue.serverTimestamp(),
    };
  }

  MarketplaceProductModel copyWith({
    String? id,
    String? sellerId,
    String? sellerName,
    String? sellerPhone,
    String? sellerAvatarUrl,
    String? sellerCity,
    String? sellerProvince,
    String? category,
    String? subCategory,
    String? title,
    double? price,
    List<String>? imageUrls,
    String? narrativeScript,
    String? audioUrl,
    VocalType? vocalType,
    double? audioDurationSeconds,
    Map<String, dynamic>? attributes,
    String? status,
    int? viewsCount,
    int? sharesCount,
    int? likesCount,
    Map<String, String>? subtitles,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return MarketplaceProductModel(
      id: id ?? this.id,
      sellerId: sellerId ?? this.sellerId,
      sellerName: sellerName ?? this.sellerName,
      sellerPhone: sellerPhone ?? this.sellerPhone,
      sellerAvatarUrl: sellerAvatarUrl ?? this.sellerAvatarUrl,
      sellerCity: sellerCity ?? this.sellerCity,
      sellerProvince: sellerProvince ?? this.sellerProvince,
      category: category ?? this.category,
      subCategory: subCategory ?? this.subCategory,
      title: title ?? this.title,
      price: price ?? this.price,
      imageUrls: imageUrls ?? this.imageUrls,
      narrativeScript: narrativeScript ?? this.narrativeScript,
      audioUrl: audioUrl ?? this.audioUrl,
      vocalType: vocalType ?? this.vocalType,
      audioDurationSeconds: audioDurationSeconds ?? this.audioDurationSeconds,
      attributes: attributes ?? this.attributes,
      status: status ?? this.status,
      viewsCount: viewsCount ?? this.viewsCount,
      sharesCount: sharesCount ?? this.sharesCount,
      likesCount: likesCount ?? this.likesCount,
      subtitles: subtitles ?? this.subtitles,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
//............................................................................//

//No ke-5....................................................................//
//MODEL PERMOHONAN HAPUS PRODUK MARKETPLACE (ADMIN & SUB-ADMIN APPROVAL)     //
class MarketplaceDeleteRequestModel {
  final String id; // Document ID Tiket Permohonan
  final String productId; // ID Produk yang diajukan untuk dihapus
  final String sellerId; // ID Toko Pemilik Produk
  final String sellerName; // Nama Toko
  final String productTitle; // Judul Produk
  final double productPrice; // Harga Jual Produk
  final String productImageUrl; // Foto Utama Produk
  final String category; // Kategori Produk
  final String sellerCity; // Kota Lokasi Toko
  final String deleteReason; // Alasan Penghapusan oleh Seller
  final String status; // 'PENDING', 'APPROVED', 'REJECTED'
  final DateTime createdAt;
  final DateTime? reviewedAt;
  final String? reviewedBy; // Email Admin/Sub-Admin Peninjau
  final String? rejectReason; // Alasan Penolakan dari Admin/Sub-Admin

  const MarketplaceDeleteRequestModel({
    required this.id,
    required this.productId,
    required this.sellerId,
    required this.sellerName,
    required this.productTitle,
    required this.productPrice,
    this.productImageUrl = '',
    this.category = '',
    this.sellerCity = '',
    required this.deleteReason,
    this.status = 'PENDING',
    required this.createdAt,
    this.reviewedAt,
    this.reviewedBy,
    this.rejectReason,
  });

  bool get isPending => status == 'PENDING';
  bool get isApproved => status == 'APPROVED';
  bool get isRejected => status == 'REJECTED';

  factory MarketplaceDeleteRequestModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return MarketplaceDeleteRequestModel.fromMap(data, doc.id);
  }

  factory MarketplaceDeleteRequestModel.fromMap(Map<String, dynamic> map, String docId) {
    DateTime parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      return DateTime.now();
    }

    return MarketplaceDeleteRequestModel(
      id: docId,
      productId: map['product_id']?.toString() ?? '',
      sellerId: map['seller_id']?.toString() ?? '',
      sellerName: map['seller_name']?.toString() ?? 'Toko',
      productTitle: map['product_title']?.toString() ?? 'Produk',
      productPrice: (map['product_price'] is num) ? (map['product_price'] as num).toDouble() : 0.0,
      productImageUrl: map['product_image_url']?.toString() ?? '',
      category: map['category']?.toString() ?? '',
      sellerCity: map['seller_city']?.toString() ?? '',
      deleteReason: map['delete_reason']?.toString() ?? '',
      status: map['status']?.toString() ?? 'PENDING',
      createdAt: parseDate(map['created_at']),
      reviewedAt: map['reviewed_at'] != null ? parseDate(map['reviewed_at']) : null,
      reviewedBy: map['reviewed_by']?.toString(),
      rejectReason: map['reject_reason']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'request_id': id,
      'product_id': productId,
      'seller_id': sellerId,
      'seller_name': sellerName,
      'product_title': productTitle,
      'product_price': productPrice,
      'product_image_url': productImageUrl,
      'category': category,
      'seller_city': sellerCity,
      'delete_reason': deleteReason,
      'status': status,
      'created_at': Timestamp.fromDate(createdAt),
      'reviewed_at': reviewedAt != null ? Timestamp.fromDate(reviewedAt!) : null,
      'reviewed_by': reviewedBy,
      'reject_reason': rejectReason,
    };
  }
}
//............................................................................//