import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class DetailBarangScreen extends StatelessWidget {
  final Map<String, dynamic> data;
  final String docId;

  const DetailBarangScreen({super.key, required this.data, required this.docId});

  Future<List<Map<String, dynamic>>> fetchHargaHistory() async {
    print('📄 DOC ID dipakai: $docId');

    final snapshot = await FirebaseFirestore.instance
        .collection('harga_history')
        .orderBy('tanggal', descending: true)
        .get();

    final filtered = snapshot.docs.where((doc) {
      final data = doc.data();
      final barangId = data['barangId'] ?? data['barang_id'];
      if (barangId is String) {
        return barangId == docId;
      } else if (barangId is DocumentReference) {
        return barangId.id == docId;
      }
      return false;
    }).map((doc) {
      print('✅ Ditemukan data: ${doc.data()}');
      return doc.data() as Map<String, dynamic>;
    }).toList();

    return filtered;
  }


  @override
  Widget build(BuildContext context) {
    final imageUrl = data['gambar'];
    final hargaModal = data['harga_formatted'] ?? '-';
    final hargaJual = data['harga_jual'] ?? 0;
    final hargaJualFormatted = NumberFormat.decimalPattern('id_ID').format(hargaJual);

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Barang')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (imageUrl != null)
              GestureDetector(
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (BuildContext context) {
                      return Dialog(
                        child: Image.network(imageUrl, fit: BoxFit.contain),
                      );
                    },
                  );
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      Image.network(
                        imageUrl,
                        width: double.infinity,
                        height: 250,
                        fit: BoxFit.cover,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white70,
                            borderRadius: BorderRadius.circular(50),
                            border: Border.all(color: Colors.black, width: 2),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(6.0),
                            child: Icon(Icons.zoom_in, size: 30, color: Colors.black),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Container(
                height: 250,
                color: Colors.grey[300],
                child: const Icon(Icons.image_not_supported, size: 100),
              ),
            const SizedBox(height: 20),

            // Card informasi detail barang
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    buildDetailRow('Merk Mobil', data['merk_mobil']),
                    buildDetailRow('Tipe Barang', data['tipe']),
                    buildDetailRow('Satuan', data['satuan']),
                    buildDetailRow('Harga Modal', 'Rp $hargaModal'),
                    buildDetailRow('Harga Jual', 'Rp $hargaJualFormatted'),
                    buildDetailRow('Stok', data['stok']?.toString()),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),
            const Text('Riwayat Perubahan Harga',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),

            // Menampilkan harga_history
            FutureBuilder<List<Map<String, dynamic>>>(
              future: fetchHargaHistory(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final history = snapshot.data ?? [];
                if (history.isEmpty) {
                  return const Text('Belum ada riwayat perubahan harga.');
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: history.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = history[index];
                    final hargaLama = NumberFormat.decimalPattern('id_ID').format(item['harga_lama']);
                    final hargaBaru = NumberFormat.decimalPattern('id_ID').format(item['harga_baru']);
                    final tanggal = (item['tanggal'] as Timestamp).toDate();
                    final tanggalStr = DateFormat('dd MMM yyyy, HH:mm').format(tanggal);

                    return ListTile(
                      leading: const Icon(Icons.history),
                      title: Text('Rp $hargaLama → Rp $hargaBaru'),
                      subtitle: Text('Tanggal: $tanggalStr'),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget buildDetailRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          Expanded(
            flex: 5,
            child: Text(
              value ?? '-',
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}
