import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'loginpage.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'dart:math';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final usernameController = TextEditingController();
  final referralCodeController = TextEditingController();
  bool isPasswordVisible = false;
  bool isJoiningFamily = false;

  // Generate random family code
  String generateFamilyCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random();
    return String.fromCharCodes(
      Iterable.generate(
          16, (_) => chars.codeUnitAt(random.nextInt(chars.length))),
    );
  }

  // Validate referral code exists
  Future<String?> validateReferralCode(String code) async {
    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('familyCode', isEqualTo: code)
          .where('isPrimary', isEqualTo: true)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        return querySnapshot.docs.first.id; // Return primary user UID
      }
      return null;
    } catch (e) {
      print('Error validating referral code: $e');
      return null;
    }
  }

  void showJoinFamilyDialog(String familyCode) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
         shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
        ),
        title: Text(
          'PERINGATAN AKUN BERSAMA!',
          style: TextStyle(fontFamily: 'OpenSans', fontSize: 16.sp, color: Colors.red),
        ),
        content: Text(
          'Apakah Anda yakin ingin bergabung ke akun bersama dengan kode: $familyCode?\n\nSetelah Anda bergabung, akun Anda akan terhubung secara permanen dengan akun utama pemilik kode tersebut. \nMulai saat itu, semua data seperti transaksi, anggaran, dan catatan lainnya akan disatukan dalam satu database bersama. Anda tidak akan dapat keluar atau kembali menjadi akun mandiri.',
          style: TextStyle(fontSize: 14.sp, fontFamily: 'OpenSans 2'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('BATAL', style: TextStyle(color: Colors.red)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              registerUser();
            },
            child: Text('YA, BERGABUNG',
                style: TextStyle(
                  color: const Color(0xFF03346E),
                )),
          ),
        ],
      ),
    );
  }

  void registerUser() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();
    final confirmPassword = confirmPasswordController.text.trim();
    final username = usernameController.text.trim();
    final referralCode = referralCodeController.text.trim();

    if (email.isEmpty || password.isEmpty || username.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mohon isi semua field')),
      );
      return;
    }

    if (password != confirmPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password tidak cocok')),
      );
      return;
    }

    if (password.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password minimal 8 karakter')),
      );
      return;
    }

    // Validate referral code if joining family
    String? primaryUserUid;
    if (isJoiningFamily) {
      if (referralCode.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mohon masukkan kode referral')),
        );
        return;
      }

      primaryUserUid = await validateReferralCode(referralCode);
      if (primaryUserUid == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Kode referral tidak valid atau tidak ditemukan')),
        );
        return;
      }
    }

    try {
      UserCredential userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: password);

      // Prepare user data
      Map<String, dynamic> userData = {
        'username': username,
        'email': email,
        'created_at': Timestamp.now(),
      };

      if (isJoiningFamily) {
        // Secondary account
        userData['isPrimary'] = false;
        userData['familyCode'] = referralCode;
        userData['primaryUserUid'] = primaryUserUid;
      } else {
        // Primary account
        userData['isPrimary'] = true;
        userData['familyCode'] = generateFamilyCode();
        userData['primaryUserUid'] =
            userCredential.user!.uid; // Self-reference for primary
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(userCredential.user!.uid)
          .set(userData);

      if (mounted) {
        setState(() {
          emailController.clear();
          passwordController.clear();
          confirmPasswordController.clear();
          usernameController.clear();
          referralCodeController.clear();
          isJoiningFamily = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isJoiningFamily
                ? 'Berhasil bergabung ke akun bersama'
                : 'Berhasil mendaftar'),
          ),
        );

        // Delay sebentar agar snackbar terlihat, lalu arahkan ke LoginPage
        Future.delayed(const Duration(seconds: 1), () {
          navigateToLoginPage();
        });
      }
    } on FirebaseAuthException catch (e) {
      String errorMsg = 'Terjadi kesalahan';
      if (e.code == 'email-already-in-use') {
        errorMsg = 'Email sudah digunakan';
      } else if (e.code == 'invalid-email') {
        errorMsg = 'Email tidak valid';
      } else if (e.code == 'weak-password') {
        errorMsg = 'Password terlalu lemah';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMsg)),
      );
    }
  }

  void navigateToLoginPage() {
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const LoginPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Column(
            children: [
              Container(
                height: 255.h,
                width: double.infinity,
                color: Colors.white,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/images/logodaftar.png',
                      height: 130.h,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFF03346E),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(40.r),
                      topRight: Radius.circular(40.r),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black45,
                        blurRadius: 5,
                        offset: Offset(0, -5),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    padding:
                        EdgeInsets.symmetric(horizontal: 24.w, vertical: 40.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Tombol Back dan Teks 'MENDAFTAR'
                        Row(
                          children: [
                            SizedBox(width: 10.w),
                            InkWell(
                              onTap: navigateToLoginPage,
                              child:
                                  Icon(Icons.arrow_back, color: Colors.white),
                            ),
                            Expanded(
                              child: Text(
                                'MENDAFTAR',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'OpenSans',
                                  fontSize: 22.sp,
                                  color: Colors.white,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black45,
                                      offset: Offset(1, 2),
                                      blurRadius: 3,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(width: 40.w),
                          ],
                        ),
                        SizedBox(height: 30.h),

                        Container(
                          height: 45.h,
                          child: TextField(
                            controller: usernameController,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: Colors.white,
                              labelText: 'Username',
                              labelStyle: TextStyle(color: Colors.grey),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                          ),
                        ),

                        SizedBox(height: 15.h),
                        Container(
                          height: 45.h,
                          child: TextField(
                            controller: emailController,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: Colors.white,
                              labelText: 'Email',
                              labelStyle: TextStyle(color: Colors.grey),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                          ),
                        ),

                        SizedBox(height: 15.h),

                        Container(
                          height: 45.h,
                          child: TextField(
                            controller: passwordController,
                            obscureText: !isPasswordVisible,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: Colors.white,
                              labelText: 'Password',
                              labelStyle: TextStyle(color: Colors.grey),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                          ),
                        ),

                        SizedBox(height: 15.h),

                        Container(
                          height: 45.h,
                          child: TextField(
                            controller: confirmPasswordController,
                            obscureText: !isPasswordVisible,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: Colors.white,
                              labelText: 'Ulang Password',
                              labelStyle: TextStyle(color: Colors.grey),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                          ),
                        ),

                        SizedBox(height: 10.h),
                        Row(
                          children: [
                            Checkbox(
                              value: isPasswordVisible,
                              onChanged: (val) {
                                setState(() {
                                  isPasswordVisible = val ?? false;
                                });
                              },
                              checkColor: const Color(0xFF03346E),
                              activeColor: Colors.white,
                              side: BorderSide(
                                color: Colors.white,
                                width: 2.w,
                              ),
                            ),
                            const Text(
                              'Lihat password',
                              style: TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                        // Family Account Checkbox
                        Row(
                          children: [
                            Checkbox(
                              value: isJoiningFamily,
                              onChanged: (val) {
                                setState(() {
                                  isJoiningFamily = val ?? false;
                                  if (!isJoiningFamily) {
                                    referralCodeController.clear();
                                  }
                                });
                              },
                              checkColor: const Color(0xFF03346E),
                              activeColor: Colors.white,
                              side: BorderSide(
                                color: Colors.white,
                                width: 2.w,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'Bergabung ke akun bersama (keluarga)',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ),
                          ],
                        ),

                        // Referral Code Field (only show when joining family)
                        if (isJoiningFamily) ...[
                          SizedBox(height: 5.h),
                          Container(
                            height: 45.h,
                            child: TextField(
                              controller: referralCodeController,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: Colors.white,
                                labelText: 'Masukkan kode dari akun utama',
                                labelStyle: TextStyle(color: Colors.grey),
                                hintStyle: TextStyle(
                                    color: Colors.grey.shade400,
                                    fontSize: 12.sp),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                            ),
                          ),
                        ],

                        SizedBox(height: 10.h),

                        SizedBox(height: 10.h),
                        Container(
                          width: double.infinity,
                          height: 40.h,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                            onPressed: () {
                              if (isJoiningFamily &&
                                  referralCodeController.text.isNotEmpty) {
                                showJoinFamilyDialog(
                                    referralCodeController.text.trim());
                              } else {
                                registerUser();
                              }
                            },
                            child: Text(
                              'DAFTAR',
                              style: TextStyle(
                                fontSize: 17.sp,
                                fontFamily: 'OpenSans',
                                color: Colors.black,
                              ),
                            ),
                          ),
                        ),

                        SizedBox(height: 10.h),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
