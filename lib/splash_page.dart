import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:safespend/onboard1.dart';
import 'package:safespend/navbar.dart';
import 'package:safespend/LOGIN/loginpage.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    _checkAuthenticationStatus();
  }

  // Method untuk mengecek apakah session masih valid (kurang dari 3 hari)
  Future<bool> _isSessionValid() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastLoginTimestamp = prefs.getInt('last_login_timestamp');

      if (lastLoginTimestamp == null) {
        return false;
      }

      final lastLoginTime =
          DateTime.fromMillisecondsSinceEpoch(lastLoginTimestamp);
      final currentTime = DateTime.now();
      final difference = currentTime.difference(lastLoginTime);

      // Cek apakah sudah lebih dari 3 hari (72 jam)
      return difference.inHours < 72;
    } catch (e) {
      print('Error checking session validity: $e');
      return false;
    }
  }

  // Method untuk logout otomatis
  Future<void> _autoLogout() async {
    try {
      await FirebaseAuth.instance.signOut();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('last_login_timestamp');
    } catch (e) {
      print('Error during auto logout: $e');
    }
  }

  Future<void> _checkAuthenticationStatus() async {
    // Tunggu 3 detik untuk menampilkan splash screen
    await Future.delayed(const Duration(seconds: 3));

    try {
      final currentUser = FirebaseAuth.instance.currentUser;

      if (currentUser != null) {
        // User sudah login, cek apakah session masih valid
        final isSessionValid = await _isSessionValid();

        if (isSessionValid) {
          // Session masih valid, langsung ke BOTTOMNAVBAR
          _navigateToHome();
        } else {
          // Session sudah expired (lebih dari 3 hari), logout otomatis
          await _autoLogout();
          _navigateToLogin();
        }
      } else {
        // User belum login, cek apakah ini pertama kali buka app
        _navigateToOnboarding();
      }
    } catch (e) {
      print('Error checking authentication status: $e');
      // Jika ada error, arahkan ke onboarding
      _navigateToOnboarding();
    }
  }

  void _navigateToHome() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const BottomNavBar()),
    );
  }

  void _navigateToLogin() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
    );
  }

  void _navigateToOnboarding() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const Onboard1()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MediaQuery.removePadding(
        context: context,
        removeTop: true,
        removeBottom: true,
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              tileMode: TileMode.clamp,
              colors: [
                Color(0xFF03346E),
                Color.fromARGB(255, 37, 66, 144),
              ],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Column(
                children: [
                  Image.asset(
                    'assets/images/logosplash.png',
                    height: 250,
                    width: 250,
                  ),
                  const SizedBox(height: 20),
                ],
              ),
              Column(
                children: [
                  Lottie.asset(
                    'assets/images/load6.json',
                    width: 100,
                    height: 100,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Memuat aplikasi...',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                      fontFamily: 'OpenSans',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
