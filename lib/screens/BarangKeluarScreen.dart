import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:intl/intl.dart';

class BarangKeluarScreen extends StatefulWidget {
  const BarangKeluarScreen({super.key});

  @override
  State<BarangKeluarScreen> createState() => _BarangKeluarScreenState();
}

class _BarangKeluarScreenState extends State<BarangKeluarScreen> {
  String? selectedItemId;
  int jumlah = 1;
  final TextEditingController jumlahController = TextEditingController(text: '1');
  DateTime selectedDate = DateTime.now();
  final _formKey = GlobalKey<FormState>();
  Map<String, dynamic> selectedItemData = {};
  String namaPembeli = '';
  int totalModal = 0;
  int hargabeli = 0;
  int totalHarga = 0;
  int totalProfit = 0;

  @override
  void initState() {
    super.initState();
    jumlahController.text = '1';
  }

  @override
  void dispose() {
    jumlahController.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> fetchItems() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('stock')
        .where('stok', isGreaterThan: 0)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'id': doc.id,
        'label': '${data['merk_mobil']} - ${data['tipe']} (Stok: ${data['stok']})',
        ...data,
      };
    }).toList();
  }

  void _updateTotalHarga() {
    final hargaModal = selectedItemData['harga'] ?? 0;
    final hargaJual = selectedItemData['harga_jual'] ?? 0;
    setState(() {
      totalModal = hargaModal * jumlah;
      totalHarga = hargaJual * jumlah;
      totalProfit = (hargaJual - hargaModal) * jumlah;
    });
  }


  Future<void> kurangiStok() async {
    if (selectedItemId == null || jumlah <= 0 || namaPembeli.trim().isEmpty) return;

    try {
      final docRef = FirebaseFirestore.instance.collection('stock').doc(selectedItemId);
      final docSnapshot = await docRef.get();

      if (!docSnapshot.exists) return;

      final data = docSnapshot.data()!;
      final currentStok = data['stok'] ?? 0;

      final hargaModal = selectedItemData['harga'] ?? 0; // ✅ Harga modal asli dari stock
      final hargaJual = selectedItemData['harga_jual'] ?? 0;

      if (jumlah > currentStok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Stok tidak mencukupi untuk permintaan ini')),
        );
        return;
      }

      final profit = (hargaJual - hargaModal) * jumlah;
      final hargaFormatted = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(hargaModal); // ✅ Format harga modal

      await docRef.update({'stok': currentStok - jumlah});

      final merkMobil = selectedItemData['merk_mobil']?.toString().trim() ?? '';
      final tipe = selectedItemData['tipe']?.toString().trim() ?? '';

      await FirebaseFirestore.instance.collection('barang_keluar').add({
        'barangId': selectedItemId,
        'merk_mobil': merkMobil,
        'tipe': tipe,
        'jumlah': jumlah,
        'tanggal': Timestamp.fromDate(selectedDate),
        'sisa': currentStok - jumlah,
        'pembeli': namaPembeli.trim(),
        'harga': hargaModal, // ✅ Harga modal
        'harga_formatted': hargaFormatted, // ✅ Harga modal diformat
        'total_harga_jual': hargaJual * jumlah,
        'profit': profit,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Barang keluar disimpan.\nProfit: Rp${NumberFormat('#,###').format(profit)}')),
      );

      setState(() {
        jumlah = 1;
        selectedItemId = null;
        selectedItemData = {};
        namaPembeli = '';
        jumlahController.text = '1';
        totalHarga = 0;
        totalProfit = 0;
      });

      _formKey.currentState?.reset();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Terjadi kesalahan: $e')),
      );
    }
  }



  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => selectedDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    final rupiah = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Barang Keluar')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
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
                          _updateTotalHarga();
                        }
                      },
                      dropdownDecoratorProps: const DropDownDecoratorProps(
                        dropdownSearchDecoration: InputDecoration(
                          labelText: 'Pilih Barang',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      popupProps: PopupProps.menu(
                        showSearchBox: true,
                        searchFieldProps: const TextFieldProps(
                          decoration: InputDecoration(
                            labelText: 'Cari Barang',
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
                  controller: jumlahController,
                  decoration: const InputDecoration(
                    labelText: 'Jumlah Barang',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (val) {
                    setState(() {
                      jumlah = int.tryParse(val) ?? 0;
                      _updateTotalHarga();
                    });
                  },
                  validator: (val) {
                    final value = int.tryParse(val ?? '') ?? 0;
                    return value <= 0 ? 'Masukkan jumlah valid' : null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Nama / Plat Nomor Pembeli',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (val) => namaPembeli = val,
                  validator: (val) => (val == null || val.trim().isEmpty) ? 'Wajib diisi' : null,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: Text('Tanggal: ${DateFormat.yMMMd().format(selectedDate)}')),
                    TextButton.icon(
                      onPressed: _selectDate,
                      icon: const Icon(Icons.calendar_today),
                      label: const Text('Pilih Tanggal'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (selectedItemData['harga_jual'] != null && jumlah > 0) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Total Modal: ${rupiah.format(totalModal)}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),

                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Harga Jual: ${rupiah.format(totalHarga)}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Profit: ${rupiah.format(totalProfit)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  icon: const Icon(Icons.save),
                  label: const Text('Simpan Barang Keluar'),
                  onPressed: () {
                    if (_formKey.currentState!.validate()) {
                      kurangiStok();
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
