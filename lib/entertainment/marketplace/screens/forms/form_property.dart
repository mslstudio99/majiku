//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/forms/                    //
// FILE: FORM_PROPERTY.DART                                                   //
// FORM PROPERTI (RUMAH, TANAH, RUKO, AKSES JALAN, LOKASI & BILINGUAL)        //
//============================================================================//

//No ke-1....................................................................//
//IMPORTS, DEPENDENCIES & HELPER FORMATTERS                                  //
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../providers/config_provider.dart';
import '../../models/marketplace_model.dart';
import '../../services/firestore_marketplace_service.dart';

/// Formatter otomatis mengubah teks menjadi HURUF BESAR / KAPITAL
class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}

/// Formatter otomatis pemisah ribuan dengan titik (cth: 1.500.000.000)
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }

    final digitsOnly = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.isEmpty) {
      return newValue.copyWith(text: '');
    }

    final chars = digitsOnly.split('').reversed.toList();
    final buffer = StringBuffer();
    for (int i = 0; i < chars.length; i++) {
      if (i > 0 && i % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(chars[i]);
    }
    final formatted = buffer.toString().split('').reversed.join('');

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Struktur Data Foto Properti untuk Reordering & Pengurutan Alami
class ProductImageItem {
  final String fileName;
  final Uint8List bytes;

  ProductImageItem({
    required this.fileName,
    required this.bytes,
  });
}
//............................................................................//

//No ke-2....................................................................//
//WIDGET DECLARATION & STATE SETUP                                           //
class FormProperty extends ConsumerStatefulWidget {
  final MarketplaceSellerModel seller;

  const FormProperty({
    super.key,
    required this.seller,
  });

  @override
  ConsumerState<FormProperty> createState() => _FormPropertyState();
}

class _FormPropertyState extends ConsumerState<FormProperty> {
  final _formKey = GlobalKey<FormState>();
  final FirestoreMarketplaceService _service = FirestoreMarketplaceService();
  final ImagePicker _picker = ImagePicker();

  // Controllers Isian Properti
  final TextEditingController _jenisPropertiController = TextEditingController();
  final TextEditingController _luasTanahController = TextEditingController();
  final TextEditingController _luasBangunanController = TextEditingController();
  final TextEditingController _legalitasController = TextEditingController();

  // Controllers Lokasi Properti
  final TextEditingController _provinsiController = TextEditingController();
  final TextEditingController _kotaController = TextEditingController();
  final TextEditingController _kecamatanController = TextEditingController();
  final TextEditingController _desaController = TextEditingController();
  final TextEditingController _alamatController = TextEditingController();

  // Controllers Finansial & Catatan
  final TextEditingController _currencyController = TextEditingController();
  final TextEditingController _hargaController = TextEditingController();
  final TextEditingController _keteranganController = TextEditingController();

  // State Akses Jalan (Default: Mobil)
  String _selectedAksesJalan = 'Mobil';

  // Pilihan Karakter Vokal Narasi AI (Default: Laki-laki / Pria)
  VocalType _selectedVocal = VocalType.pria;

  // Daftar foto portrait (Min 4, Max 8)
  final List<ProductImageItem> _selectedImages = [];
  bool _isSubmitting = false;
  String _uploadStatusMessage = '';

  // Label Petunjuk Slot Foto Portrait (Bilingual)
  static const List<Map<String, String>> _photoSlotLabels = [
    {'en': 'Photo 1: Front Facade', 'id': 'Foto 1: Fasad / Depan'},
    {'en': 'Photo 2: Main Room', 'id': 'Foto 2: Ruang Utama / Tamu'},
    {'en': 'Photo 3: Kitchen / Interior', 'id': 'Foto 3: Dapur / Interior'},
    {'en': 'Photo 4: Bedroom / Bath', 'id': 'Foto 4: Kamar Tidur / Mandi'},
    {'en': 'Photo 5: Yard / Garage (Opt)', 'id': 'Foto 5: Halaman / Garasi (Opt)'},
    {'en': 'Photo 6: Road Access (Opt)', 'id': 'Foto 6: Akses Jalan Depan (Opt)'},
    {'en': 'Photo 7: Environment (Opt)', 'id': 'Foto 7: Lingkungan Sekitar (Opt)'},
    {'en': 'Photo 8: Certificate/Other (Opt)', 'id': 'Foto 8: Legalitas/Lainnya (Opt)'},
  ];

  @override
  void initState() {
    super.initState();
    // Default Mata Uang Sesuai Negara Seller
    final country = widget.seller.country.toLowerCase();
    if (country.contains('indonesia')) {
      _currencyController.text = 'IDR';
    } else if (country.contains('malaysia')) {
      _currencyController.text = 'MYR';
    } else if (country.contains('singapore')) {
      _currencyController.text = 'SGD';
    } else if (country.contains('japan')) {
      _currencyController.text = 'JPY';
    } else {
      _currencyController.text = 'USD';
    }

    // Auto-fill wilayah dari profil seller jika tersedia
    _provinsiController.text = widget.seller.province;
    _kotaController.text = widget.seller.city;
  }

  @override
  void dispose() {
    _jenisPropertiController.dispose();
    _luasTanahController.dispose();
    _luasBangunanController.dispose();
    _legalitasController.dispose();
    _provinsiController.dispose();
    _kotaController.dispose();
    _kecamatanController.dispose();
    _desaController.dispose();
    _alamatController.dispose();
    _currencyController.dispose();
    _hargaController.dispose();
    _keteranganController.dispose();
    super.dispose();
  }
//............................................................................//

//No ke-3....................................................................//
//SMART AUTO-SORT ASCENDING, CAMERA/GALLERY PICKER & REORDER LOGIC          //
  int _naturalCompare(String a, String b) {
    final regex = RegExp(r'(\d+)|(\D+)');
    final aMatches = regex.allMatches(a.toLowerCase()).map((m) => m.group(0)!).toList();
    final bMatches = regex.allMatches(b.toLowerCase()).map((m) => m.group(0)!).toList();

    for (int i = 0; i < aMatches.length && i < bMatches.length; i++) {
      final aPart = aMatches[i];
      final bPart = bMatches[i];
      final aNum = int.tryParse(aPart);
      final bNum = int.tryParse(bPart);

      if (aNum != null && bNum != null) {
        final comp = aNum.compareTo(bNum);
        if (comp != 0) return comp;
      } else {
        final comp = aPart.compareTo(bPart);
        if (comp != 0) return comp;
      }
    }
    return aMatches.length.compareTo(bMatches.length);
  }

  /// [AUTO-FIT LETTERBOX 9:16]: Membungkus foto ke kanvas portrait 9:16
  Future<Uint8List> _fitToPortrait916(Uint8List originalBytes, ui.Image decodedImage) async {
    final int sw = decodedImage.width;
    final int sh = decodedImage.height;

    final double currentRatio = sw / sh;
    const double targetRatio = 9.0 / 16.0;

    if ((currentRatio - targetRatio).abs() < 0.02 || currentRatio < targetRatio) {
      return originalBytes;
    }

    try {
      final int targetWidth = sw;
      final int targetHeight = (sw * 16 / 9).round();

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, targetWidth.toDouble(), targetHeight.toDouble()),
      );

      final paintBg = Paint()..color = Colors.black;
      canvas.drawRect(
        Rect.fromLTWH(0, 0, targetWidth.toDouble(), targetHeight.toDouble()),
        paintBg,
      );

      final double dy = (targetHeight - sh) / 2.0;
      canvas.drawImage(decodedImage, Offset(0, dy), Paint());

      final picture = recorder.endRecording();
      final ui.Image finalImage = await picture.toImage(targetWidth, targetHeight);
      final ByteData? byteData = await finalImage.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        return byteData.buffer.asUint8List();
      }
    } catch (e) {
      debugPrint('[AUTO-FIT 9:16 ERROR]: $e');
    }

    return originalBytes;
  }

  void _showImageSourcePicker(String Function(String, String) t, bool isIndo) {
    final remainingSlots = 8 - _selectedImages.length;
    if (remainingSlots <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('Maximum 8 portrait photos reached.', 'Maksimal 8 foto portrait telah tercapai.')),
          backgroundColor: Colors.amberAccent,
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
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

                Text(
                  t('Upload Property Photo', 'Unggah Foto Properti'),
                  style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  t('Available slots: $remainingSlots photos remaining.', 'Slot tersedia: tersisa $remainingSlots foto.'),
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                const Divider(color: Colors.white12, height: 18),

                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.amberAccent.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.photo_camera_rounded, color: Colors.amberAccent, size: 22),
                  ),
                  title: Text(
                    t('Take Live Photo (Camera)', 'Ambil Foto Langsung (Kamera HP)'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _captureFromCamera(t);
                  },
                ),
                const SizedBox(height: 6),

                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.cyanAccent.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.photo_library_rounded, color: Colors.cyanAccent, size: 22),
                  ),
                  title: Text(
                    t('Choose from Gallery / Documents', 'Pilih dari Galeri / Dokumen'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _pickFromGallery(t);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _captureFromCamera(String Function(String, String) t) async {
    if (_selectedImages.length >= 8) return;

    try {
      final XFile? capturedFile = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
        maxWidth: 1080,
      );

      if (capturedFile == null) return;

      final bytes = await capturedFile.readAsBytes();
      final decodedImage = await decodeImageFromList(bytes);
      final effectiveBytes = await _fitToPortrait916(bytes, decodedImage);

      if (mounted) {
        setState(() {
          _selectedImages.add(ProductImageItem(
            fileName: 'camera_${DateTime.now().millisecondsSinceEpoch}.jpg',
            bytes: effectiveBytes,
          ));
        });
      }
    } catch (e) {
      debugPrint('[CAMERA ERROR]: $e');
    }
  }

  Future<void> _pickFromGallery(String Function(String, String) t) async {
    final remainingSlots = 8 - _selectedImages.length;
    if (remainingSlots <= 0) return;

    try {
      final List<XFile> pickedFiles = await _picker.pickMultiImage(
        imageQuality: 85,
        maxWidth: 1080,
      );

      if (pickedFiles.isEmpty) return;

      pickedFiles.sort((a, b) => _naturalCompare(a.name, b.name));

      final List<ProductImageItem> validItems = [];
      for (final xfile in pickedFiles) {
        if (_selectedImages.length + validItems.length >= 8) break;

        final bytes = await xfile.readAsBytes();
        final decodedImage = await decodeImageFromList(bytes);
        final effectiveBytes = await _fitToPortrait916(bytes, decodedImage);

        validItems.add(ProductImageItem(fileName: xfile.name, bytes: effectiveBytes));
      }

      if (validItems.isNotEmpty && mounted) {
        setState(() {
          _selectedImages.addAll(validItems);
        });
      }
    } catch (e) {
      debugPrint('[IMAGE PICKER ERROR]: $e');
    }
  }

  void _swapImages(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _selectedImages.length ||
        newIndex < 0 || newIndex >= _selectedImages.length ||
        oldIndex == newIndex) {
      return;
    }

    setState(() {
      final temp = _selectedImages[oldIndex];
      _selectedImages[oldIndex] = _selectedImages[newIndex];
      _selectedImages[newIndex] = temp;
    });
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }
//............................................................................//

//No ke-4....................................................................//
//MAIN FORM BUILD, INPUT FIELDS & EFFICIENT ROAD ACCESS SELECTOR             //
  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(appLanguageProvider);
    final isIndo = currentLocale.languageCode == 'id';
    String t(String en, String id) => isIndo ? id : en;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Jenis Properti (KAPITAL, MAKS 50 KARAKTER)
          _buildTextField(
            controller: _jenisPropertiController,
            label: t('Property Type', 'Jenis Properti'),
            hint: t('e.g. RUMAH TINGGAL, VILLA, TANAH KAVLING, RUKO', 'Contoh: RUMAH TINGGAL, VILLA, TANAH KAVLING, RUKO'),
            icon: Icons.home_work_rounded,
            maxLength: 50,
            inputFormatters: [UpperCaseTextFormatter()],
            validator: (v) => (v == null || v.trim().isEmpty) ? t('Required', 'Wajib diisi') : null,
          ),
          const SizedBox(height: 14),

          // 2. Baris Luas Tanah (m2) & Luas Bangunan (m2)
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  controller: _luasTanahController,
                  label: t('Land Area (m2)', 'Luas Tanah (m2)'),
                  hint: t('e.g. 120', 'Contoh: 120'),
                  icon: Icons.square_foot_rounded,
                  keyboardType: TextInputType.number,
                  maxLength: 8,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) => (v == null || v.trim().isEmpty) ? t('Required', 'Wajib diisi') : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: _luasBangunanController,
                  label: t('Building Area (m2)', 'Luas Bangunan (m2)'),
                  hint: t('e.g. 90 (0 jika tanah kosong)', 'Contoh: 90 (0 jika tanah kosong)'),
                  icon: Icons.domain_rounded,
                  keyboardType: TextInputType.number,
                  maxLength: 8,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) => (v == null || v.trim().isEmpty) ? t('Required', 'Wajib diisi') : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 3. AKSES JALAN (PILIHAN EFISIEN SEBARIS: MOBIL, RODA 3, MOTOR, JALAN KAKI)
          _buildAksesJalanSelector(t, isIndo),
          const SizedBox(height: 14),

          // 4. Legalitas (KAPITAL, MAKS 50 KARAKTER)
          _buildTextField(
            controller: _legalitasController,
            label: t('Legality / Certificates', 'Legalitas Dokumen'),
            hint: t('e.g. SHM, HGB, AJB, GIRIK', 'Contoh: SHM, HGB, AJB, GIRIK'),
            icon: Icons.verified_user_rounded,
            maxLength: 50,
            inputFormatters: [UpperCaseTextFormatter()],
            validator: (v) => (v == null || v.trim().isEmpty) ? t('Required', 'Wajib diisi') : null,
          ),
          const SizedBox(height: 18),

          // --- SEKSI LOKASI PROPERTI ---
          _buildSectionHeader(
            icon: Icons.location_on_rounded,
            title: t('Property Location Details', 'Rincian Lokasi Properti'),
            subtitle: t('Specify precise regional location', 'Tentukan wilayah lokasi properti secara rinci'),
          ),
          const SizedBox(height: 12),

          // Baris Provinsi & Kota/Kabupaten
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  controller: _provinsiController,
                  label: t('Province', 'Provinsi'),
                  hint: t('e.g. Jawa Timur', 'Contoh: Jawa Timur'),
                  icon: Icons.map_rounded,
                  maxLength: 40,
                  validator: (v) => (v == null || v.trim().isEmpty) ? t('Required', 'Wajib diisi') : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: _kotaController,
                  label: t('City / Regency', 'Kota / Kabupaten'),
                  hint: t('e.g. Surabaya', 'Contoh: Surabaya'),
                  icon: Icons.location_city_rounded,
                  maxLength: 40,
                  validator: (v) => (v == null || v.trim().isEmpty) ? t('Required', 'Wajib diisi') : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Baris Kecamatan & Desa
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  controller: _kecamatanController,
                  label: t('District', 'Kecamatan'),
                  hint: t('e.g. Sukolilo', 'Contoh: Sukolilo'),
                  icon: Icons.near_me_rounded,
                  maxLength: 40,
                  validator: (v) => (v == null || v.trim().isEmpty) ? t('Required', 'Wajib diisi') : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: _desaController,
                  label: t('Village / Sub-district', 'Desa / Kelurahan'),
                  hint: t('e.g. Keputih', 'Contoh: Keputih'),
                  icon: Icons.home_rounded,
                  maxLength: 40,
                  validator: (v) => (v == null || v.trim().isEmpty) ? t('Required', 'Wajib diisi') : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Alamat Lengkap (Opsional)
          _buildTextField(
            controller: _alamatController,
            label: t('Full Address (Optional)', 'Alamat / Blok / Nomor (Opsional)'),
            hint: t('e.g. Komplek Permata Indah Blok A No. 12', 'Contoh: Komplek Permata Indah Blok A No. 12'),
            icon: Icons.place_rounded,
            maxLines: 2,
            maxLength: 120,
          ),
          const SizedBox(height: 14),

          // --- BARIS MATA UANG & HARGA JUAL ---
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 95,
                child: _buildTextField(
                  controller: _currencyController,
                  label: t('Currency', 'Mata Uang'),
                  hint: 'IDR',
                  icon: Icons.monetization_on_rounded,
                  maxLength: 6,
                  inputFormatters: [UpperCaseTextFormatter()],
                  validator: (v) => (v == null || v.trim().isEmpty) ? t('Required', 'Wajib') : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildTextField(
                  controller: _hargaController,
                  label: t('Selling Price (Cash)', 'Harga Jual Properti'),
                  hint: t('e.g. 750.000.000', 'Contoh: 750.000.000'),
                  icon: Icons.payments_rounded,
                  keyboardType: TextInputType.number,
                  maxLength: 18,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    ThousandsSeparatorInputFormatter(),
                  ],
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return t('Price required', 'Harga wajib diisi');
                    final raw = v.replaceAll('.', '').trim();
                    final pr = double.tryParse(raw);
                    if (pr == null || pr <= 0) {
                      return t('Invalid price', 'Harga tidak valid');
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Keterangan Lainnya (Opsional, Maks. 200 Karakter)
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _keteranganController,
            builder: (context, val, _) {
              final length = val.text.length;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _buildTextField(
                    controller: _keteranganController,
                    label: t('Additional Notes (Optional)', 'Keterangan Lainnya (Opsional)'),
                    hint: t(
                      'e.g. Free furniture, near campus, flood-free area.',
                      'Contoh: Free AC, dekat kampus ITS, bebas banjir, siap huni.',
                    ),
                    icon: Icons.notes_rounded,
                    maxLines: 3,
                    maxLength: 200,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 6),
                    child: Text(
                      '$length / 200 ${t('characters', 'karakter')}',
                      style: TextStyle(
                        color: length > 190 ? Colors.redAccent : Colors.white38,
                        fontSize: 10.5,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),

          // --- SECTION UPLOAD FOTO PORTRAIT REORDERABLE (MIN 4, MAX 8) ---
          _buildSectionHeader(
            icon: Icons.photo_library_rounded,
            title: t('Portrait Photos (Min 4, Max 8)', 'Upload Foto Portrait (Min 4, Maks 8)'),
            subtitle: t('Drag & drop or use arrows to organize photo sequence.', 'Atur urutan foto fasad dan ruangan terbaik.'),
          ),
          const SizedBox(height: 12),
          _buildReorderablePhotoGrid(t, isIndo),
          const SizedBox(height: 24),

          // --- SECTION PILIHAN KARAKTER VOKAL TTS ---
          _buildSectionHeader(
            icon: Icons.record_voice_over_rounded,
            title: t('AI Voice Character', 'Jenis Vokal Narator AI'),
            subtitle: t('Select vocal timbre for automated promotional narration', 'Pilih karakter suara pembaca narasi promosi'),
          ),
          const SizedBox(height: 12),
          _buildVocalSelector(t),
          const SizedBox(height: 32),

          // --- TOMBOL SUBMIT ---
          _buildSubmitButton(t, isIndo),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // --- PEMILIH AKSES JALAN EFISIEN (MOBIL, RODA 3, MOTOR, JALAN KAKI) ---
  Widget _buildAksesJalanSelector(String Function(String, String) t, bool isIndo) {
    final List<Map<String, dynamic>> options = [
      {'name': 'Mobil', 'en': 'Car', 'icon': Icons.directions_car_rounded},
      {'name': 'Roda 3', 'en': '3-Wheeler', 'icon': Icons.electric_rickshaw_rounded},
      {'name': 'Motor', 'en': 'Motorcycle', 'icon': Icons.two_wheeler_rounded},
      {'name': 'Jalan Kaki', 'en': 'Walking', 'icon': Icons.directions_walk_rounded},
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.alt_route_rounded, color: Colors.amberAccent, size: 19),
              const SizedBox(width: 8),
              Text(
                t('Road Access Type', 'Akses Jalan Properti'),
                style: const TextStyle(color: Colors.white60, fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: options.map((opt) {
              final name = opt['name'] as String;
              final label = isIndo ? name : (opt['en'] as String);
              final icon = opt['icon'] as IconData;
              final isSelected = _selectedAksesJalan == name;

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: () => setState(() => _selectedAksesJalan = name),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.amberAccent : const Color(0xFF141418),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected ? Colors.amberAccent : Colors.white10,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            icon,
                            color: isSelected ? Colors.black : Colors.amberAccent,
                            size: 18,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            label,
                            style: TextStyle(
                              color: isSelected ? Colors.black : Colors.white70,
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: Colors.amberAccent.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.amberAccent.withOpacity(0.4), width: 1),
          ),
          child: Icon(icon, color: Colors.amberAccent, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(color: Colors.white54, fontSize: 11.5),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    int maxLines = 1,
    int? maxLength,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
      maxLines: maxLines,
      maxLength: maxLength,
      buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
      style: const TextStyle(color: Colors.white, fontSize: 13.5),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
        hintText: hint,
        hintStyle: TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 12),
        prefixIcon: Icon(icon, color: Colors.amberAccent, size: 19),
        filled: true,
        fillColor: const Color(0xFF1E1E24),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.amberAccent, width: 1.2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }

  // --- GRID 8 FOTO DENGAN PEMILIH KAMERA / GALERI BILINGUAL ---
  Widget _buildReorderablePhotoGrid(String Function(String, String) t, bool isIndo) {
    final bool isWeb = kIsWeb || MediaQuery.of(context).size.width >= 768;
    final int crossAxisCount = isWeb ? 8 : 4;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _selectedImages.length < 4 ? Colors.redAccent.withOpacity(0.4) : Colors.white12,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_selectedImages.length} / 8 ${t("Photos Selected", "Foto Terpilih")}',
                style: TextStyle(
                  color: _selectedImages.length >= 4 ? Colors.lightGreenAccent : Colors.redAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                ),
              ),
              if (_selectedImages.length < 8)
                TextButton.icon(
                  onPressed: () => _showImageSourcePicker(t, isIndo),
                  icon: const Icon(Icons.add_a_photo_rounded, color: Colors.amberAccent, size: 18),
                  label: Text(
                    t('Add Photo', 'Tambah Foto'),
                    style: const TextStyle(color: Colors.amberAccent, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 8,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: isWeb ? 6 : 8,
              mainAxisSpacing: 8,
              childAspectRatio: 9 / 16,
            ),
            itemBuilder: (context, slotIdx) {
              final bool hasImage = slotIdx < _selectedImages.length;
              final slotLabel = _photoSlotLabels[slotIdx][isIndo ? 'id' : 'en']!;

              if (hasImage) {
                return DragTarget<int>(
                  onWillAcceptWithDetails: (details) => details.data != slotIdx,
                  onAcceptWithDetails: (details) => _swapImages(details.data, slotIdx),
                  builder: (context, candidateData, rejectedData) {
                    final bool isHovered = candidateData.isNotEmpty;

                    final Widget photoCard = AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isHovered ? Colors.amberAccent : Colors.white24,
                          width: isHovered ? 2.5 : 1.0,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.memory(_selectedImages[slotIdx].bytes, fit: BoxFit.cover),
                            Positioned(
                              bottom: 0,
                              left: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.85),
                                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(7)),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    if (slotIdx > 0)
                                      GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => _swapImages(slotIdx, slotIdx - 1),
                                        child: const Padding(
                                          padding: EdgeInsets.symmetric(horizontal: 2),
                                          child: Icon(Icons.chevron_left_rounded, color: Colors.amberAccent, size: 14),
                                        ),
                                      )
                                    else
                                      const SizedBox(width: 14),
                                    Text(
                                      '#${slotIdx + 1}',
                                      style: TextStyle(color: Colors.white, fontSize: isWeb ? 8.5 : 9.5, fontWeight: FontWeight.bold),
                                    ),
                                    if (slotIdx < _selectedImages.length - 1)
                                      GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => _swapImages(slotIdx, slotIdx + 1),
                                        child: const Padding(
                                          padding: EdgeInsets.symmetric(horizontal: 2),
                                          child: Icon(Icons.chevron_right_rounded, color: Colors.amberAccent, size: 14),
                                        ),
                                      )
                                    else
                                      const SizedBox(width: 14),
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              top: 3,
                              right: 3,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _removeImage(slotIdx),
                                child: Container(
                                  padding: const EdgeInsets.all(2.5),
                                  decoration: const BoxDecoration(color: Colors.black87, shape: BoxShape.circle),
                                  child: const Icon(Icons.close, color: Colors.white, size: 13),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );

                    final Widget feedbackWidget = IgnorePointer(
                      child: Material(
                        color: Colors.transparent,
                        elevation: 8,
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: isWeb ? 72 : 88,
                          height: isWeb ? 128 : 156,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(_selectedImages[slotIdx].bytes, fit: BoxFit.cover),
                          ),
                        ),
                      ),
                    );

                    if (kIsWeb) {
                      return Draggable<int>(
                        data: slotIdx,
                        feedback: feedbackWidget,
                        childWhenDragging: Opacity(opacity: 0.3, child: photoCard),
                        child: photoCard,
                      );
                    } else {
                      return LongPressDraggable<int>(
                        data: slotIdx,
                        feedback: feedbackWidget,
                        childWhenDragging: Opacity(opacity: 0.3, child: photoCard),
                        child: photoCard,
                      );
                    }
                  },
                );
              }

              return GestureDetector(
                onTap: () => _showImageSourcePicker(t, isIndo),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF141418),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: slotIdx < 4 ? Colors.amberAccent.withOpacity(0.4) : Colors.white12,
                    ),
                  ),
                  padding: EdgeInsets.all(isWeb ? 2 : 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_a_photo_outlined,
                        color: slotIdx < 4 ? Colors.amberAccent : Colors.white24,
                        size: isWeb ? 16 : 20,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        slotIdx < 4 ? t('Required', 'Wajib') : t('Optional', 'Opsional'),
                        style: TextStyle(
                          color: slotIdx < 4 ? Colors.amberAccent : Colors.white30,
                          fontSize: isWeb ? 7.5 : 8.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        slotLabel.split(': ').last,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white38, fontSize: isWeb ? 7.0 : 8.0),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          if (_selectedImages.length < 4) ...[
            const SizedBox(height: 8),
            Text(
              t(
                '⚠️ Minimum 4 portrait photos required for optimal AI visual narration.',
                '⚠️ Minimal unggah 4 foto portrait agar narasi visual AI optimal.',
              ),
              style: TextStyle(color: Colors.redAccent.withOpacity(0.9), fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVocalSelector(String Function(String, String) t) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E24),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedVocal = VocalType.pria),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _selectedVocal == VocalType.pria ? Colors.amberAccent.withOpacity(0.2) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _selectedVocal == VocalType.pria ? Colors.amberAccent : Colors.white12,
                    width: 1.2,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.man_rounded, color: _selectedVocal == VocalType.pria ? Colors.amberAccent : Colors.white60, size: 20),
                    const SizedBox(width: 6),
                    Text(
                      t('Male Voice', 'Laki-laki (Pria)'),
                      style: TextStyle(
                        color: _selectedVocal == VocalType.pria ? Colors.amberAccent : Colors.white70,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedVocal = VocalType.wanita),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _selectedVocal == VocalType.wanita ? Colors.pinkAccent.withOpacity(0.2) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _selectedVocal == VocalType.wanita ? Colors.pinkAccent : Colors.white12,
                    width: 1.2,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.woman_rounded, color: _selectedVocal == VocalType.wanita ? Colors.pinkAccent : Colors.white60, size: 20),
                    const SizedBox(width: 6),
                    Text(
                      t('Female Voice', 'Perempuan (Wanita)'),
                      style: TextStyle(
                        color: _selectedVocal == VocalType.wanita ? Colors.pinkAccent : Colors.white70,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
//............................................................................//

//No ke-5....................................................................//
//SUBMIT LOGIC & ACTION BUTTON (CREATE PROPERTY & TRIGGER AI)                //
  Future<void> _submitPropertyProduct(String Function(String, String) t, bool isIndo) async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedImages.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t('Minimum 4 portrait photos required!', 'Wajib mengunggah minimal 4 foto portrait!')),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _uploadStatusMessage = t('Uploading property portrait photos...', 'Mengunggah foto portrait properti...');
    });

    try {
      final sellerKey = widget.seller.sellerId.isNotEmpty
          ? widget.seller.sellerId
          : widget.seller.id;

      if (sellerKey.isEmpty) {
        throw Exception(t('Store profile ID is invalid.', 'ID profil toko tidak valid.'));
      }

      final String jenisProperti = _jenisPropertiController.text.trim().toUpperCase();
      final String luasTanah = _luasTanahController.text.trim();
      final String luasBangunan = _luasBangunanController.text.trim();
      final String legalitas = _legalitasController.text.trim().toUpperCase();

      final String provinsi = _provinsiController.text.trim();
      final String kota = _kotaController.text.trim();
      final String kecamatan = _kecamatanController.text.trim();
      final String desa = _desaController.text.trim();
      final String alamat = _alamatController.text.trim();

      final double price = double.parse(_hargaController.text.replaceAll('.', '').trim());
      final String currency = _currencyController.text.trim().toUpperCase().isNotEmpty
          ? _currencyController.text.trim().toUpperCase()
          : 'IDR';
      final String notes = _keteranganController.text.trim();

      // Judul Ringkas: [JENIS PROPERTI] LT [X]m2 / LB [Y]m2 - [KOTA]
      final String productTitle = '$jenisProperti LT ${luasTanah}m2 / LB ${luasBangunan}m2 - $kota'.trim();

      final String newProductId = _service.generateNewProductId(sellerId: sellerKey);

      final Map<String, dynamic> attributesMap = {
        'jenis_properti': jenisProperti,
        'luas_tanah': luasTanah,
        'luas_bangunan': luasBangunan,
        'akses_jalan': _selectedAksesJalan,
        'legalitas': legalitas,
        'provinsi': provinsi,
        'kota': kota,
        'kecamatan': kecamatan,
        'desa': desa,
        'alamat': alamat,
        'currency': currency,
        'keterangan_lainnya': notes,
      };

      final String folderSlug = _service.generateProductFolderSlug(
        category: widget.seller.businessCategory,
        productId: newProductId,
        attributes: attributesMap,
        fallbackTitle: productTitle,
      );

      // Deskripsi Rapi untuk Gemini AI
      final String deskripsiRapi = isIndo
          ? '''
=== DATA PROPERTI / REAL ESTATE ===
Kategori Bisnis: ${widget.seller.businessCategory}
Jenis Properti: $jenisProperti
Luas Tanah: ${luasTanah} m2
Luas Bangunan: ${luasBangunan} m2
Akses Jalan: $_selectedAksesJalan
Legalitas Dokumen: $legalitas
Lokasi: $desa, Kec. $kecamatan, $kota, Prov. $provinsi
Alamat Detail: ${alamat.isNotEmpty ? alamat : "Sesuai wilayah"}
Harga Penawaran: $currency ${_hargaController.text.trim()}
Agen / Showroom: ${widget.seller.storeName} (${widget.seller.city})
Catatan Tambahan: ${notes.isNotEmpty ? notes : "Properti strategis, investasi menguntungkan, siap survei."}
'''.trim()
          : '''
=== PROPERTY / REAL ESTATE DATA ===
Business Category: ${widget.seller.businessCategory}
Property Type: $jenisProperti
Land Area: ${luasTanah} sqm
Building Area: ${luasBangunan} sqm
Road Access: $_selectedAksesJalan
Legality: $legalitas
Location: $desa, Dist. $kecamatan, $kota, Prov. $provinsi
Detailed Address: ${alamat.isNotEmpty ? alamat : "As specified"}
Selling Price: $currency ${_hargaController.text.trim()}
Agent / Showroom: ${widget.seller.storeName} (${widget.seller.city})
Additional Notes: ${notes.isNotEmpty ? notes : "Strategic property, great investment, ready to inspect."}
'''.trim();

      attributesMap['deskripsi_produk'] = deskripsiRapi;

      final List<String> uploadedUrls = await _service.uploadProductImages(
        sellerId: sellerKey,
        folderSlug: folderSlug,
        imageBytesList: _selectedImages.map((e) => e.bytes).toList(),
      );

      setState(() {
        _uploadStatusMessage = t(
          'Registering property & triggering Gemini AI promotion...',
          'Mendaftarkan properti & memicu racikan narasi AI...',
        );
      });

      await _service.createMarketplaceProduct(
        seller: widget.seller,
        productId: newProductId,
        folderSlug: folderSlug,
        title: productTitle,
        price: price,
        imageUrls: uploadedUrls,
        vocalType: _selectedVocal,
        attributes: attributesMap,
      );

      if (mounted) {
        setState(() => _isSubmitting = false);

        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF1E1E24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.amberAccent, size: 26),
                const SizedBox(width: 8),
                Text(
                  t('Property Published!', 'Properti Berhasil Diunggah!'),
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ],
            ),
            content: Text(
              t(
                'The system is crafting a persuasive promotional narrative with Gemini AI and generating promo audio matching your chosen vocal character.\n\nThe property will be live on the Marketplace feed shortly.',
                'Sistem sedang merangkai narasi promosi persuasif dengan Gemini AI serta membuat audio promosi sesuai karakter vokal pilihan Anda.\n\nProperti akan segera tayang di feed etalase Marketplace.',
              ),
              style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amberAccent,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).pop();
                },
                child: Text(t('Great, Understood', 'OK, Mantap'), style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${t("An error occurred", "Terjadi kesalahan")}: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Widget _buildSubmitButton(String Function(String, String) t, bool isIndo) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.amberAccent,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 5,
        ),
        onPressed: _isSubmitting ? null : () => _submitPropertyProduct(t, isIndo),
        child: _isSubmitting
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2.2),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _uploadStatusMessage.isNotEmpty ? _uploadStatusMessage : t('Processing...', 'Memproses...'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              )
            : const Text(
                'Submit',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 0.5),
              ),
      ),
    );
  }
}
//............................................................................//