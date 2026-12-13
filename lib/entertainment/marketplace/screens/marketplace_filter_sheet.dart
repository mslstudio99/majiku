//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/                          //
// FILE: MARKETPLACE_FILTER_SHEET.DART                                        //
// LEMBAR FILTER MARKETPLACE (21 KATEGORI BISNIS & 100 NEGARA LOKASI PERANGKAT)//
//============================================================================//

//No ke-1....................................................................//
//IMPORTS, DEPENDENCIES & WIDGET DECLARATION                                 //
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/config_provider.dart';
import '../models/marketplace_model.dart';

class MarketplaceFilterSheet extends ConsumerStatefulWidget {
  final String? initialCategory;
  final String? initialLocation;
  final void Function(String? category, String? location)? onApplyFilter;
  final String Function(String, String) t;
  final bool isIndo;

  const MarketplaceFilterSheet({
    super.key,
    this.initialCategory,
    this.initialLocation,
    this.onApplyFilter,
    required this.t,
    required this.isIndo,
  });

  /// Helper statis untuk menampilkan lembar filter dari layar mana pun
  static void show({
    required BuildContext context,
    String? initialCategory,
    String? initialLocation,
    void Function(String? category, String? location)? onApplyFilter,
    required String Function(String, String) t,
    required bool isIndo,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF1E1E24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => MarketplaceFilterSheet(
        initialCategory: initialCategory,
        initialLocation: initialLocation,
        onApplyFilter: onApplyFilter,
        t: t,
        isIndo: isIndo,
      ),
    );
  }

  @override
  ConsumerState<MarketplaceFilterSheet> createState() => _MarketplaceFilterSheetState();
}
//............................................................................//

//No ke-2....................................................................//
//100 COUNTRIES DATABASE, 6 CONTINENTS & SMART LOCATION RESOLVER             //
class MarketplaceLocationDatabase {
  static const List<String> continents = [
    'Asia',
    'Europe',
    'North America',
    'South America',
    'Africa',
    'Oceania',
  ];

  static const Map<String, List<String>> continentCountries = {
    'Asia': [
      'Indonesia 🇮🇩', 'Malaysia 🇲🇾', 'Singapore 🇸🇬', 'Thailand 🇹🇭', 'Vietnam 🇻🇳',
      'Philippines 🇵🇭', 'Japan 🇯🇵', 'South Korea 🇰🇷', 'China 🇨🇳', 'India 🇮🇳',
      'Saudi Arabia 🇸🇦', 'United Arab Emirates 🇦🇪', 'Qatar 🇶🇦', 'Turkey 🇹🇷',
      'Kuwait 🇰🇼', 'Oman 🇴🇲', 'Bahrain 🇧🇭', 'Hong Kong 🇭🇰', 'Taiwan 🇹🇼',
      'Pakistan 🇵🇰', 'Bangladesh 🇧🇩', 'Sri Lanka 🇱🇰', 'Brunei 🇧🇳', 'Jordan 🇯🇴',
      'Lebanon 🇱🇧', 'Uzbekistan 🇺🇿', 'Kazakhstan 🇰🇿',
    ],
    'Europe': [
      'United Kingdom 🇬🇧', 'Germany 🇩🇪', 'France 🇫🇷', 'Italy 🇮🇹', 'Spain 🇪🇸',
      'Netherlands 🇳🇱', 'Switzerland 🇨🇭', 'Sweden 🇸🇪', 'Norway 🇳🇴', 'Denmark 🇩🇰',
      'Finland 🇫🇮', 'Belgium 🇧🇪', 'Austria 🇦🇹', 'Poland 🇵🇱', 'Portugal 🇵🇹',
      'Greece 🇬🇷', 'Ireland 🇮🇪', 'Czech Republic 🇨🇿', 'Romania 🇷🇴', 'Hungary 🇭🇺',
      'Ukraine 🇺🇦', 'Croatia 🇭🇷', 'Slovakia 🇸🇰', 'Bulgaria 🇧🇬', 'Luxembourg 🇱🇺',
    ],
    'North America': [
      'United States 🇺🇸', 'Canada 🇨🇦', 'Mexico 🇲🇽', 'Panama 🇵🇦', 'Costa Rica 🇨🇷',
      'Dominican Republic 🇩🇴', 'Guatemala 🇬🇹', 'Jamaica 🇯🇲', 'Bahamas 🇧🇸',
      'Honduras 🇭🇳', 'El Salvador 🇸🇻', 'Trinidad and Tobago 🇹🇹',
    ],
    'South America': [
      'Brazil 🇧🇷', 'Argentina 🇦🇷', 'Colombia 🇨🇴', 'Chile 🇨🇱', 'Peru 🇵🇪',
      'Ecuador 🇪🇨', 'Uruguay 🇺🇾', 'Paraguay 🇵🇾', 'Bolivia 🇧🇴', 'Venezuela 🇻🇪',
    ],
    'Africa': [
      'South Africa 🇿🇦', 'Egypt 🇪🇬', 'Nigeria 🇳🇬', 'Kenya 🇰🇪', 'Morocco 🇲🇦',
      'Ghana 🇬🇭', 'Algeria 🇩🇿', 'Ethiopia 🇪🇹', 'Tunisia 🇹🇳', 'Tanzania 🇹🇿',
      'Uganda 🇺🇬', 'Senegal 🇸🇳', 'Ivory Coast 🇨🇮', 'Mauritius 🇲🇺', 'Angola 🇦🇴',
    ],
    'Oceania': [
      'Australia 🇦🇺', 'New Zealand 🇳🇿', 'Fiji 🇫🇯', 'Papua New Guinea 🇵🇬',
      'Samoa 🇼🇸', 'Vanuatu 🇻🇺', 'Solomon Islands 🇸🇧', 'Tonga 🇹🇴',
    ],
  };

  /// Daftar lengkap seluruh 100 negara untuk pencarian instan
  static List<String> get allCountries {
    final List<String> list = [];
    for (final cList in continentCountries.values) {
      list.addAll(cList);
    }
    return list;
  }

  /// [PENCARI CERDAS LOKASI]: Mencocokkan string negara Majiku ke daftar 100 negara
  static String resolveCountryName(String? rawCountry) {
    if (rawCountry == null ||
        rawCountry.trim().isEmpty ||
        rawCountry.trim().toLowerCase() == 'unknown') {
      return 'Indonesia 🇮🇩';
    }

    final clean = rawCountry.trim().toLowerCase();

    // Prioritas mutlak Indonesia
    if (clean.contains('indonesia') || clean == 'id') {
      return 'Indonesia 🇮🇩';
    }

    // Cocokkan ke database 100 negara
    for (final country in allCountries) {
      final baseName = country.replaceAll(RegExp(r'[^a-zA-Z\s]'), '').trim().toLowerCase();
      if (clean.contains(baseName) || baseName.contains(clean)) {
        return country;
      }
    }

    return 'Indonesia 🇮🇩';
  }

  /// [DEFAULT PERANGKAT RESMI MAJIKU]: Mengunci default ke Indonesia 🇮🇩
  /// Bebas dari salah baca bahasa keyboard / browser OS (seperti en_US).
  static String detectDeviceCountry() {
    return 'Indonesia 🇮🇩';
  }
}
//............................................................................//

//No ke-3....................................................................//
//STATE & INTERACTIVE FILTER LOGIC (WITH PERSISTENT MEMORY)                  //
class _MarketplaceFilterSheetState extends ConsumerState<MarketplaceFilterSheet> {
  // [MEMORI PERSISTEN SISTEM]: Menyimpan pilihan terakhir pengguna di sesi aplikasi
  static String? _persistedCategory;
  static String? _persistedLocation;

  String? _tempCategory;
  String? _tempLocation;

  String _selectedContinent = 'Asia';
  String _locationSearchQuery = '';
  final TextEditingController _locationSearchController = TextEditingController();
  final ScrollController _continentScrollController = ScrollController();

  bool _canScrollLeft = false;
  bool _canScrollRight = true;

  @override
  void initState() {
    super.initState();

    // 1. Pulihkan Kategori Terakhir atau Parameter Awal
    _tempCategory = widget.initialCategory ?? _persistedCategory;

    // 2. [LOKASI RESMI MAJIKU DENGAN SINKRONISASI PERSISTEN]:
    if (widget.initialLocation != null && widget.initialLocation!.isNotEmpty) {
      _tempLocation = MarketplaceLocationDatabase.resolveCountryName(widget.initialLocation);
      _persistedLocation = _tempLocation;
    } else if (_persistedLocation != null && _persistedLocation!.isNotEmpty) {
      _tempLocation = _persistedLocation;
    } else {
      // Default awal perangkat: Indonesia 🇮🇩
      _tempLocation = MarketplaceLocationDatabase.detectDeviceCountry();
      _persistedLocation = _tempLocation;
    }

    _continentScrollController.addListener(_updateContinentScrollIndicators);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateContinentScrollIndicators();
    });
  }

  void _updateContinentScrollIndicators() {
    if (!_continentScrollController.hasClients) return;
    final maxScroll = _continentScrollController.position.maxScrollExtent;
    final currentScroll = _continentScrollController.offset;

    final canLeft = currentScroll > 5;
    final canRight = currentScroll < maxScroll - 5;

    if (canLeft != _canScrollLeft || canRight != _canScrollRight) {
      if (mounted) {
        setState(() {
          _canScrollLeft = canLeft;
          _canScrollRight = canRight;
        });
      }
    }
  }

  void _scrollContinents(bool right) {
    if (!_continentScrollController.hasClients) return;
    final targetOffset = right
        ? (_continentScrollController.offset + 140.0)
        : (_continentScrollController.offset - 140.0);
    _continentScrollController.animateTo(
      targetOffset.clamp(0.0, _continentScrollController.position.maxScrollExtent),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _continentScrollController.removeListener(_updateContinentScrollIndicators);
    _continentScrollController.dispose();
    _locationSearchController.dispose();
    super.dispose();
  }
//............................................................................//

//No ke-4....................................................................//
//MAIN BUILD, 21 BUSINESS CATEGORIES & CONTINENT SELECTOR                    //
  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final isIndo = widget.isIndo;
    final double bottomInset = MediaQuery.of(context).padding.bottom;

    // Filter daftar negara berdasarkan kotak pencarian atau benua yang aktif
    List<String> displayedCountries = [];
    if (_locationSearchQuery.trim().isNotEmpty) {
      displayedCountries = MarketplaceLocationDatabase.allCountries
          .where((c) => c.toLowerCase().contains(_locationSearchQuery.trim().toLowerCase()))
          .toList();
    } else {
      displayedCountries = MarketplaceLocationDatabase.continentCountries[_selectedContinent] ?? [];
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWideScreen = constraints.maxWidth >= 700;

        return Container(
          height: MediaQuery.of(context).size.height * 0.85,
          padding: EdgeInsets.fromLTRB(20, 16, 20, 14.0 + bottomInset),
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
              const SizedBox(height: 16),

              // Header & Tombol Reset
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.tune_rounded, color: Colors.amberAccent, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        t('Marketplace Filter', 'Filter Etalase Marketplace'),
                        style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  if (_tempCategory != null || _tempLocation != null)
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _tempCategory = null;
                          _tempLocation = null;
                        });
                        _persistedCategory = null;
                        _persistedLocation = null;
                        if (widget.onApplyFilter != null) {
                          widget.onApplyFilter!(null, null);
                        }
                      },
                      child: Text(
                        t('Reset', 'Reset'),
                        style: const TextStyle(color: Colors.amberAccent, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              ),
              const Divider(color: Colors.white12, height: 20),

              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // =======================================================
                      // 1. KATEGORI BISNIS SELLER (21 RESMI MARKETPLACE)
                      // =======================================================
                      Row(
                        children: [
                          const Icon(Icons.storefront_rounded, color: Colors.amberAccent, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            t('SELLER BUSINESS CATEGORY (21)', 'KATEGORI BISNIS SELLER (21)'),
                            style: const TextStyle(color: Colors.amberAccent, fontSize: 12.5, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: MarketplaceCategoryRegistry.categories.map((cat) {
                          final isSelected = _tempCategory == cat;

                          return ChoiceChip(
                            label: Text(
                              cat,
                              style: TextStyle(
                                color: isSelected ? Colors.black : Colors.white,
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              ),
                            ),
                            selected: isSelected,
                            selectedColor: Colors.amberAccent,
                            backgroundColor: const Color(0xFF2B2B36),
                            side: BorderSide(color: isSelected ? Colors.amberAccent : Colors.white12),
                            onSelected: (selected) {
                              setState(() {
                                _tempCategory = selected ? cat : null;
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 24),

                      // =======================================================
                      // 2. LOKASI NEGARA (GLOBAL + SEARCH + 6 BENUA & 100 NEGARA)
                      // =======================================================
                      Row(
                        children: [
                          const Icon(Icons.public, color: Colors.cyanAccent, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            t('STORE / PRODUCT LOCATION (100 COUNTRIES)', 'LOKASI TOKO / NEGARA (100 NEGARA)'),
                            style: const TextStyle(color: Colors.cyanAccent, fontSize: 12.5, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Opsi Cepat: Global (Semua Negara)
                      InkWell(
                        onTap: () {
                          setState(() {
                            if (_tempLocation == 'Global') {
                              _tempLocation = null;
                            } else {
                              _tempLocation = 'Global';
                            }
                          });
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: _tempLocation == 'Global' ? Colors.cyanAccent.withOpacity(0.2) : const Color(0xFF2B2B36),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _tempLocation == 'Global' ? Colors.cyanAccent : Colors.white12,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.language_rounded,
                                color: _tempLocation == 'Global' ? Colors.cyanAccent : Colors.white70,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                t('Global (All Countries)', 'Global (Semua Negara)'),
                                style: TextStyle(
                                  color: _tempLocation == 'Global' ? Colors.cyanAccent : Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: _tempLocation == 'Global' ? FontWeight.bold : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Search Bar Pencarian Negara
                      TextField(
                        controller: _locationSearchController,
                        style: const TextStyle(color: Colors.white, fontSize: 13.5),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search, color: Colors.white54, size: 18),
                          hintText: t('Search country (e.g. Indonesia, Japan)...', 'Cari negara (cth: Indonesia, Japan)...'),
                          hintStyle: const TextStyle(color: Colors.white24, fontSize: 12.5),
                          filled: true,
                          fillColor: const Color(0xFF141418),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          isDense: true,
                          suffixIcon: _locationSearchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, color: Colors.white54, size: 16),
                                  onPressed: () {
                                    setState(() {
                                      _locationSearchController.clear();
                                      _locationSearchQuery = '';
                                    });
                                  },
                                )
                              : null,
                        ),
                        onChanged: (val) {
                          setState(() {
                            _locationSearchQuery = val;
                          });
                        },
                      ),
                      const SizedBox(height: 12),

                      // Navigasi 6 Benua Adaptif (Web PC vs HP Layar Sentuh)
                      if (_locationSearchQuery.trim().isEmpty) ...[
                        if (isWideScreen)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: MarketplaceLocationDatabase.continents.map((continent) {
                              final isCurrent = _selectedContinent == continent;
                              return FilterChip(
                                avatar: Icon(
                                  isCurrent ? Icons.public : Icons.folder_open_rounded,
                                  color: isCurrent ? Colors.black : Colors.cyanAccent.shade100,
                                  size: 15,
                                ),
                                label: Text(continent),
                                labelStyle: TextStyle(
                                  color: isCurrent ? Colors.black : Colors.cyanAccent.shade100,
                                  fontSize: 12,
                                  fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
                                ),
                                selected: isCurrent,
                                showCheckmark: false,
                                selectedColor: Colors.cyanAccent,
                                backgroundColor: const Color(0xFF132330),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  side: BorderSide(
                                    color: isCurrent
                                        ? Colors.cyanAccent
                                        : Colors.cyanAccent.withOpacity(0.35),
                                    width: 1.0,
                                  ),
                                ),
                                onSelected: (selected) {
                                  if (selected) {
                                    setState(() {
                                      _selectedContinent = continent;
                                    });
                                  }
                                },
                              );
                            }).toList(),
                          )
                        else
                          Row(
                            children: [
                              if (_canScrollLeft)
                                InkWell(
                                  onTap: () => _scrollContinents(false),
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    margin: const EdgeInsets.only(right: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF132330),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.cyanAccent.withOpacity(0.5), width: 0.8),
                                    ),
                                    child: const Icon(Icons.chevron_left_rounded, color: Colors.cyanAccent, size: 18),
                                  ),
                                ),

                              Expanded(
                                child: SingleChildScrollView(
                                  controller: _continentScrollController,
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  child: Row(
                                    children: MarketplaceLocationDatabase.continents.map((continent) {
                                      final isCurrent = _selectedContinent == continent;
                                      return Padding(
                                        padding: const EdgeInsets.only(right: 8),
                                        child: FilterChip(
                                          avatar: Icon(
                                            isCurrent ? Icons.public : Icons.folder_open_rounded,
                                            color: isCurrent ? Colors.black : Colors.cyanAccent.shade100,
                                            size: 14,
                                          ),
                                          label: Text(continent),
                                          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          labelStyle: TextStyle(
                                            color: isCurrent ? Colors.black : Colors.cyanAccent.shade100,
                                            fontSize: 11.5,
                                            fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
                                          ),
                                          selected: isCurrent,
                                          showCheckmark: false,
                                          selectedColor: Colors.cyanAccent,
                                          backgroundColor: const Color(0xFF132330),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                            side: BorderSide(
                                              color: isCurrent
                                                  ? Colors.cyanAccent
                                                  : Colors.cyanAccent.withOpacity(0.35),
                                              width: 1.0,
                                            ),
                                          ),
                                          onSelected: (selected) {
                                            if (selected) {
                                              setState(() {
                                                _selectedContinent = continent;
                                              });
                                            }
                                          },
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ),

                              if (_canScrollRight)
                                InkWell(
                                  onTap: () => _scrollContinents(true),
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    margin: const EdgeInsets.only(left: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF132330),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.cyanAccent.withOpacity(0.5), width: 0.8),
                                    ),
                                    child: const Icon(Icons.chevron_right_rounded, color: Colors.cyanAccent, size: 18),
                                  ),
                                ),
                            ],
                          ),
                        const SizedBox(height: 12),
                      ],
//............................................................................//

//No ke-5....................................................................//
//COUNTRY CHIPS GRID & APPLY FILTER ACTION BUTTON                            //
                      // Grid Pilihan 100 Negara (Tema Amber Kontras)
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: displayedCountries.map((country) {
                          final isSelected = _tempLocation == country;

                          return ChoiceChip(
                            label: Text(
                              country,
                              style: TextStyle(
                                color: isSelected ? Colors.black : Colors.white,
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              ),
                            ),
                            selected: isSelected,
                            selectedColor: Colors.amberAccent,
                            backgroundColor: const Color(0xFF2B2B36),
                            side: BorderSide(color: isSelected ? Colors.amberAccent : Colors.white12),
                            onSelected: (selected) {
                              setState(() {
                                _tempLocation = selected ? country : null;
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),

              // Tombol Terapkan Filter
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amberAccent,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 3,
                  ),
                  icon: const Icon(Icons.check_rounded, size: 20),
                  label: Text(
                    t('Apply Filter', 'Terapkan Filter'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  onPressed: () {
                    // [SIMPAN PILIHAN TERAKHIR SECARA PERSISTEN]:
                    _persistedCategory = _tempCategory;
                    _persistedLocation = _tempLocation;

                    if (widget.onApplyFilter != null) {
                      widget.onApplyFilter!(_tempCategory, _tempLocation);
                    }
                    Navigator.of(context).pop();
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
//............................................................................//