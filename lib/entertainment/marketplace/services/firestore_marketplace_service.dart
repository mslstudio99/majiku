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
  static const String colMarketplaceRequests = 'marketplace_delete_requests'; // Koleksi Tiket Permohonan Hapus Produk
//............................................................................//

//No ke-3....................................................................//
//RBAC GATEWAYS & AUTO-HEALING SELLER (PIPA MURNI ROLE PENGGUNA)             //
  /// Memeriksa apakah pengguna memiliki hak akses sebagai Seller atau Sub-Seller
  Future<bool> checkIsAuthorizedSeller(String userId, {String? userEmail}) async {
    if (userId.isEmpty) return false;
    try {
      final userDoc = await _firestore.collection(colUsers).doc(userId).get();
      if (userDoc.exists) {
        final userData = userDoc.data() ?? {};
        final role = userData['role']?.toString().toLowerCase() ?? '';
        final isAdmin = userData['is_admin'] == true || role.contains('admin');
        final isSeller = userData['is_seller'] == true || role.contains('seller');
        // [RESMI]: Deteksi peran sub-seller (dengan toleransi admin-seller lama)
        final isSubSeller = userData['is_sub_seller'] == true ||
            role.contains('sub-seller') ||
            userData['is_admin_seller'] == true ||
            role.contains('admin-seller');
        final sellerId = userData['seller_id']?.toString() ?? userData['managed_seller_id']?.toString() ?? '';

        if (isAdmin || isSeller || isSubSeller || sellerId.trim().isNotEmpty) {
          return true;
        }
      }

      // Cek dokumen di koleksi marketplace jika dicatat dengan ID berupa UID
      final sellerDoc = await _firestore.collection(colMarketplace).doc(userId).get();
      if (sellerDoc.exists && sellerDoc.data()?['is_verified'] == true) {
        return true;
      }

      // [RESMI]: Cek apakah email user terdaftar di salah satu toko sebagai Sub-Seller
      final cleanEmail = (userEmail ?? '').trim().toLowerCase();
      if (cleanEmail.isNotEmpty) {
        final qSnap = await _firestore
            .collection(colMarketplace)
            .where('sub_seller_emails', arrayContains: cleanEmail)
            .limit(1)
            .get();
        if (qSnap.docs.isNotEmpty) {
          return true;
        }

        // [ANTI-REGRESI FALLBACK]: Cek array admin_seller_emails jika ada data lama
        final oldSnap = await _firestore
            .collection(colMarketplace)
            .where('admin_seller_emails', arrayContains: cleanEmail)
            .limit(1)
            .get();
        if (oldSnap.docs.isNotEmpty) {
          return true;
        }
      }

      return false;
    } catch (e) {
      debugPrint('[MARKETPLACE RBAC ERROR]: $e');
      return false;
    }
  }
//............................................................................//

//No ke-4....................................................................//
//SELLER STORE PROFILE MANAGEMENT & SINGLE IMAGE STORAGE UPLOADER           //
  /// Mengambil profil toko seller dengan resolver bertingkat: sellerId -> userId -> email -> sub_seller_emails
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

      // 2. Prioritas Kedua: Cari via userId -> Cek field seller_id atau managed_seller_id di users/{uid}
      if (userId != null && userId.trim().isNotEmpty) {
        final userDoc = await _firestore.collection(colUsers).doc(userId.trim()).get();
        if (userDoc.exists) {
          final uData = userDoc.data() ?? {};
          final mappedSellerId = uData['seller_id']?.toString() ?? uData['managed_seller_id']?.toString();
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

      // 3. Prioritas Ketiga: Fallback via Email Pemilik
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

        // [RESMI]: Fallback Otomatis untuk SUB-SELLER -> Cari toko tempat email ditugaskan
        final subEmailSnap = await _firestore
            .collection(colMarketplace)
            .where('sub_seller_emails', arrayContains: cleanEmail)
            .limit(1)
            .get();
        if (subEmailSnap.docs.isNotEmpty) {
          return MarketplaceSellerModel.fromFirestore(subEmailSnap.docs.first);
        }

        // [ANTI-REGRESI FALLBACK]: Toleransi array admin_seller_emails lama
        final oldAdminSnap = await _firestore
            .collection(colMarketplace)
            .where('admin_seller_emails', arrayContains: cleanEmail)
            .limit(1)
            .get();
        if (oldAdminSnap.docs.isNotEmpty) {
          return MarketplaceSellerModel.fromFirestore(oldAdminSnap.docs.first);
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

  /// Menyimpan/Memperbarui profil toko seller, mengunci ke users/{uid},
  /// serta melakukan [CASCADING BATCH UPDATE] ke seluruh produk milik seller
  Future<void> saveSellerProfile(MarketplaceSellerModel seller) async {
    final docKey = seller.sellerId.isNotEmpty ? seller.sellerId : seller.id;
    if (docKey.isEmpty) return;

    // 1. Simpan Pembaruan Dokumen Induk Toko di marketplace/{sellerId}
    await _firestore.collection(colMarketplace).doc(docKey).set(
          seller.toMap(),
          SetOptions(merge: true),
        );

    // 2. Sinkronkan seller_id ke dokumen users/{ownerUid}
    if (seller.ownerUid.isNotEmpty) {
      try {
        await _firestore.collection(colUsers).doc(seller.ownerUid).set({
          'seller_id': docKey,
          'is_seller': true,
          'role': 'seller',
        }, SetOptions(merge: true));
      } catch (_) {}
    }

    // 3. [CASCADING BATCH UPDATE OTOMATIS]: Sinkronkan nama toko baru, avatar,
    // kota & provinsi ke seluruh dokumen produk yang pernah diunggah oleh seller ini
    try {
      final productsSnap = await _firestore
          .collection(colMarketplace)
          .doc(docKey)
          .collection(subColProducts)
          .get();

      if (productsSnap.docs.isNotEmpty) {
        const int chunkSize = 400;
        final docsList = productsSnap.docs;

        for (var i = 0; i < docsList.length; i += chunkSize) {
          final endIdx = (i + chunkSize > docsList.length) ? docsList.length : i + chunkSize;
          final chunk = docsList.sublist(i, endIdx);

          final batch = _firestore.batch();
          for (final doc in chunk) {
            batch.update(doc.reference, {
              'seller_name': seller.storeName.trim(),
              'seller_avatar_url': seller.avatarUrl,
              'seller_city': seller.city.trim(),
              'seller_province': seller.province.trim(),
              'updated_at': FieldValue.serverTimestamp(),
            });
          }
          await batch.commit();
        }
      }
    } catch (e) {
      debugPrint('[MARKETPLACE CASCADING UPDATE ERROR]: $e');
    }
  }

  /// Upload 1 foto profil atau 1 foto lokasi bisnis ke Storage (marketplace/{sellerId}/profile/)
  Future<String> uploadSellerSingleImage({
    required String sellerId,
    required String folderName,
    required Uint8List imageBytes,
  }) async {
    final cleanSellerId = sellerId.trim();
    if (cleanSellerId.isEmpty) {
      throw Exception('Gagal upload: Seller ID toko tidak boleh kosong.');
    }

    try {
      final fileName = '${folderName}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storagePath = 'marketplace/$cleanSellerId/profile/$fileName';

      final ref = _storage.ref().child(storagePath);
      final metadata = SettableMetadata(contentType: 'image/jpeg');

      final uploadTask = await ref.putData(imageBytes, metadata);
      return await uploadTask.ref.getDownloadURL();
    } catch (e) {
      debugPrint('[MARKETPLACE SELLER IMAGE UPLOAD ERROR]: $e');
      rethrow;
    }
  }

  /// Mengunci dan menyimpan profil bisnis seller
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
    String? businessPhotoUrl,
  }) async {
    try {
      final user = _auth.currentUser;
      final effectiveEmail = (email != null && email.isNotEmpty) ? email : (user?.email ?? '');

      String sellerId = '';
      final userDoc = await _firestore.collection(colUsers).doc(uid).get();
      if (userDoc.exists) {
        sellerId = userDoc.data()?['seller_id']?.toString() ?? '';
      }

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
        businessPhotoUrl: businessPhotoUrl ?? '',
        subSellerEmails: const [],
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

    // 2. KATEGORI: KENDARAAN RODA 2 (MOTOR)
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
        final storagePath = 'marketplace/$cleanSellerId/$cleanFolderSlug/photos/$fileName';

        final ref = _storage.ref().child(storagePath);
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

      final updatedAttributes = Map<String, dynamic>.from(attributes);
      if (folderSlug != null && folderSlug.trim().isNotEmpty) {
        updatedAttributes['storage_folder_slug'] = folderSlug.trim();
      }

      // [BARU & PENTING]: Salin negara toko seller ke attributes produk agar filter negara instan 0 ms
      updatedAttributes['seller_country'] = seller.country.trim().isNotEmpty
          ? seller.country.trim()
          : 'Indonesia 🇮🇩';

      final newProduct = MarketplaceProductModel(
        id: effectiveProductId,
        sellerId: sellerKey,
        sellerName: seller.storeName,
        sellerPhone: seller.phoneNumber,
        sellerAvatarUrl: seller.avatarUrl,
        sellerCity: seller.city,
        sellerProvince: seller.province,
        category: seller.businessCategory,
        subCategory: '',
        title: title.trim(),
        price: price,
        imageUrls: imageUrls,
        vocalType: vocalType,
        attributes: updatedAttributes,
        status: 'PROCESSING',
        createdAt: DateTime.now(),
      );

      await docRef.set(newProduct.toMap());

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
  /// Mengambil daftar seluruh produk katalog secara global (Mendukung READY & SOLD_OUT)
  Future<List<MarketplaceProductModel>> fetchHomeProducts({int limit = 60}) async {
    try {
      final snapshot = await _firestore
          .collectionGroup(subColProducts)
          .where('status', whereIn: ['READY', 'SOLD_OUT'])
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

  /// Stream feed katalog produk secara realtime (Mendukung Unit Aktif READY & Terjual SOLD_OUT)
  Stream<List<MarketplaceProductModel>> streamReadyProducts({
    String? category,
    String? subCategory,
    int limit = 60,
  }) {
    Query query = _firestore
        .collectionGroup(subColProducts)
        .where('status', whereIn: ['READY', 'SOLD_OUT'])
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

  /// Stream seluruh produk milik seller tertentu (Aktif, Terjual, Sedang Diproses, Menunggu Hapus)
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

    if (sellerId != null && sellerId.isNotEmpty) {
      final ref = _firestore.collection(colMarketplace).doc(sellerId).collection(subColProducts).doc(productId);
      final snap = await ref.get();
      if (snap.exists) return ref;
    }

    try {
      final qSnap = await _firestore.collectionGroup(subColProducts).where(FieldPath.documentId, isEqualTo: productId).limit(1).get();
      if (qSnap.docs.isNotEmpty) {
        return qSnap.docs.first.reference;
      }
    } catch (_) {}
    return null;
  }

  /// Memperbarui nominal harga jual produk secara langsung & aman
  Future<void> updateProductPrice(String productId, double newPrice, {String? sellerId}) async {
    if (productId.isEmpty || newPrice < 0) return;
    final docRef = await _resolveProductDocRef(productId, sellerId: sellerId);
    if (docRef == null) {
      throw Exception('Dokumen produk tidak ditemukan untuk pembaruan harga.');
    }

    await docRef.update({
      'price': newPrice,
      'updated_at': FieldValue.serverTimestamp(),
    });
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

  /// Menghapus produk secara permanen dari etalase seller & mengurangi counter total unit
  Future<void> deleteProduct(String productId, {required String sellerId}) async {
    final docRef = await _resolveProductDocRef(productId, sellerId: sellerId);
    if (docRef == null) return;

    await docRef.delete();

    if (sellerId.isNotEmpty) {
      try {
        await _firestore.collection(colMarketplace).doc(sellerId).update({
          'total_products': FieldValue.increment(-1),
          'updated_at': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
  }

  // =========================================================================
  // [ALUR PERSETUJUAN HAPUS PRODUK: SELLER PENGAJUAN & ADMIN/SUB-ADMIN APPROVAL]
  // =========================================================================

  /// [SELLER]: Mengajukan permohonan hapus produk ke Admin Pusat & Sub-Admin
  Future<void> requestDeleteProduct({
    required MarketplaceProductModel product,
    required String deleteReason,
    required String sellerId,
  }) async {
    final effectiveSellerId = sellerId.isNotEmpty ? sellerId : product.sellerId;
    if (effectiveSellerId.isEmpty || product.id.isEmpty) {
      throw Exception('ID Produk dan Seller ID tidak boleh kosong.');
    }

    // 1. Ubah status produk menjadi 'PENDING_DELETE' agar tidak tayang di feed umum
    final docRef = await _resolveProductDocRef(product.id, sellerId: effectiveSellerId);
    if (docRef != null) {
      await docRef.update({
        'status': 'PENDING_DELETE',
        'updated_at': FieldValue.serverTimestamp(),
      });
    }

    // 2. Buat dokumen tiket permohonan di koleksi marketplace_delete_requests
    final reqRef = _firestore.collection(colMarketplaceRequests).doc();
    final firstImg = product.imageUrls.isNotEmpty ? product.imageUrls.first : '';

    final deleteRequest = MarketplaceDeleteRequestModel(
      id: reqRef.id,
      productId: product.id,
      sellerId: effectiveSellerId,
      sellerName: product.sellerName,
      productTitle: product.title,
      productPrice: product.price,
      productImageUrl: firstImg,
      category: product.category,
      sellerCity: product.sellerCity,
      deleteReason: deleteReason.trim(),
      status: 'PENDING',
      createdAt: DateTime.now(),
    );

    await reqRef.set(deleteRequest.toMap());
  }

  /// [ADMIN & SUB-ADMIN]: Stream daftar tiket permohonan hapus produk secara realtime
  Stream<List<MarketplaceDeleteRequestModel>> streamDeleteRequests({String? statusFilter}) {
    Query query = _firestore
        .collection(colMarketplaceRequests)
        .orderBy('created_at', descending: true);

    if (statusFilter != null && statusFilter.isNotEmpty) {
      query = query.where('status', isEqualTo: statusFilter);
    }

    return query.snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => MarketplaceDeleteRequestModel.fromFirestore(doc))
          .toList();
    });
  }

  /// [ADMIN & SUB-ADMIN]: Menyetujui permohonan hapus produk -> Hapus permanen
  Future<void> approveDeleteRequest(
    MarketplaceDeleteRequestModel request, {
    required String adminEmail,
  }) async {
    // 1. Hapus produk secara permanen dari database etalase
    await deleteProduct(request.productId, sellerId: request.sellerId);

    // 2. Tandai tiket permohonan menjadi 'APPROVED'
    await _firestore.collection(colMarketplaceRequests).doc(request.id).update({
      'status': 'APPROVED',
      'reviewed_by': adminEmail,
      'reviewed_at': FieldValue.serverTimestamp(),
    });
  }

  /// [ADMIN & SUB-ADMIN]: Menolak permohonan hapus produk -> Kembalikan produk ke etalase
  Future<void> rejectDeleteRequest(
    String requestId, {
    required String adminEmail,
    String? rejectReason,
    required String productId,
    required String sellerId,
  }) async {
    // 1. Kembalikan status produk menjadi 'READY'
    final docRef = await _resolveProductDocRef(productId, sellerId: sellerId);
    if (docRef != null) {
      await docRef.update({
        'status': 'READY',
        'updated_at': FieldValue.serverTimestamp(),
      });
    }

    // 2. Tandai tiket permohonan menjadi 'REJECTED'
    await _firestore.collection(colMarketplaceRequests).doc(requestId).update({
      'status': 'REJECTED',
      'reject_reason': rejectReason?.trim() ?? '',
      'reviewed_by': adminEmail,
      'reviewed_at': FieldValue.serverTimestamp(),
    });
  }

  /// Mencatat penambahan jumlah tayangan (Views) di sisi produk dan sisi toko secara atomik
  Future<void> incrementProductViews(String productId, {String? sellerId}) async {
    if (productId.isEmpty) return;
    try {
      final docRef = await _resolveProductDocRef(productId, sellerId: sellerId);
      if (docRef != null) {
        await docRef.update({'views_count': FieldValue.increment(1)});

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

  /// Mengambil data provinsi toko seller dari dokumen induk (marketplace/{sellerId})
  Future<String> getSellerProvince(String sellerId) async {
    if (sellerId.isEmpty) return '';
    try {
      final doc = await _firestore.collection(colMarketplace).doc(sellerId.trim()).get();
      if (doc.exists) {
        return (doc.data()?['province'] ?? '').toString().trim();
      }
    } catch (_) {}
    return '';
  }

  /// Mengambil data negara toko seller dari dokumen induk (marketplace/{sellerId})
  Future<String> getSellerCountry(String sellerId) async {
    if (sellerId.isEmpty) return 'Indonesia 🇮🇩';
    try {
      final doc = await _firestore.collection(colMarketplace).doc(sellerId.trim()).get();
      if (doc.exists) {
        final c = (doc.data()?['country'] ?? '').toString().trim();
        return c.isNotEmpty ? c : 'Indonesia 🇮🇩';
      }
    } catch (_) {}
    return 'Indonesia 🇮🇩';
  }
//............................................................................//

//No ke-7....................................................................//
//SELLER GOVERNANCE, MULTI-ROLE & SUB-SELLER MANAGEMENT (UP TO 5 EMAILS)     //
  /// [RESMI]: Menambahkan email Sub-Seller baru (Maksimal 5 sub-seller per toko)
  Future<Map<String, dynamic>> addSubSeller({
    required String sellerId,
    required String targetEmail,
  }) async {
    final cleanEmail = targetEmail.trim().toLowerCase();
    if (sellerId.isEmpty || cleanEmail.isEmpty) {
      return {'success': false, 'message': 'Seller ID dan email tidak boleh kosong.'};
    }

    try {
      // 1. Ambil dokumen toko seller
      final sellerDoc = await _firestore.collection(colMarketplace).doc(sellerId).get();
      if (!sellerDoc.exists) {
        return {'success': false, 'message': 'Data toko tidak ditemukan.'};
      }

      final sellerData = sellerDoc.data() ?? {};
      final ownerEmail = (sellerData['email'] ?? '').toString().trim().toLowerCase();
      if (cleanEmail == ownerEmail) {
        return {'success': false, 'message': 'Pemilik toko tidak dapat ditambahkan sebagai sub-seller.'};
      }

      final List<String> currentSubs = List<String>.from(sellerData['sub_seller_emails'] ?? sellerData['admin_seller_emails'] ?? []);
      if (currentSubs.length >= 5) {
        return {'success': false, 'message': 'Maksimal 5 Sub-Seller telah tercapai.'};
      }

      if (currentSubs.map((e) => e.toLowerCase()).contains(cleanEmail)) {
        return {'success': false, 'message': 'Email ini sudah terdaftar sebagai Sub-Seller.'};
      }

      // 2. Verifikasi apakah email terdaftar di database pengguna Majiku (users)
      final userSnap = await _firestore.collection(colUsers).where('email', isEqualTo: cleanEmail).limit(1).get();
      if (userSnap.docs.isEmpty) {
        return {'success': false, 'message': 'Email belum terdaftar sebagai pengguna Majiku.'};
      }

      final targetUserDoc = userSnap.docs.first;
      final targetUid = targetUserDoc.id;
      final targetUserData = targetUserDoc.data();
      final currentRole = (targetUserData['role']?.toString() ?? 'user').toLowerCase().trim();

      // 3. Masukkan email ke dokumen toko (Dual sync array demi anti-regresi)
      await _firestore.collection(colMarketplace).doc(sellerId).update({
        'sub_seller_emails': FieldValue.arrayUnion([cleanEmail]),
        'admin_seller_emails': FieldValue.arrayUnion([cleanEmail]),
        'updated_at': FieldValue.serverTimestamp(),
      });

      // 4. Update data role pengguna di koleksi users menjadi sub-seller
      final roleParts = currentRole.split(',').map((r) => r.trim()).where((r) => r.isNotEmpty && r != 'user' && r != 'admin-seller').toSet();
      roleParts.add('sub-seller');

      await _firestore.collection(colUsers).doc(targetUid).set({
        'role': roleParts.join(', '),
        'is_sub_seller': true,
        'managed_seller_id': sellerId,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return {'success': true, 'message': 'Sub-Seller berhasil ditambahkan.'};
    } catch (e) {
      debugPrint('[ADD SUB-SELLER ERROR]: $e');
      return {'success': false, 'message': 'Terjadi kesalahan: $e'};
    }
  }

  /// [ANTI-REGRESI ALIAS]: Kompatibilitas mundur jika ada yang memanggil addAdminSeller
  Future<Map<String, dynamic>> addAdminSeller({
    required String sellerId,
    required String targetEmail,
  }) => addSubSeller(sellerId: sellerId, targetEmail: targetEmail);

  /// [RESMI]: Menghapus / Mencabut akses Sub-Seller
  Future<Map<String, dynamic>> removeSubSeller({
    required String sellerId,
    required String targetEmail,
  }) async {
    final cleanEmail = targetEmail.trim().toLowerCase();
    if (sellerId.isEmpty || cleanEmail.isEmpty) {
      return {'success': false, 'message': 'Seller ID dan email tidak boleh kosong.'};
    }

    try {
      // 1. Hapus email dari toko seller
      await _firestore.collection(colMarketplace).doc(sellerId).update({
        'sub_seller_emails': FieldValue.arrayRemove([cleanEmail]),
        'admin_seller_emails': FieldValue.arrayRemove([cleanEmail]),
        'updated_at': FieldValue.serverTimestamp(),
      });

      // 2. Cabut role sub-seller di users/{targetUid}
      final userSnap = await _firestore.collection(colUsers).where('email', isEqualTo: cleanEmail).limit(1).get();
      if (userSnap.docs.isNotEmpty) {
        final targetUserDoc = userSnap.docs.first;
        final targetUid = targetUserDoc.id;
        final targetUserData = targetUserDoc.data();
        final currentRole = (targetUserData['role']?.toString() ?? 'user').toLowerCase().trim();

        final roleParts = currentRole
            .split(',')
            .map((r) => r.trim())
            .where((r) => r.isNotEmpty && r != 'sub-seller' && r != 'admin-seller')
            .toList();
        final newRole = roleParts.isNotEmpty ? roleParts.join(', ') : 'user';

        await _firestore.collection(colUsers).doc(targetUid).set({
          'role': newRole,
          'is_sub_seller': false,
          'is_admin_seller': false,
          'managed_seller_id': FieldValue.delete(),
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      return {'success': true, 'message': 'Akses Sub-Seller berhasil dicabut.'};
    } catch (e) {
      debugPrint('[REMOVE SUB-SELLER ERROR]: $e');
      return {'success': false, 'message': 'Gagal mencabut akses: $e'};
    }
  }

  /// [ANTI-REGRESI ALIAS]: Kompatibilitas mundur jika ada yang memanggil removeAdminSeller
  Future<Map<String, dynamic>> removeAdminSeller({
    required String sellerId,
    required String targetEmail,
  }) => removeSubSeller(sellerId: sellerId, targetEmail: targetEmail);

  /// Mencari data akun pengguna berdasarkan alamat email (Untuk Admin Upgrade)
  Future<Map<String, dynamic>?> findUserByEmail(String email) async {
    final clean = email.trim().toLowerCase();
    if (clean.isEmpty) return null;

    try {
      final snap = await _firestore
          .collection(colUsers)
          .where('email', isEqualTo: clean)
          .limit(1)
          .get();

      if (snap.docs.isNotEmpty) {
        final doc = snap.docs.first;
        final data = doc.data();
        data['uid'] = doc.id;
        return data;
      }
    } catch (e) {
      debugPrint('[MARKETPLACE GOVERNANCE ERROR] findUserByEmail: $e');
    }
    return null;
  }

  /// Menyetujui & Mengupgrade akun pengguna menjadi SELLER
  Future<bool> upgradeUserToSeller(
    String targetUid, {
    required String targetEmail,
    String? displayName,
    String? storeName,
    String? businessCategory,
    String? city,
  }) async {
    if (targetUid.isEmpty || targetEmail.isEmpty) return false;

    try {
      final cleanEmail = targetEmail.trim().toLowerCase();
      final effectiveName = displayName?.trim().isNotEmpty == true ? displayName!.trim() : 'Seller';
      final effectiveStoreName = storeName?.trim().isNotEmpty == true ? storeName!.trim() : '$effectiveName Store';
      final effectiveCategory = businessCategory?.trim().isNotEmpty == true
          ? businessCategory!.trim()
          : MarketplaceCategoryRegistry.categoryKendaraanRoda4;

      final userDoc = await _firestore.collection(colUsers).doc(targetUid).get();
      final userData = userDoc.data() ?? {};
      String existingSellerId = userData['seller_id']?.toString() ?? '';
      String currentRole = (userData['role']?.toString() ?? 'user').toLowerCase().trim();

      String newRole = 'seller';
      final roleParts = currentRole.split(',').map((r) => r.trim()).where((r) => r.isNotEmpty && r != 'user').toSet();
      
      if (roleParts.contains('admin') || roleParts.contains('mytube_admin') || userData['is_admin'] == true) {
        newRole = 'admin';
      } else {
        roleParts.add('seller');
        final orderedList = <String>[];
        if (roleParts.contains('creator')) orderedList.add('creator');
        if (roleParts.contains('seller')) orderedList.add('seller');
        newRole = orderedList.join(', ');
      }

      final String sellerId = existingSellerId.isNotEmpty
          ? existingSellerId
          : _firestore.collection(colMarketplace).doc().id;

      final rawHandle = effectiveStoreName
          .toLowerCase()
          .replaceAll(RegExp(r'\s+'), '_')
          .replaceAll(RegExp(r'[^a-z0-9_]'), '');

      // [BARU]: Diselaraskan menggunakan parameter subSellerEmails: const []
      final newSeller = MarketplaceSellerModel(
        id: sellerId,
        ownerUid: targetUid,
        email: cleanEmail,
        storeName: effectiveStoreName,
        handle: '@$rawHandle',
        businessCategory: effectiveCategory,
        city: city?.trim() ?? '',
        subSellerEmails: const [],
        isNicheLocked: true,
        isVerified: true,
        createdAt: DateTime.now(),
      );

      await _firestore.collection(colMarketplace).doc(sellerId).set(
            newSeller.toMap(),
            SetOptions(merge: true),
          );

      await _firestore.collection(colUsers).doc(targetUid).set({
        'role': newRole,
        'is_seller': true,
        'seller_id': sellerId,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return true;
    } catch (e) {
      debugPrint('[MARKETPLACE GOVERNANCE ERROR] upgradeUserToSeller: $e');
      return false;
    }
  }

  /// Mencabut akses Seller secara aman tanpa merusak peran lain
  Future<bool> downgradeSellerToUser(String targetUid, {required String targetEmail}) async {
    if (targetUid.isEmpty) return false;

    try {
      final userDoc = await _firestore.collection(colUsers).doc(targetUid).get();
      final userData = userDoc.data() ?? {};
      final sellerId = userData['seller_id']?.toString() ?? '';
      String currentRole = (userData['role']?.toString() ?? 'user').toLowerCase().trim();

      if (sellerId.isNotEmpty) {
        await _firestore.collection(colMarketplace).doc(sellerId).set({
          'is_verified': false,
          'status': 'DORMANT',
          'suspended_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      final roleParts = currentRole.split(',').map((r) => r.trim()).where((r) => r.isNotEmpty && r != 'seller').toList();
      String newRole = roleParts.isNotEmpty ? roleParts.join(', ') : 'user';

      await _firestore.collection(colUsers).doc(targetUid).set({
        'role': newRole,
        'is_seller': false,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return true;
    } catch (e) {
      debugPrint('[MARKETPLACE GOVERNANCE ERROR] downgradeSellerToUser: $e');
      return false;
    }
  }

  /// Reaktivasi Toko Seller yang berstatus Non-Aktif
  Future<Map<String, dynamic>> reactivateSeller({
    required String sellerId,
    required String email,
  }) async {
    try {
      final sellerDoc = await _firestore.collection(colMarketplace).doc(sellerId).get();
      if (!sellerDoc.exists) {
        return {'success': false, 'message': 'Data toko seller tidak ditemukan.'};
      }

      final ownerUid = sellerDoc.data()?['owner_uid']?.toString() ?? '';

      await _firestore.collection(colMarketplace).doc(sellerId).set({
        'is_verified': true,
        'status': 'ACTIVE',
        'reactivated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (ownerUid.isNotEmpty) {
        final userDoc = await _firestore.collection(colUsers).doc(ownerUid).get();
        final currentRole = (userDoc.data()?['role']?.toString() ?? '').toLowerCase().trim();
        final roleParts = currentRole.split(',').map((r) => r.trim()).where((r) => r.isNotEmpty && r != 'user').toSet();
        roleParts.add('seller');

        final orderedList = <String>[];
        if (roleParts.contains('creator')) orderedList.add('creator');
        if (roleParts.contains('seller')) orderedList.add('seller');
        final newRole = orderedList.isNotEmpty ? orderedList.join(', ') : 'seller';

        await _firestore.collection(colUsers).doc(ownerUid).set({
          'role': newRole,
          'is_seller': true,
          'seller_id': sellerId,
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      return {'success': true, 'message': 'Toko seller berhasil direaktivasi.'};
    } catch (e) {
      return {'success': false, 'message': 'Gagal reaktivasi: $e'};
    }
  }

  /// Hapus Toko Seller Secara Permanen
  Future<Map<String, dynamic>> deleteSellerPermanently({
    required String sellerId,
    required String email,
  }) async {
    try {
      final sellerDoc = await _firestore.collection(colMarketplace).doc(sellerId).get();
      final ownerUid = sellerDoc.data()?['owner_uid']?.toString() ?? '';

      await _firestore.collection(colMarketplace).doc(sellerId).delete();

      if (ownerUid.isNotEmpty) {
        final userDoc = await _firestore.collection(colUsers).doc(ownerUid).get();
        final currentRole = (userDoc.data()?['role']?.toString() ?? '').toLowerCase().trim();
        final roleParts = currentRole.split(',').map((r) => r.trim()).where((r) => r.isNotEmpty && r != 'seller').toList();
        final newRole = roleParts.isNotEmpty ? roleParts.join(', ') : 'user';

        await _firestore.collection(colUsers).doc(ownerUid).set({
          'role': newRole,
          'is_seller': false,
          'seller_id': FieldValue.delete(),
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      return {'success': true, 'message': 'Toko seller berhasil dihapus permanen.'};
    } catch (e) {
      return {'success': false, 'message': 'Gagal menghapus toko: $e'};
    }
  }

  /// Stream daftar seluruh Seller Aktif untuk tabel Admin
  Stream<List<Map<String, dynamic>>> streamActiveSellers() {
    return _firestore
        .collection(colMarketplace)
        .where('is_verified', isEqualTo: true)
        .snapshots()
        .map((snap) {
      return snap.docs.map((d) {
        final data = d.data();
        data['seller_id'] = d.id;
        return data;
      }).toList();
    });
  }

  /// Stream daftar Toko Seller yang Non-Aktif
  Stream<List<Map<String, dynamic>>> streamInactiveSellers() {
    return _firestore
        .collection(colMarketplace)
        .where('is_verified', isEqualTo: false)
        .snapshots()
        .map((snap) {
      return snap.docs.map((d) {
        final data = d.data();
        data['seller_id'] = d.id;
        return data;
      }).toList();
    });
  }
} // <--- PENUTUP RESMI CLASS FirestoreMarketplaceService
//............................................................................//