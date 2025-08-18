import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:safespend/navbar.dart';
import 'package:safespend/LOGIN/registerpage.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool isPasswordVisible = false;
  bool isLoading = false;

  double lupaPasswordScale = 1.0;
  double daftarScale = 1.0;

  bool isEmailEntered = false;

  List<Map<String, String>> savedCredentials = [];
  List<Map<String, String>> emailSuggestions = [];
  bool showEmailSuggestions = false;
  FocusNode emailFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    loadSavedCredentials();

    emailController.addListener(() {
      SaranEmailSebelumnya(emailController.text);
    });

    emailFocusNode.addListener(() {
      setState(() {
        showEmailSuggestions =
            emailFocusNode.hasFocus && emailSuggestions.isNotEmpty;
      });
    });
  }

  @override
  void dispose() {
    emailFocusNode.dispose();
    super.dispose();
  }

  Future<void> loadSavedCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final credentialsJson = prefs.getString('saved_credentials');

      if (credentialsJson != null) {
        final List<dynamic> credentialsList = json.decode(credentialsJson);
        setState(() {
          savedCredentials = credentialsList
              .map((item) => Map<String, String>.from(item))
              .toList();
        });
      }
    } catch (e) {
      print('Error loading saved credentials: $e');
    }
  }

  Future<void> saveCredentials(String email) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      bool exists = savedCredentials.any((cred) => cred['email'] == email);

      if (!exists) {
        savedCredentials.insert(0, {'email': email});
        if (savedCredentials.length > 2) {
          savedCredentials = savedCredentials.take(2).toList();
        }
        final credentialsJson = json.encode(savedCredentials);
        await prefs.setString('saved_credentials', credentialsJson);
      }
    } catch (e) {
      print('Error saving credentials: $e');
    }
  }

  void SaranEmailSebelumnya(String query) {
    setState(() {
      if (query.isEmpty) {
        emailSuggestions = savedCredentials;
      } else {
        emailSuggestions = savedCredentials
            .where((cred) =>
                cred['email']!.toLowerCase().contains(query.toLowerCase()))
            .toList();
      }
      showEmailSuggestions =
          emailFocusNode.hasFocus && emailSuggestions.isNotEmpty;
    });
  }

  Widget buildSuggestionItem(Map<String, String> credential) {
    return Container(
      margin: EdgeInsets.symmetric(vertical: 2.h),
      child: Material(
        color: Colors.white,
        child: InkWell(
          onTap: () {
            emailController.text = credential['email']!;
            setState(() {
              showEmailSuggestions = false;
            });
            emailFocusNode.unfocus();
          },
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            child: Row(
              children: [
                const Icon(
                  Icons.email,
                  color: Color(0xFF03346E),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    credential['email']!,
                    style: TextStyle(
                      color: Colors.black87,
                      fontSize: 14.sp,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget buildSuggestionsBox(List<Map<String, String>> suggestions) {
    if (suggestions.isEmpty) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            constraints: const BoxConstraints(maxHeight: 120),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(4),
              child: Column(
                children: suggestions
                    .take(3)
                    .map((cred) => buildSuggestionItem(cred))
                    .toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Method untuk menyimpan timestamp login
  Future<void> saveLoginTimestamp() async {
    final prefs = await SharedPreferences.getInstance();
    final currentTime = DateTime.now().millisecondsSinceEpoch;
    await prefs.setInt('last_login_timestamp', currentTime);
  }

  // Method untuk mengecek apakah session masih valid (kurang dari 3 hari)
  static Future<bool> isSessionValid() async {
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
  static Future<void> autoLogout() async {
    try {
      await FirebaseAuth.instance.signOut();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('last_login_timestamp');
    } catch (e) {
      print('Error during auto logout: $e');
    }
  }

  // Method untuk get primary user UID for family accounts
  Future<String?> getPrimaryUserUid(String currentUserUid) async {
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUserUid)
          .get();

      if (userDoc.exists) {
        final userData = userDoc.data()!;
        final isPrimary = userData['isPrimary'] ?? true;
        
        if (isPrimary) {
          return currentUserUid; // This is primary account
        } else {
          return userData['primaryUserUid']; // Return primary user UID
        }
      }
      return currentUserUid;
    } catch (e) {
      print('Error getting primary user UID: $e');
      return currentUserUid;
    }
  }

  // Method untuk save primary user info to SharedPreferences
  Future<void> savePrimaryUserInfo(String currentUserUid, String primaryUserUid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('current_user_uid', currentUserUid);
      await prefs.setString('primary_user_uid', primaryUserUid);
      
      // Debug log
      print('Saved current UID: $currentUserUid');
      print('Saved primary UID: $primaryUserUid');
      print('Is secondary account: ${currentUserUid != primaryUserUid}');
    } catch (e) {
      print('Error saving primary user info: $e');
    }
  }

  Future<void> login() async {
    setState(() {
      isLoading = true;
    });

    try {
      UserCredential userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );

      // Get primary user UID for family account functionality
      String? primaryUserUid = await getPrimaryUserUid(userCredential.user!.uid);
      
      // Save both current and primary user info
      await savePrimaryUserInfo(userCredential.user!.uid, primaryUserUid ?? userCredential.user!.uid);

      // Save credentials after successful login
      await saveCredentials(emailController.text.trim());

      // Simpan timestamp login setelah berhasil login
      await saveLoginTimestamp();

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const BottomNavBar()),
      );
    } on FirebaseAuthException catch (e) {
      String message = '';
      if (e.code == 'user-not-found') {
        message = 'Email tidak ditemukan.';
      } else if (e.code == 'wrong-password') {
        message = 'Password salah.';
      } else {
        message = 'Login gagal: ${e.message}';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> resetPassword() async {
    if (emailController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Ketik email dan klik kembali.")),
      );
    } else {
      try {
        await FirebaseAuth.instance.sendPasswordResetEmail(
          email: emailController.text.trim(),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Email reset password telah dikirim.")),
        );
        setState(() {
          isEmailEntered = true;
        });
      } on FirebaseAuthException catch (e) {
        String message = e.message ?? 'Terjadi kesalahan.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        onTap: () {
          setState(() {
            showEmailSuggestions = false;
          });
          FocusScope.of(context).unfocus();
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Column(
              children: [
                // Bagian atas putih
                Container(
                  height: 255.h,
                  width: double.infinity,
                  color: Colors.white,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset(
                        'assets/images/logomasuk.png',
                        height: 130.h,
                      ),
                    ],
                  ),
                ),

                // Bagian bawah biru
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
                      padding: EdgeInsets.symmetric(
                          horizontal: 24.w, vertical: 40.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            'SELAMAT DATANG',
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

                          SizedBox(height: 50.h),

                          // Email dan Email yang tersimpan
                          Column(
                            children: [
                              Container(
                                height: 45.h,
                                child: TextField(
                                  controller: emailController,
                                  focusNode: emailFocusNode,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: Colors.white,
                                    labelText: 'E-mail',
                                    labelStyle: TextStyle(color: Colors.grey),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12.r),
                                    ),
                                  ),
                                ),
                              ),
                              if (showEmailSuggestions)
                                buildSuggestionsBox(
                                  emailSuggestions,
                                ),
                            ],
                          ),

                          SizedBox(height: 25.h),

                          // Password dan Password yang tersimpan
                          Column(
                            children: [
                              Container(
                                height: 45.h,
                                child: TextField(
                                  obscureText: !isPasswordVisible,
                                  controller: passwordController,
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
                            ],
                          ),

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
                                side: const BorderSide(
                                    color: Colors.white, width: 2),
                              ),
                              const Text(
                                'Lihat password',
                                style: TextStyle(color: Colors.white),
                              ),
                            ],
                          ),

                          SizedBox(height: 25.h),

                          Align(
                            alignment: Alignment.centerRight,
                            child: GestureDetector(
                              onTapDown: (_) {
                                setState(() {
                                  lupaPasswordScale = 0.95;
                                });
                              },
                              onTapUp: (_) {
                                setState(() {
                                  lupaPasswordScale = 1.0;
                                });
                                if (!isEmailEntered) {
                                  resetPassword();
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text(
                                            "Proses reset password sudah dilakukan.")),
                                  );
                                }
                              },
                              onTapCancel: () {
                                setState(() {
                                  lupaPasswordScale = 1.0;
                                });
                              },
                              child: AnimatedScale(
                                scale: lupaPasswordScale,
                                duration: const Duration(milliseconds: 100),
                                child: Text(
                                  'Lupa Password?',
                                  style: TextStyle(
                                    fontFamily: 'OpenSans',
                                    color: Colors.white,
                                    fontSize: 15.h,
                                    decoration: TextDecoration.underline,
                                    decorationColor: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),

                          SizedBox(height: 20.h),

                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                              onPressed: isLoading ? null : login,
                              child: isLoading
                                  ? const CircularProgressIndicator(
                                      color: Colors.blue)
                                  : Text(
                                      'MASUK',
                                      style: TextStyle(
                                          fontFamily: 'OpenSans',
                                          color: Colors.black,
                                          fontSize: 16.h),
                                    ),
                            ),
                          ),

                          SizedBox(height: 20.h),

                          GestureDetector(
                            onTapDown: (_) {
                              setState(() {
                                daftarScale = 0.95;
                              });
                            },
                            onTapUp: (_) {
                              setState(() {
                                daftarScale = 1.0;
                              });
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) => const RegisterPage()),
                              );
                            },
                            onTapCancel: () {
                              setState(() {
                                daftarScale = 1.0;
                              });
                            },
                            child: AnimatedScale(
                              scale: daftarScale,
                              duration: const Duration(milliseconds: 100),
                              child: Text.rich(
                                TextSpan(
                                  text: 'Belum punya akun nih? ',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontFamily: 'OpenSans 2',
                                    fontSize: 15.sp,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: 'Daftar',
                                      style: TextStyle(
                                        fontFamily: 'OpenSans',
                                        decoration: TextDecoration.underline,
                                        decorationColor: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              ],
            );
          },
        ),
      ),
    );
  }
}