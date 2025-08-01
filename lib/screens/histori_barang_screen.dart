import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class HistoriBarangScreen extends StatefulWidget {
  const HistoriBarangScreen({super.key});

  @override
  State<HistoriBarangScreen> createState() => _HistoriBarangScreenState();
}

class _HistoriBarangScreenState extends State<HistoriBarangScreen> {
  final masukRef = FirebaseFirestore.instance.collection('barang_masuk');
  final keluarRef = FirebaseFirestore.instance.collection('barang_keluar');
  final stockRef = FirebaseFirestore.instance.collection('stock');

  DateTime? startDate;
  DateTime? endDate;
  String searchQuery = '';
  String selectedTipe = 'Semua';
  String selectedJenis = 'Semua';
  List<String> tipeList = ['Semua'];

  List<Map<String, dynamic>> historiData = [];
  Map<String, dynamic> stockMap = {};

  @override
  void initState() {
    super.initState();
    fetchTipeList();
    _loadHistoriData();
  }

  Future<void> fetchTipeList() async {
    final stockSnapshot = await stockRef.get();
    final Set<String> tipeSet = {'Semua'};

    for (var doc in stockSnapshot.docs) {
      final tipe = doc.data()['tipe'];
      if (tipe != null) tipeSet.add(tipe);
    }

    setState(() {
      tipeList = tipeSet.toList();
    });
  }

  Future<void> _loadHistoriData() async {
    final stockSnapshot = await stockRef.get();
    stockMap = {for (var doc in stockSnapshot.docs) doc.id: doc.data()};

    final masukData = await masukRef.get();
    final keluarData = await keluarRef.get();

    List<Map<String, dynamic>> result = [];

    for (var doc in masukData.docs) {
      final data = doc.data();
      final barangId = data['barangId'];
      final stock = stockMap[barangId];

      if (stock != null) {
        result.add({
          'id': doc.id,
          'barangId': barangId,
          'type': 'masuk',
          'merk_mobil': stock['merk_mobil'] ?? '',
          'tipe': stock['tipe'] ?? '',
          'jumlah': data['jumlah'],
          'tanggal': data['tanggal'],
          'tanggal_pembelian': data['tanggal_pembelian'],
          'sisa': data['sisa'] ?? 0,
        });
      }
    }

    for (var doc in keluarData.docs) {
      final data = doc.data();
      final barangId = data['barangId'];
      final stock = stockMap[barangId];

      if (stock != null) {
        result.add({
          'id': doc.id,
          'barangId': barangId,
          'type': 'keluar',
          'merk_mobil': stock['merk_mobil'] ?? '',
          'tipe': stock['tipe'] ?? '',
          'jumlah': data['jumlah'],
          'tanggal': data['tanggal'],
          'sisa': data['sisa'] ?? 0,
          'pembeli': data['pembeli'] ?? '-',
        });
      }
    }

    result.sort((a, b) => b['tanggal'].compareTo(a['tanggal']));
    setState(() => historiData = result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Histori Transaksi')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Cari Merk Mobil / Tipe',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (val) => setState(() => searchQuery = val.toLowerCase()),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        decoration: const InputDecoration(
                          labelText: 'Filter Tipe',
                          border: OutlineInputBorder(),
                        ),
                        value: selectedTipe,
                        items: tipeList
                            .map((tipe) => DropdownMenuItem(value: tipe, child: Text(tipe)))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) setState(() => selectedTipe = value);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        decoration: const InputDecoration(
                          labelText: 'Jenis Transaksi',
                          border: OutlineInputBorder(),
                        ),
                        value: selectedJenis,
                        items: ['Semua', 'Masuk', 'Keluar']
                            .map((jenis) => DropdownMenuItem(value: jenis, child: Text(jenis)))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) setState(() => selectedJenis = value);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: DateTime.now(),
                            firstDate: DateTime(2023),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) setState(() => startDate = picked);
                        },
                        child: Text(startDate == null
                            ? 'Tanggal Mulai'
                            : DateFormat('dd MMM yyyy').format(startDate!)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: DateTime.now(),
                            firstDate: DateTime(2023),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) setState(() => endDate = picked);
                        },
                        child: Text(endDate == null
                            ? 'Tanggal Akhir'
                            : DateFormat('dd MMM yyyy').format(endDate!)),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() {
                        startDate = null;
                        endDate = null;
                      }),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadHistoriData,
              child: Builder(
                builder: (context) {
                  final filteredData = historiData.where((item) {
                    final merk = (item['merk_mobil'] ?? '').toString().toLowerCase();
                    final tipe = (item['tipe'] ?? '').toString();
                    final jenis = (item['type'] ?? '').toString();
                    final tanggal = (item['tanggal'] as Timestamp).toDate();

                    final matchSearch = merk.contains(searchQuery) || tipe.toLowerCase().contains(searchQuery);
                    final matchTipe = selectedTipe == 'Semua' || tipe == selectedTipe;
                    final matchJenis = selectedJenis == 'Semua' || jenis == selectedJenis.toLowerCase();
                    final matchDate = (startDate == null || tanggal.isAfter(startDate!.subtract(const Duration(days: 1)))) &&
                        (endDate == null || tanggal.isBefore(endDate!.add(const Duration(days: 1))));

                    return matchSearch && matchTipe && matchJenis && matchDate;
                  }).toList();

                  if (filteredData.isEmpty) {
                    return const Center(child: Text('Belum ada histori barang.'));
                  }

                  return ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: filteredData.length,
                    itemBuilder: (context, index) {
                      final item = filteredData[index];
                      final isKeluar = item['type'] == 'keluar';

                      final tanggalPembelian = item['tanggal_pembelian'] is Timestamp
                          ? (item['tanggal_pembelian'] as Timestamp).toDate()
                          : null;

                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: ListTile(
                          leading: Icon(
                            isKeluar ? Icons.arrow_upward : Icons.arrow_downward,
                            color: isKeluar ? Colors.red : Colors.green,
                          ),
                          title: Text('${item['merk_mobil']} - ${item['tipe']}'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Jumlah ${isKeluar ? 'Keluar' : 'Masuk'}: ${item['jumlah']}'),
                              if (!isKeluar)
                                Text('Tanggal Pembelian: ${tanggalPembelian != null ? DateFormat('dd MMM yyyy').format(tanggalPembelian) : '-'}'),
                              Text('${isKeluar ? 'Tanggal' : 'Tanggal Sampai'}: ${DateFormat('dd MMM yyyy').format((item['tanggal'] as Timestamp).toDate())}'),
                              Text('Sisa Stok: ${item['sisa']}'),
                              if (isKeluar)
                                Text('Pembeli: ${item['pembeli'] ?? '-'}'),
                            ],
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _hapusTransaksi(item),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _hapusTransaksi(Map<String, dynamic> item) async {
    try {
      final barangId = item['barangId'];
      final jumlah = item['jumlah'];
      final isMasuk = item['type'] == 'masuk';

      final stockDoc = stockRef.doc(barangId);
      final stockSnapshot = await stockDoc.get();

      if (!stockSnapshot.exists) return;

      final currentStock = stockSnapshot['stok'] ?? 0;
      final newStock = isMasuk ? (currentStock - jumlah) : (currentStock + jumlah);
      await stockDoc.update({'stok': newStock});

      final collection = isMasuk ? masukRef : keluarRef;
      await collection.doc(item['id']).delete();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transaksi berhasil dihapus dan stok diperbarui.')),
      );

      await _loadHistoriData();
    } catch (e) {
      print('❌ Error saat menghapus transaksi: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menghapus transaksi.')),
      );
    }
  }
}
