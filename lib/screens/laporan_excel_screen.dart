import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path/path.dart' as p;

class LaporanExcelScreen extends StatefulWidget {
  const LaporanExcelScreen({super.key});

  @override
  State<LaporanExcelScreen> createState() => _LaporanExcelScreenState();
}

class _LaporanExcelScreenState extends State<LaporanExcelScreen> {
  DateTime? startDate;
  DateTime? endDate;
  List<Map<String, dynamic>> data = [];
  bool isAscending = true;
  String searchQuery = '';
  String selectedTipe = 'Semua';
  String _selectedJenisFilter = 'Semua';
  int? sortColumnIndex;

  List<String> tipeOptions = ['Semua'];

  @override
  void initState() {
    super.initState();
    fetchTipeOptionsFromFirebase();
    fetchHistoriData();
  }

  Future<void> fetchTipeOptionsFromFirebase() async {
    final snapshot = await FirebaseFirestore.instance.collection('stock').get();
    final tipeSet = <String>{};

    for (var doc in snapshot.docs) {
      final data = doc.data();
      if (data.containsKey('tipe')) {
        tipeSet.add(data['tipe']);
      }
    }

    setState(() {
      tipeOptions = ['Semua', ...tipeSet.toList()..sort()];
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
      final hargaTotal = hargaSatuan * jumlah;

      final hargaFormatted = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(hargaTotal);

      result.add({
        'nama': (item['merk_mobil'] != null && item['merk_mobil'] != '-')
            ? item['merk_mobil']
            : (item['nama'] ?? '-'),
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

      final hargaModal = item['harga'] ?? 0;
      final jumlah = item['jumlah'] ?? 0;
      final totalModal = hargaModal * jumlah;

      final totalJual = item['total_harga_jual'] ?? 0;
      final profit = totalJual - totalModal;

      print('DEBUG => modal: $hargaModal x $jumlah = $totalModal, jual: $totalJual, profit: $profit');

      final hargaFormatted = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(totalModal);

      final hargaJualFormatted = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(totalJual);

      final profitFormatted = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(profit);

      result.add({
        'nama': (item['merk_mobil'] != null && item['merk_mobil'] != '-')
            ? item['merk_mobil']
            : (item['nama'] ?? '-'),
        'tipe': item['tipe'] ?? '-',
        'jumlah': jumlah,
        'harga_formatted': hargaFormatted,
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
    var filtered = data.where((item) {
      final searchLower = searchQuery.toLowerCase();
      final cocokCari = item.entries.any((entry) => entry.value.toString().toLowerCase().contains(searchLower));
      final cocokTipe = selectedTipe == 'Semua' || item['tipe'] == selectedTipe;
      final cocokJenis = _selectedJenisFilter == 'Semua' || item['type'] == _selectedJenisFilter;
      return cocokCari && cocokTipe && cocokJenis;
    }).toList();

    filtered.sort((a, b) {
      final aDate = a['tanggal'] as DateTime;
      final bDate = b['tanggal'] as DateTime;
      return isAscending ? aDate.compareTo(bDate) : bDate.compareTo(aDate);
    });

    return filtered;
  }

  Future<void> generateExcel(BuildContext context) async {
    if (Platform.isAndroid) {
      if (!await Permission.manageExternalStorage.isGranted) {
        final status = await Permission.manageExternalStorage.request();
        if (!status.isGranted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Izin penyimpanan ditolak')),
          );
          return;
        }
      }
    }

    final excel = Excel.createExcel();
    final Sheet sheet = excel['Sheet1'];
    final formatter = DateFormat('dd MMM yyyy');

    int rowIndex = 0;

    sheet.cell(CellIndex.indexByString("A${rowIndex + 1}")).value = TextCellValue('Laporan Transaksi Barang - Sentosa Storage');
    rowIndex++;

    sheet.cell(CellIndex.indexByString("A${rowIndex + 1}")).value =
        TextCellValue('Periode: ${startDate != null ? formatter.format(startDate!) : '-'} s/d ${endDate != null ? formatter.format(endDate!) : '-'}');
    rowIndex++;

    rowIndex++;

    final headers = ['No', 'Merk Mobil', 'Tipe', 'Jumlah', 'Harga Modal', 'Harga Jual', 'Tanggal', 'Jenis', 'Pembeli', 'Profit'];

    for (int i = 0; i < headers.length; i++) {
      final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: rowIndex));
      cell.value = TextCellValue(headers[i]);
    }
    rowIndex++;

    final cellStyle = CellStyle(
      bold: false,
      fontSize: 10,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
      textWrapping: TextWrapping.WrapText,
    );

    for (int i = 0; i < filteredData.length; i++) {
      final item = filteredData[i];
      final rowValues = [
        (i + 1).toString(),
        item['nama'],
        item['tipe'],
        item['jumlah'].toString(),
        item['harga_formatted'].toString(),
        item['harga_jual'].toString(),
        formatter.format(item['tanggal']),
        item['type'],
        item['pembeli'] ?? '-',
        item['profit'].toString(),
      ];


      for (int j = 0; j < rowValues.length; j++) {
        final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: j, rowIndex: rowIndex));
        cell.value = TextCellValue(rowValues[j]);
        cell.cellStyle = cellStyle;
      }
      rowIndex++;
    }

    final bytes = excel.encode();
    final downloadDir = Directory('/storage/emulated/0/Download');
    String filePath = await getUniqueFileName(downloadDir.path, 'laporan_sentosa_storage.xlsx');
    final file = File(filePath);
    await file.writeAsBytes(bytes!);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Laporan berhasil disimpan di:\n$filePath')),
    );
  }


  Future<String> getUniqueFileName(String dirPath, String fileName) async {
    String filePath = '$dirPath/$fileName';
    int counter = 1;

    while (await File(filePath).exists()) {
      String fileExtension = fileName.split('.').last;
      String baseFileName = fileName.replaceAll('.$fileExtension', '');
      filePath = '$dirPath/${baseFileName}_$counter.$fileExtension';
      counter++;
    }

    return filePath;
  }

  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat('dd MMM yyyy');

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan Excel')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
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
                        items: tipeOptions.map((tipe) => DropdownMenuItem(value: tipe, child: Text(tipe))).toList(),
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
                        value: _selectedJenisFilter,
                        items: ['Semua', 'Masuk', 'Keluar'].map((jenis) => DropdownMenuItem(value: jenis, child: Text(jenis))).toList(),
                        onChanged: (value) {
                          if (value != null) setState(() => _selectedJenisFilter = value);
                        },
                      ),
                    ),
                  ],
                )
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              children: [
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
                          if (picked != null) {
                            setState(() => endDate = picked);
                            await fetchHistoriData();
                          }
                        },
                        child: Text(endDate == null ? 'Tanggal Akhir' : formatter.format(endDate!)),
                      ),
                    ),
                    IconButton(
                      onPressed: () async {
                        setState(() {
                          startDate = null;
                          endDate = null;
                        });
                        await fetchHistoriData();
                      },
                      icon: const Icon(Icons.clear),
                    )
                  ],
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  icon: const Icon(Icons.file_download),
                  label: const Text('Download Laporan Excel'),
                  onPressed: () => generateExcel(context),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.all(8.0),
            child: Text('Preview Laporan Excel Sentosa Storage', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
          const Divider(),
          const SizedBox(height: 0.1),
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
                    const DataColumn(label: Text('Harga Modal')),
                    const DataColumn(label: Text('Harga Jual')),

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
                          DataCell(Text(item['nama'] ?? '')),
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
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
