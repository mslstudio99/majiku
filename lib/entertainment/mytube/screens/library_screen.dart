//============================================================================//
// DIREKTORI: lib/entertainment/mytube/screens/                              //
// FILE: LIBRARY_SCREEN.DART                                                 //
// LAYAR KOLEKSI MYTUBE (TAB 1: VIDEO TERSIMPAN, TAB 2: CHANNEL DIIKUTI)      //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../providers/config_provider.dart';
import '../services/firestore_mytube_service.dart';
import '../services/mytube_ad_service.dart';
import 'mytube_feed_screen.dart';
import 'mytube_channel_profile_screen.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP                                           //
class LibraryScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;

  const LibraryScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final FirestoreMytubeService _service = FirestoreMytubeService();
  User? _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
//............................................................................//

//No ke-3....................................................................//
//MAIN BUILD, APPBAR & TABBAR                                                //
  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    final uid = _currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFF101014),
      appBar: AppBar(
        backgroundColor: const Color(0xFF18181F),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          t('My Library', 'Koleksi Saya'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.amberAccent,
          indicatorWeight: 2.5,
          labelColor: Colors.amberAccent,
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
          tabs: [
            Tab(
              icon: const Icon(Icons.bookmark_rounded, size: 20),
              text: t('Saved Videos', 'Video Tersimpan'),
            ),
            Tab(
              icon: const Icon(Icons.people_alt_rounded, size: 20),
              text: t('Following', 'Diikuti'),
            ),
          ],
        ),
      ),
      body: uid.isEmpty
          ? _buildGuestState(t)
          : TabBarView(
              controller: _tabController,
              children: [
                _buildSavedVideosTab(uid, t, isIndo),
                _buildFollowingChannelsTab(uid, t, isIndo),
              ],
            ),
    );
  }

  Widget _buildGuestState(String Function(String, String) t) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline_rounded, color: Colors.white24, size: 56),
          const SizedBox(height: 14),
          Text(
            t('Please sign in to view your library.', 'Silakan masuk akun untuk melihat koleksi Anda.'),
            style: const TextStyle(color: Colors.white60, fontSize: 13.5),
          ),
        ],
      ),
    );
  }
//............................................................................//

//No ke-4....................................................................//
//TAB 1: SAVED VIDEOS (NAVIGASI KE FEED DENGAN INITIAL VIDEO & AD CHECK)     //
  Widget _buildSavedVideosTab(
    String uid,
    String Function(String, String) t,
    bool isIndo,
  ) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('mytube_saves')
          .orderBy('saved_at', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.amberAccent),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.bookmark_border_rounded, color: Colors.white24, size: 64),
                const SizedBox(height: 14),
                Text(
                  t('No saved videos yet.', 'Belum ada video yang disimpan.'),
                  style: const TextStyle(color: Colors.white54, fontSize: 14),
                ),
                const SizedBox(height: 6),
                Text(
                  t(
                    'Bookmark videos from the feed to watch them later.',
                    'Tandai video di feed untuk ditonton kembali nanti.',
                  ),
                  style: const TextStyle(color: Colors.white30, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, idx) {
            final data = docs[idx].data() as Map<String, dynamic>;
            final videoId = data['video_id']?.toString() ?? docs[idx].id;
            final videoType = data['video_type']?.toString().toUpperCase() ?? 'SHORT';
            final channelId = data['channel_id']?.toString() ?? '';
            final uploaderEmail = data['uploader_email']?.toString() ?? '';
            final uploaderId = data['uploader_id']?.toString() ?? '';
            final isLong = videoType == 'LONG';

            return Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  // [NATURAL BREAK INTERSTITIAL]: Putar video target langsung di Feed Screen
                  MytubeAdService.instance.showAdIfEligible(
                    onActionProceed: () {
                      if (context.mounted) {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => MytubeFeedScreen(
                              initialVideoId: videoId,
                              initialVideoType: videoType,
                            ),
                          ),
                        );
                      }
                    },
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E24),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white10, width: 0.8),
                  ),
                  child: Row(
                    children: [
                      // Badge Tipe Video (SHORT / LONG)
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: isLong
                              ? Colors.orangeAccent.withOpacity(0.15)
                              : Colors.amberAccent.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isLong
                                ? Colors.orangeAccent.withOpacity(0.4)
                                : Colors.amberAccent.withOpacity(0.4),
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          isLong ? Icons.tv_rounded : Icons.bolt,
                          color: isLong ? Colors.orangeAccent : Colors.amberAccent,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Informasi Dokumen Video
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              videoId,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.white10,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    isLong ? 'Long Video' : 'Shorts',
                                    style: TextStyle(
                                      color: isLong ? Colors.orangeAccent : Colors.amberAccent,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  t('Tap to play', 'Ketuk untuk putar'),
                                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Tombol Hapus Simpanan
                      IconButton(
                        tooltip: t('Remove from saved', 'Hapus dari simpanan'),
                        icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 22),
                        onPressed: () async {
                          await _service.toggleSaveVideo(
                            videoId: videoId,
                            userId: uid,
                            channelId: channelId,
                            uploaderEmail: uploaderEmail,
                            uploaderId: uploaderId,
                            videoType: videoType,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
//............................................................................//

//No ke-5....................................................................//
//TAB 2: FOLLOWING CHANNELS (NAVIGASI KE CHANNEL PROFILE SCREEN & UNFOLLOW)  //
  Widget _buildFollowingChannelsTab(
    String uid,
    String Function(String, String) t,
    bool isIndo,
  ) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('mytube_following')
          .orderBy('followed_at', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.amberAccent),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.people_outline_rounded, color: Colors.white24, size: 64),
                const SizedBox(height: 14),
                Text(
                  t('Not following any channels yet.', 'Belum mengikuti channel mana pun.'),
                  style: const TextStyle(color: Colors.white54, fontSize: 14),
                ),
                const SizedBox(height: 6),
                Text(
                  t(
                    'Follow creators in MyTube to keep up with their latest videos.',
                    'Ikuti kreator di MyTube untuk melihat video terbaru mereka.',
                  ),
                  style: const TextStyle(color: Colors.white30, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, idx) {
            final data = docs[idx].data() as Map<String, dynamic>;
            final creatorKey = docs[idx].id;
            final channelName = data['channel_name']?.toString() ?? 'Creator';
            final avatarUrl = data['avatar_url']?.toString() ?? '';

            return Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  // [NAVIGASI KE CHANNEL PROFILE]: Menuju ke Halaman Profil Saluran Kreator
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => MytubeChannelProfileScreen(
                        channelKey: creatorKey,
                        initialChannelName: channelName,
                        initialAvatarUrl: avatarUrl,
                      ),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E24),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white10, width: 0.8),
                  ),
                  child: Row(
                    children: [
                      // Avatar Saluran Kreator
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: Colors.white12,
                        backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                        child: avatarUrl.isEmpty
                            ? const Icon(Icons.person, color: Colors.white54, size: 22)
                            : null,
                      ),
                      const SizedBox(width: 14),

                      // Nama Saluran Kreator
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '@$channelName',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              t('View Channel', 'Lihat Saluran'),
                              style: const TextStyle(color: Colors.white38, fontSize: 11),
                            ),
                          ],
                        ),
                      ),

                      // Tombol Berhenti Mengikuti (Unfollow)
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white70,
                          backgroundColor: Colors.white10,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: Colors.white24, width: 0.8),
                          ),
                        ),
                        onPressed: () async {
                          await _service.toggleFollowCreator(
                            userId: uid,
                            creatorKey: creatorKey,
                            channelName: channelName,
                            avatarUrl: avatarUrl,
                          );
                        },
                        child: Text(
                          t('Unfollow', 'Berhenti'),
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
//............................................................................//