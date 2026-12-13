//============================================================================//
// DIREKTORI: lib/entertainment/marketplace/screens/forms/                    //
// FILE: FORM_BARANG_UMUM.DART                                                //
// FORM PRODUK BARANG UMUM (GENERAL GOODS, HARMONIKA SATUAN A-Z & BILINGUAL)  //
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

/// Formatter otomatis pemisah ribuan Rupiah dengan titik (cth: 150.000)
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

/// Struktur Data Foto Produk untuk Reordering & Pengurutan Alami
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
class FormBarangUmum extends ConsumerStatefulWidget {
  final MarketplaceSellerModel seller;

  const FormBarangUmum({
    super.key,
    required this.seller,
  });

  @override
  ConsumerState<FormBarangUmum> createState() => _FormBarangUmumState();
}

class _FormBarangUmumState extends ConsumerState<FormBarangUmum> {
  final _formKey = GlobalKey<FormState>();
  final FirestoreMarketplaceService _service = FirestoreMarketplaceService();
  final ImagePicker _picker = ImagePicker();

  // Controllers Isian Produk Barang Umum
  final TextEditingController _jenisProdukController = TextEditingController();
  final TextEditingController _merkController = TextEditingController();
  final TextEditingController _pabrikanController = TextEditingController();

  // Controller Mata Uang Mandiri (IDR, USD, MYR, EUR, dll)
  final TextEditingController _currencyController = TextEditingController();
  final TextEditingController _hargaController = TextEditingController();
  
  // [BARU]: Controller Satuan Bebas Mandiri (Bisa Ketik Sendiri, Default: 'Unit')
  final TextEditingController _satuanController = TextEditingController(text: 'Unit');

  // Controller Stok Barang dengan Nilai Bawaan / Default: 1
  final TextEditingController _stokController = TextEditingController(text: '1');
  final TextEditingController _keteranganController = TextEditingController();

  // Pilihan Karakter Vokal Narasi AI (Default: Laki-laki / Pria)
  VocalType _selectedVocal = VocalType.pria;

  // Daftar foto portrait (Min 4, Max 8)
  final List<ProductImageItem> _selectedImages = [];
  bool _isSubmitting = false;
  String _uploadStatusMessage = '';

  // Label Petunjuk Slot Foto Portrait (Bilingual)
  static const List<Map<String, String>> _photoSlotLabels = [
    {'en': 'Photo 1: Main View', 'id': 'Foto 1: Tampak Utama'},
    {'en': 'Photo 2: Side/Angle', 'id': 'Foto 2: Tampak Samping'},
    {'en': 'Photo 3: Detail/Label', 'id': 'Foto 3: Detail / Merek'},
    {'en': 'Photo 4: Packaging/Set', 'id': 'Foto 4: Kemasan / Paket'},
    {'en': 'Photo 5: Extra Angle (Opt)', 'id': 'Foto 5: Sudut Tambahan (Opt)'},
    {'en': 'Photo 6: Usage/Function (Opt)', 'id': 'Foto 6: Pemakaian (Opt)'},
    {'en': 'Photo 7: Specifications (Opt)', 'id': 'Foto 7: Spesifikasi (Opt)'},
    {'en': 'Photo 8: Other Details (Opt)', 'id': 'Foto 8: Rincian Lain (Opt)'},
  ];

  @override
  void initState() {
    super.initState();
    // Default Mata Uang Fleksibel Sesuai Negara Toko Seller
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
  }

  @override
  void dispose() {
    _jenisProdukController.dispose();
    _merkController.dispose();
    _pabrikanController.dispose();
    _currencyController.dispose();
    _hargaController.dispose();
    _satuanController.dispose();
    _stokController.dispose();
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

  /// [AUTO-FIT LETTERBOX 9:16]: Membungkus foto lanskap/kotak ke dalam kanvas portrait 9:16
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

  /// [MODAL PEMILIH SUMBER FOTO: KAMERA HP VS GALERI DOKUMEN (BILINGUAL)]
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
                  t('Upload Product Photo', 'Unggah Foto Produk'),
                  style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  t(
                    'Available slots: $remainingSlots photos remaining.',
                    'Slot tersedia: tersisa $remainingSlots foto.',
                  ),
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                const Divider(color: Colors.white12, height: 18),

                // 1. OPSI: KAMERA HP LANGSUNG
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
                  subtitle: Text(
                    t('Capture product directly from device camera', 'Potret barang langsung dengan kamera HP'),
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _captureFromCamera(t);
                  },
                ),
                const SizedBox(height: 6),

                // 2. OPSI: GALERI / DOKUMEN PERANGKAT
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
                    t('Choose from Gallery / Documents', 'Pilih dari Galeri / Dokumen Perangkat'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  subtitle: Text(
                    t('Select one or multiple photos at once', 'Pilih satu atau beberapa foto sekaligus dari galeri'),
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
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
//MAIN FORM BUILD, INPUT FIELDS & CUSTOM EDITABLE SATUAN DI ATAS STOK        //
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
          // 1. Jenis Produk (KAPITAL, MAKS 50 KARAKTER)
          _buildTextField(
            controller: _jenisProdukController,
            label: t('Product Type / Name', 'Jenis Produk'),
            hint: t('e.g. SEMEN PORTLAND, KAOS POLOS, SMARTPHONE', 'Contoh: SEMEN PORTLAND, KAOS POLOS, SMARTPHONE'),
            icon: Icons.category_rounded,
            maxLength: 50,
            inputFormatters: [UpperCaseTextFormatter()],
            validator: (v) => (v == null || v.trim().isEmpty) ? t('Required', 'Wajib diisi') : null,
          ),
          const SizedBox(height: 14),

          // 2. Baris Merk & Pabrikan (KAPITAL, MAKS 50 KARAKTER)
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  controller: _merkController,
                  label: t('Brand', 'Merk'),
                  hint: t('e.g. HOLCIM, ERIGO, SAMSUNG', 'Contoh: HOLCIM, ERIGO, SAMSUNG'),
                  icon: Icons.branding_watermark_rounded,
                  maxLength: 50,
                  inputFormatters: [UpperCaseTextFormatter()],
                  validator: (v) => (v == null || v.trim().isEmpty) ? t('Required', 'Wajib diisi') : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: _pabrikanController,
                  label: t('Manufacturer', 'Pabrikan'),
                  hint: t('e.g. PT. SEMEN INDONESIA', 'Contoh: PT. SEMEN INDONESIA'),
                  icon: Icons.business_rounded,
                  maxLength: 50,
                  inputFormatters: [UpperCaseTextFormatter()],
                  validator: (v) => (v == null || v.trim().isEmpty) ? t('Required', 'Wajib diisi') : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 3. Baris MATA UANG MANDIRI & HARGA JUAL CASH
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Kolom Mata Uang Mandiri (IDR, USD, MYR, dll)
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

              // Kolom Nominal Harga Jual
              Expanded(
                child: _buildTextField(
                  controller: _hargaController,
                  label: t('Selling Price (Cash)', 'Harga Jual (Cash)'),
                  hint: t('e.g. 75.000 (Min. 1.000)', 'Contoh: 75.000 (Min. 1.000)'),
                  icon: Icons.payments_rounded,
                  keyboardType: TextInputType.number,
                  maxLength: 15,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    ThousandsSeparatorInputFormatter(),
                  ],
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return t('Price is required', 'Harga jual wajib diisi');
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

          // 4. [BARU]: BARIS SATUAN BEBAS KETIK DENGAN HINT CONTOH FLEKSIBEL
          _buildTextField(
            controller: _satuanController,
            label: t('Unit of Measure', 'Satuan Produk'),
            hint: t(
              'e.g. Unit, Pcs, Box, Pack, Sheet, Kg, etc.',
              'Contoh: Unit, Pcs, Box, Dus, Lembar, Paket, Kg, dll',
            ),
            icon: Icons.straighten_rounded,
            maxLength: 20,
            validator: (v) => (v == null || v.trim().isEmpty) ? t('Required', 'Wajib diisi') : null,
          ),
          const SizedBox(height: 14),

          // 5. BARIS JUMLAH STOK (BERADA TEPAT DI BAWAH SATUAN)
          _buildTextField(
            controller: _stokController,
            label: t('Stock Quantity', 'Jumlah Stok'),
            hint: t('e.g. 100', 'Contoh: 100'),
            icon: Icons.inventory_rounded,
            keyboardType: TextInputType.number,
            maxLength: 8,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (v) {
              if (v == null || v.trim().isEmpty) return t('Required', 'Wajib diisi');
              final st = int.tryParse(v.trim());
              if (st == null || st < 0) return t('Invalid stock', 'Stok tidak valid');
              return null;
            },
          ),
          const SizedBox(height: 14),

          // 6. Keterangan Lainnya (Opsional, Maks. 200 Karakter)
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
                      'e.g. Original warranty, premium grade material, ready to ship.',
                      'Contoh: Bergaransi resmi, bahan kualitas premium, siap kirim.',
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
            subtitle: t(
              'Drag & drop to swap position. Auto-sorted ascending by file name on selection.',
              'Seret foto untuk menukar posisi atau gunakan panah navigasi pada kartu.',
            ),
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
                        boxShadow: isHovered
                            ? [
                                BoxShadow(
                                  color: Colors.amberAccent.withOpacity(0.55),
                                  blurRadius: 10,
                                  spreadRadius: 1,
                                )
                              ]
                            : null,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.memory(
                              _selectedImages[slotIdx].bytes,
                              fit: BoxFit.cover,
                            ),

                            if (isHovered)
                              Container(
                                color: Colors.amberAccent.withOpacity(0.3),
                                child: const Center(
                                  child: Icon(Icons.swap_horiz_rounded, color: Colors.amberAccent, size: 28),
                                ),
                              ),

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
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: isWeb ? 8.5 : 9.5,
                                        fontWeight: FontWeight.bold,
                                      ),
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
                                  decoration: const BoxDecoration(
                                    color: Colors.black87,
                                    shape: BoxShape.circle,
                                  ),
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
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.memory(_selectedImages[slotIdx].bytes, fit: BoxFit.cover),
                                Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.amberAccent, width: 2.5),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );

                    if (kIsWeb) {
                      return Draggable<int>(
                        data: slotIdx,
                        feedback: feedbackWidget,
                        childWhenDragging: Opacity(
                          opacity: 0.3,
                          child: photoCard,
                        ),
                        child: photoCard,
                      );
                    } else {
                      return LongPressDraggable<int>(
                        data: slotIdx,
                        feedback: feedbackWidget,
                        childWhenDragging: Opacity(
                          opacity: 0.3,
                          child: photoCard,
                        ),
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
                  color: _selectedVocal == VocalType.pria
                      ? Colors.amberAccent.withOpacity(0.2)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _selectedVocal == VocalType.pria ? Colors.amberAccent : Colors.white12,
                    width: 1.2,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.man_rounded,
                      color: _selectedVocal == VocalType.pria ? Colors.amberAccent : Colors.white60,
                      size: 20,
                    ),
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
                  color: _selectedVocal == VocalType.wanita
                      ? Colors.pinkAccent.withOpacity(0.2)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _selectedVocal == VocalType.wanita ? Colors.pinkAccent : Colors.white12,
                    width: 1.2,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.woman_rounded,
                      color: _selectedVocal == VocalType.wanita ? Colors.pinkAccent : Colors.white60,
                      size: 20,
                    ),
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
//SUBMIT LOGIC & ACTION BUTTON (CREATE GENERAL PRODUCT & TRIGGER AI)          //
  Future<void> _submitGeneralProduct(String Function(String, String) t, bool isIndo) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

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
      _uploadStatusMessage = t('Uploading product portrait photos...', 'Mengunggah foto portrait produk...');
    });

    try {
      final sellerKey = widget.seller.sellerId.isNotEmpty
          ? widget.seller.sellerId
          : widget.seller.id;

      if (sellerKey.isEmpty) {
        throw Exception(t('Store profile ID is invalid.', 'ID profil toko tidak valid.'));
      }

      final String jenisProduk = _jenisProdukController.text.trim().toUpperCase();
      final String merk = _merkController.text.trim().toUpperCase();
      final String pabrikan = _pabrikanController.text.trim().toUpperCase();
      final double price = double.parse(_hargaController.text.replaceAll('.', '').trim());
      final String currency = _currencyController.text.trim().toUpperCase().isNotEmpty
          ? _currencyController.text.trim().toUpperCase()
          : 'IDR';
      
      // [BARU]: Ambil teks satuan mandiri dari controller (Fallback aman: 'Unit')
      final String satuan = _satuanController.text.trim().isNotEmpty
          ? _satuanController.text.trim()
          : 'Unit';

      // [SAFE FALLBACK]: Jika kosong/tidak valid otomatis kembali ke 1
      final int stock = int.tryParse(_stokController.text.trim()) ?? 1;
      final String notes = _keteranganController.text.trim();

      // Judul Ringkas Produk: JENIS PRODUK + MERK + PABRIKAN
      final String productTitle = '$jenisProduk $merk $pabrikan'.trim();

      final String newProductId = _service.generateNewProductId(sellerId: sellerKey);

      // Peta Atribut Produk Barang Umum
      final Map<String, dynamic> attributesMap = {
        'jenis_produk': jenisProduk,
        'merk': merk,
        'pabrikan': pabrikan,
        'stok': stock,
        'satuan': satuan,
        'currency': currency,
        'keterangan_lainnya': notes,
      };

      final String folderSlug = _service.generateProductFolderSlug(
        category: widget.seller.businessCategory,
        productId: newProductId,
        attributes: attributesMap,
        fallbackTitle: productTitle,
      );

      // [INTEGRASI TOTAL KE DESKRIPSI GEMINI AI DENGAN SATUAN MANDIRI]:
      final String deskripsiRapi = isIndo
          ? '''
=== DATA PRODUK UMUM ===
Kategori Bisnis: ${widget.seller.businessCategory}
Jenis Produk: $jenisProduk
Merk Produk: $merk
Pabrikan / Produsen: $pabrikan
Harga Jual: $currency ${_hargaController.text.trim()} / $satuan
Jumlah Stok Tersedia: $stock $satuan
Toko Penjual: ${widget.seller.storeName} (${widget.seller.city})
Catatan Tambahan: ${notes.isNotEmpty ? notes : "Kualitas produk original dan terjamin, siap order."}
'''.trim()
          : '''
=== GENERAL PRODUCT DATA ===
Business Category: ${widget.seller.businessCategory}
Product Type: $jenisProduk
Brand: $merk
Manufacturer: $pabrikan
Selling Price: $currency ${_hargaController.text.trim()} / $satuan
Available Stock: $stock $satuan
Store: ${widget.seller.storeName} (${widget.seller.city})
Additional Notes: ${notes.isNotEmpty ? notes : "Original quality guaranteed, ready to order."}
'''.trim();

      attributesMap['deskripsi_produk'] = deskripsiRapi;

      final List<String> uploadedUrls = await _service.uploadProductImages(
        sellerId: sellerKey,
        folderSlug: folderSlug,
        imageBytesList: _selectedImages.map((e) => e.bytes).toList(),
      );

      setState(() {
        _uploadStatusMessage = t(
          'Registering product & triggering Gemini AI promotion...',
          'Mendaftarkan produk & memicu racikan narasi AI...',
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
                  t('Product Published!', 'Produk Berhasil Diunggah!'),
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ],
            ),
            content: Text(
              t(
                'The system is crafting a persuasive promotional narrative with Gemini AI and generating promo audio matching your chosen vocal character.\n\nThe product will be live on the Marketplace feed shortly.',
                'Sistem sedang merangkai narasi promosi persuasif dengan Gemini AI serta membuat audio promosi sesuai karakter vokal pilihan Anda.\n\nProduk akan segera tayang di feed etalase Marketplace.',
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
        onPressed: _isSubmitting ? null : () => _submitGeneralProduct(t, isIndo),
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