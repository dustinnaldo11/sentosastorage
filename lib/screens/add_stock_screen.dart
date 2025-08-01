import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:intl/intl.dart';
import 'package:dropdown_search/dropdown_search.dart';

class AddStockScreen extends StatefulWidget {
  const AddStockScreen({super.key});

  @override
  State<AddStockScreen> createState() => _AddStockScreenState();
}

class _AddStockScreenState extends State<AddStockScreen> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _tipeController = TextEditingController();
  final _satuanController = TextEditingController();
  final _hargaController = TextEditingController();
  final _hargaJualController = TextEditingController();
  final _merkMobilController = TextEditingController();
  final _tipeBarangController = TextEditingController();

  File? _selectedImage;
  bool _isLoading = false;

  final ImagePicker _picker = ImagePicker();

  final String cloudName = "di9sqd3wu";
  final String uploadPreset = "sentosa";

  List<Map<String, dynamic>> _sparepartList = [];

  List<String> _merkMobilList = [];
  List<String> _tipeBarangList = [];

  @override
  void initState() {
    super.initState();
    _fetchSparepartList();
  }

  Future<void> _fetchSparepartList() async {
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
        setState(() {
          _selectedImage = File(pickedFile.path);
        });
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Izin kamera tidak diberikan.')),
      );
    }
  }

  Future<Map<String, String>?> _uploadToCloudinary(File imageFile) async {
    try {
      final fileName = const Uuid().v4();
      final dio = Dio();

      FormData formData = FormData.fromMap({
        "file": await MultipartFile.fromFile(imageFile.path, filename: fileName),
        "upload_preset": uploadPreset,
      });

      final response = await dio.post(
        "https://api.cloudinary.com/v1_1/$cloudName/image/upload",
        data: formData,
      );

      if (response.statusCode == 200) {
        return {
          "imageUrl": response.data["secure_url"],
          "publicId": response.data["public_id"],
        };
      } else {
        debugPrint("Upload gagal: ${response.statusMessage}");
        return null;
      }
    } catch (e) {
      debugPrint("Error Cloudinary: $e");
      return null;
    }
  }

  Future<void> _submit() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      try {
        String? imageUrl;
        String? publicId;

        if (_selectedImage != null) {
          final uploadResult = await _uploadToCloudinary(_selectedImage!);
          if (uploadResult != null) {
            imageUrl = uploadResult['imageUrl'];
            publicId = uploadResult['publicId'];
          }
        }

        final rawHarga = _hargaController.text.replaceAll('.', '');
        final rawHargaJual = _hargaJualController.text.replaceAll('.', '');
        final hargaInt = int.tryParse(rawHarga) ?? 0;
        final hargaJualInt = int.tryParse(rawHargaJual) ?? 0;

        final merkInput = _merkMobilController.text.trim();
        final tipeInput = _tipeBarangController.text.trim();

        final exists = _sparepartList.any((item) =>
        item['merk_mobil'] == merkInput && item['tipe'] == tipeInput);

        if (!exists) {
          await FirebaseFirestore.instance.collection('sparepart').add({
            'merk_mobil': merkInput,
            'tipe': tipeInput,
          });
          _sparepartList.add({'merk_mobil': merkInput, 'tipe': tipeInput});
        }

        final docRef = await FirebaseFirestore.instance.collection('stock').add({
          'merk_mobil': merkInput,
          'tipe': tipeInput,
          'satuan': _satuanController.text.trim(),
          'harga': hargaInt,
          'harga_formatted': _hargaController.text.trim(),
          'harga_jual': hargaJualInt,
          'stok': 0,
          'gambar': imageUrl,
          'public_id': publicId,
        });

        await docRef.update({'barangId': docRef.id});

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Barang berhasil ditambahkan')),
          );
          Navigator.pop(context);
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menambahkan barang: $e')),
        );
      } finally {
        setState(() => _isLoading = false);
      }
    }
  }

  void _onHargaChanged(String value, TextEditingController controller) {
    String newValue = value.replaceAll('.', '');
    if (newValue.isEmpty) {
      controller.text = '';
      return;
    }
    final formatter = NumberFormat('#,###', 'id_ID');
    String formatted = formatter.format(int.parse(newValue));
    controller.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  @override
  void dispose() {
    _namaController.dispose();
    _tipeController.dispose();
    _satuanController.dispose();
    _hargaController.dispose();
    _hargaJualController.dispose();
    _merkMobilController.dispose();
    _tipeBarangController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Barang')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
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
                      child: _selectedImage != null
                          ? ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(
                          _selectedImage!,
                          fit: BoxFit.cover,
                        ),
                      )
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

              // DropdownSearch Merk Mobil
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
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Masukkan merk mobil'
                    : null,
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
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Masukkan tipe barang'
                    : null,
              ),

              const SizedBox(height: 10),
              TextFormField(
                controller: _satuanController,
                decoration: const InputDecoration(labelText: 'Satuan'),
                validator: (value) =>
                value == null || value.trim().isEmpty ? 'Masukkan satuan' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _hargaController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Harga Modal (Rp)'),
                onChanged: (val) => _onHargaChanged(val, _hargaController),
                validator: (value) =>
                value == null || value.trim().isEmpty ? 'Masukkan harga' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _hargaJualController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Harga Jual (Rp)'),
                onChanged: (val) => _onHargaChanged(val, _hargaJualController),
                validator: (value) =>
                value == null || value.trim().isEmpty ? 'Masukkan harga jual' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: '0',
                enabled: false,
                decoration: InputDecoration(
                  labelText: 'Stok',
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.grey.shade200,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _submit,
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}