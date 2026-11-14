//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/services/                         //
// FILE: FIRESTORE_MARKETPLACE_SERVICE.DART                                   //
// SERVICE MARKETPLACE BERHIERARKI (SELLER ID INDUK & COLLECTION GROUP PROD)  //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/marketplace_model.dart';
//............................................................................//

//No ke-2....................................................................//
//SERVICE DEFINITION & HIERARCHICAL DATABASE CONSTANTS                       //
class FirestoreMarketplaceService {
  static final FirestoreMarketplaceService _instance =
      FirestoreMarketplaceService._internal();

  factory FirestoreMarketplaceService({FirebaseFirestore? firestore}) => _instance;

  FirestoreMarketplaceService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Konstanta Koleksi Berjenjang (Persis Standar MyTube)
  static const String colMarketplace = 'marketplace'; // Koleksi Induk Toko Seller
  static const String subColProducts = 'products'; // Sub-Koleksi Produk Unit
  static const String colUsers = 'users'; // Dokumen Akun Pengguna Majiku
  static const String subColLikes = 'likes';
  static const String subColSaves = 'marketplace_saves';
//............................................................................//

//No ke-3....................................................................//
//RBAC GATEWAYS & AUTO-HEALING SELLER (PIPA MURNI ROLE PENGGUNA)             //
  /// Memeriksa apakah pengguna memiliki hak akses sebagai Seller atau Admin
  Future<bool> checkIsAuthorizedSeller(String userId) async {
    if (userId.isEmpty) return false;
    try {
      final userDoc = await _firestore.collection(colUsers).doc(userId).get();
      if (userDoc.exists) {
        final userData = userDoc.data() ?? {};
        final role = userData['role']?.toString().toLowerCase();
        final isAdmin = userData['is_admin'] == true || role == 'admin';
        final isSeller = userData['is_seller'] == true || role == 'seller';
        final sellerId = userData['seller_id']?.toString() ?? '';

        if (isAdmin || isSeller || sellerId.trim().isNotEmpty) {
          return true;
        }
      }

      // Cek dokumen di koleksi marketplace jika dicatat dengan ID berupa UID
      final sellerDoc = await _firestore.collection(colMarketplace).doc(userId).get();
      if (sellerDoc.exists && sellerDoc.data()?['is_verified'] == true) {
        return true;
      }

      return false;
    } catch (e) {
      debugPrint('[MARKETPLACE RBAC ERROR]: $e');
      return false;
    }
  }
//............................................................................//

//No ke-4....................................................................//
//SELLER STORE PROFILE MANAGEMENT (NAMA BISNIS, 17 KATEGORI & LOKASI WILAYAH)//
  /// Mengambil profil toko seller dengan resolver bertingkat: sellerId -> users/{uid} -> Email
  Future<MarketplaceSellerModel?> getSellerProfile(
    String email, {
    String? userId,
    String? sellerId,
  }) async {
    final cleanEmail = email.trim().toLowerCase();

    try {
      // 1. Prioritas Utama: Cari via sellerId abadi
      if (sellerId != null && sellerId.trim().isNotEmpty) {
        final doc = await _firestore.collection(colMarketplace).doc(sellerId.trim()).get();
        if (doc.exists) {
          return MarketplaceSellerModel.fromFirestore(doc);
        }
      }

      // 2. Prioritas Kedua: Cari via userId -> Cek field seller_id di users/{uid}
      if (userId != null && userId.trim().isNotEmpty) {
        final userDoc = await _firestore.collection(colUsers).doc(userId.trim()).get();
        if (userDoc.exists) {
          final mappedSellerId = userDoc.data()?['seller_id']?.toString();
          if (mappedSellerId != null && mappedSellerId.isNotEmpty) {
            final sellerDoc = await _firestore.collection(colMarketplace).doc(mappedSellerId).get();
            if (sellerDoc.exists) {
              return MarketplaceSellerModel.fromFirestore(sellerDoc);
            }
          }
        }

        // Cari via query field owner_uid di marketplace
        final qSnap = await _firestore
            .collection(colMarketplace)
            .where('owner_uid', isEqualTo: userId.trim())
            .limit(1)
            .get();
        if (qSnap.docs.isNotEmpty) {
          return MarketplaceSellerModel.fromFirestore(qSnap.docs.first);
        }

        // Fallback dokumen toko bernama UID
        final uidDoc = await _firestore.collection(colMarketplace).doc(userId.trim()).get();
        if (uidDoc.exists) {
          return MarketplaceSellerModel.fromFirestore(uidDoc);
        }
      }

      // 3. Prioritas Ketiga: Fallback via Email
      if (cleanEmail.isNotEmpty) {
        final directEmailDoc = await _firestore.collection(colMarketplace).doc(cleanEmail).get();
        if (directEmailDoc.exists) {
          return MarketplaceSellerModel.fromFirestore(directEmailDoc);
        }

        final emailSnap = await _firestore
            .collection(colMarketplace)
            .where('email', isEqualTo: cleanEmail)
            .limit(1)
            .get();
        if (emailSnap.docs.isNotEmpty) {
          return MarketplaceSellerModel.fromFirestore(emailSnap.docs.first);
        }
      }

      return null;
    } catch (e) {
      debugPrint('[MARKETPLACE GET PROFILE ERROR]: $e');
      return null;
    }
  }

  /// Stream profil toko seller secara realtime
  Stream<MarketplaceSellerModel?> streamSellerProfile(String docKey) {
    if (docKey.isEmpty) return Stream.value(null);
    return _firestore.collection(colMarketplace).doc(docKey).snapshots().map((doc) {
      if (doc.exists) {
        return MarketplaceSellerModel.fromFirestore(doc);
      }
      return null;
    });
  }

  /// Menyimpan/Memperbarui profil toko seller dan mengunci ke users/{uid}
  Future<void> saveSellerProfile(MarketplaceSellerModel seller) async {
    final docKey = seller.sellerId.isNotEmpty ? seller.sellerId : seller.id;
    if (docKey.isEmpty) return;

    await _firestore.collection(colMarketplace).doc(docKey).set(
          seller.toMap(),
          SetOptions(merge: true),
        );

    // Sinkronkan seller_id ke dokumen users/{ownerUid}
    if (seller.ownerUid.isNotEmpty) {
      try {
        await _firestore.collection(colUsers).doc(seller.ownerUid).set({
          'seller_id': docKey,
          'is_seller': true,
          'role': 'seller',
        }, SetOptions(merge: true));
      } catch (_) {}
    }
  }

  /// Mengunci dan menyimpan profil bisnis seller (Tanpa Sub-Kategori)
  Future<bool> lockSellerNiche({
    required String uid,
    required String storeName,
    required String businessCategory,
    required String country,
    required String province,
    required String city,
    required String district,
    required String address,
    required String googleMapsUrl,
    required String phoneNumber,
    String? email,
    String? avatarUrl,
  }) async {
    try {
      final user = _auth.currentUser;
      final effectiveEmail = (email != null && email.isNotEmpty) ? email : (user?.email ?? '');

      // Cek apakah user sudah punya seller_id
      String sellerId = '';
      final userDoc = await _firestore.collection(colUsers).doc(uid).get();
      if (userDoc.exists) {
        sellerId = userDoc.data()?['seller_id']?.toString() ?? '';
      }

      // Jika belum ada, buat Auto-ID baru di koleksi marketplace
      if (sellerId.isEmpty) {
        sellerId = _firestore.collection(colMarketplace).doc().id;
      }

      final rawHandle = storeName.toLowerCase().replaceAll(RegExp(r'\s+'), '_').replaceAll(RegExp(r'[^a-z0-9_]'), '');

      final updatedSeller = MarketplaceSellerModel(
        id: sellerId,
        ownerUid: uid,
        email: effectiveEmail,
        storeName: storeName.trim(),
        handle: '@$rawHandle',
        businessCategory: businessCategory.trim(),
        country: country.trim(),
        province: province.trim(),
        city: city.trim(),
        district: district.trim(),
        address: address.trim(),
        googleMapsUrl: googleMapsUrl.trim(),
        phoneNumber: phoneNumber.trim(),
        avatarUrl: avatarUrl ?? (user?.photoURL ?? ''),
        isNicheLocked: true,
        isVerified: true,
        createdAt: DateTime.now(),
      );

      await saveSellerProfile(updatedSeller);
      return true;
    } catch (e) {
      debugPrint('[MARKETPLACE LOCK NICHE ERROR]: $e');
      return false;
    }
  }
//............................................................................//

//No ke-5....................................................................//
//STORAGE UPLOADER, CATEGORY SLUG GENERATOR & HIERARCHICAL PRODUCT CREATION  //
  /// Menghasilkan slug nama folder produk yang informatif & unik berdasarkan kategori
  /// Contoh Otomotif Roda 4: Toyota-Innova_Zenix-Hitam-2024-B1234XYZ_a8K9x
  String generateProductFolderSlug({
    required String category,
    required String productId,
    required Map<String, dynamic> attributes,
    String? fallbackTitle,
  }) {
    final shortId = productId.length > 6
        ? productId.substring(productId.length - 6)
        : productId;

    String sanitize(String input) {
      return input
          .trim()
          .replaceAll(RegExp(r'\s+'), '_')
          .replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '');
    }

    final cleanCategory = category.trim().toLowerCase();

    // 1. KATEGORI: KENDARAAN RODA 4 (OTOMOTIF MOBIL)
    if (cleanCategory.contains('mobil') ||
        cleanCategory.contains('roda 4') ||
        cleanCategory.contains('roda_4')) {
      final pabrikan = sanitize(attributes['pabrikan']?.toString() ?? 'Mobil');
      final model = sanitize(attributes['merk_mobil']?.toString() ??
          attributes['merkMobil']?.toString() ??
          '');
      final warna = sanitize(attributes['warna']?.toString() ?? '');
      final tahun = sanitize(attributes['tahun']?.toString() ?? '');
      final plat = sanitize(attributes['nomor_polisi']?.toString() ??
          attributes['nomorPolisi']?.toString() ??
          '');

      final parts = [pabrikan, model, warna, tahun, plat]
          .where((p) => p.isNotEmpty)
          .toList();
      final slugCore = parts.isNotEmpty ? parts.join('-') : 'Unit_Mobil';
      return '${slugCore}_$shortId';
    }

    // 2. KATEGORI: KENDARAAN RODA 2 (MOTOR) - MASA DEPAN
    if (cleanCategory.contains('motor') ||
        cleanCategory.contains('roda 2') ||
        cleanCategory.contains('roda_2')) {
      final pabrikan = sanitize(attributes['pabrikan']?.toString() ?? 'Motor');
      final model = sanitize(attributes['merk_motor']?.toString() ??
          attributes['merkMotor']?.toString() ??
          '');
      final warna = sanitize(attributes['warna']?.toString() ?? '');
      final tahun = sanitize(attributes['tahun']?.toString() ?? '');
      final plat = sanitize(attributes['nomor_polisi']?.toString() ??
          attributes['nomorPolisi']?.toString() ??
          '');

      final parts = [pabrikan, model, warna, tahun, plat]
          .where((p) => p.isNotEmpty)
          .toList();
      final slugCore = parts.isNotEmpty ? parts.join('-') : 'Unit_Motor';
      return '${slugCore}_$shortId';
    }

    // 3. KATEGORI LAINNYA (FALLBACK UMUM)
    final titleBase = sanitize(fallbackTitle != null && fallbackTitle.trim().isNotEmpty
        ? fallbackTitle
        : (attributes['title']?.toString() ?? 'Produk'));
    return '${titleBase}_$shortId';
  }

  /// Menghasilkan ID unik produk baru di Firestore toko seller
  String generateNewProductId({required String sellerId}) {
    final cleanSellerId = sellerId.trim();
    if (cleanSellerId.isEmpty) {
      throw Exception('Seller ID toko tidak boleh kosong.');
    }
    return _firestore
        .collection(colMarketplace)
        .doc(cleanSellerId)
        .collection(subColProducts)
        .doc()
        .id;
  }

  /// Mengunggah daftar foto portrait berbasis bytes (Uint8List) ke folder produk informatif di Storage toko
  Future<List<String>> uploadProductImages({
    required String sellerId,
    required String folderSlug,
    required List<Uint8List> imageBytesList,
  }) async {
    final cleanSellerId = sellerId.trim();
    final cleanFolderSlug = folderSlug.trim();

    if (cleanSellerId.isEmpty) {
      throw Exception('Gagal upload: Seller ID toko tidak boleh kosong.');
    }
    if (cleanFolderSlug.isEmpty) {
      throw Exception('Gagal upload: Nama folder produk tidak boleh kosong.');
    }

    final List<String> downloadUrls = [];

    for (int i = 0; i < imageBytesList.length; i++) {
      try {
        final bytes = imageBytesList[i];
        final fileName = 'photo_${i + 1}_${DateTime.now().millisecondsSinceEpoch}.jpg';
        // Path Terstruktur: marketplace/{sellerId}/{folderSlug}/photos/...
        final storagePath = 'marketplace/$cleanSellerId/$cleanFolderSlug/photos/$fileName';

        final ref = _storage.ref().child(storagePath);

        // [CLEAN METADATA STANDAR MYTUBE]: Mencegah penolakan CORS preflight di browser Web
        final metadata = SettableMetadata(contentType: 'image/jpeg');

        final uploadTask = await ref.putData(bytes, metadata);
        final downloadUrl = await uploadTask.ref.getDownloadURL();
        downloadUrls.add(downloadUrl);
      } catch (e) {
        debugPrint('[MARKETPLACE STORAGE ERROR] Foto ke-$i: $e');
        rethrow;
      }
    }

    return downloadUrls;
  }

  /// Membuat entri produk baru di sub-koleksi: marketplace/{sellerId}/products/{productId}
  Future<String> createMarketplaceProduct({
    required MarketplaceSellerModel seller,
    required String title,
    required double price,
    required List<String> imageUrls,
    required VocalType vocalType,
    required Map<String, dynamic> attributes,
    String? productId,
    String? folderSlug,
  }) async {
    final sellerKey = seller.sellerId.isNotEmpty ? seller.sellerId : seller.id;
    if (sellerKey.isEmpty) throw Exception('Seller ID toko tidak boleh kosong.');

    try {
      final docRef = (productId != null && productId.trim().isNotEmpty)
          ? _firestore
              .collection(colMarketplace)
              .doc(sellerKey)
              .collection(subColProducts)
              .doc(productId.trim())
          : _firestore
              .collection(colMarketplace)
              .doc(sellerKey)
              .collection(subColProducts)
              .doc();

      final String effectiveProductId = docRef.id;

      // Sisipkan nama folder slug ke attributes agar backend AI mengetahui folder Storage yang tepat
      final updatedAttributes = Map<String, dynamic>.from(attributes);
      if (folderSlug != null && folderSlug.trim().isNotEmpty) {
        updatedAttributes['storage_folder_slug'] = folderSlug.trim();
      }

      final newProduct = MarketplaceProductModel(
        id: effectiveProductId,
        sellerId: sellerKey,
        sellerName: seller.storeName,
        sellerPhone: seller.phoneNumber,
        sellerAvatarUrl: seller.avatarUrl,
        sellerCity: seller.city,
        category: seller.businessCategory,
        subCategory: '', // Kategori tunggal resmi tanpa sub-kategori
        title: title.trim(),
        price: price,
        imageUrls: imageUrls,
        vocalType: vocalType,
        attributes: updatedAttributes,
        status: 'PROCESSING', // Menunggu proses narasi promosi Gemini AI & TTS
        createdAt: DateTime.now(),
      );

      // Simpan produk ke sub-koleksi
      await docRef.set(newProduct.toMap());

      // Increment agregasi total produk di dokumen induk toko
      try {
        await _firestore.collection(colMarketplace).doc(sellerKey).update({
          'total_products': FieldValue.increment(1),
          'updated_at': FieldValue.serverTimestamp(),
        });
      } catch (_) {}

      return effectiveProductId;
    } catch (e) {
      debugPrint('[MARKETPLACE CREATE ERROR]: $e');
      rethrow;
    }
  }
//............................................................................//

//No ke-6....................................................................//
//GLOBAL CATALOG QUERIES (COLLECTION GROUP), VIEWS & METRICS TRACKING        //
  /// Mengambil daftar seluruh produk katalog secara global (Query Paralel Beranda 3 Seksi)
  Future<List<MarketplaceProductModel>> fetchHomeProducts({int limit = 60}) async {
    try {
      final snapshot = await _firestore
          .collectionGroup(subColProducts)
          .where('status', isEqualTo: 'READY')
          .orderBy('created_at', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs
          .map((doc) => MarketplaceProductModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      debugPrint('[MARKETPLACE FETCH HOME ERROR]: $e');
      return [];
    }
  }

  /// Stream feed katalog produk siap tayang secara realtime (Query Collection Group)
  Stream<List<MarketplaceProductModel>> streamReadyProducts({
    String? category,
    String? subCategory,
    int limit = 50,
  }) {
    Query query = _firestore
        .collectionGroup(subColProducts)
        .where('status', isEqualTo: 'READY')
        .orderBy('created_at', descending: true);

    if (category != null && category.isNotEmpty) {
      query = query.where('category', isEqualTo: category);
    }

    if (subCategory != null && subCategory.isNotEmpty) {
      query = query.where('sub_category', isEqualTo: subCategory);
    }

    return query.limit(limit).snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => MarketplaceProductModel.fromFirestore(doc))
          .toList();
    });
  }

  /// Stream seluruh produk milik seller tertentu (Aktif, Terjual, Sedang Diproses)
  Stream<List<MarketplaceProductModel>> streamSellerProducts(String sellerId) {
    if (sellerId.isEmpty) return Stream.value([]);
    return _firestore
        .collection(colMarketplace)
        .doc(sellerId)
        .collection(subColProducts)
        .orderBy('created_at', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => MarketplaceProductModel.fromFirestore(doc))
          .toList();
    });
  }

  /// Helper Pencari Dokumen Produk Lintas Toko
  Future<DocumentReference?> _resolveProductDocRef(String productId, {String? sellerId}) async {
    if (productId.isEmpty) return null;

    // 1. Prioritas Utama: Cari di bawah toko sellerId langsung
    if (sellerId != null && sellerId.isNotEmpty) {
      final ref = _firestore.collection(colMarketplace).doc(sellerId).collection(subColProducts).doc(productId);
      final snap = await ref.get();
      if (snap.exists) return ref;
    }

    // 2. Fallback: Cari via collectionGroup
    try {
      final qSnap = await _firestore.collectionGroup(subColProducts).where(FieldPath.documentId, isEqualTo: productId).limit(1).get();
      if (qSnap.docs.isNotEmpty) {
        return qSnap.docs.first.reference;
      }
    } catch (_) {}
    return null;
  }

  /// Mengubah status ketersediaan produk (Tersedia / Terjual)
  Future<void> toggleProductSoldStatus(String productId, bool isSold, {String? sellerId}) async {
    final docRef = await _resolveProductDocRef(productId, sellerId: sellerId);
    if (docRef == null) return;

    await docRef.update({
      'status': isSold ? 'SOLD_OUT' : 'READY',
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  /// Menghapus produk dari etalase seller & mengurangi counter total unit
  Future<void> deleteProduct(String productId, {required String sellerId}) async {
    final docRef = await _resolveProductDocRef(productId, sellerId: sellerId);
    if (docRef == null) return;

    await docRef.delete();

    // Kurangi counter total produk di dokumen toko
    if (sellerId.isNotEmpty) {
      try {
        await _firestore.collection(colMarketplace).doc(sellerId).update({
          'total_products': FieldValue.increment(-1),
          'updated_at': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
  }

  /// Mencatat penambahan jumlah tayangan (Views) di sisi produk dan sisi toko secara atomik
  Future<void> incrementProductViews(String productId, {String? sellerId}) async {
    if (productId.isEmpty) return;
    try {
      final docRef = await _resolveProductDocRef(productId, sellerId: sellerId);
      if (docRef != null) {
        await docRef.update({'views_count': FieldValue.increment(1)});

        // Catat ke dokumen toko seller induk
        final effectiveSellerId = sellerId ?? docRef.parent.parent?.id;
        if (effectiveSellerId != null && effectiveSellerId.isNotEmpty) {
          try {
            await _firestore.collection(colMarketplace).doc(effectiveSellerId).update({
              'total_views': FieldValue.increment(1),
            });
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  /// Mencatat penambahan jumlah bagikan (Shares)
  Future<void> incrementProductShares(String productId, {String? sellerId}) async {
    if (productId.isEmpty) return;
    try {
      final docRef = await _resolveProductDocRef(productId, sellerId: sellerId);
      if (docRef != null) {
        await docRef.update({'shares_count': FieldValue.increment(1)});
      }
    } catch (_) {}
  }
}
//............................................................................//