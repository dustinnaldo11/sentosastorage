import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class LaporanScreen extends StatefulWidget {
  const LaporanScreen({super.key});

  @override
  State<LaporanScreen> createState() => _LaporanScreenState();
}

class _LaporanScreenState extends State<LaporanScreen> {
  DateTime? startDate;
  DateTime? endDate;
  String searchQuery = '';
  String selectedTipe = 'Semua';
  String selectedJenis = 'Semua';
  bool isAscending = true;
  int? sortColumnIndex;

  List<Map<String, dynamic>> data = [];
  List<String> tipeList = ['Semua'];

  pw.MemoryImage? logoImage;
  pw.MemoryImage? logoImage1;

  @override
  void initState() {
    super.initState();
    fetchHistoriData();
    fetchTipeList();
    loadImages();
  }

  Future<void> loadImages() async {
    final bytes1 = await rootBundle.load('assets/logosj.png');
    final bytes2 = await rootBundle.load('assets/logo.png');

    setState(() {
      logoImage = pw.MemoryImage(bytes1.buffer.asUint8List());
      logoImage1 = pw.MemoryImage(bytes2.buffer.asUint8List());
    });
  }

  Future<void> fetchTipeList() async {
    final masuk = await FirebaseFirestore.instance.collection('barang_masuk').get();
    final keluar = await FirebaseFirestore.instance.collection('barang_keluar').get();

    final Set<String> tipeSet = {'Semua'};

    for (var doc in masuk.docs) {
      final tipe = doc.data()['tipe'];
      if (tipe != null) tipeSet.add(tipe);
    }

    for (var doc in keluar.docs) {
      final tipe = doc.data()['tipe'];
      if (tipe != null) tipeSet.add(tipe);
    }

    setState(() {
      tipeList = tipeSet.toList();
    });
  }

  Future<void> fetchHistoriData() async {
    final stockSnapshot = await FirebaseFirestore.instance.collection('stock').get();
    final stockMap = <String, dynamic>{};

    for (var doc in stockSnapshot.docs) {
      stockMap[doc.id] = doc.data();
    }

    final masuk = await FirebaseFirestore.instance.collection('barang_masuk').get();
    final keluar = await FirebaseFirestore.instance.collection('barang_keluar').get();

    final List<Map<String, dynamic>> result = [];

    for (var doc in masuk.docs) {
      final item = doc.data();
      final barangId = item['barangId'];
      final stockData = stockMap[barangId];

      final hargaSatuan = stockData?['harga'] ?? 0;
      final jumlah = item['jumlah'] ?? 0;
      final totalHargaJual = item['total_harga_jual'] ?? 0;
      final hargaModalPerUnit = stockData?['harga'] ?? 0; // AMBIL DARI STOCK
      final profit = item['profit'] ?? 0;

      final hargaModalTotal = hargaModalPerUnit * jumlah;
      final hargaFormatted = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(hargaModalTotal);


      final hargaJualFormatted = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(totalHargaJual);

      final profitFormatted = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(profit);


      result.add({
        'merk_mobil': stockData?['merk_mobil'] ?? '-',
        'tipe': item['tipe'],
        'jumlah': jumlah,
        'harga_formatted': hargaFormatted,
        'harga_jual': '-',
        'pembeli': '-',
        'tanggal': (item['tanggal'] as Timestamp).toDate(),
        'type': 'Masuk',
        'profit': '-',
      });
    }

    for (var doc in keluar.docs) {
      final item = doc.data();
      final barangId = item['barangId'];
      final stockData = stockMap[barangId];
      final hargaModalPerUnit = stockData?['harga'] ?? 0;
      final jumlah = item['jumlah'] ?? 0;
      final hargaModalTotal = hargaModalPerUnit * jumlah;

      final hargaFormatted = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(hargaModalTotal);

      final totalHargaJual = item['total_harga_jual'] ?? 0;
      final profit = item['profit'] ?? 0;

      final hargaJualFormatted = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(totalHargaJual);

      final profitFormatted = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(profit);

      result.add({
        'merk_mobil': stockData?['merk_mobil'] ?? '-',
        'tipe': item['tipe'],
        'jumlah': jumlah,
        'harga_formatted': hargaFormatted, // ✅ Harga modal langsung
        'harga_jual': hargaJualFormatted,
        'pembeli': item['pembeli'] ?? '-',
        'tanggal': (item['tanggal'] as Timestamp).toDate(),
        'type': 'Keluar',
        'profit': profitFormatted,
      });
    }




    result.sort((a, b) => b['tanggal'].compareTo(a['tanggal']));

    final filtered = result.where((item) {
      final date = item['tanggal'] as DateTime;
      return (startDate == null || date.isAfter(startDate!.subtract(const Duration(days: 1)))) &&
          (endDate == null || date.isBefore(endDate!.add(const Duration(days: 1))));
    }).toList();

    setState(() => data = filtered);
  }

  List<Map<String, dynamic>> get filteredData {
    List<Map<String, dynamic>> list = data.where((item) {
      final query = searchQuery.toLowerCase();
      final cocokSearch = item.entries.any((e) => e.value.toString().toLowerCase().contains(query));
      final cocokTipe = selectedTipe == 'Semua' || item['tipe'] == selectedTipe;
      final cocokJenis = selectedJenis == 'Semua' || item['type'] == selectedJenis;
      return cocokSearch && cocokTipe && cocokJenis;
    }).toList();

    list.sort((a, b) {
      final comparison = a['tanggal'].compareTo(b['tanggal']);
      return isAscending ? comparison : -comparison;
    });

    return list;
  }

  Future<Uint8List> generatePdf(List<Map<String, dynamic>> data) async {
    final pdf = pw.Document();
    final dateFormat = DateFormat('dd MMM yyyy');
    final todayDate = dateFormat.format(DateTime.now());
    final periode = 'Periode: ${startDate != null ? dateFormat.format(startDate!) : '-'}'
        ' s/d ${endDate != null ? dateFormat.format(endDate!) : '-'}';

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(margin: const pw.EdgeInsets.all(24)),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(height: 4),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Container(width: 60, height: 60, child: logoImage != null ? pw.Image(logoImage!) : pw.SizedBox()),
                pw.Column(
                  children: [
                    pw.Text('Sentosa Jaya Motor', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Jl. Sentosa No.12, Sungai Pinang Dalam, Kec. Sungai Pinang', style: pw.TextStyle(fontSize: 12)),
                    pw.Text('Telp: 0813-4620-0168', style: pw.TextStyle(fontSize: 12)),
                  ],
                ),
                pw.Container(width: 75, height: 75, child: logoImage1 != null ? pw.Image(logoImage1!) : pw.SizedBox()),
              ],
            ),
            pw.Divider(thickness: 2),
            pw.Center(child: pw.Text('LAPORAN TRANSAKSI BARANG', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold))),
            pw.Center(child: pw.Text(periode, style: pw.TextStyle(fontSize: 12))),
            pw.Text('Tanggal Cetak: $todayDate', style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 10),
          ],
        ),
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Halaman ${context.pageNumber} dari ${context.pagesCount}', style: const pw.TextStyle(fontSize: 10)),
        ),
        build: (context) => [
          pw.Table.fromTextArray(
            headers: ['No', 'Merk Mobil', 'Tipe', 'Jumlah', 'Tanggal', 'Jenis', 'Harga Modal', 'Harga Jual', 'Pembeli', 'Profit'],
            data: List.generate(data.length, (index) {
              final item = data[index];
              return [
                (index + 1).toString(),
                item['merk_mobil'] ?? '-',
                item['tipe'] ?? '-',
                item['jumlah']?.toString() ?? '-',
                dateFormat.format(item['tanggal']),
                item['type'] ?? '-',
                item['harga_formatted'] ?? '-',
                item['harga_jual'] ?? '-',
                item['pembeli'] ?? '-',
                item['profit'] ?? '-',
              ];
            }),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            cellAlignment: pw.Alignment.centerLeft,
            headerDecoration: pw.BoxDecoration(color: PdfColors.grey300),
            border: pw.TableBorder.all(width: 0.5),
          ),
          pw.SizedBox(height: 40),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Container(
                width: 110,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text('Mengetahui,', style: const pw.TextStyle(fontSize: 12)),
                    pw.Text('Kepala Bengkel', style: const pw.TextStyle(fontSize: 12)),
                    pw.SizedBox(height: 50),
                    pw.Text('Timotius Frans Lie', style: const pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return pdf.save();
  }





  @override
    Widget build(BuildContext context) {
      final formatter = DateFormat('dd MMM yyyy');

      return Scaffold(
        appBar: AppBar(title: const Text('Laporan PDF')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Cari data...',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                onChanged: (value) {
                  setState(() => searchQuery = value);
                },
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
                        if (picked != null) {
                          setState(() => startDate = picked);
                          await fetchHistoriData();
                        }
                      },
                      child: Text(startDate == null ? 'Tanggal Mulai' : formatter.format(startDate!)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime(2023),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setState(() => endDate = picked);
                          await fetchHistoriData();
                        }
                      },
                      child: Text(endDate == null ? 'Tanggal Akhir' : formatter.format(endDate!)),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () async {
                      setState(() {
                        startDate = null;
                        endDate = null;
                      });
                      await fetchHistoriData();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Preview & Cetak PDF'),
                onPressed: () async {
                  final pdfFile = await generatePdf(filteredData);
                  await Printing.layoutPdf(onLayout: (_) => pdfFile);
                },
              ),
              const Divider(),
              const Text(
                'Preview Laporan PDF Sentosa Storage',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              Expanded(
                child: filteredData.isEmpty
                    ? const Center(child: Text('Tidak ada data untuk ditampilkan.'))
                    : SingleChildScrollView(
                  scrollDirection: Axis.vertical,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      sortAscending: isAscending,
                      sortColumnIndex: sortColumnIndex,
                      dataRowMinHeight: 30,
                      dataRowMaxHeight: 35,
                      columnSpacing: 20,
                      horizontalMargin: 4,
                      columns: [
                        const DataColumn(label: Text('No.')),
                        const DataColumn(label: Text('Merk Mobil')),
                        const DataColumn(label: Text('Tipe')),
                        const DataColumn(label: Text('Jumlah')),
                        DataColumn(
                          label: const Text('Harga Modal'),
                        ),
                        DataColumn(
                          label: const Text('Harga jual'),
                        ),
                        DataColumn(
                          label: const Text('Tanggal'),
                          onSort: (columnIndex, ascending) {
                            setState(() {
                              sortColumnIndex = columnIndex;
                              isAscending = ascending;
                            });
                          },
                        ),
                        const DataColumn(label: Text('Jenis')),
                        const DataColumn(label: Text('Pembeli')),
                        const DataColumn(label: Text('Profit')),

                      ],
                      rows: List<DataRow>.generate(
                          filteredData.length,
                              (index) {
                            final item = filteredData[index];
                            return DataRow(
                              cells: [
                                DataCell(Text('${index + 1}')),
                                DataCell(Text(item['merk_mobil'] ?? '')),
                                DataCell(Text(item['tipe'] ?? '')),
                                DataCell(Text('${item['jumlah'] ?? 0}')),
                                DataCell(Text(item['harga_formatted'] ?? '-')),
                                DataCell(Text(item['harga_jual'] ?? '-')),
                                DataCell(Text(DateFormat('dd MMM yyyy').format(item['tanggal']))),
                                DataCell(Text(item['type'] ?? '-')),
                                DataCell(Text(item['pembeli'] ?? '-')),
                                DataCell(Text(item['profit'] ?? '-')),

                              ],
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }
