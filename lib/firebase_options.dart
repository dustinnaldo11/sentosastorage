
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
///
/// Example:
/// ```dart
/// import 'firebase_options.dart';
/// // ...
/// await Firebase.initializeApp(
///   options: DefaultFirebaseOptions.currentPlatform,
/// );
/// ```
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyC7jw9Igt1oxDaauVc894dqAMT3uZpfrus',
    appId: '1:294148236042:web:1dec978f5dc5599311d0f3',
    messagingSenderId: '294148236042',
    projectId: 'sentosa-storage',
    authDomain: 'sentosa-storage.firebaseapp.com',
    storageBucket: 'sentosa-storage.firebasestorage.app',
    measurementId: 'G-GSCSN6L29D',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyB0pSQ7yK8VNYXGzLZa4-m-couuOiimlhQ',
    appId: '1:294148236042:android:f04a7781775efda411d0f3',
    messagingSenderId: '294148236042',
    projectId: 'sentosa-storage',
    storageBucket: 'sentosa-storage.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyA1rFIBHQytenaVUOWdAN31SvZ_IDCcTPI',
    appId: '1:294148236042:ios:5a0bf659f9cb684311d0f3',
    messagingSenderId: '294148236042',
    projectId: 'sentosa-storage',
    storageBucket: 'sentosa-storage.firebasestorage.app',
    iosBundleId: 'com.example.sentosaStoragea',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyA1rFIBHQytenaVUOWdAN31SvZ_IDCcTPI',
    appId: '1:294148236042:ios:5a0bf659f9cb684311d0f3',
    messagingSenderId: '294148236042',
    projectId: 'sentosa-storage',
    storageBucket: 'sentosa-storage.firebasestorage.app',
    iosBundleId: 'com.example.sentosaStoragea',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyC7jw9Igt1oxDaauVc894dqAMT3uZpfrus',
    appId: '1:294148236042:web:7079407f895c57d511d0f3',
    messagingSenderId: '294148236042',
    projectId: 'sentosa-storage',
    authDomain: 'sentosa-storage.firebaseapp.com',
    storageBucket: 'sentosa-storage.firebasestorage.app',
    measurementId: 'G-49SZKMFT8K',
  );
}
