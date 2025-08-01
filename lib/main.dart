import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

// Screens
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/register_screen.dart';
import 'screens/user_list_screen.dart';
import 'screens/stock_list_screen.dart';
import 'screens/add_stock_screen.dart';
import 'screens/BarangKeluarScreen.dart';
import 'screens/BarangMasukScreen.dart';
import 'screens/Histori_Barang_Screen.dart';
import 'screens/laporan_screen.dart';
import 'screens/laporan_excel_screen.dart';
import 'screens/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const SentosaStorageApp());
}

class SentosaStorageApp extends StatelessWidget {
  const SentosaStorageApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sentosa Storage',
      theme: ThemeData(
        primarySwatch: Colors.blueGrey,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),

      initialRoute: '/splash',
      routes: {
        '/splash': (context) => const SplashScreen(),
        '/login': (context) => const LoginScreen(),
        '/dashboard': (context) => const DashboardScreen(),
        '/register': (context) => const RegisterScreen(),
        '/userlist': (context) => const UserListScreen(),
        '/stock': (context) => const StockListScreen(),
        '/addstock': (context) => const AddStockScreen(),
        '/barangmasuk': (context) => const BarangMasukScreen(),
        '/barangkeluar': (context) => const BarangKeluarScreen(),
        '/histori': (context) => const HistoriBarangScreen(),
        '/laporan': (context) => const LaporanScreen(),
        '/laporanexcel': (context) => const LaporanExcelScreen(),
      },
      onUnknownRoute: (settings) => MaterialPageRoute(
        builder: (_) => const Scaffold(
          body: Center(child: Text('Halaman tidak ditemukan')),
        ),
      ),
    );
  }

}
