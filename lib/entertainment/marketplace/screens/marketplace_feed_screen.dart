//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: MARKETPLACE_FEED_SCREEN.DART                                         //
// LAYAR FEED PORTRAIT 9:16 (AUDIO-SLIDESHOW SYNC, DESKRIPSI & WHATSAPP)      //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS & DEPENDENCIES                                                     //
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../../providers/config_provider.dart';
import '../models/marketplace_model.dart';
import '../services/firestore_marketplace_service.dart';
import 'marketplace_home_screen.dart';
import 'marketplace_seller_profile_screen.dart';
import 'marketplace_chat_room_screen.dart';
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP (DILENGKAPI TICKER, MUTEX & KOLEKSI STATE)//
class MarketplaceFeedScreen extends ConsumerStatefulWidget {
  final String? initialProductId;

  const MarketplaceFeedScreen({
    super.key,
    this.initialProductId,
  });

  @override
  ConsumerState<MarketplaceFeedScreen> createState() => _MarketplaceFeedScreenState();
}

class _MarketplaceFeedScreenState extends ConsumerState<MarketplaceFeedScreen>
    with TickerProviderStateMixin {
  final FirestoreMarketplaceService _service = FirestoreMarketplaceService();
  late final PageController _pageController;

  List<MarketplaceProductModel> _products = [];
  int _currentIndex = 0;
  bool _isLoading = true;
  bool _hasJumpedToInitial = false;

  User? _currentUser;
  StreamSubscription<List<MarketplaceProductModel>>? _productsSubscription;

  // [KUNCI ANTI-SUARA DOBEL]: Session Guard Mutex untuk Pemutar Audio Asynchronous
  int _activeSessionId = 0;
  VideoPlayerController? _pendingController;
  VideoPlayerController? _audioController;

  Timer? _slideshowTimer;
  int _currentPhotoIndex = 0;
  bool _isAudioPlaying = false;
  bool _isMuted = false;
  bool _isPlaybackFinished = false;

  // [EFEK ZOOM-PAN SINEMATIK]: Controller Animasi Ken Burns
  late AnimationController _zoomPanController;
  late Animation<double> _scaleAnimation;
  late Animation<Offset> _panAnimation;

  // Cache lokal interaksi pengguna & Penambahan View Instan (0 ms)
  final Set<String> _likedProductIds = {};
  final Set<String> _savedProductIds = {};
  final Set<String> _followingSellerIds = {};
  final Map<String, int> _localViewsDelta = {}; // [BARU]: Penambah view instan di layar

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    _pageController = PageController();

    _zoomPanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3500),
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _zoomPanController, curve: Curves.easeInOutSine),
    );

    _panAnimation = Tween<Offset>(
      begin: const Offset(0.0, 0.0),
      end: const Offset(0.015, -0.01),
    ).animate(
      CurvedAnimation(parent: _zoomPanController, curve: Curves.easeInOutSine),
    );

    _loadUserSavedAndFollowingIds();
    _loadFeedProducts();
  }

  @override
  void dispose() {
    _hardStopPlayback();
    _productsSubscription?.cancel();
    _productsSubscription = null;
    _zoomPanController.dispose();
    _pageController.dispose();
    super.dispose();
  }
//............................................................................//

//No ke-3....................................................................//
//LIFECYCLE, AUDIO INITIALIZER (ANTI-RACE CONDITION) & INTERACTION LOGIC     //
  // Helper dwibahasa reaktif state internal
  bool get _isIndo => ref.read(appLanguageProvider).languageCode == 'id';
  String _t(String en, String id) => _isIndo ? id : en;

  Future<void> _loadUserSavedAndFollowingIds() async {
    final uid = _currentUser?.uid;
    if (uid == null || uid.isEmpty) return;

    try {
      final savesSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('marketplace_saves')
          .get();

      final followSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('marketplace_following')
          .get();

      if (mounted) {
        setState(() {
          _savedProductIds.addAll(savesSnap.docs.map((d) => d.id));
          _followingSellerIds.addAll(followSnap.docs.map((d) => d.id));
        });
      }
    } catch (_) {}
  }

  /// [HELPER PENCATAT VIEW PARIPURNA]: Langsung update angka di layar (0 ms) & kirim ke Firestore
  void _recordProductView(MarketplaceProductModel product) {
    if (product.id.isEmpty) return;

    // 1. Pembaruan Instan di Layar Pengguna
    if (mounted) {
      setState(() {
        _localViewsDelta[product.id] = (_localViewsDelta[product.id] ?? 0) + 1;
      });
    }

    // 2. Sinkronisasi Permanen ke Database Firestore di Latar Belakang
    _service.incrementProductViews(product.id, sellerId: product.sellerId);
  }

  /// Menghitung total view terkini (Data Firestore + Penambahan Lokal Saat Ini)
  int _getEffectiveViews(MarketplaceProductModel product) {
    final delta = _localViewsDelta[product.id] ?? 0;
    return product.viewsCount + delta;
  }

  Future<void> _loadFeedProducts() async {
    _productsSubscription?.cancel();
    _productsSubscription = _service.streamReadyProducts().listen((data) {
      if (!mounted) return;

      final bool isFirstLoad = _products.isEmpty;

      setState(() {
        _products = data;
        _isLoading = false;
      });

      // 1. Lompat ke produk sasaran & CATAT VIEW saat pertama kali dibuka dari Beranda
      if (!_hasJumpedToInitial && widget.initialProductId != null && _products.isNotEmpty) {
        final targetIdx = _products.indexWhere((p) => p.id == widget.initialProductId);
        if (targetIdx != -1) {
          _hasJumpedToInitial = true;
          _currentIndex = targetIdx;

          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_pageController.hasClients) {
              _pageController.jumpToPage(targetIdx);
            }
          });

          _initProductPlayback(targetIdx);
          _recordProductView(_products[targetIdx]); // [PENCATAT VIEW DARI HOME]
          return;
        }
      }

      // 2. Pemutaran awal jika dibuka langsung ke feed
      if (isFirstLoad &&
          _audioController == null &&
          _pendingController == null &&
          _products.isNotEmpty &&
          !_hasJumpedToInitial) {
        _initProductPlayback(_currentIndex);
        _recordProductView(_products[_currentIndex]); // [PENCATAT VIEW AWAL]
      }
    });
  }

  void _hardStopPlayback() {
    _activeSessionId++;

    _slideshowTimer?.cancel();
    _slideshowTimer = null;
    _zoomPanController.stop();

    if (_pendingController != null) {
      _pendingController!.dispose();
      _pendingController = null;
    }

    if (_audioController != null) {
      _audioController!.removeListener(_audioProgressListener);
      _audioController!.pause();
      _audioController!.dispose();
      _audioController = null;
    }
    _isAudioPlaying = false;
  }

  void _onPageChanged(int index) {
    if (index == _currentIndex && (_audioController != null || _pendingController != null)) {
      return;
    }

    setState(() {
      _currentIndex = index;
      _currentPhotoIndex = 0;
      _isPlaybackFinished = false;
    });

    _initProductPlayback(index);

    // [PENCATAT VIEW SAAT SCROLL]:
    if (index < _products.length) {
      _recordProductView(_products[index]);
    }
  }

  Future<void> _initProductPlayback(int index) async {
    _hardStopPlayback();

    if (index >= _products.length) return;
    final product = _products[index];

    if (product.audioUrl.isNotEmpty) {
      final int currentSession = _activeSessionId;

      try {
        final controller = VideoPlayerController.networkUrl(Uri.parse(product.audioUrl));
        _pendingController = controller;

        await controller.initialize();

        if (currentSession != _activeSessionId || !mounted) {
          controller.dispose();
          return;
        }

        _pendingController = null;

        controller.setLooping(false);
        controller.setVolume(_isMuted ? 0.0 : 1.0);
        controller.addListener(_audioProgressListener);

        await controller.play();

        if (currentSession != _activeSessionId || !mounted) {
          controller.removeListener(_audioProgressListener);
          controller.pause();
          controller.dispose();
          return;
        }

        setState(() {
          _audioController = controller;
          _isAudioPlaying = true;
          _isPlaybackFinished = false;
        });

        _startSlideshowSync(product, controller.value.duration);
      } catch (e) {
        debugPrint('[MARKETPLACE AUDIO ERROR]: $e');
        if (_pendingController != null) {
          _pendingController!.dispose();
          _pendingController = null;
        }
      }
    }
  }

  void _audioProgressListener() {
    if (_audioController == null || !mounted) return;

    final value = _audioController!.value;
    if (value.isInitialized && value.duration > Duration.zero) {
      if (value.position >= value.duration) {
        setState(() {
          _isAudioPlaying = false;
          _isPlaybackFinished = true;
        });
        _slideshowTimer?.cancel();
        _zoomPanController.stop();
        _audioController?.pause();
      }
    }
  }

  void _startSlideshowSync(MarketplaceProductModel product, Duration audioDuration) {
    _slideshowTimer?.cancel();

    final photoCount = product.imageUrls.length;
    final totalSeconds = audioDuration.inSeconds > 0 ? audioDuration.inSeconds : 15;
    final int intervalMs = photoCount > 1
        ? ((totalSeconds * 1000) / photoCount).round().clamp(2500, 6000)
        : totalSeconds * 1000;

    _zoomPanController.duration = Duration(milliseconds: intervalMs);
    _zoomPanController.forward(from: 0.0);

    if (photoCount <= 1) return;

    _slideshowTimer = Timer.periodic(Duration(milliseconds: intervalMs), (timer) {
      if (!mounted || _isPlaybackFinished || !_isAudioPlaying) {
        timer.cancel();
        return;
      }

      setState(() {
        _currentPhotoIndex = (_currentPhotoIndex + 1) % photoCount;
      });

      _zoomPanController.forward(from: 0.0);
    });
  }

  // --- PEMICU PLAY / PAUSE & PENAMBAH VIEW SAAT REPLAY ---
  void _togglePlayPause() {
    if (_audioController == null) {
      if (_currentIndex < _products.length) {
        _initProductPlayback(_currentIndex);
        _recordProductView(_products[_currentIndex]);
      }
      return;
    }

    setState(() {
      if (_audioController!.value.isPlaying) {
        _audioController!.pause();
        _slideshowTimer?.cancel();
        _zoomPanController.stop();
        _isAudioPlaying = false;
      } else {
        // [KUNCI VIEW REPLAY]: Jika diputar ulang dari posisi selesai, catat penambahan view baru!
        if (_isPlaybackFinished) {
          _audioController!.seekTo(Duration.zero);
          _isPlaybackFinished = false;
          _currentPhotoIndex = 0;

          if (_currentIndex < _products.length) {
            _recordProductView(_products[_currentIndex]); // Tambah view saat Replay!
          }
        }

        _audioController!.play();
        if (_currentIndex < _products.length) {
          _startSlideshowSync(_products[_currentIndex], _audioController!.value.duration);
        }
        _isAudioPlaying = true;
      }
    });
  }

  void _toggleMute() {
    setState(() {
      _isMuted = !_isMuted;
      _audioController?.setVolume(_isMuted ? 0.0 : 1.0);
    });
  }

  void _toggleLike(String productId) {
    setState(() {
      if (_likedProductIds.contains(productId)) {
        _likedProductIds.remove(productId);
      } else {
        _likedProductIds.add(productId);
      }
    });
  }

  Future<void> _toggleSaveProduct(MarketplaceProductModel product) async {
    final uid = _currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('Please log in first to save this product.', 'Silakan login terlebih dahulu untuk menyimpan produk.')),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final isSaved = _savedProductIds.contains(product.id);
    setState(() {
      if (isSaved) {
        _savedProductIds.remove(product.id);
      } else {
        _savedProductIds.add(product.id);
      }
    });

    final docRef = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('marketplace_saves')
        .doc(product.id);

    try {
      if (isSaved) {
        await docRef.delete();
      } else {
        await docRef.set({
          'product_id': product.id,
          'seller_id': product.sellerId,
          'title': product.title,
          'price': product.price,
          'image_url': product.imageUrls.isNotEmpty ? product.imageUrls.first : '',
          'seller_name': product.sellerName,
          'seller_city': product.sellerCity,
          'category': product.category,
          'saved_at': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint('[MARKETPLACE SAVE ERROR]: $e');
    }
  }

  Future<void> _toggleFollowSeller(MarketplaceProductModel product) async {
    final uid = _currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('Please log in first to follow this store.', 'Silakan login terlebih dahulu untuk mengikuti toko.')),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final sellerId = product.sellerId;
    if (sellerId.isEmpty) return;

    final isFollowing = _followingSellerIds.contains(sellerId);
    setState(() {
      if (isFollowing) {
        _followingSellerIds.remove(sellerId);
      } else {
        _followingSellerIds.add(sellerId);
      }
    });

    final docRef = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('marketplace_following')
        .doc(sellerId);

    try {
      if (isFollowing) {
        await docRef.delete();
      } else {
        await docRef.set({
          'seller_id': sellerId,
          'store_name': product.sellerName,
          'seller_city': product.sellerCity,
          'avatar_url': product.sellerAvatarUrl,
          'followed_at': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint('[MARKETPLACE FOLLOW ERROR]: $e');
    }
  }

  String _formatRupiah(double amount) {
    final str = amount.toInt().toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i != 0) buffer.write('.');
    }
    return 'Rp ${buffer.toString().split('').reversed.join('')}';
  }

  String _formatCompact(int count) {
    if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(1)}M';
    } else if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return '$count';
  }
//............................................................................//

//No ke-4....................................................................//
//MAIN BUILD, PAGEVIEW VERTICAL & BOTTOM NAVIGATION BAR (PESAN SISTEM MAJIKU)//
  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _hardStopPlayback();
          _productsSubscription?.cancel();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: Colors.amberAccent))
            : _products.isEmpty
                ? _buildEmptyState(t)
                : Stack(
                    children: [
                      // 1. PAGEVIEW VERTIKAL FEED PORTRAIT
                      PageView.builder(
                        controller: _pageController,
                        scrollDirection: Axis.vertical,
                        itemCount: _products.length,
                        onPageChanged: _onPageChanged,
                        itemBuilder: (context, index) {
                          final product = _products[index];
                          return _buildFeedItem(product, t);
                        },
                      ),

                      // 2. TOP BAR MINIMALIS
                      _buildTopBar(t),

                      // 3. BOTTOM NAVIGATION BAR (MP, DESKRIPSI, PESAN SISTEM, LIBRARY)
                      _buildBottomNavigationBar(t, isIndo),
                    ],
                  ),
      ),
    );
  }

  Widget _buildTopBar(String Function(String, String) t) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
              onPressed: () {
                _hardStopPlayback();
                _productsSubscription?.cancel();
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (context) => const MarketplaceHomeScreen()),
                  );
                }
              },
            ),

            IconButton(
              icon: Icon(
                _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                color: Colors.white,
                size: 22,
              ),
              onPressed: _toggleMute,
            ),
          ],
        ),
      ),
    );
  }

  // --- BOTTOM NAVIGATION BAR (MP, DESKRIPSI, PESAN KE SELLER, LIBRARY) ---
  Widget _buildBottomNavigationBar(String Function(String, String) t, bool isIndo) {
    final currentProduct = (_products.isNotEmpty && _currentIndex < _products.length)
        ? _products[_currentIndex]
        : null;

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: EdgeInsets.only(
          top: 6,
          bottom: MediaQuery.of(context).padding.bottom > 0 ? MediaQuery.of(context).padding.bottom : 6,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF0F0F12).withOpacity(0.94),
          border: const Border(top: BorderSide(color: Colors.white12, width: 0.8)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            // 1. KATALOG BERANDA MP
            InkWell(
              onTap: () {
                _hardStopPlayback();
                _productsSubscription?.cancel();
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (context) => const MarketplaceHomeScreen()),
                  );
                }
              },
              borderRadius: BorderRadius.circular(12),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.grid_view_rounded, color: Colors.white70, size: 24),
                    SizedBox(height: 2),
                    Text('MP', style: TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),

            // 2. TOMBOL DESKRIPSI & SPESIFIKASI UNIT (DWIBAHASA)
            InkWell(
              onTap: () {
                if (currentProduct != null) {
                  _showDescriptionSheet(currentProduct, t, isIndo);
                }
              },
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.description_rounded, color: Colors.white70, size: 24),
                    const SizedBox(height: 2),
                    Text(
                      t('Description', 'Deskripsi'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),

            // 3. TOMBOL PESAN KE SELLER (SALURAN SISTEM MAJIKU)
            InkWell(
              onTap: () {
                if (currentProduct != null) {
                  _openInSystemSellerChat(currentProduct, t, isIndo);
                }
              },
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.forum_rounded, color: Colors.amberAccent, size: 23),
                    const SizedBox(height: 2),
                    Text(
                      t('Message', 'Pesan'),
                      style: const TextStyle(color: Colors.amberAccent, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),

            // 4. TOMBOL LIBRARY KOLEKSI
            InkWell(
              onTap: () => _showLibraryModalSheet(t, isIndo),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.bookmarks_rounded, color: Colors.white70, size: 22),
                    const SizedBox(height: 2),
                    Text(
                      t('Library', 'Koleksi'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- ITEM FEED DENGAN PENGUNCI PORTRAIT 9:16 DAN TRANSISI PUDAR LEMBUT ---
  Widget _buildFeedItem(MarketplaceProductModel product, String Function(String, String) t) {
    final photoUrls = product.imageUrls;
    final int safePhotoIdx = _currentPhotoIndex < photoUrls.length ? _currentPhotoIndex : 0;
    final currentPhoto = photoUrls.isNotEmpty ? photoUrls[safePhotoIdx] : '';

    final double bottomSafePadding = MediaQuery.of(context).padding.bottom > 0
        ? MediaQuery.of(context).padding.bottom + 65.0
        : 72.0;

    return Center(
      child: AspectRatio(
        aspectRatio: 9 / 16,
        child: Container(
          color: Colors.black,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _togglePlayPause,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRect(
                  child: AnimatedBuilder(
                    animation: _zoomPanController,
                    builder: (context, child) {
                      final scale = _isAudioPlaying ? _scaleAnimation.value : 1.0;
                      final offset = _isAudioPlaying ? _panAnimation.value : Offset.zero;

                      return Transform.translate(
                        offset: Offset(
                          offset.dx * 360.0,
                          offset.dy * 640.0,
                        ),
                        child: Transform.scale(
                          scale: scale,
                          child: child,
                        ),
                      );
                    },
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 800),
                      switchInCurve: Curves.easeInOut,
                      switchOutCurve: Curves.easeInOut,
                      transitionBuilder: (Widget child, Animation<double> animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: child,
                        );
                      },
                      child: SizedBox.expand(
                        key: ValueKey<String>(currentPhoto),
                        child: currentPhoto.isNotEmpty
                            ? Image.network(
                                currentPhoto,
                                fit: BoxFit.cover,
                                alignment: Alignment.center,
                                errorBuilder: (_, __, ___) => Container(color: const Color(0xFF141418)),
                              )
                            : Container(color: const Color(0xFF141418)),
                      ),
                    ),
                  ),
                ),

                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 380,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withOpacity(0.95),
                          Colors.black.withOpacity(0.55),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),

                if (photoUrls.length > 1)
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 48,
                    left: 16,
                    right: 16,
                    child: Row(
                      children: List.generate(photoUrls.length, (i) {
                        final bool isPassed = i <= safePhotoIdx;
                        return Expanded(
                          child: Container(
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: isPassed ? Colors.amberAccent : Colors.white24,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),

                if (!_isAudioPlaying)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.amberAccent.withOpacity(0.8), width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.5),
                            blurRadius: 16,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Icon(
                        _isPlaybackFinished ? Icons.replay_rounded : Icons.play_arrow_rounded,
                        color: Colors.amberAccent,
                        size: 44,
                      ),
                    ),
                  ),

                Positioned(
                  right: 12,
                  bottom: bottomSafePadding,
                  child: _buildRightActionColumn(product, t),
                ),

                Positioned(
                  left: 16,
                  right: 76,
                  bottom: bottomSafePadding - 10,
                  child: _buildBottomMetadata(product, t),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
//............................................................................//

//No ke-5....................................................................//
//RIGHT ACTIONS, IN-SYSTEM CHAT NAVIGATOR, SPESIFIKASI & MODAL LIBRARY       //
  Widget _buildRightActionColumn(MarketplaceProductModel product, String Function(String, String) t) {
    final isLiked = _likedProductIds.contains(product.id);
    final isSaved = _savedProductIds.contains(product.id);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. TAYANGAN (VIEWS)
        _buildActionButton(
          icon: Icons.remove_red_eye_rounded,
          iconColor: Colors.white70,
          label: _formatCompact(_getEffectiveViews(product)),
          onTap: () {},
        ),
        const SizedBox(height: 14),

        // 2. TOMBOL LIKE
        _buildActionButton(
          icon: isLiked ? Icons.favorite : Icons.favorite_border,
          iconColor: isLiked ? Colors.redAccent : Colors.white,
          label: _formatCompact(product.likesCount + (isLiked ? 1 : 0)),
          onTap: () => _toggleLike(product.id),
        ),
        const SizedBox(height: 14),

        // 3. TOMBOL SIMPAN / BOOKMARK
        _buildActionButton(
          icon: isSaved ? Icons.bookmark : Icons.bookmark_border,
          iconColor: isSaved ? Colors.amberAccent : Colors.white,
          label: isSaved ? t('Saved', 'Tersimpan') : t('Save', 'Simpan'),
          onTap: () => _toggleSaveProduct(product),
        ),
        const SizedBox(height: 14),

        // 4. TOMBOL BAGIKAN (SHARE)
        _buildActionButton(
          icon: Icons.share_rounded,
          iconColor: Colors.white,
          label: _formatCompact(product.sharesCount),
          onTap: () => _shareProduct(product),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required Color iconColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.4),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 26),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomMetadata(MarketplaceProductModel product, String Function(String, String) t) {
    final carAttrs = product.carAttributes;
    final isFollowing = _followingSellerIds.contains(product.sellerId);
    final isSelf = _currentUser?.uid == product.sellerId;

    // Lokalisasi transmisi (Matic -> Automatic)
    final txLabel = carAttrs.transmisi.toLowerCase() == 'matic'
        ? t('Automatic', 'Matic')
        : carAttrs.transmisi;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: Colors.white12,
              backgroundImage: product.sellerAvatarUrl.isNotEmpty
                  ? NetworkImage(product.sellerAvatarUrl)
                  : null,
              child: product.sellerAvatarUrl.isEmpty
                  ? const Icon(Icons.person, color: Colors.white70, size: 14)
                  : null,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '@${product.sellerName}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.verified, color: Colors.blueAccent, size: 13),

            if (!isSelf && product.sellerId.isNotEmpty) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _toggleFollowSeller(product),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isFollowing ? const Color(0xFF1E1E24) : Colors.amberAccent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isFollowing ? Colors.white30 : Colors.amberAccent,
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    isFollowing ? t('Following', 'Mengikuti') : t('+ Follow', '+ Ikuti'),
                    style: TextStyle(
                      color: isFollowing ? Colors.amberAccent : Colors.black,
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),

        Text(
          _formatRupiah(product.price),
          style: const TextStyle(
            color: Colors.amberAccent,
            fontWeight: FontWeight.w900,
            fontSize: 21,
            letterSpacing: 0.5,
            shadows: [Shadow(color: Colors.black, blurRadius: 4, offset: Offset(1, 1))],
          ),
        ),
        const SizedBox(height: 3),

        Text(
          product.title.toUpperCase(),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13.5,
            shadows: [Shadow(color: Colors.black, blurRadius: 4, offset: Offset(1, 1))],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 6),

        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            _buildBadge('${t('Yr', 'Th')} ${carAttrs.tahun}', Colors.white12, Colors.white),
            _buildBadge(txLabel, Colors.white12, Colors.cyanAccent),
            _buildBadge(
              carAttrs.pajakOn ? t('Tax ON', 'Pajak ON') : t('Tax OFF', 'Pajak OFF'),
              carAttrs.pajakOn ? const Color(0xFF10B981) : Colors.redAccent,
              Colors.white,
            ),
            _buildBadge('${t('Docs', 'Surat')} ${carAttrs.suratSurat}', Colors.white12, Colors.amberAccent),
            _buildBadge('📍 ${product.sellerCity}', Colors.lightGreenAccent.withOpacity(0.18), Colors.lightGreenAccent),
          ],
        ),
      ],
    );
  }

  Widget _buildBadge(String text, Color bgColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 9.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // --- [NAVIGATOR RESMI]: MEMBUKA RUANG CHAT 2 ARAH REALTIME ---
  void _openInSystemSellerChat(MarketplaceProductModel product, String Function(String, String) t, bool isIndo) {
    final uid = _currentUser?.uid ?? '';
    if (uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('Please log in first to message the seller.', 'Silakan login terlebih dahulu untuk mengirim pesan ke penjual.')),
          backgroundColor: Colors.amberAccent,
        ),
      );
      return;
    }

    if (uid == product.sellerId) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('This is your own store product.', 'Ini adalah produk toko Anda sendiri.')),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    // Jeda suara & animasi feed saat masuk ke ruang chat
    if (_audioController != null && _audioController!.value.isPlaying) {
      _audioController!.pause();
      _slideshowTimer?.cancel();
      _zoomPanController.stop();
      setState(() => _isAudioPlaying = false);
    }

    // Buka Layar Ruang Obrolan 2 Arah
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => MarketplaceChatRoomScreen(
          product: product,
          buyerId: uid,
          buyerName: _currentUser?.displayName ?? (isIndo ? 'Calon Pembeli' : 'Potential Buyer'),
          buyerEmail: _currentUser?.email,
          buyerAvatarUrl: _currentUser?.photoURL,
          isSellerPerspective: false,
        ),
      ),
    );
  }

  // --- MODAL LEMBAR DESKRIPSI (TOMBOL CTA PESAN SISTEM & SPESIFIKASI DWIBAHASA) ---
  void _showDescriptionSheet(MarketplaceProductModel product, String Function(String, String) t, bool isIndo) {
    final carAttrs = product.carAttributes;

    // [BARU]: Ekstraksi Cerdas Huruf Awal Plat Nomor (Murni Huruf Kode, cth: B, DK, AD)
    final rawPlate = (product.attributes['nomor_polisi'] ??
            product.attributes['nomorPolisi'] ??
            '')
        .toString()
        .trim();

    String plateDisplay = '';
    if (rawPlate.isNotEmpty) {
      final match = RegExp(r'^[a-zA-Z]{1,2}').firstMatch(rawPlate);
      if (match != null) {
        plateDisplay = match.group(0)!.toUpperCase();
      } else if (rawPlate.length <= 2) {
        plateDisplay = rawPlate.toUpperCase();
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.72,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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
                      const Icon(Icons.description_rounded, color: Colors.amberAccent, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        t('Product Description', 'Deskripsi & Spesifikasi Unit'),
                        style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const Divider(color: Colors.white12, height: 16),

              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.title.toUpperCase(),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatRupiah(product.price),
                        style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 20),
                      ),
                      const SizedBox(height: 16),

                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF141418),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white12, width: 0.8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t('Vehicle Specifications:', 'Spesifikasi Kendaraan:'),
                              style: const TextStyle(
                                color: Colors.amberAccent,
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _buildSpecRow(t('Manufacturer', 'Pabrikan'), carAttrs.pabrikan),
                            _buildSpecRow(t('Brand / Model', 'Merk / Model'), carAttrs.merkMobil),
                            _buildSpecRow(t('Production Year', 'Tahun Pembuatan'), carAttrs.tahun),
                            _buildSpecRow(t('Vehicle Color', 'Warna Kendaraan'), carAttrs.warna),
                            _buildSpecRow(
                              t('Transmission', 'Transmisi'),
                              carAttrs.transmisi.toLowerCase() == 'matic'
                                  ? t('Automatic (Matic)', 'Otomatis (Matic)')
                                  : carAttrs.transmisi,
                            ),
                            _buildSpecRow(t('Documents', 'Surat-Surat'), carAttrs.suratSurat),
                            _buildSpecRow(
                              t('Tax Status', 'Kondisi Pajak'),
                              carAttrs.pajakOn
                                  ? t('Active / Paid (ON)', 'Pajak Hidup / Aktif (ON)')
                                  : t('Expired / Off (OFF)', 'Pajak Mati / Non-aktif (OFF)'),
                            ),
                            // [BARU]: Plat Nomor (Murni Kode Huruf Saja, cth: B, DK, AD)
                            if (plateDisplay.isNotEmpty)
                              _buildSpecRow(t('License Plate', 'Plat Nomor'), plateDisplay),
                            _buildSpecRow(t('Showroom Location', 'Lokasi Showroom'), '${product.sellerCity} (${product.sellerName})'),
                            if (carAttrs.keteranganLainnya.isNotEmpty)
                              _buildSpecRow(t('Additional Notes', 'Catatan Tambahan'), carAttrs.keteranganLainnya),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),

              // [TOMBOL CTA]: KIRIM PESAN KE PENJUAL (LANGSUNG KE RUANG CHAT)
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amberAccent,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.forum_rounded, size: 20),
                  label: Text(
                    t('Message Seller via Majiku', 'Kirim Pesan ke Penjual'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _openInSystemSellerChat(product, t, isIndo);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSpecRow(String label, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 12.5,
              ),
            ),
          ),
          const Text(
            ': ',
            style: TextStyle(color: Colors.white38, fontSize: 12.5),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.left,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showLibraryModalSheet(String Function(String, String) t, bool isIndo) {
    final uid = _currentUser?.uid ?? '';
    if (uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('Please log in first to view your collection.', 'Silakan login terlebih dahulu untuk membuka koleksi Anda.')),
          backgroundColor: Colors.amberAccent,
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF16161A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DefaultTabController(
          length: 2,
          child: Container(
            height: MediaQuery.of(context).size.height * 0.78,
            padding: const EdgeInsets.only(top: 14),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 12),
                TabBar(
                  indicatorColor: Colors.amberAccent,
                  labelColor: Colors.amberAccent,
                  unselectedLabelColor: Colors.white60,
                  labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  tabs: [
                    Tab(
                      icon: const Icon(Icons.bookmark_outline, size: 20),
                      text: t('Saved Products', 'Unit Tersimpan'),
                    ),
                    Tab(
                      icon: const Icon(Icons.storefront_outlined, size: 20),
                      text: t('Following Stores', 'Toko Diikuti'),
                    ),
                  ],
                ),
                const Divider(color: Colors.white12, height: 1),

                Expanded(
                  child: TabBarView(
                    children: [
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('users')
                            .doc(uid)
                            .collection('marketplace_saves')
                            .orderBy('saved_at', descending: true)
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator(color: Colors.amberAccent));
                          }

                          final docs = snapshot.data?.docs ?? [];
                          if (docs.isEmpty) {
                            return Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.bookmark_border_rounded, color: Colors.white24, size: 54),
                                  const SizedBox(height: 12),
                                  Text(
                                    t('No saved products yet.', 'Belum ada produk yang disimpan.'),
                                    style: const TextStyle(color: Colors.white54, fontSize: 13.5),
                                  ),
                                ],
                              ),
                            );
                          }

                          return ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: docs.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, idx) {
                              final data = docs[idx].data() as Map<String, dynamic>;
                              final productId = data['product_id'] ?? docs[idx].id;
                              final title = data['title'] ?? t('Vehicle Unit', 'Unit Kendaraan');
                              final price = (data['price'] as num?)?.toDouble() ?? 0.0;
                              final imageUrl = data['image_url'] ?? '';
                              final sellerCity = data['seller_city'] ?? '';

                              return InkWell(
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  final targetIdx = _products.indexWhere((p) => p.id == productId);
                                  if (targetIdx != -1) {
                                    _pageController.jumpToPage(targetIdx);
                                  }
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E1E24),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: imageUrl.isNotEmpty
                                            ? Image.network(
                                                imageUrl,
                                                width: 52,
                                                height: 52,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) => Container(
                                                  width: 52,
                                                  height: 52,
                                                  color: Colors.white12,
                                                  child: const Icon(Icons.directions_car, color: Colors.white38),
                                                ),
                                              )
                                            : Container(
                                                width: 52,
                                                height: 52,
                                                color: Colors.white12,
                                                child: const Icon(Icons.directions_car, color: Colors.white38),
                                              ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title.toUpperCase(),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              _formatRupiah(price),
                                              style: const TextStyle(
                                                color: Colors.amberAccent,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                            if (sellerCity.isNotEmpty)
                                              Text(
                                                '📍 $sellerCity',
                                                style: const TextStyle(color: Colors.white38, fontSize: 10.5),
                                              ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                                        onPressed: () async {
                                          await docs[idx].reference.delete();
                                          setState(() => _savedProductIds.remove(productId));
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),

                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('users')
                            .doc(uid)
                            .collection('marketplace_following')
                            .orderBy('followed_at', descending: true)
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator(color: Colors.amberAccent));
                          }

                          final docs = snapshot.data?.docs ?? [];
                          if (docs.isEmpty) {
                            return Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.storefront_outlined, color: Colors.white24, size: 54),
                                  const SizedBox(height: 12),
                                  Text(
                                    t('Not following any stores yet.', 'Belum mengikuti toko mana pun.'),
                                    style: const TextStyle(color: Colors.white54, fontSize: 13.5),
                                  ),
                                ],
                              ),
                            );
                          }

                          return ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: docs.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, idx) {
                              final data = docs[idx].data() as Map<String, dynamic>;
                              final sellerId = data['seller_id'] ?? docs[idx].id;
                              final storeName = data['store_name'] ?? t('Showroom', 'Showroom');
                              final avatarUrl = data['avatar_url'] ?? '';
                              final sellerCity = data['seller_city'] ?? '';

                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1E1E24),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor: Colors.white12,
                                      backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                                      child: avatarUrl.isEmpty ? const Icon(Icons.store, color: Colors.white54) : null,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '@$storeName',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                          if (sellerCity.isNotEmpty)
                                            Text(
                                              '📍 $sellerCity',
                                              style: const TextStyle(color: Colors.white38, fontSize: 11),
                                            ),
                                        ],
                                      ),
                                    ),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.white60,
                                        backgroundColor: Colors.white10,
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                      ),
                                      onPressed: () async {
                                        await docs[idx].reference.delete();
                                        setState(() => _followingSellerIds.remove(sellerId));
                                      },
                                      child: Text(
                                        t('Unfollow', 'Berhenti'),
                                        style: const TextStyle(fontSize: 11),
                                      ),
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
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _shareProduct(MarketplaceProductModel product) async {
    _service.incrementProductShares(product.id, sellerId: product.sellerId);
    final text = _isIndo
        ? '🚗 Dijual: ${product.title}\nHarga: ${_formatRupiah(product.price)}\nLokasi: ${product.sellerCity}\n\nLihat selengkapnya di Marketplace Majiku!'
        : '🚗 For Sale: ${product.title}\nPrice: ${_formatRupiah(product.price)}\nLocation: ${product.sellerCity}\n\nCheck it out on Majiku Marketplace!';
    await Clipboard.setData(ClipboardData(text: text));

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('Link & unit info copied to clipboard!', 'Tautan & info unit berhasil disalin ke clipboard!')),
          backgroundColor: const Color(0xFF2563EB),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Widget _buildEmptyState(String Function(String, String) t) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.smart_display_outlined, color: Colors.white30, size: 64),
          const SizedBox(height: 16),
          Text(
            t('No marketplace feed items available yet.', 'Belum ada konten tayangan marketplace.'),
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
//............................................................................//