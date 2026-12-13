//============================================================================//
// DIREKTORI: lib/screens/                                                    //
// FILE: SUB_ADMIN_MANAGEMENT_SCREEN.DART                                     //
// LAYAR KELOLA SUB-ADMIN EKSKLUSIF ADMIN UTAMA (TAMBAH & CABUT AKSES)        //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & WIDGET DECLARATION                                               //
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/config_provider.dart';

class SubAdminManagementScreen extends ConsumerStatefulWidget {
  const SubAdminManagementScreen({super.key});

  @override
  ConsumerState<SubAdminManagementScreen> createState() =>
      _SubAdminManagementScreenState();
}
//............................................................................//

//No ke-2....................................................................//
//STATE SETUP & MUTATION LOGIC (ADD & REMOVE SUB-ADMIN)                      //
class _SubAdminManagementScreenState
    extends ConsumerState<SubAdminManagementScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _emailController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  /// Menambahkan pengguna menjadi Sub-Admin
  Future<void> _addSubAdmin(String Function(String, String) t) async {
    final cleanEmail = _emailController.text.trim().toLowerCase();

    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('Please enter a valid email address.', 'Masukkan alamat email yang valid.')),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (cleanEmail == 'mohsyahiral@gmail.com') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('Superadmin cannot be appointed as Sub-Admin.', 'Admin Utama tidak dapat dijadikan Sub-Admin.')),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final userQuery = await _firestore
          .collection('users')
          .where('email', isEqualTo: cleanEmail)
          .limit(1)
          .get();

      if (userQuery.docs.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(t('User account with this email is not registered in Majiku.', 'Akun dengan email ini belum terdaftar di sistem Majiku.')),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }

      final doc = userQuery.docs.first;
      final currentRole = (doc.data()['role']?.toString() ?? 'user').toLowerCase().trim();

      // Komposisi multi-peran dengan pemisah koma
      final roleParts = currentRole
          .split(',')
          .map((r) => r.trim())
          .where((r) => r.isNotEmpty && r != 'user')
          .toSet();

      if (roleParts.contains('sub-admin')) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(t('This account is already a Sub-Admin.', 'Akun ini sudah memiliki hak Sub-Admin.')),
              backgroundColor: Colors.amberAccent,
            ),
          );
        }
        return;
      }

      roleParts.add('sub-admin');

      await _firestore.collection('users').doc(doc.id).set({
        'role': roleParts.join(', '),
        'is_sub_admin': true,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      _emailController.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t('Sub-Admin successfully assigned!', 'Sub-Admin berhasil ditunjuk!')),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${t("Failed to assign Sub-Admin", "Gagal menunjuk Sub-Admin")}: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Mencabut hak akses Sub-Admin
  Future<void> _removeSubAdmin(String uid, String email, String Function(String, String) t, bool isIndo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          t('Revoke Sub-Admin Access?', 'Cabut Hak Sub-Admin?'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          isIndo
              ? 'Akun "$email" tidak akan dapat mengelola persetujuan konten, upgrade akun, dan moderasi lagi.'
              : 'Account "$email" will no longer be able to manage content approvals, account upgrades, and moderation.',
          style: const TextStyle(color: Colors.white70, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            child: Text(t('Cancel', 'Batal'), style: const TextStyle(color: Colors.white54)),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            child: Text(t('Revoke Access', 'Ya, Cabut Akses'), style: const TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final userDoc = await _firestore.collection('users').doc(uid).get();
      if (!userDoc.exists) return;

      final currentRole = (userDoc.data()?['role']?.toString() ?? 'user').toLowerCase().trim();
      final roleParts = currentRole
          .split(',')
          .map((r) => r.trim())
          .where((r) => r.isNotEmpty && r != 'sub-admin')
          .toList();

      final newRole = roleParts.isNotEmpty ? roleParts.join(', ') : 'user';

      await _firestore.collection('users').doc(uid).set({
        'role': newRole,
        'is_sub_admin': false,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t('Sub-Admin access revoked.', 'Hak Sub-Admin berhasil dicabut.')),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${t("Failed to revoke access", "Gagal mencabut akses")}: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }
//............................................................................//

//No ke-3....................................................................//
//MAIN BUILD, INPUT CARD & REALTIME STREAM OF ACTIVE SUB-ADMINS              //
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
          t('Central Sub-Admin Management', 'Kelola Sub-Admin Pusat'),
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. BANNER INFORMASI OTORITAS SUB-ADMIN
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2E1A47), Color(0xFF1E1E24)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF818CF8).withOpacity(0.5), width: 1.2),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF818CF8).withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.security_rounded, color: Color(0xFF818CF8), size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t('Sub-Admin Delegation', 'Pendelegasian Sub-Admin'),
                          style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          t(
                            'Sub-Admins can manage MyTube approvals, creator tiers, and seller upgrades, but CANNOT appoint other Sub-Admins.',
                            'Sub-Admin dapat mengelola approval konten, creator, dan seller, tetapi TIDAK BISA menunjuk Sub-Admin lainnya.',
                          ),
                          style: const TextStyle(color: Colors.white70, fontSize: 11.5, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 2. FORM TAMBAH EMAIL SUB-ADMIN
            Text(
              t('APPOINT NEW SUB-ADMIN', 'TETAPKAN SUB-ADMIN BARU'),
              style: const TextStyle(color: Color(0xFF818CF8), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E24),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                children: [
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: t('Enter registered user email...', 'Ketik email pengguna terdaftar...'),
                      hintStyle: const TextStyle(color: Colors.white24, fontSize: 12.5),
                      prefixIcon: const Icon(Icons.email_outlined, color: Color(0xFF818CF8), size: 19),
                      filled: true,
                      fillColor: const Color(0xFF141418),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6366F1),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _isSubmitting ? null : () => _addSubAdmin(t),
                      icon: _isSubmitting
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: Text(
                        _isSubmitting ? t('Processing...', 'Memproses...') : t('Assign Sub-Admin', 'Tetapkan Sebagai Sub-Admin'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // 3. DAFTAR SUB-ADMIN AKTIF
            Text(
              t('ACTIVE SUB-ADMINS LIST', 'DAFTAR SUB-ADMIN PUSAT AKTIF'),
              style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8),
            ),
            const SizedBox(height: 10),

            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _firestore.collection('users').snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: Color(0xFF818CF8))));
                }

                final docs = snapshot.data?.docs ?? [];
                // Filter pengguna yang memiliki hak sub-admin
                final subAdmins = docs.where((doc) {
                  final data = doc.data();
                  final role = (data['role']?.toString() ?? '').toLowerCase();
                  return role.contains('sub-admin') || data['is_sub_admin'] == true;
                }).toList();

                if (subAdmins.isEmpty) {
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E24),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.admin_panel_settings_outlined, color: Colors.white24, size: 48),
                        const SizedBox(height: 10),
                        Text(
                          t('No Sub-Admins appointed yet.', 'Belum ada Sub-Admin yang ditunjuk.'),
                          style: const TextStyle(color: Colors.white54, fontSize: 13),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: subAdmins.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final data = subAdmins[idx].data();
                    final uid = subAdmins[idx].id;
                    final email = data['email']?.toString() ?? '-';
                    final name = data['displayName']?.toString() ?? email.split('@')[0];

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E24),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF818CF8).withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: const Color(0xFF818CF8).withOpacity(0.2),
                            child: const Icon(Icons.shield_outlined, color: Color(0xFF818CF8), size: 18),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  email,
                                  style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                            tooltip: t('Revoke Sub-Admin', 'Cabut Hak Sub-Admin'),
                            onPressed: () => _removeSubAdmin(uid, email, t, isIndo),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
//............................................................................//