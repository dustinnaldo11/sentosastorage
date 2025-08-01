import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';

import 'edit_stock_screen.dart';
import 'detail_barang_screen.dart';

class StockListScreen extends StatefulWidget {
  const StockListScreen({super.key});

  @override
  State<StockListScreen> createState() => _StockListScreenState();
}

class _StockListScreenState extends State<StockListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  String formatRupiah(num number) {
    final formatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0);
    return formatter.format(number);
  }

  Future<void> deleteImageFromCloudinary(String publicId) async {
    const String cloudName = 'di9sqd3wu';
    const String apiKey = '324345452789456';
    const String apiSecret = 'de1BbHvWxl9AcRuenbKwGBWUZSc';

    final auth = 'Basic ${base64Encode(utf8.encode('$apiKey:$apiSecret'))}';

    try {
      await Dio().delete(
        'https://api.cloudinary.com/v1_1/$cloudName/resources/image/upload',
        queryParameters: {
          'public_ids[]': publicId,
        },
        options: Options(headers: {'Authorization': auth}),
      );
    } catch (e) {
      debugPrint('❌ Gagal menghapus gambar dari Cloudinary: $e');
    }
  }

  Future<void> deleteRelatedData(String merkMobil) async {
    final firestore = FirebaseFirestore.instance;

    try {
      final collections = ['barang_masuk', 'barang_keluar', 'history'];
      for (final collectionName in collections) {
        final snapshot = await firestore
            .collection(collectionName)
            .where('merk_mobil', isEqualTo: merkMobil)
            .get();

        for (final doc in snapshot.docs) {
          await doc.reference.delete();
        }
      }
    } catch (e) {
      debugPrint('❌ Gagal menghapus data terkait: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final stockRef = FirebaseFirestore.instance.collection('stock');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Stok Barang'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {
                  _searchQuery = value.toLowerCase();
                });
              },
              decoration: InputDecoration(
                hintText: 'Cari merk mobil...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: stockRef.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Center(child: Text('Terjadi kesalahan'));
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final allStocks = snapshot.data!.docs;
                final filteredStocks = _searchQuery.isEmpty
                    ? allStocks
                    : allStocks.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final nama = (data['merk_mobil'] ?? '').toString().toLowerCase();
                  return nama.contains(_searchQuery);
                }).toList();

                if (filteredStocks.isEmpty) {
                  return const Center(child: Text('Tidak ada data yang sesuai'));
                }

                return ListView.builder(
                  itemCount: filteredStocks.length,
                  itemBuilder: (context, index) {
                    final stock = filteredStocks[index];
                    final data = stock.data() as Map<String, dynamic>;
                    final imageUrl = data['gambar'];
                    final publicId = data['gambar_id'];
                    final hargaString = data['harga'].toString().replaceAll('.', '');
                    final harga = int.tryParse(hargaString) ?? 0;

                    return GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DetailBarangScreen(
                              data: data,
                              docId: stock.id, // ✅ Agar harga_history tampil
                            ),
                          ),
                        );
                      },
                      child: Card(
                        margin: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                        elevation: 4,
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (imageUrl != null)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    imageUrl,
                                    height: 80,
                                    width: 80,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              else
                                Container(
                                  height: 80,
                                  width: 80,
                                  color: Colors.grey[300],
                                  child: const Icon(Icons.image_not_supported),
                                ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      data['merk_mobil'] ?? 'Tanpa Merk',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                    ),
                                    const SizedBox(height: 4),
                                    Text('Tipe   : ${data['tipe'] ?? ''}'),
                                    Text('Satuan : ${data['satuan'] ?? ''}'),
                                    Text('Harga  : ${formatRupiah(harga)}'),
                                    Text('Stok   : ${data['stok'] ?? 0}'),
                                  ],
                                ),
                              ),
                              Column(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit, color: Colors.blue),
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => EditStockScreen(
                                            docId: stock.id,
                                            item: data,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () async {
                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Hapus Barang'),
                                          content: const Text(
                                              'Yakin ingin menghapus barang ini? Semua data transaksi terkait juga akan dihapus.'),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(ctx, false),
                                              child: const Text('Batal'),
                                            ),
                                            TextButton(
                                              onPressed: () => Navigator.pop(ctx, true),
                                              child: const Text('Hapus'),
                                            ),
                                          ],
                                        ),
                                      );

                                      if (confirm == true) {
                                        try {
                                          if (publicId != null && publicId.toString().isNotEmpty) {
                                            await deleteImageFromCloudinary(publicId);
                                          }

                                          final merkMobil = data['merk_mobil'] ?? '';
                                          await deleteRelatedData(merkMobil);
                                          await stock.reference.delete();

                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text('Barang dan semua data transaksi berhasil dihapus'),
                                              ),
                                            );
                                          }
                                        } catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('Gagal menghapus barang: $e')),
                                            );
                                          }
                                        }
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.pushNamed(context, '/addstock'),
        child: const Icon(Icons.add),
      ),
    );
  }
}
