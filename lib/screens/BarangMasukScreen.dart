import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:dropdown_search/dropdown_search.dart';

class BarangMasukScreen extends StatefulWidget {
  const BarangMasukScreen({super.key});

  @override
  State<BarangMasukScreen> createState() => _BarangMasukScreenState();
}

class _BarangMasukScreenState extends State<BarangMasukScreen> {
  String? selectedItemId;
  int jumlah = 0;
  DateTime tanggalTransaksi = DateTime.now();
  DateTime tanggalPembelian = DateTime.now();
  final _formKey = GlobalKey<FormState>();
  Map<String, dynamic> selectedItemData = {};
  List<Map<String, dynamic>> itemsList = [];

  Future<void> tambahStok() async {
    if (selectedItemId == null || jumlah <= 0) return;

    try {
      final docRef = FirebaseFirestore.instance.collection('stock').doc(selectedItemId);
      final docSnapshot = await docRef.get();

      if (docSnapshot.exists) {
        final data = docSnapshot.data()!;
        final currentStok = (data['stok'] ?? 0) as int;
        final newStok = currentStok + jumlah;

        final harga = data['harga'] ?? 0;
        final hargaFormatted = NumberFormat.currency(
          locale: 'id_ID',
          symbol: 'Rp ',
          decimalDigits: 0,
        ).format(harga);

        await docRef.update({'stok': newStok});

        final merk = selectedItemData['merk_mobil'] ?? '';
        final tipe = selectedItemData['tipe'] ?? '';

        await FirebaseFirestore.instance.collection('barang_masuk').add({
          'barangId': selectedItemId,
          'merk_mobil': merk,
          'tipe': tipe,
          'jumlah': jumlah,
          'tanggal': Timestamp.fromDate(tanggalTransaksi),
          'tanggal_pembelian': Timestamp.fromDate(tanggalPembelian),
          'sisa': newStok,
          'harga_formatted': hargaFormatted,
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Stok berhasil ditambahkan')),
        );

        setState(() {
          jumlah = 0;
          selectedItemId = null;
          selectedItemData = {};
        });

        _formKey.currentState?.reset();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Barang tidak ditemukan')),
        );
      }
    } catch (e) {
      print('🔥 Error tambahStok: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menambahkan stok: $e')),
      );
    }
  }

  Future<void> _selectDate(
      BuildContext context, DateTime currentDate, void Function(DateTime) onConfirm) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: currentDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => onConfirm(picked));
  }

  Future<List<Map<String, dynamic>>> fetchItems() async {
    final snapshot = await FirebaseFirestore.instance.collection('stock').get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'id': doc.id,
        'merk_mobil': data['merk_mobil'],
        'tipe': data['tipe'],
        'stok': data['stok'],
        'label': '${data['merk_mobil']} - ${data['tipe']}',
      };
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Barang Masuk')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              FutureBuilder<List<Map<String, dynamic>>>(
                future: fetchItems(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const CircularProgressIndicator();
                  final items = snapshot.data!;
                  return DropdownSearch<Map<String, dynamic>>(
                    items: items,
                    itemAsString: (item) => item['label'],
                    selectedItem: selectedItemId != null
                        ? items.firstWhere((i) => i['id'] == selectedItemId, orElse: () => {})
                        : null,
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          selectedItemId = val['id'];
                          selectedItemData = val;
                        });
                      }
                    },
                    dropdownDecoratorProps: const DropDownDecoratorProps(
                      dropdownSearchDecoration: InputDecoration(
                        labelText: 'Pilih Merk Mobil',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    popupProps: PopupProps.menu(
                      showSearchBox: true,
                      searchFieldProps: const TextFieldProps(
                        decoration: InputDecoration(
                          labelText: 'Cari Merk Mobil',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                      itemBuilder: (context, item, isSelected) {
                        return ListTile(
                          title: Text('${item['merk_mobil']} (${item['tipe']})'),
                          trailing: Text(
                            'Stok: ${item['stok']}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        );
                      },
                    ),
                    validator: (val) => val == null ? 'Pilih barang terlebih dahulu' : null,
                  );
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                decoration: const InputDecoration(labelText: 'Jumlah Barang'),
                keyboardType: TextInputType.number,
                onChanged: (val) => jumlah = int.tryParse(val) ?? 0,
                validator: (val) => (jumlah <= 0) ? 'Masukkan jumlah yang valid' : null,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text('Tanggal Pembelian: ${DateFormat.yMMMd().format(tanggalPembelian)}'),
                  ),
                  TextButton.icon(
                    onPressed: () => _selectDate(context, tanggalPembelian, (picked) {
                      tanggalPembelian = picked;
                    }),
                    icon: const Icon(Icons.shopping_bag),
                    label: const Text('Pilih Pembelian'),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: Text('Tanggal Sampai: ${DateFormat.yMMMd().format(tanggalTransaksi)}'),
                  ),
                  TextButton.icon(
                    onPressed: () => _selectDate(context, tanggalTransaksi, (picked) {
                      tanggalTransaksi = picked;
                    }),
                    icon: const Icon(Icons.calendar_today),
                    label: const Text('Pilih Tanggal'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                icon: const Icon(Icons.save),
                label: const Text('Simpan Barang Masuk'),
                onPressed: () {
                  if (_formKey.currentState!.validate()) {
                    tambahStok();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
