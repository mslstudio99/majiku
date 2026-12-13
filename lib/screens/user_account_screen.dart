//============================================================================//
// DIREKTORI: LIB/SCREENS/                                                    //
// FILE: USER_ACCOUNT_SCREEN.DART                                             //
// HALAMAN AKUN PENGGUNA & PEMISAHAN AREA (CREATOR VS SELLER & ADMIN)         //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/user_provider.dart';
import '../view_model/auth_view_model.dart';
import '../providers/config_provider.dart';
import 'sub_admin_management_screen.dart'; // [BARU]: Layar Kelola Sub-Admin Pusat

// --- [MYTUBE] Impor Layar Portal Hub, Approval, Upgrade & Content Management Admin ---
import '../entertainment/mytube/screens/mytube_admin_portal_screen.dart';
import '../entertainment/mytube/screens/mytube_approval_screen.dart';
import '../entertainment/mytube/screens/mytube_account_upgrade.dart';
import '../entertainment/mytube/screens/content_management_screen.dart';

// --- [MARKETPLACE] Impor Seller Studio, Upgrade & Approval Admin/Sub-Admin ---
import '../entertainment/marketplace/screens/seller_studio_screen.dart';
import '../entertainment/marketplace/screens/marketplace_account_upgrade.dart';
import '../entertainment/marketplace/screens/marketplace_content_approval_screen.dart'; // [BARU]: Layar Persetujuan Hapus Konten Marketplace
//............................................................................//

//No ke-2....................................................................//
//WIDGET CLASS & HELPERS (ROLE BADGES & PORTAL BUTTONS WITH SUB-ADMIN)       //
class UserAccountScreen extends ConsumerWidget {
  const UserAccountScreen({super.key});

  String _t(bool isIndo, String en, String id) {
    return isIndo ? id : en;
  }

  Widget _buildInfoRow(String title, String value, {bool isHighlightAdmin = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              color: Colors.grey,
            ),
          ),
          if (isHighlightAdmin)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.2),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.amberAccent, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.security, color: Colors.amberAccent, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.amberAccent,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            )
          else
            Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }

  // [RESMI]: Helper Tampilan Badge Peran Lengkap (ADMIN, SUB-ADMIN, CREATOR, SELLER, SUB-SELLER, USER)
  Widget _buildRoleBadgeRow(
    String title,
    String role, {
    bool isSeller = false,
    bool isAdmin = false,
    bool isSubAdmin = false,
    bool isSubSeller = false,
  }) {
    Color badgeColor = Colors.blueGrey;
    String badgeLabel = 'USER';
    IconData badgeIcon = Icons.person_outline;

    final lowerRole = role.toLowerCase().trim();

    // 1. Admin Utama / Superadmin (Royal Indigo)
    if (isAdmin) {
      badgeColor = const Color(0xFF6366F1);
      badgeLabel = 'ADMIN';
      badgeIcon = Icons.admin_panel_settings_rounded;
    }
    // 2. Sub-Admin Pusat (Purple Accent)
    else if (isSubAdmin || lowerRole.contains('sub-admin')) {
      badgeColor = const Color(0xFF818CF8);
      badgeLabel = 'SUB ADMIN';
      badgeIcon = Icons.security_rounded;
    }
    // 3. Sub-Seller Toko (Teal Accent)
    else if (isSubSeller || lowerRole.contains('sub-seller')) {
      badgeColor = Colors.tealAccent;
      badgeLabel = 'SUB SELLER';
      badgeIcon = Icons.badge_rounded;
    }
    // 4. Pemilik Toko / Seller (Amber Accent)
    else if (isSeller || lowerRole.contains('seller')) {
      badgeColor = Colors.amberAccent;
      badgeLabel = 'SELLER';
      badgeIcon = Icons.storefront_rounded;
    }
    // 5. Kreator MyTube (Emerald Green)
    else if (lowerRole.contains('creator')) {
      badgeColor = const Color(0xFF10B981);
      badgeLabel = 'CREATOR';
      badgeIcon = Icons.verified_rounded;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, color: Colors.grey),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: badgeColor.withOpacity(0.18),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: badgeColor, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(badgeIcon, color: badgeColor, size: 16),
                const SizedBox(width: 6),
                Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: badgeColor,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _launchURL(String urlString) async {
    final Uri url = Uri.parse(urlString);
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      debugPrint('Could not launch $urlString');
    }
  }

  Widget _buildPlatformButton({
    required IconData icon,
    required String title,
    required String subtitle,
    required String url,
    required Color color,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.4),
            blurRadius: 12,
            offset: const Offset(0, 6),
          )
        ],
      ),
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: Colors.white.withOpacity(0.3),
          highlightColor: Colors.white.withOpacity(0.1),
          onTap: () => _launchURL(url),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold, 
                          fontSize: 16,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.open_in_new, color: Colors.white70, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // [BARU & EKSKLUSIF ADMIN UTAMA]: Tombol Kelola & Tambah Sub-Admin Pusat
  Widget _buildSubAdminPortalButton({
    required BuildContext context,
    required bool isIndo,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF818CF8).withOpacity(0.7),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withOpacity(0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Material(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: const Color(0xFF818CF8).withOpacity(0.2),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const SubAdminManagementScreen(),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF818CF8).withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.admin_panel_settings_rounded,
                    color: Color(0xFF818CF8),
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _t(isIndo, 'Manage Sub-Admins', 'Tambah & Kelola Sub-Admin'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Color(0xFF818CF8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF6366F1).withOpacity(0.3),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'MASTER',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _t(
                          isIndo,
                          'Appoint and manage operational Sub-Admins for Majiku',
                          'Tunjuk dan kelola staf Sub-Admin operasional Majiku',
                        ),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios,
                  color: Color(0xFF818CF8),
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 1. Tombol: Studio Kreator (MyTube)
  Widget _buildAdminPortalButton({
    required BuildContext context,
    required bool isIndo,
    required bool hasAccess,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasAccess ? Colors.amberAccent.withOpacity(0.6) : Colors.white12,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: hasAccess ? Colors.amber.withOpacity(0.2) : Colors.black26,
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Material(
        color: hasAccess ? const Color(0xFF231F15) : const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: Colors.amberAccent.withOpacity(0.2),
          onTap: () {
            if (hasAccess) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const MytubeAdminPortalScreen(),
                ),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _t(
                      isIndo,
                      'Access Denied: CREATOR, SUB-ADMIN, or ADMIN status required.',
                      'Akses Ditolak: Membutuhkan status CREATOR, SUB-ADMIN, atau ADMIN.',
                    ),
                  ),
                  backgroundColor: Colors.redAccent,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: hasAccess ? Colors.amberAccent.withOpacity(0.2) : Colors.white10,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    hasAccess ? Icons.video_collection_rounded : Icons.lock_outline,
                    color: hasAccess ? Colors.amberAccent : Colors.white38,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _t(isIndo, 'Creator Studio', 'Studio Kreator'),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: hasAccess ? Colors.amberAccent : Colors.white60,
                              ),
                            ),
                          ),
                          if (hasAccess) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.verified, color: Colors.amberAccent, size: 14),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hasAccess
                            ? _t(isIndo, 'Upload & manage your channel videos', 'Unggah & kelola video saluran Anda')
                            : _t(isIndo, 'CREATOR or ADMIN status required', 'Perlu status CREATOR atau ADMIN'),
                        style: TextStyle(
                          color: hasAccess ? Colors.white70 : Colors.white30,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios,
                  color: hasAccess ? Colors.amberAccent : Colors.white24,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 2. Tombol: Persetujuan Edit Konten Mytube (Admin & Sub-Admin)
  Widget _buildApprovalPortalButton({
    required BuildContext context,
    required bool isIndo,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF2563EB).withOpacity(0.6),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2563EB).withOpacity(0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Material(
        color: const Color(0xFF141C2E),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: const Color(0xFF2563EB).withOpacity(0.2),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const MytubeApprovalScreen(),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB).withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.gavel_rounded,
                    color: Color(0xFF60A5FA),
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _t(isIndo, 'MyTube Content Edit Approval', 'Persetujuan Edit Konten Mytube'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Color(0xFF60A5FA),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB).withOpacity(0.25),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'ADMIN',
                              style: TextStyle(
                                color: Color(0xFF93C5FD),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _t(
                          isIndo,
                          'Review creator edit & delete video requests',
                          'Tinjau permohonan edit & hapus video kreator',
                        ),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios,
                  color: Color(0xFF60A5FA),
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 3. Tombol: Manajemen Akun Kreator (Admin & Sub-Admin)
  Widget _buildUpgradePortalButton({
    required BuildContext context,
    required bool isIndo,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF10B981).withOpacity(0.6),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10B981).withOpacity(0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Material(
        color: const Color(0xFF12241D),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: const Color(0xFF10B981).withOpacity(0.2),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const MytubeAccountUpgradeScreen(),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.manage_accounts_rounded,
                    color: Color(0xFF34D399),
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _t(isIndo, 'Creator Account Management', 'Manajemen Akun Kreator'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Color(0xFF34D399),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withOpacity(0.25),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'ADMIN',
                              style: TextStyle(
                                color: Color(0xFFA7F3D0),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _t(
                          isIndo,
                          'Manage creator memberships & approve user accounts',
                          'Kelola keanggotaan CREATOR & setujui status user',
                        ),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios,
                  color: Color(0xFF34D399),
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 4. Tombol: Daftar Channel (Admin & Sub-Admin)
  Widget _buildContentManagementButton({
    required BuildContext context,
    required bool isIndo,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFF59E0B).withOpacity(0.6),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF59E0B).withOpacity(0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Material(
        color: const Color(0xFF241C12),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: const Color(0xFFF59E0B).withOpacity(0.2),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const ContentManagementScreen(),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.table_chart_rounded,
                    color: Color(0xFFFBBF24),
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _t(isIndo, 'Channel Directory', 'Daftar Channel'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Color(0xFFFBBF24),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B).withOpacity(0.25),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'ADMIN',
                              style: TextStyle(
                                color: Color(0xFFFDE68A),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _t(
                          isIndo,
                          'Monitor registered channels, audit videos & direct content control',
                          'Pantau daftar channel, audit video & kendali konten langsung',
                        ),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios,
                  color: Color(0xFFFBBF24),
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 1. Tombol: Studio Seller (Marketplace)
  Widget _buildMarketplaceStudioButton({
    required BuildContext context,
    required bool isIndo,
    required bool hasAccess,
    bool isSubSeller = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasAccess
              ? (isSubSeller ? Colors.tealAccent.withOpacity(0.7) : Colors.amberAccent.withOpacity(0.7))
              : Colors.white12,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: hasAccess
                ? (isSubSeller ? Colors.tealAccent.withOpacity(0.18) : Colors.amberAccent.withOpacity(0.18))
                : Colors.black26,
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Material(
        color: hasAccess
            ? (isSubSeller ? const Color(0xFF142422) : const Color(0xFF261E14))
            : const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: isSubSeller ? Colors.tealAccent.withOpacity(0.2) : Colors.amberAccent.withOpacity(0.2),
          onTap: () {
            if (hasAccess) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const SellerStudioScreen(),
                ),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _t(
                      isIndo,
                      'Access Denied: SELLER, SUB-SELLER, or ADMIN status required.',
                      'Akses Ditolak: Membutuhkan status SELLER, SUB-SELLER, atau ADMIN.',
                    ),
                  ),
                  backgroundColor: Colors.redAccent,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: hasAccess
                        ? (isSubSeller ? Colors.tealAccent.withOpacity(0.2) : Colors.amberAccent.withOpacity(0.2))
                        : Colors.white10,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    hasAccess
                        ? (isSubSeller ? Icons.badge_rounded : Icons.store_mall_directory_rounded)
                        : Icons.lock_outline,
                    color: hasAccess
                        ? (isSubSeller ? Colors.tealAccent : Colors.amberAccent)
                        : Colors.white38,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _t(isIndo, 'Seller Studio', 'Studio Seller'),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: hasAccess
                                    ? (isSubSeller ? Colors.tealAccent : Colors.amberAccent)
                                    : Colors.white60,
                              ),
                            ),
                          ),
                          if (hasAccess) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: isSubSeller
                                    ? Colors.tealAccent.withOpacity(0.25)
                                    : Colors.amberAccent.withOpacity(0.25),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isSubSeller ? 'SUB SELLER' : 'SELLER',
                                style: TextStyle(
                                  color: isSubSeller ? Colors.tealAccent : Colors.amberAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hasAccess
                            ? (isSubSeller
                                ? _t(isIndo, 'Manage products, chats, and stock as assistant', 'Bantu kelola produk, chat & stok unit toko')
                                : _t(isIndo, 'Manage your showroom, catalog, and buyer inquiries', 'Kelola showroom, katalog produk, dan pesan pembeli'))
                            : _t(isIndo, 'SELLER, SUB-SELLER, or ADMIN status required', 'Perlu status SELLER, SUB-SELLER, atau ADMIN'),
                        style: TextStyle(
                          color: hasAccess ? Colors.white70 : Colors.white30,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios,
                  color: hasAccess
                      ? (isSubSeller ? Colors.tealAccent : Colors.amberAccent)
                      : Colors.white24,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 2. Tombol: Persetujuan Edit Konten Marketplace (Admin & Sub-Admin)
  Widget _buildMarketplaceApprovalPortalButton({
    required BuildContext context,
    required bool isIndo,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.redAccent.withOpacity(0.6),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.redAccent.withOpacity(0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Material(
        color: const Color(0xFF241416),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: Colors.redAccent.withOpacity(0.2),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const MarketplaceContentApprovalScreen(),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.gavel_rounded,
                    color: Colors.redAccent,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _t(isIndo, 'Marketplace Content Edit Approval', 'Persetujuan Edit Konten Marketplace'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Colors.redAccent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.redAccent.withOpacity(0.25),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'ADMIN',
                              style: TextStyle(
                                color: Colors.redAccent,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _t(
                          isIndo,
                          'Review and approve seller product deletion requests',
                          'Tinjau & setujui permohonan hapus produk dari seller',
                        ),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios,
                  color: Colors.redAccent,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 3. Tombol: Manajemen Akun Seller (Admin & Sub-Admin)
  Widget _buildMarketplaceUpgradePortalButton({
    required BuildContext context,
    required bool isIndo,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.amberAccent.withOpacity(0.6),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.amberAccent.withOpacity(0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Material(
        color: const Color(0xFF241C12),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: Colors.amberAccent.withOpacity(0.2),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const MarketplaceAccountUpgradeScreen(),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amberAccent.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.store_mall_directory_rounded,
                    color: Colors.amberAccent,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _t(isIndo, 'Seller Account Management', 'Manajemen Akun Seller'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: Colors.amberAccent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.amberAccent.withOpacity(0.25),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'ADMIN',
                              style: TextStyle(
                                color: Colors.amberAccent,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _t(
                          isIndo,
                          'Manage seller memberships, verify stores & approve merchant accounts',
                          'Kelola keanggotaan SELLER, verifikasi toko & setujui akun penjual',
                        ),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios,
                  color: Colors.amberAccent,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
//............................................................................//

//No ke-3....................................................................//
//MAIN BUILD & APPBAR                                                        //
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsyncValue = ref.watch(firestoreUserProvider);
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';

    return Scaffold(
      appBar: AppBar(
        title: Text(_t(isIndo, 'My Account', 'Akun Saya')),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: _t(isIndo, 'Sign Out', 'Keluar'),
            onPressed: () {
              ref.read(authViewModelProvider.notifier).signOut();
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
//............................................................................//

//No ke-4....................................................................//
//STATE HANDLING (LOADING & ERROR)                                           //
      body: userAsyncValue.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              _t(isIndo, 'Error loading user data: $error', 'Gagal memuat data pengguna: $error'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ),
//............................................................................//

//No ke-5....................................................................//
//STATE DATA (SUCCESS) & MAIN UI (3 AREA: ADMIN PUSAT, MYTUBE, MARKETPLACE)   //
        data: (user) {
          if (user.uid.isEmpty) {
            return Center(
              child: Text(_t(isIndo, 'User not logged in.', 'Pengguna belum login.')),
            );
          }

          // [EVALUASI OTORISASI BERJENJANG DARI MODEL APPUSER]:
          final bool isSuperAdmin = user.isSuperAdmin;
          final bool isSubAdmin = user.isSubAdmin;
          final bool hasAdminPrivileges = user.hasAdminPrivileges;
          final bool isCreator = user.isCreator;
          final bool isSeller = user.isSellerRole;

          final lowerRole = user.role.toLowerCase().trim();
          final bool isSubSeller = lowerRole.contains('sub-seller');

          return ListView(
            padding: const EdgeInsets.all(24.0),
            children: [
              Text(
                _t(isIndo, 'Account Details', 'Detail Akun'),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              
              _buildInfoRow('Email', user.email),
              const Divider(),

              // [BARIS 1: PERAN / ROLE]: Hak Akses Otoritas Sistem (ADMIN, SUB-ADMIN, CREATOR, SELLER, SUB-SELLER, USER)
              _buildRoleBadgeRow(
                _t(isIndo, 'System Role', 'Peran / Hak Akses'),
                user.role,
                isAdmin: isSuperAdmin,
                isSubAdmin: isSubAdmin,
                isSeller: isSeller,
                isSubSeller: isSubSeller,
              ),
              const Divider(),
              
              // [BARIS 2: MEMBERSHIP TIER]: Paket Langganan Billing Majiku
              _buildInfoRow(
                _t(isIndo, 'Membership Tier', 'Paket Langganan'),
                user.userTier.toUpperCase(),
              ),
              const Divider(),
              
              _buildInfoRow(
                _t(isIndo, 'Token Majiku (TM)', 'Token Majiku (TM)'),
                user.tokenBalance.toString(),
              ),
              const Divider(),
              
              const SizedBox(height: 40),

              // --- Bagian Pengaturan Aplikasi ---
              Text(
                _t(isIndo, 'App Settings', 'Pengaturan Aplikasi'),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.language, color: Colors.blueGrey),
                      title: Text(_t(isIndo, 'Language', 'Bahasa')),
                      subtitle: Text(isIndo ? 'Indonesia' : 'English'),
                      trailing: Switch(
                        activeColor: Colors.blue,
                        value: isIndo,
                        onChanged: (val) {
                          if (val) {
                            ref.read(appLanguageProvider.notifier).state = const Locale('id');
                          } else {
                            ref.read(appLanguageProvider.notifier).state = const Locale('en');
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),

              // --- Bagian Platform Eksternal ---
              Text(
                _t(isIndo, 'Other Platforms', 'Platform Lainnya'),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              
              _buildPlatformButton(
                icon: Icons.language,
                title: _t(isIndo, 'Web Version', 'Versi Web'),
                subtitle: 'app.majiku.net',
                url: 'https://app.majiku.net/',
                color: Colors.deepPurple,
              ),

              _buildPlatformButton(
                icon: Icons.shop,
                title: _t(isIndo, 'App Version', 'Versi Aplikasi'),
                subtitle: 'Google Play Store',
                url: 'https://play.google.com/store/apps/details?id=com.mslstudio.majiku',
                color: Colors.green,
              ),

              const SizedBox(height: 28),

              // ===============================================================
              // [AREA 1]: AREA ADMIN PUSAT (SUPERADMIN ONLY)
              // ===============================================================
              if (isSuperAdmin) ...[
                Text(
                  _t(isIndo, 'Central Admin Area', 'Area Admin Pusat'),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF818CF8)),
                ),
                const SizedBox(height: 16),
                
                // Menu Eksklusif Superadmin: Tambah & Kelola Sub-Admin
                _buildSubAdminPortalButton(
                  context: context,
                  isIndo: isIndo,
                ),
                const SizedBox(height: 28),
              ],

              // ===============================================================
              // [AREA 2]: AREA ADMIN & KREATOR (MYTUBE)
              // ===============================================================
              Text(
                _t(isIndo, 'Admin & Creator Area (MyTube)', 'Area Admin & Kreator (MyTube)'),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              
              // 1. Studio Kreator (Terbuka untuk Kreator & Admin Privileges)
              _buildAdminPortalButton(
                context: context,
                isIndo: isIndo,
                hasAccess: isCreator,
              ),

              // 2. Persetujuan Edit Konten Mytube (Bisa Diakses Superadmin & Sub-Admin)
              if (hasAdminPrivileges)
                _buildApprovalPortalButton(
                  context: context,
                  isIndo: isIndo,
                ),

              // 3. Manajemen Akun Kreator (Bisa Diakses Superadmin & Sub-Admin)
              if (hasAdminPrivileges)
                _buildUpgradePortalButton(
                  context: context,
                  isIndo: isIndo,
                ),

              // 4. Daftar Channel (Bisa Diakses Superadmin & Sub-Admin)
              if (hasAdminPrivileges)
                _buildContentManagementButton(
                  context: context,
                  isIndo: isIndo,
                ),

              const SizedBox(height: 28),

              // ===============================================================
              // [AREA 3]: AREA ADMIN & PENJUAL (MARKETPLACE)
              // ===============================================================
              Text(
                _t(isIndo, 'Admin & Seller Area (Marketplace)', 'Area Admin & Penjual (Marketplace)'),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),

              // 1. Studio Seller (Seller, Sub-Seller, Superadmin & Sub-Admin)
              _buildMarketplaceStudioButton(
                context: context,
                isIndo: isIndo,
                hasAccess: isSeller,
                isSubSeller: isSubSeller,
              ),

              // 2. Persetujuan Edit Konten Marketplace (Khusus Superadmin & Sub-Admin)
              if (hasAdminPrivileges)
                _buildMarketplaceApprovalPortalButton(
                  context: context,
                  isIndo: isIndo,
                ),

              // 3. Manajemen Akun Seller (Bisa Diakses Superadmin & Sub-Admin)
              if (hasAdminPrivileges)
                _buildMarketplaceUpgradePortalButton(
                  context: context,
                  isIndo: isIndo,
                ),
              
              const SizedBox(height: 20),
            ],
          );
        },
      ),
    );
  }
}
//............................................................................//