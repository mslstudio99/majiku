//============================================================================//
// DIREKTORI: lib/entertainment/mytube/screens/                              //
// FILE: MYTUBE_CHANNEL_PROFILE_SCREEN.DART                                  //
// PROFIL SALURAN KREATOR MYTUBE (CLEAN HEADER, 2 TAB: SHORTS & LONG)        //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

import '../../../providers/config_provider.dart';
import '../../../providers/user_provider.dart';
import '../../../services/firestore_service.dart';
import '../models/creator_mytube_model.dart';
import '../models/video_mytube_model.dart';
import '../services/firestore_mytube_service.dart';
import '../services/mytube_ad_service.dart';
import 'mytube_feed_screen.dart';
import 'mytube_home_screen.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP                                           //
class MytubeChannelProfileScreen extends ConsumerStatefulWidget {
  final String channelKey; // Bisa berupa channelId atau email/UID
  final String? initialChannelName;
  final String? initialAvatarUrl;

  const MytubeChannelProfileScreen({
    super.key,
    required this.channelKey,
    this.initialChannelName,
    this.initialAvatarUrl,
  });

  @override
  ConsumerState<MytubeChannelProfileScreen> createState() => _MytubeChannelProfileScreenState();
}

class _MytubeChannelProfileScreenState extends ConsumerState<MytubeChannelProfileScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreMytubeService _service = FirestoreMytubeService();
  late final TabController _tabController;

  User? _currentUser;
  bool _isFollowing = false;
  bool _isFollowLoading = false;

  // Batas pagination untuk seksi "Video Lainnya"
  int _shortsOthersLimit = 6;
  int _longsOthersLimit = 6;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this); // 2 Tab: Shorts & Long
    _currentUser = FirebaseAuth.instance.currentUser;
    _checkInitialFollowStatus();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _checkInitialFollowStatus() async {
    final uid = _currentUser?.uid;
    if (uid == null || uid.isEmpty || widget.channelKey.isEmpty) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('mytube_following')
          .doc(widget.channelKey.trim())
          .get();

      if (mounted) {
        setState(() {
          _isFollowing = doc.exists;
        });
      }
    } catch (_) {}
  }

  Future<void> _handleToggleFollow(CreatorMytubeModel creator) async {
    final user = _currentUser;
    if (user == null || _isFollowLoading) return;

    setState(() => _isFollowLoading = true);

    final success = await _service.toggleFollowCreator(
      userId: user.uid,
      creatorKey: creator.channelId.isNotEmpty ? creator.channelId : widget.channelKey,
      channelName: creator.channelName,
      avatarUrl: creator.avatarUrl,
      dominantCategory: '',
      preferredLanguage: '',
      followerName: user.displayName ?? 'Pengikut MyTube',
      followerAvatar: user.photoURL ?? '',
      followerEmail: user.email ?? '',
    );

    if (mounted) {
      setState(() {
        if (success) {
          _isFollowing = !_isFollowing;
        }
        _isFollowLoading = false;
      });

      if (_isFollowing) {
        FirestoreService().logFeatureActivity(
          featureKey: 'mytube',
          subFeatureKey: 'follow_channel_profile',
          eventType: 'conversion',
        );
      }
    }
  }

  void _shareChannel(CreatorMytubeModel creator, bool isIndo) async {
    final shareUrl = 'https://app.majiku.net/?c=${creator.channelId}';
    final shareText = isIndo
        ? '🎬 Kunjungi Saluran MyTube @${creator.channelName}!\n$shareUrl'
        : '🎬 Check out MyTube Channel @${creator.channelName}!\n$shareUrl';

    await Clipboard.setData(ClipboardData(text: shareText));

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isIndo
                ? 'Tautan saluran berhasil disalin ke papan klip!'
                : 'Channel link copied to clipboard!',
          ),
          backgroundColor: const Color(0xFF2563EB),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }
//............................................................................//

//No ke-3....................................................................//
//MAIN BUILD & APPBAR                                                        //
  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    final userCountry = ref.watch(firestoreUserProvider).value?.country;
    final activeLangCode = MytubeHomeScreen.resolveLanguageCode(
      userCountry: userCountry,
      isAppIndo: isIndo,
    );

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
          widget.initialChannelName != null ? '@${widget.initialChannelName}' : 'Channel',
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: StreamBuilder<CreatorMytubeModel?>(
        stream: _service.streamCreatorProfile(
          widget.channelKey.contains('@') ? widget.channelKey : '',
          channelId: !widget.channelKey.contains('@') ? widget.channelKey : null,
        ),
        builder: (context, snapshot) {
          final creator = snapshot.data ??
              CreatorMytubeModel.empty(
                widget.channelKey,
                defaultName: widget.initialChannelName ?? 'Creator',
                defaultAvatar: widget.initialAvatarUrl ?? '',
              );

          return NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              return [
                SliverToBoxAdapter(
                  child: _buildCleanHeader(creator, t, isIndo),
                ),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _SliverAppBarDelegate(
                    TabBar(
                      controller: _tabController,
                      indicatorColor: Colors.amberAccent,
                      labelColor: Colors.amberAccent,
                      unselectedLabelColor: Colors.white60,
                      labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      tabs: [
                        Tab(
                          icon: const Icon(Icons.bolt, size: 18),
                          text: t('Shorts', 'Shorts'),
                        ),
                        Tab(
                          icon: const Icon(Icons.tv_rounded, size: 18),
                          text: t('Videos', 'Video Panjang'),
                        ),
                      ],
                    ),
                  ),
                ),
              ];
            },
            body: TabBarView(
              controller: _tabController,
              children: [
                // TAB 1: SHORTS (DEFAULT)
                _buildChannelContentTab(
                  videoType: 'SHORT',
                  othersLimit: _shortsOthersLimit,
                  onLoadMore: () => setState(() => _shortsOthersLimit += 6),
                  activeLangCode: activeLangCode,
                  t: t,
                ),

                // TAB 2: LONG VIDEOS
                _buildChannelContentTab(
                  videoType: 'LONG',
                  othersLimit: _longsOthersLimit,
                  onLoadMore: () => setState(() => _longsOthersLimit += 6),
                  activeLangCode: activeLangCode,
                  t: t,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
//............................................................................//

//No ke-4....................................................................//
//CLEAN HEADER (AVATAR, STATS 3 BOX, FOLLOW & SHARE)                         //
  Widget _buildCleanHeader(CreatorMytubeModel creator, String Function(String, String) t, bool isIndo) {
    final avatar = creator.avatarUrl.isNotEmpty ? creator.avatarUrl : (widget.initialAvatarUrl ?? '');
    final name = creator.channelName.isNotEmpty ? creator.channelName : (widget.initialChannelName ?? 'Creator');
    final handle = creator.handle.isNotEmpty ? creator.handle : '@${name.toLowerCase().replaceAll(' ', '_')}';

    final isSelf = _currentUser != null &&
        (_currentUser!.uid == creator.creatorId ||
            (_currentUser!.email != null && _currentUser!.email!.toLowerCase() == creator.email.toLowerCase()));

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      decoration: const BoxDecoration(
        color: Color(0xFF16161C),
        border: Border(bottom: BorderSide(color: Colors.white10, width: 0.8)),
      ),
      child: Column(
        children: [
          // 1. Avatar Saluran Besar
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.amberAccent, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.amberAccent.withOpacity(0.25),
                  blurRadius: 12,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: CircleAvatar(
              radius: 42,
              backgroundColor: const Color(0xFF1E1E24),
              backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
              child: avatar.isEmpty
                  ? const Icon(Icons.person, color: Colors.white54, size: 42)
                  : null,
            ),
          ),
          const SizedBox(height: 12),

          // 2. Nama Channel + Centang Verifikasi
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (creator.isVerified) ...[
                const SizedBox(width: 6),
                const Icon(Icons.verified, color: Colors.blueAccent, size: 18),
              ],
            ],
          ),
          const SizedBox(height: 4),

          // 3. Handle Saluran
          Text(
            handle,
            style: const TextStyle(color: Colors.white54, fontSize: 13),
          ),
          const SizedBox(height: 18),

          // 4. Baris 3 Kotak Statistik (Videos, Followers, Views)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildStatBox(
                label: t('Videos', 'Video'),
                value: _formatCompact(creator.totalVideos),
                icon: Icons.video_collection_rounded,
                iconColor: Colors.amberAccent,
              ),
              _buildStatBox(
                label: t('Followers', 'Pengikut'),
                value: _formatCompact(creator.totalFollowers),
                icon: Icons.people_alt_rounded,
                iconColor: Colors.cyanAccent,
              ),
              _buildStatBox(
                label: t('Views', 'Tayangan'),
                value: _formatCompact(creator.totalViews),
                icon: Icons.remove_red_eye_rounded,
                iconColor: Colors.orangeAccent,
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 5. Tombol Aksi: Follow / Unfollow & Share
          Row(
            children: [
              if (!isSelf)
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isFollowing ? const Color(0xFF262630) : Colors.amberAccent,
                      foregroundColor: _isFollowing ? Colors.white : Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: _isFollowing ? Colors.white24 : Colors.amberAccent,
                          width: 1,
                        ),
                      ),
                    ),
                    onPressed: _isFollowLoading ? null : () => _handleToggleFollow(creator),
                    icon: _isFollowLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.amberAccent),
                          )
                        : Icon(
                            _isFollowing ? Icons.how_to_reg_rounded : Icons.person_add_alt_1_rounded,
                            size: 18,
                          ),
                    label: Text(
                      _isFollowing ? t('Following', 'Mengikuti') : t('Follow', 'Ikuti'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                    ),
                  ),
                ),
              if (!isSelf) const SizedBox(width: 10),

              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: const Color(0xFF1E1E24),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: Colors.white24, width: 1),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => _shareChannel(creator, isIndo),
                  icon: const Icon(Icons.share_rounded, size: 17, color: Colors.white70),
                  label: Text(
                    t('Share', 'Bagikan'),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      width: 100,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E26),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          Icon(icon, color: iconColor, size: 18),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ],
      ),
    );
  }
//............................................................................//

//No ke-5....................................................................//
//TAB CONTENT BUILDER: 6 NEW, 6 POPULER, 6 LAINNYA + MUAT LEBIH BANYAK       //
  Widget _buildChannelContentTab({
    required String videoType,
    required int othersLimit,
    required VoidCallback onLoadMore,
    required String? activeLangCode,
    required String Function(String, String) t,
  }) {
    final isLong = videoType == 'LONG';

    return StreamBuilder<List<VideoMytubeModel>>(
      stream: _service.getVideosByTypeStream(
        videoType: videoType,
        channelId: widget.channelKey.contains('@') ? null : widget.channelKey,
        uploaderEmail: widget.channelKey.contains('@') ? widget.channelKey : null,
        limit: 100,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(40),
              child: CircularProgressIndicator(color: Colors.amberAccent),
            ),
          );
        }

        final allVideos = snapshot.data ?? [];
        if (allVideos.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isLong ? Icons.tv_off_rounded : Icons.bolt,
                    color: Colors.white24,
                    size: 56,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isLong
                        ? t('No Long Videos uploaded yet.', 'Belum ada Video Panjang yang diunggah.')
                        : t('No Shorts uploaded yet.', 'Belum ada Video Short yang diunggah.'),
                    style: const TextStyle(color: Colors.white54, fontSize: 13.5),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        // ==========================================================
        // DEDUPLIKASI KONTEN SALURAN: 6 NEW, 6 POPULER, 6 LAINNYA
        // ==========================================================
        final Set<String> displayedIds = {};

        // 1. Seksi New: 6 Video Rilis Terbaru
        final newVideos = allVideos.take(6).toList();
        displayedIds.addAll(newVideos.map((v) => v.id));

        // 2. Seksi Populer: 6 Video Terpopuler (Views tertinggi di luar Seksi New)
        final popularPool = allVideos.where((v) => !displayedIds.contains(v.id)).toList();
        popularPool.sort((a, b) => b.viewsCount.compareTo(a.viewsCount));
        final popularVideos = popularPool.take(6).toList();
        displayedIds.addAll(popularVideos.map((v) => v.id));

        // 3. Seksi Lainnya: Sisa Video yang Belum Muncul
        final othersPool = allVideos.where((v) => !displayedIds.contains(v.id)).toList();
        othersPool.sort((a, b) => b.viewsCount.compareTo(a.viewsCount));

        // Potong sesuai limit pagination (default 6)
        final othersVideos = othersPool.take(othersLimit).toList();
        final bool hasMoreToLoad = othersPool.length > othersLimit;

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- SEKSI 1: NEW (MAKSIMAL 6) ---
              if (newVideos.isNotEmpty) ...[
                _buildSectionTitle(
                  title: isLong ? 'New Videos' : 'ShoVi New',
                  subtitle: t('Latest releases', 'Video terbaru rilis'),
                  icon: Icons.fiber_new_rounded,
                  iconColor: Colors.amberAccent,
                ),
                const SizedBox(height: 12),
                _buildResponsiveGrid(newVideos, isLong, activeLangCode, t),
                const SizedBox(height: 28),
              ],

              // --- SEKSI 2: POPULER (MAKSIMAL 6) ---
              if (popularVideos.isNotEmpty) ...[
                _buildSectionTitle(
                  title: isLong ? 'Popular Videos' : 'ShoVi Populer',
                  subtitle: t('Most watched on this channel', 'Paling banyak ditonton di saluran ini'),
                  icon: Icons.local_fire_department_rounded,
                  iconColor: Colors.deepOrangeAccent,
                ),
                const SizedBox(height: 12),
                _buildResponsiveGrid(popularVideos, isLong, activeLangCode, t),
                const SizedBox(height: 28),
              ],

              // --- SEKSI 3: LAINNYA (6 VIDEO + TOMBOL MUAT LEBIH BANYAK) ---
              if (othersVideos.isNotEmpty) ...[
                _buildSectionTitle(
                  title: isLong ? 'Other Videos' : 'ShoVi Others',
                  subtitle: t('More from this creator', 'Video lainnya dari kreator ini'),
                  icon: Icons.auto_awesome_motion_rounded,
                  iconColor: Colors.cyanAccent,
                ),
                const SizedBox(height: 12),
                _buildResponsiveGrid(othersVideos, isLong, activeLangCode, t),

                // Tombol Muat Lebih Banyak jika stok masih ada
                if (hasMoreToLoad) ...[
                  const SizedBox(height: 20),
                  Center(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.amberAccent,
                        backgroundColor: const Color(0xFF1E1E26),
                        side: const BorderSide(color: Colors.amberAccent, width: 1),
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                      onPressed: onLoadMore,
                      icon: const Icon(Icons.expand_more_rounded, size: 20),
                      label: Text(
                        t('Load More Videos', 'Muat Video Lainnya'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildSectionTitle({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: iconColor.withOpacity(0.35)),
          ),
          child: Icon(icon, color: iconColor, size: 18),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 15.5,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildResponsiveGrid(
    List<VideoMytubeModel> videos,
    bool isLong,
    String? activeLangCode,
    String Function(String, String) t,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth >= 800;
        final int cols = isLong ? (isWide ? 3 : 1) : (isWide ? 5 : 2);
        final double ratio = isLong ? 1.20 : 0.52;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 12,
            mainAxisSpacing: 16,
            childAspectRatio: ratio,
          ),
          itemCount: videos.length,
          itemBuilder: (context, idx) {
            return _buildVideoCard(videos[idx], isLong, activeLangCode, t);
          },
        );
      },
    );
  }
//............................................................................//

//No ke-6....................................................................//
//VIDEO CARD PERSIS HOME: JUDUL ATAS, POSTER THUMBNAIL, VIEWS & KATEGORI     //
  Widget _buildVideoCard(
    VideoMytubeModel video,
    bool isLongVideo,
    String? activeLangCode,
    String Function(String, String) t,
  ) {
    final double targetPosterRatio = isLongVideo ? (16 / 9) : (9 / 16);

    final List<String> effectiveCategories = video.categories.isNotEmpty
        ? video.categories
        : (video.category.trim().isNotEmpty ? [video.category.trim()] : const ['Comedy & Funny']);

    return InkWell(
      onTap: () {
        MytubeAdService.instance.showAdIfEligible(
          onActionProceed: () {
            if (mounted) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => MytubeFeedScreen(
                    initialVideoId: video.id,
                    initialVideoType: isLongVideo ? 'LONG' : 'SHORT',
                  ),
                ),
              );
            }
          },
        );
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A22),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12, width: 0.8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.35),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. JUDUL DI ATAS THUMBNAIL (HURUF BESAR / KAPITAL)
            SizedBox(
              height: 36,
              child: _buildDynamicTitle(video, activeLangCode),
            ),
            const SizedBox(height: 6),

            // 2. POSTER THUMBNAIL DENGAN BADGE DURASI
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: targetPosterRatio,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(color: const Color(0xFF141418)),
                        if (video.thumbnailUrl.isNotEmpty)
                          Image.network(
                            video.thumbnailUrl,
                            fit: BoxFit.contain,
                            alignment: Alignment.center,
                            errorBuilder: (_, __, ___) => _buildFallbackPoster(),
                          )
                        else
                          _buildFallbackPoster(),

                        // Badge Durasi di Sudut Kanan Bawah
                        Positioned(
                          bottom: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.8),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _formatDuration(video.durationSeconds),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),

            // 3. BARIS 1: KATEGORI 1 (RATA KIRI)
            Align(
              alignment: Alignment.centerLeft,
              child: _buildCategoryBadge(effectiveCategories.first),
            ),
            const SizedBox(height: 4),

            // 4. BARIS 2: VIEWS & KATEGORI 2 (JIKA ADA)
            Row(
              children: [
                const Icon(Icons.remove_red_eye_rounded, color: Colors.white38, size: 12),
                const SizedBox(width: 4),
                Text(
                  _formatCompact(video.viewsCount),
                  style: const TextStyle(color: Colors.white38, fontSize: 10.5),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: effectiveCategories.length > 1
                        ? _buildCategoryBadge(effectiveCategories[1])
                        : const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryBadge(String categoryName) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        categoryName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.amberAccent,
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildDynamicTitle(VideoMytubeModel video, String? targetLangCode) {
    if (targetLangCode != null && targetLangCode.isNotEmpty) {
      final memoryKey = '${video.id}_$targetLangCode';

      if (MytubeHomeScreen.titleMemoryCache.containsKey(memoryKey)) {
        return Text(
          MytubeHomeScreen.titleMemoryCache[memoryKey]!.toUpperCase(),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            height: 1.25,
          ),
        );
      }

      final sharedTitleUrl = video.titles?[targetLangCode];
      if (sharedTitleUrl != null && sharedTitleUrl.isNotEmpty) {
        if (MytubeHomeScreen.titleMemoryCache.containsKey(sharedTitleUrl)) {
          return Text(
            MytubeHomeScreen.titleMemoryCache[sharedTitleUrl]!.toUpperCase(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              height: 1.25,
            ),
          );
        }

        return FutureBuilder<String>(
          future: http.get(Uri.parse(sharedTitleUrl)).then((res) {
            if (res.statusCode == 200 && res.body.trim().isNotEmpty) {
              final upper = res.body.trim().toUpperCase();
              MytubeHomeScreen.titleMemoryCache[memoryKey] = upper;
              MytubeHomeScreen.titleMemoryCache[sharedTitleUrl] = upper;
              return upper;
            }
            return video.title.toUpperCase();
          }).catchError((_) => video.title.toUpperCase()),
          builder: (context, snap) {
            final titleText = (snap.data ?? video.title).toUpperCase();
            return Text(
              titleText,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                height: 1.25,
              ),
            );
          },
        );
      }
    }

    return Text(
      video.title.toUpperCase(),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 12,
        fontWeight: FontWeight.bold,
        height: 1.25,
      ),
    );
  }

  Widget _buildFallbackPoster() {
    return Container(
      color: const Color(0xFF141418),
      child: const Center(
        child: Icon(Icons.play_circle_fill_rounded, color: Colors.white24, size: 36),
      ),
    );
  }

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _formatCompact(int count) {
    if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(1)}M';
    } else if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return '$count';
  }
}

// Delegate pembantu TabBar agar tetap menempel (pinned) saat di-scroll
class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;

  _SliverAppBarDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: const Color(0xFF18181F),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return false;
  }
}
//............................................................................//