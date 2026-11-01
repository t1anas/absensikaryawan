import 'package:firebase_auth/firebase_auth.dart';

class LayananSesi {
  static String? get uidSaya => FirebaseAuth.instance.currentUser?.uid;

  static Future<void> keluar() => FirebaseAuth.instance.signOut();
}