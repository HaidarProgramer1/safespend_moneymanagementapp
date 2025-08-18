// File: lib/utils/user_helper.dart
// Buat file baru ini di folder utils

import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserHelper {
  // Method ini akan selalu mengembalikan primary UID untuk database access
  static Future<String> getEffectiveUserUid() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final primaryUserUid = prefs.getString('primary_user_uid');
      
      // Jika ada primary UID yang disimpan, gunakan itu (untuk akun sekunder)
      if (primaryUserUid != null && primaryUserUid.isNotEmpty) {
        return primaryUserUid;
      }
      
      // Jika tidak ada, gunakan current user UID (untuk akun primer)
      final currentUser = FirebaseAuth.instance.currentUser;
      return currentUser?.uid ?? '';
    } catch (e) {
      print('Error getting effective user UID: $e');
      final currentUser = FirebaseAuth.instance.currentUser;
      return currentUser?.uid ?? '';
    }
  }

  // Method untuk mendapatkan current user UID (yang sebenarnya login)
  static String getCurrentUserUid() {
    final currentUser = FirebaseAuth.instance.currentUser;
    return currentUser?.uid ?? '';
  }

  // Method untuk mengecek apakah user saat ini adalah akun primer
  static Future<bool> isPrimaryAccount() async {
    try {
      final effectiveUid = await getEffectiveUserUid();
      final currentUid = getCurrentUserUid();
      return effectiveUid == currentUid;
    } catch (e) {
      return true; // Default as primary if error
    }
  }

  // Method untuk clear user data saat logout
  static Future<void> clearUserData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('current_user_uid');
      await prefs.remove('primary_user_uid');
    } catch (e) {
      print('Error clearing user data: $e');
    }
  }
}