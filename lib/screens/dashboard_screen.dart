import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool expandManajemenPengguna = true;
  bool expandMenuUtama = true;

  int totalMasuk = 0;
  int totalKeluar = 0;
  int transaksiHariIni = 0;
  int totalStok = 0;
  int totalJenisBarang = 0;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchDashboardData();
  }

  Future<void> fetchDashboardData() async {
    try {
      final now = DateTime.now();
      final todayStart = DateTime(now.year, now.month, now.day);
      final startOfMonth = DateTime(now.year, now.month, 1);

      final barangMasuk = await FirebaseFirestore.instance
          .collection('barang_masuk')
          .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth))
          .get();

      final barangKeluar = await FirebaseFirestore.instance
          .collection('barang_keluar')
          .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth))
          .get();

      final transaksiTodayMasuk = await FirebaseFirestore.instance
          .collection('barang_masuk')
          .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart))
          .get();

      final transaksiTodayKeluar = await FirebaseFirestore.instance
          .collection('barang_keluar')
          .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart))
          .get();

      final stokSnapshot = await FirebaseFirestore.instance.collection('stock').get();

      int masuk = 0;
      int keluar = 0;
      int stok = 0;

      for (var doc in barangMasuk.docs) {
        masuk += int.tryParse(doc['jumlah'].toString()) ?? 0;
      }
      for (var doc in barangKeluar.docs) {
        keluar += int.tryParse(doc['jumlah'].toString()) ?? 0;
      }
      for (var doc in stokSnapshot.docs) {
        stok += int.tryParse(doc['stok'].toString()) ?? 0;
      }

      setState(() {
        totalMasuk = masuk;
        totalKeluar = keluar;
        transaksiHariIni = transaksiTodayMasuk.docs.length + transaksiTodayKeluar.docs.length;
        totalStok = stok;
        totalJenisBarang = stokSnapshot.docs.length;
        isLoading = false;
      });
    } catch (e) {
      print("❌ Error ambil data dashboard: $e");
      setState(() => isLoading = false);
    }
  }

  Widget buildInfoCard(String title, int value, IconData icon, Color color) {
    return Card(
      elevation: 4,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: color, width: 6)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 36, color: color),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(value.toString(), style: const TextStyle(fontSize: 20)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        title: const Text('Dashboard'),
        leading: IconButton(
          icon: const Icon(Icons.menu),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => Navigator.pushReplacementNamed(context, '/login'),
          ),
        ],
      ),
      drawer: buildDrawer(context),
      body: RefreshIndicator(
        onRefresh: fetchDashboardData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Ringkasan Aktivitas Gudang',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              buildInfoCard('📦 Barang Masuk Bulan Ini', totalMasuk, Icons.arrow_downward, Colors.green),
              buildInfoCard('📤 Barang Keluar Bulan Ini', totalKeluar, Icons.arrow_upward, Colors.red),
              buildInfoCard('🧾 Transaksi Hari Ini', transaksiHariIni, Icons.receipt_long, Colors.blue),
              buildInfoCard('📊 Total Stok Saat Ini', totalStok, Icons.inventory, Colors.orange),
              buildInfoCard('🧮 Total Jenis Barang', totalJenisBarang, Icons.category, Colors.teal),
            ],
          ),
        ),
      ),
    );
  }

  Drawer buildDrawer(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            height: 100,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF5F4896), Color(0xFF564187)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const DrawerHeader(
              margin: EdgeInsets.zero,
              padding: EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Menu',
                  style: TextStyle(color: Colors.white, fontSize: 24),
                ),
              ),
            ),
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              initiallyExpanded: expandMenuUtama,
              leading: const Icon(Icons.menu),
              title: const Text('Menu Utama'),
              childrenPadding: const EdgeInsets.only(left: 24),
              children: [
                ListTile(
                  leading: const Icon(Icons.inventory),
                  title: const Text('Stok Barang'),
                  onTap: () => Navigator.pushNamed(context, '/stock'),
                ),
                ListTile(
                  leading: const Icon(Icons.arrow_downward),
                  title: const Text('Barang Masuk'),
                  onTap: () => Navigator.pushNamed(context, '/barangmasuk'),
                ),
                ListTile(
                  leading: const Icon(Icons.arrow_upward),
                  title: const Text('Barang Keluar'),
                  onTap: () => Navigator.pushNamed(context, '/barangkeluar'),
                ),
                ListTile(
                  leading: const Icon(Icons.history),
                  title: const Text('Histori Transaksi'),
                  onTap: () => Navigator.pushNamed(context, '/histori'),
                ),
              ],
            ),
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              initiallyExpanded: expandMenuUtama,
              leading: const Icon(Icons.print),
              title: const Text('Cetak Laporan'),
              childrenPadding: const EdgeInsets.only(left: 24),
              children: [
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf),
                  title: const Text('Laporan PDF'),
                  onTap: () => Navigator.pushNamed(context, '/laporan'),
                ),
                ListTile(
                  leading: const Icon(Icons.download),
                  title: const Text('Laporan Excel'),
                  onTap: () => Navigator.pushNamed(context, '/laporanexcel'),
                ),
              ],
            ),
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              initiallyExpanded: expandManajemenPengguna,
              leading: const Icon(Icons.people),
              title: const Text('Manajemen Pengguna'),
              childrenPadding: const EdgeInsets.only(left: 24),
              children: [
                ListTile(
                  leading: const Icon(Icons.person_add),
                  title: const Text('Registrasi Pengguna Baru'),
                  onTap: () => Navigator.pushNamed(context, '/register'),
                ),
                ListTile(
                  leading: const Icon(Icons.list),
                  title: const Text('Daftar Pengguna'),
                  onTap: () => Navigator.pushNamed(context, '/userlist'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
