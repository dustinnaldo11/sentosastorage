import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:dropdown_search/dropdown_search.dart';

class EditStockScreen extends StatefulWidget {
  final String docId;
  final Map<String, dynamic> item;

  const EditStockScreen({super.key, required this.docId, required this.item});

  @override
  State<EditStockScreen> createState() => _EditStockScreenState();
}

class _EditStockScreenState extends State<EditStockScreen> {
  late TextEditingController _merkMobilController;
  late TextEditingController _tipeBarangController;
  late TextEditingController _satuanController;
  late TextEditingController _hargaController;
  late TextEditingController _hargaJualController;

  File? _newImage;
  final ImagePicker _picker = ImagePicker();
  String? _imageUrl;
  String? _publicId;
  bool _isFormattingHarga = false;
  bool _isFormattingHargaJual = false;

  bool _isLoading = false;
  int _liveStok = 0;

  final String cloudName = 'di9sqd3wu';
  final String uploadPreset = 'sentosa';
  final String apiKey = '324345452789456';
  final String apiSecret = 'de1BbHvWxl9AcRuenbKwGBWUZSc';

  List<Map<String, dynamic>> _sparepartList = [];

  List<String> _merkMobilList = [];
  List<String> _tipeBarangList = [];

  @override
  void initState() {
    super.initState();
    _merkMobilController = TextEditingController(text: widget.item['merk_mobil']);
    _tipeBarangController = TextEditingController(text: widget.item['tipe']);
    _satuanController = TextEditingController(text: widget.item['satuan']);
    _imageUrl = widget.item['gambar'];
    _publicId = widget.item['public_id'];

    final rawHarga = widget.item['harga'];
    final rawHargaJual = widget.item['harga_jual'];
    int hargaInt = rawHarga is int ? rawHarga : int.tryParse(rawHarga.toString().replaceAll('.', '')) ?? 0;
    int hargaJualInt = rawHargaJual is int ? rawHargaJual : int.tryParse(rawHargaJual.toString().replaceAll('.', '')) ?? 0;

    _hargaController = TextEditingController(text: _formatHarga(hargaInt));
    _hargaJualController = TextEditingController(text: _formatHarga(hargaJualInt));

    _hargaController.addListener(() {
      if (_isFormattingHarga) return;
      _isFormattingHarga = true;

      final text = _hargaController.text.replaceAll('.', '');
      if (text.isEmpty) {
        _hargaController.text = '';
      } else {
        final value = int.tryParse(text) ?? 0;
        _hargaController.text = NumberFormat.decimalPattern('id_ID').format(value);
        _hargaController.selection = TextSelection.collapsed(offset: _hargaController.text.length);
      }

      _isFormattingHarga = false;
    });

    _hargaJualController.addListener(() {
      if (_isFormattingHargaJual) return;
      _isFormattingHargaJual = true;

      final text = _hargaJualController.text.replaceAll('.', '');
      if (text.isEmpty) {
        _hargaJualController.text = '';
      } else {
        final value = int.tryParse(text) ?? 0;
        _hargaJualController.text = NumberFormat.decimalPattern('id_ID').format(value);
        _hargaJualController.selection = TextSelection.collapsed(offset: _hargaJualController.text.length);
      }

      _isFormattingHargaJual = false;
    });

    _fetchLiveStok();
    _fetchDropdownData();
  }

  Future<void> _fetchDropdownData() async {
    final snapshot = await FirebaseFirestore.instance.collection('sparepart').get();

    setState(() {
      _sparepartList = snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'merk_mobil': data['merk_mobil'] ?? data['nama_mobil'] ?? '-', // fallback dari nama_mobil lama
          'tipe': data['tipe'] as String,
        };
      }).toList();

      _merkMobilList = _sparepartList.map((e) => e['merk_mobil'].toString()).toSet().toList();

      _tipeBarangList = _sparepartList.map((e) => e['tipe'].toString()).toSet().toList();

    });
  }

  String _formatHarga(int value) {
    return NumberFormat.decimalPattern('id_ID').format(value);
  }

  Future<void> _fetchLiveStok() async {
    final doc = await FirebaseFirestore.instance.collection('stock').doc(widget.docId).get();
    if (doc.exists && doc.data()?['stok'] != null) {
      setState(() => _liveStok = doc['stok']);
    }
  }

  Future<void> _showImageSourceDialog() async {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Kamera'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Galeri'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    final status = await Permission.camera.request();
    if (status.isGranted) {
      final pickedFile = await _picker.pickImage(source: source, imageQuality: 70);
      if (pickedFile != null) {
        setState(() => _newImage = File(pickedFile.path));
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Izin kamera tidak diberikan.')),
      );
    }
  }

  Future<Map<String, String>?> _uploadImageToCloudinary(File imageFile) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(imageFile.path),
      'upload_preset': uploadPreset,
    });
    try {
      final response = await Dio().post(
        'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
        data: formData,
      );
      if (response.statusCode == 200) {
        return {
          'url': response.data['secure_url'],
          'public_id': response.data['public_id'],
        };
      }
    } catch (e) {
      debugPrint('❌ Gagal upload ke Cloudinary: $e');
    }
    return null;
  }

  String _generateSignature(String publicId, int timestamp) {
    final data = 'public_id=$publicId&timestamp=$timestamp$apiSecret';
    return sha1.convert(utf8.encode(data)).toString();
  }

  Future<void> _deleteOldImage(String publicId) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final signature = _generateSignature(publicId, timestamp);
    final formData = FormData.fromMap({
      'public_id': publicId,
      'api_key': apiKey,
      'timestamp': timestamp,
      'signature': signature,
    });
    try {
      final response = await Dio().post(
        'https://api.cloudinary.com/v1_1/$cloudName/image/destroy',
        data: formData,
      );
      debugPrint('✅ Respons hapus gambar: ${response.data}');
    } catch (e) {
      debugPrint('❌ Gagal hapus gambar lama: $e');
    }
  }

  Future<void> _updateStock() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    String? newImageUrl = _imageUrl;
    String? newPublicId = _publicId;

    if (_newImage != null) {
      final uploadResult = await _uploadImageToCloudinary(_newImage!);
      if (uploadResult != null) {
        newImageUrl = uploadResult['url'];
        newPublicId = uploadResult['public_id'];
        if (_publicId?.isNotEmpty ?? false) {
          _deleteOldImage(_publicId!);
        }
      }
    }

    final hargaInt = int.tryParse(_hargaController.text.replaceAll('.', '')) ?? 0;
    final hargaJualInt = int.tryParse(_hargaJualController.text.replaceAll('.', '')) ?? 0;
    final oldHarga = widget.item['harga'] ?? 0;
    final newMerk = _merkMobilController.text.trim();
    final newTipe = _tipeBarangController.text.trim();
    final oldMerk = widget.item['merk_mobil']?.toString().trim() ?? '';
    final oldTipe = widget.item['tipe']?.toString().trim() ?? '';

    if (hargaInt != oldHarga) {
      await FirebaseFirestore.instance.collection('harga_history').add({
        'barangId': widget.docId,
        'harga_lama': oldHarga,
        'harga_baru': hargaInt,
        'tanggal': Timestamp.now(),
      });

    }

    if (newMerk != oldMerk || newTipe != oldTipe) {
      final snapshot = await FirebaseFirestore.instance
          .collection('sparepart')
          .where('nama_mobil', isEqualTo: newMerk)
          .where('tipe', isEqualTo: newTipe)
          .get();
      if (snapshot.docs.isEmpty) {
        await FirebaseFirestore.instance.collection('sparepart').add({
          'nama_mobil': newMerk,
          'tipe': newTipe,
        });
      }
    }

    await FirebaseFirestore.instance.collection('stock').doc(widget.docId).update({
      'merk_mobil': newMerk,
      'tipe': newTipe,
      'satuan': _satuanController.text.trim(),
      'stok': _liveStok,
      'harga': hargaInt,
      'harga_formatted': _hargaController.text.trim(),
      'harga_jual': hargaJualInt,
      'gambar': newImageUrl,
      'public_id': newPublicId,
    });

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Barang berhasil diperbarui')),
      );
      Navigator.pop(context);
    }

    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Barang')),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                GestureDetector(
                  onTap: _showImageSourceDialog,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        height: 180,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade400),
                          color: Colors.grey.shade200,
                        ),
                        child: _newImage != null
                            ? ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(_newImage!, fit: BoxFit.cover))
                            : _imageUrl != null
                            ? ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(_imageUrl!, fit: BoxFit.cover))
                            : const Center(child: Text('Tap untuk pilih gambar')),
                      ),
                      Positioned(
                        bottom: 8,
                        right: 8,
                        child: CircleAvatar(
                          backgroundColor: Colors.black54,
                          child: const Icon(Icons.camera_alt, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                DropdownSearch<String>(
                  items: _merkMobilList,
                  selectedItem: _merkMobilController.text,
                  onChanged: (val) {
                    if (val != null) _merkMobilController.text = val;
                  },
                  popupProps: const PopupProps.menu(
                    showSearchBox: true,
                    searchFieldProps: TextFieldProps(
                      decoration: InputDecoration(
                        labelText: 'Cari Merk Mobil',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  dropdownDecoratorProps: const DropDownDecoratorProps(
                    dropdownSearchDecoration: InputDecoration(
                      labelText: 'Pilih Merk Mobil',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _merkMobilController,
                  decoration: const InputDecoration(labelText: 'Atau Ketik Merk Mobil Baru'),
                ),
                const SizedBox(height: 10),
                DropdownSearch<String>(
                  items: _tipeBarangList,
                  selectedItem: _tipeBarangController.text,
                  onChanged: (val) {
                    if (val != null) _tipeBarangController.text = val;
                  },
                  popupProps: const PopupProps.menu(
                    showSearchBox: true,
                    searchFieldProps: TextFieldProps(
                      decoration: InputDecoration(
                        labelText: 'Cari Tipe Barang',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  dropdownDecoratorProps: const DropDownDecoratorProps(
                    dropdownSearchDecoration: InputDecoration(
                      labelText: 'Pilih Tipe Barang',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _tipeBarangController,
                  decoration: const InputDecoration(labelText: 'Atau Ketik Tipe Barang Baru'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _satuanController,
                  decoration: const InputDecoration(labelText: 'Satuan'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _hargaController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Harga Modal (Rp)'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _hargaJualController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Harga Jual (Rp)'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  initialValue: '$_liveStok',
                  enabled: false,
                  decoration: InputDecoration(
                    labelText: 'Stok',
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.grey.shade200,
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _updateStock,
                  icon: const Icon(Icons.save),
                  label: const Text('Simpan Perubahan'),
                ),
              ],
            ),
          ),
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.5),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
