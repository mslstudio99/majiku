//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: MARKETPLACE_ACCOUNT_UPGRADE.DART                                     //
// LAYAR PENDAFTARAN & MANAJEMEN STATUS AKUN SELLER MARKETPLACE (ADMIN PUSAT) //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../providers/config_provider.dart';
import '../models/marketplace_model.dart';
import '../services/firestore_marketplace_service.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP                                           //
class MarketplaceAccountUpgradeScreen extends ConsumerStatefulWidget {
  const MarketplaceAccountUpgradeScreen({super.key});

  @override
  ConsumerState<MarketplaceAccountUpgradeScreen> createState() =>
      _MarketplaceAccountUpgradeScreenState();
}

class _MarketplaceAccountUpgradeScreenState
    extends ConsumerState<MarketplaceAccountUpgradeScreen> {
  final FirestoreMarketplaceService _service = FirestoreMarketplaceService();
  final TextEditingController _emailSearchController = TextEditingController();

  User? _currentUser;
  bool _isSearching = false;
  bool _isProcessing = false;
  Map<String, dynamic>? _searchedUserData;
  String? _searchMessage;

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
  }

  @override
  void dispose() {
    _emailSearchController.dispose();
    super.dispose();
  }
//............................................................................//

//No ke-3....................................................................//
//ACTION HANDLERS (SEARCH, UPGRADE TO SELLER, DOWNGRADE TO USER, REACTIVATE)   //
  Future<void> _handleSearchUser(bool isIndo) async {
    final email = _emailSearchController.text.trim();
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isIndo ? 'Masukkan alamat email yang ingin dicari.' : 'Enter email address to search.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() {
      _isSearching = true;
      _searchMessage = null;
      _searchedUserData = null;
    });

    final userData = await _service.findUserByEmail(email);

    if (mounted) {
      setState(() {
        _isSearching = false;
        if (userData != null) {
          _searchedUserData = userData;
        } else {
          _searchMessage = isIndo
              ? 'Akun dengan email "$email" tidak ditemukan di sistem Majiku.'
              : 'User with email "$email" was not found in the Majiku system.';
        }
      });
    }
  }

  Future<void> _handleUpgradeToSeller(bool isIndo) async {
    if (_searchedUserData == null) return;
    final uid = _searchedUserData!['uid'] as String;
    final email = _searchedUserData!['email'] as String;
    final name = _searchedUserData!['displayName'] as String?;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.storefront_rounded, color: Colors.amberAccent, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isIndo ? 'Jadikan Akun SELLER?' : 'Upgrade to SELLER?',
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Text(
          isIndo
              ? 'Akun "$email" akan disetujui sebagai SELLER resmi, mendapatkan Seller ID toko, dan akses penuh ke Seller Studio Marketplace.'
              : 'Account "$email" will be approved as an official SELLER, receive a Seller ID, and gain full access to Marketplace Seller Studio.',
          style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            child: Text(isIndo ? 'Batal' : 'Cancel', style: const TextStyle(color: Colors.white54)),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amberAccent,
              foregroundColor: Colors.black,
            ),
            child: Text(isIndo ? 'Ya, Jadikan SELLER' : 'Yes, Make SELLER', style: const TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _isProcessing = true);
      final success = await _service.upgradeUserToSeller(
        uid,
        targetEmail: email,
        displayName: name,
      );

      if (mounted) {
        setState(() {
          _isProcessing = false;
          if (success) {
            _searchedUserData = null;
            _emailSearchController.clear();
            _searchMessage = null;
          }
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? (isIndo ? 'Berhasil! Akun resmi menjadi SELLER Marketplace dan terdata di tabel bawah.' : 'Success! Account is now an official Marketplace SELLER.')
                  : (isIndo ? 'Gagal mengubah status akun.' : 'Failed to update account status.'),
              style: const TextStyle(fontSize: 14),
            ),
            backgroundColor: success ? Colors.amberAccent : Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _handleDowngradeToUser(String uid, String email, bool isIndo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.pause_circle_outline_rounded, color: Colors.orangeAccent, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isIndo ? 'Kembalikan Status ke USER Biasa?' : 'Revoke Status to Regular USER?',
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Text(
          isIndo
              ? 'Akses seller akun "$email" akan dicabut dan dikembalikan ke USER biasa. Data showroom dan unit katalog tetap tersimpan aman di sistem.'
              : 'Seller access for "$email" will be revoked to regular USER. Showroom data and units remain safe in the system.',
          style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            child: Text(isIndo ? 'Batal' : 'Cancel', style: const TextStyle(color: Colors.white54)),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orangeAccent,
              foregroundColor: Colors.black,
            ),
            child: Text(isIndo ? 'Ya, Cabut Akses' : 'Yes, Revoke Access', style: const TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _isProcessing = true);
      final success = await _service.downgradeSellerToUser(uid, targetEmail: email);

      if (mounted) {
        setState(() {
          _isProcessing = false;
          if (success && _searchedUserData != null && _searchedUserData!['uid'] == uid) {
            _searchedUserData!['role'] = 'user';
            _searchedUserData!['is_seller'] = false;
          }
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? (isIndo ? 'Akses seller dicabut (Toko masuk ke inventaris Non-Aktif).' : 'Access revoked (Store moved to Inactive).')
                  : (isIndo ? 'Gagal mencabut status akun.' : 'Failed to revoke status.'),
              style: const TextStyle(fontSize: 14),
            ),
            backgroundColor: success ? Colors.orangeAccent : Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _handleReactivateSeller(String sellerId, String email, bool isIndo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.settings_backup_restore_rounded, color: Colors.amberAccent, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isIndo ? 'Reaktivasi Toko Seller Ini?' : 'Reactivate This Seller Store?',
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Text(
          isIndo
              ? 'Toko seller dengan ID "$sellerId" akan diaktifkan kembali dan ditautkan ke akun "$email".'
              : 'Seller store "$sellerId" will be reactivated and linked to account "$email".',
          style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            child: Text(isIndo ? 'Batal' : 'Cancel', style: const TextStyle(color: Colors.white54)),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amberAccent,
              foregroundColor: Colors.black,
            ),
            child: Text(isIndo ? 'Ya, Reaktivasi' : 'Yes, Reactivate', style: const TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _isProcessing = true);
      final res = await _service.reactivateSeller(sellerId: sellerId, email: email);

      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message'] ?? (isIndo ? 'Selesai.' : 'Done.')),
            backgroundColor: (res['success'] == true) ? Colors.amberAccent : Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _handleDeleteSellerPermanently(String sellerId, String email, bool isIndo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.delete_forever_rounded, color: Colors.redAccent, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isIndo ? 'Hapus Permanen Toko Seller?' : 'Delete Seller Permanently?',
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isIndo
                  ? 'PERINGATAN: Tindakan ini TIDAK DAPAT DIBATALKAN. Data toko dan entri produk akan dihapus bersih.'
                  : 'WARNING: This action CANNOT BE UNDONE. Store data and product entries will be permanently removed.',
              style: const TextStyle(color: Colors.redAccent, fontSize: 13, height: 1.4, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(8)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Seller ID: $sellerId', style: const TextStyle(color: Colors.amberAccent, fontSize: 11.5, fontFamily: 'monospace')),
                  const SizedBox(height: 3),
                  Text('Email: $email', style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isIndo
                  ? 'Catatan: Akun login pengguna ($email) TETAP AMAN dan dinormalkan sebagai USER biasa.'
                  : 'Note: User login account ($email) REMAINS SAFE and will be normalized as regular USER.',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            child: Text(isIndo ? 'Batal' : 'Cancel', style: const TextStyle(color: Colors.white54)),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            child: Text(
              isIndo ? 'Ya, Hapus Permanen' : 'Yes, Delete Permanently',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _isProcessing = true);
      final res = await _service.deleteSellerPermanently(sellerId: sellerId, email: email);

      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message'] ?? (isIndo ? 'Selesai.' : 'Done.')),
            backgroundColor: (res['success'] == true) ? Colors.amberAccent : Colors.redAccent,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }
//............................................................................//

//No ke-4....................................................................//
//MAIN BUILD, SEARCH FORM & SEARCH RESULT CARD (MULTI-ROLE SUPPORT)          //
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
          t('Marketplace Seller Governance', 'Manajemen Akun SELLER Marketplace'),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Baris Pencarian Email Pengguna
            Text(
              t('SEARCH USER ACCOUNT BY EMAIL', 'CARI AKUN PENGGUNA BERDASARKAN EMAIL'),
              style: const TextStyle(
                color: Colors.amberAccent,
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _emailSearchController,
                    style: const TextStyle(color: Colors.white, fontSize: 14.5),
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      hintText: t('Enter user email (e.g. user@gmail.com)', 'Ketik email user (cth: user@gmail.com)'),
                      hintStyle: const TextStyle(color: Colors.white24, fontSize: 13.5),
                      prefixIcon: const Icon(Icons.search, color: Colors.white54, size: 22),
                      filled: true,
                      fillColor: const Color(0xFF1E1E24),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    onSubmitted: (_) => _handleSearchUser(isIndo),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amberAccent,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      elevation: 0,
                    ),
                    onPressed: _isSearching ? null : () => _handleSearchUser(isIndo),
                    child: _isSearching
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                        : Text(t('Check', 'Cari'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (_searchMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.redAccent.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: Colors.redAccent, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(_searchMessage!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            if (_searchedUserData != null) ...[
              _buildSearchResultCard(t, isIndo),
              const SizedBox(height: 24),
            ],

            const Divider(color: Colors.white12, height: 28),

            // 2. Seksi Daftar Seller Aktif
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  t('ACTIVE SELLERS & SHOWROOMS', 'DAFTAR SELLER & SHOWROOM AKTIF'),
                  style: const TextStyle(
                    color: Colors.amberAccent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.1,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: Colors.amberAccent.withOpacity(0.2), borderRadius: BorderRadius.circular(6)),
                  child: const Text('VERIFIED STORES', style: TextStyle(color: Colors.amberAccent, fontSize: 10, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _buildActiveSellersStream(t, isIndo),

            const Divider(color: Colors.white12, height: 32),

            // 3. Seksi Daftar Toko Non-Aktif / Terdata (Dormant Sellers)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  t('INACTIVE / DORMANT SELLERS', 'DAFTAR TOKO NON-AKTIF / TERDATA'),
                  style: const TextStyle(
                    color: Colors.orangeAccent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.1,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: Colors.orangeAccent.withOpacity(0.2), borderRadius: BorderRadius.circular(6)),
                  child: const Text('DATA INTACT', style: TextStyle(color: Colors.orangeAccent, fontSize: 10, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              t(
                'Seller stores whose access was suspended. Products and data remain safe and can be reactivated anytime.',
                'Toko seller yang aksesnya pernah dinonaktifkan. Data toko dan produk tetap aman serta dapat direaktivasi kapan saja.',
              ),
              style: const TextStyle(color: Colors.white54, fontSize: 11.5),
            ),
            const SizedBox(height: 10),
            _buildInactiveSellersStream(t, isIndo),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResultCard(String Function(String, String) t, bool isIndo) {
    final data = _searchedUserData!;
    final email = data['email'] as String? ?? '-';
    final name = data['displayName'] as String? ?? 'Pengguna';
    final uid = data['uid'] as String? ?? '-';
    
    // [EVALUASI MULTI-ROLE BERBASIS PEMISAH KOMA]:
    final rawRole = (data['role'] as String? ?? 'user').toLowerCase();
    final roleList = rawRole.split(',').map((r) => r.trim()).toSet();

    final isAdmin = roleList.contains('admin') || roleList.contains('mytube_admin') || data['is_admin'] == true;
    final isSeller = roleList.contains('seller') || data['is_seller'] == true;
    final isCreator = roleList.contains('creator');
    final sellerId = data['seller_id'] as String? ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSeller ? Colors.amberAccent : (isAdmin ? const Color(0xFF6366F1) : (isCreator ? const Color(0xFF10B981) : Colors.white24)),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: isSeller
                    ? Colors.amberAccent.withOpacity(0.2)
                    : (isAdmin
                        ? const Color(0xFF6366F1).withOpacity(0.2)
                        : (isCreator ? const Color(0xFF10B981).withOpacity(0.2) : Colors.white10)),
                child: Icon(
                  isSeller ? Icons.storefront_rounded : (isAdmin ? Icons.security : (isCreator ? Icons.verified : Icons.person)),
                  color: isSeller ? Colors.amberAccent : (isAdmin ? Colors.indigoAccent : (isCreator ? const Color(0xFF10B981) : Colors.white54)),
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(email, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ],
                ),
              ),
              // Menampilkan Role Badge (Mendukung Tampilan Ganda)
              _buildRoleBadges(rawRole, isSeller: isSeller, isCreator: isCreator, isAdmin: isAdmin),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white10, height: 1),
          const SizedBox(height: 10),

          if (sellerId.isNotEmpty) ...[
            Text('Seller ID: $sellerId', style: const TextStyle(color: Colors.amberAccent, fontSize: 11.5, fontFamily: 'monospace')),
            const SizedBox(height: 4),
          ],
          Text('UID: $uid', style: const TextStyle(color: Colors.white30, fontSize: 11, fontFamily: 'monospace')),
          const SizedBox(height: 14),

          // [LOGIKA AKSI CERDAS MULTI-ROLE]:
          if (isAdmin) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: const Color(0xFF6366F1).withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
              child: Row(
                children: [
                  const Icon(Icons.verified, color: Colors.amberAccent, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      t('Admin account with supreme system privileges.', 'Akun ADMIN Pusat dengan hak akses sistem tertinggi.'),
                      style: TextStyle(color: Colors.indigoAccent[100], fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (isSeller) ...[
            // Jika sudah seller (baik solo seller atau creator + seller)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amberAccent.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified, color: Colors.amberAccent, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      t(
                        'Active SELLER account. Access management & revocation can be found in the Active Sellers list below.',
                        'Akun resmi SELLER aktif. Pengelolaan hak akses tersedia di Daftar Seller & Showroom Aktif di bawah.',
                      ),
                      style: const TextStyle(color: Colors.amberAccent, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            // Jika belum Seller (Termasuk jika dia sudah CREATOR, Admin tetap bisa memberinya peran ganda SELLER!)
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amberAccent,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.verified, size: 18),
                label: Text(
                  isCreator
                      ? t('Approve & Add SELLER Role', 'Setujui & Tambahkan Peran SELLER')
                      : t('Approve & Upgrade to SELLER', 'Setujui & Jadikan SELLER Marketplace'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
                onPressed: _isProcessing ? null : () => _handleUpgradeToSeller(isIndo),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // [ROLE BADGES LITERAL DENGAN DUKUNGAN PERAN GANDA]:
  Widget _buildRoleBadges(String rawRole, {required bool isSeller, required bool isCreator, required bool isAdmin}) {
    if (isAdmin) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFF6366F1).withOpacity(0.18),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFF6366F1), width: 1),
        ),
        child: const Text('ADMIN', style: TextStyle(color: Color(0xFF6366F1), fontWeight: FontWeight.bold, fontSize: 11)),
      );
    }

    final badges = <Widget>[];

    if (isCreator) {
      badges.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
          decoration: BoxDecoration(
            color: const Color(0xFF10B981).withOpacity(0.18),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFF10B981), width: 0.8),
          ),
          child: const Text('CREATOR', style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 10)),
        ),
      );
    }

    if (isSeller) {
      badges.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
          decoration: BoxDecoration(
            color: Colors.amberAccent.withOpacity(0.18),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.amberAccent, width: 0.8),
          ),
          child: const Text('SELLER', style: TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 10)),
        ),
      );
    }

    if (badges.isEmpty) {
      badges.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.blueGrey.withOpacity(0.18),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.blueGrey, width: 1),
          ),
          child: const Text('USER', style: TextStyle(color: Colors.blueGrey, fontWeight: FontWeight.bold, fontSize: 11)),
        ),
      );
    }

    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: badges,
    );
  }
//............................................................................//

//No ke-5....................................................................//
//SEKSI 1: DAFTAR SELLER AKTIF (STREAMBUILDER)                               //
  Widget _buildActiveSellersStream(String Function(String, String) t, bool isIndo) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _service.streamActiveSellers(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: Colors.amberAccent)));
        }

        final sellers = snapshot.data ?? [];

        if (sellers.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: const Color(0xFF1E1E24), borderRadius: BorderRadius.circular(10)),
            child: Center(
              child: Text(t('No active sellers yet.', 'Belum ada seller aktif.'), style: const TextStyle(color: Colors.white54, fontSize: 12.5)),
            ),
          );
        }

        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: sellers.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final s = sellers[index];
            final sellerId = s['seller_id'] as String? ?? '-';
            final email = s['email'] as String? ?? '-';
            final storeName = s['store_name'] as String? ?? 'Showroom';
            final ownerUid = s['owner_uid'] as String? ?? '';
            final category = s['business_category'] as String? ?? 'Marketplace';
            final city = s['city'] as String? ?? '';
            final createdAt = s['created_at'];

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E24),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amberAccent.withOpacity(0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: Colors.amberAccent.withOpacity(0.18),
                        child: const Icon(Icons.storefront_rounded, color: Colors.amberAccent, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(storeName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(color: Colors.amberAccent.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                                  child: const Text('SELLER', style: TextStyle(color: Colors.amberAccent, fontSize: 9.5, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(email, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                            if (city.isNotEmpty)
                              Text('📍 $city • $category', style: const TextStyle(color: Colors.white38, fontSize: 11)),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert_rounded, color: Colors.white70, size: 20),
                        color: const Color(0xFF262630),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        onSelected: (val) {
                          if (val == 'revoke') {
                            _handleDowngradeToUser(ownerUid, email, isIndo);
                          }
                        },
                        itemBuilder: (ctx) => [
                          PopupMenuItem(
                            value: 'revoke',
                            child: Row(
                              children: [
                                const Icon(Icons.pause_circle_outline_rounded, color: Colors.orangeAccent, size: 18),
                                const SizedBox(width: 10),
                                Text(t('Revoke Seller Access', 'Cabut Akses Seller'), style: const TextStyle(color: Colors.orangeAccent, fontSize: 12.5, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Divider(color: Colors.white10, height: 1),
                  const SizedBox(height: 8),

                  Row(
                    children: [
                      const Icon(Icons.tag_rounded, color: Colors.amberAccent, size: 14),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          sellerId,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.amberAccent, fontSize: 11, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                        ),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: sellerId));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(isIndo ? 'Seller ID disalin!' : 'Seller ID copied!'), duration: const Duration(seconds: 1)),
                          );
                        },
                        child: const Icon(Icons.copy_rounded, color: Colors.white54, size: 12),
                      ),
                      const Spacer(),
                      Text(_formatDateShort(createdAt, t), style: const TextStyle(color: Colors.white38, fontSize: 10.5)),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
//............................................................................//

//No ke-6....................................................................//
//SEKSI 2: DAFTAR TOKO NON-AKTIF (STREAMBUILDER) & DATE FORMATTER             //
  Widget _buildInactiveSellersStream(String Function(String, String) t, bool isIndo) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _service.streamInactiveSellers(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: Colors.orangeAccent)));
        }

        final dormantSellers = snapshot.data ?? [];

        if (dormantSellers.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: const Color(0xFF1E1E24), borderRadius: BorderRadius.circular(10)),
            child: Center(
              child: Text(
                t('No inactive seller stores found.', 'Tidak ada toko seller non-aktif.'),
                style: const TextStyle(color: Colors.white54, fontSize: 12.5),
              ),
            ),
          );
        }

        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: dormantSellers.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final s = dormantSellers[index];
            final sellerId = s['seller_id'] as String? ?? '-';
            final email = s['email'] as String? ?? '-';
            final storeName = s['store_name'] as String? ?? 'Toko Non-Aktif';
            final createdAt = s['created_at'];

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E24),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orangeAccent.withOpacity(0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: Colors.orangeAccent.withOpacity(0.18),
                        child: const Icon(Icons.archive_rounded, color: Colors.orangeAccent, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(storeName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(color: Colors.orangeAccent.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                                  child: const Text('NON-AKTIF', style: TextStyle(color: Colors.orangeAccent, fontSize: 9.5, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(email, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert_rounded, color: Colors.white70, size: 20),
                        color: const Color(0xFF262630),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        onSelected: (val) {
                          if (val == 'reactivate') {
                            _handleReactivateSeller(sellerId, email, isIndo);
                          } else if (val == 'delete') {
                            _handleDeleteSellerPermanently(sellerId, email, isIndo);
                          }
                        },
                        itemBuilder: (ctx) => [
                          PopupMenuItem(
                            value: 'reactivate',
                            child: Row(
                              children: [
                                const Icon(Icons.settings_backup_restore_rounded, color: Colors.amberAccent, size: 18),
                                const SizedBox(width: 10),
                                Text(t('Reactivate Store', 'Reaktivasi Toko'), style: const TextStyle(color: Colors.amberAccent, fontSize: 12.5, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                          const PopupMenuDivider(height: 1),
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                const Icon(Icons.delete_forever_rounded, color: Colors.redAccent, size: 18),
                                const SizedBox(width: 10),
                                Text(t('Delete Permanently', 'Hapus Toko Permanen'), style: const TextStyle(color: Colors.redAccent, fontSize: 12.5, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Divider(color: Colors.white10, height: 1),
                  const SizedBox(height: 8),

                  Row(
                    children: [
                      const Icon(Icons.tag_rounded, color: Colors.amberAccent, size: 14),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          sellerId,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.amberAccent, fontSize: 11, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                        ),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: sellerId));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(isIndo ? 'Seller ID disalin!' : 'Seller ID copied!'), duration: const Duration(seconds: 1)),
                          );
                        },
                        child: const Icon(Icons.copy_rounded, color: Colors.white54, size: 12),
                      ),
                      const Spacer(),
                      Text(_formatDateShort(createdAt, t), style: const TextStyle(color: Colors.white38, fontSize: 10.5)),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _formatDateShort(dynamic dt, String Function(String, String) t) {
    if (dt == null) return '-';
    DateTime date;
    if (dt is Timestamp) {
      date = dt.toDate();
    } else if (dt is DateTime) {
      date = dt;
    } else {
      return '-';
    }
    const monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    const monthsId = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    final m = t(monthsEn[date.month - 1], monthsId[date.month - 1]);
    return '${date.day} $m ${date.year}';
  }
}
//............................................................................//