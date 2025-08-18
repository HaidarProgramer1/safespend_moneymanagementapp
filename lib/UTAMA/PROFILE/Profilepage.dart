import 'package:flutter/material.dart';
import 'package:safespend/LOGIN/loginpage.dart';
import 'package:lottie/lottie.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:safespend/UTAMA/PROFILE/Account.dart';
import 'package:safespend/UTAMA/PROFILE/Ekspor.dart';
import 'package:safespend/UTAMA/PROFILE/Kategori.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final GlobalKey _contentKey = GlobalKey();
  double _contentHeight = 0;

  // Fungsi ambil username dari Firestore berdasarkan email
  Future<String> getUsernameByEmail(String email) async {
    try {
      QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        return snapshot.docs.first['username'];
      } else {
        return 'User not found';
      }
    } catch (e) {
      print("Error: $e");
      return 'Error fetching username';
    }
  }

  @override
  void initState() {
    super.initState();
    // Tunggu sampai frame selesai untuk mengukur tinggi konten
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final renderBox =
          _contentKey.currentContext?.findRenderObject() as RenderBox?;
      if (renderBox != null) {
        setState(() {
          _contentHeight = renderBox.size.height;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final String? userEmail = FirebaseAuth.instance.currentUser?.email;

    return Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, constraints) {
          Widget content = Column(
            key: _contentKey,
            children: [
              SizedBox(height: 85.h),
              Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    height: 170.h,
                    child: Lottie.asset('assets/images/back.json'),
                  ),
                  if (userEmail != null)
                    FutureBuilder<String>(
                      future: getUsernameByEmail(userEmail),
                      builder: (context, snapshot) {
                        if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                          String initial = snapshot.data![0].toUpperCase();
                          return CircleAvatar(
                            radius: 35.r,
                            backgroundColor: Colors.transparent,
                            child: Text(
                              initial,
                              style: TextStyle(
                                fontSize: 35.sp,
                                fontFamily: 'OpenSans',
                                color: Colors.white,
                              ),
                            ),
                          );
                        } else {
                          return const SizedBox.shrink();
                        }
                      },
                    ),
                ],
              ),
              if (userEmail != null)
                FutureBuilder<String>(
                  future: getUsernameByEmail(userEmail),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const SizedBox.shrink();
                    } else if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                      return Padding(
                        padding: EdgeInsets.all(20.r),
                        child: Text(
                          snapshot.data!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22.sp,
                            fontFamily: 'OpenSans',
                          ),
                        ),
                      );
                    } else {
                      return const SizedBox.shrink();
                    }
                  },
                ),
              Padding(
                padding: EdgeInsets.all(28.r),
                child: Column(
                  children: [
                    _buildGradientButton(context, "EKSPOR DATA", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ExportDataPage()),
                      );
                    }),
                    SizedBox(height: 18.h),
                    _buildGradientButton(context, "AKUN", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => AccountPage()),
                      );
                    }),
                    SizedBox(height: 18.h),
                    _buildGradientButton(context, "KATEGORI", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => KategoriPage()),
                      );
                    }),
                    SizedBox(height: 18.h),
                    _buildNormalButton(context, "KELUAR", Colors.red),
                  ],
                ),
              ),
            ],
          );

          bool shouldScroll = _contentHeight > 100.h;

          return shouldScroll
              ? SingleChildScrollView(
                  child: Column(
                    children: [
                      content,
                      SizedBox(height: 200.h),
                    ],
                  ),
                )
              : content;
        },
      ),
    );
  }

  // Tombol dengan background gradient
  Widget _buildGradientButton(
      BuildContext context, String text, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      height: 50.h,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              Color.fromARGB(255, 3, 44, 94),
              Color.fromARGB(255, 77, 109, 200),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 4,
              spreadRadius: 1,
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontFamily: 'OpenSans',
              fontSize: 17.sp,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNormalButton(BuildContext context, String text, Color color) {
    return SizedBox(
      width: double.infinity,
      height: 50.h,
      child: ElevatedButton(
        onPressed: () {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                contentPadding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                title: Text('Konfirmasi Logout',
                    style: TextStyle(fontFamily: 'OpenSans', fontSize: 20.sp)),
                content: const Text(
                  'Apakah Anda yakin ingin keluar dari akun?',
                  style: TextStyle(fontFamily: 'OpenSans 1'),
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    child: const Text('Batal'),
                    style: TextButton.styleFrom(foregroundColor: Colors.black),
                  ),
                  TextButton(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await FirebaseAuth.instance.signOut();
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const LoginPage(),
                        ),
                      );
                    },
                    child: const Text('Keluar'),
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                  ),
                ],
              );
            },
          );
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          elevation: 6,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 17.sp,
            fontFamily: 'OpenSans',
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
