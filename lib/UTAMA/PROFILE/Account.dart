import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/cekinternet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final TextEditingController _usernameController = TextEditingController();

  String username = '';
  String email = '';
  bool isPrimaryAccount = true;
  String familyCode = '';
  bool isCodeVisible = false;

  final user = FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    fetchUserData();
  }

  Future<String> getEffectiveUserUid() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final primaryUserUid = prefs.getString('primary_user_uid');
      return primaryUserUid ?? user!.uid;
    } catch (e) {
      return user!.uid;
    }
  }

  Future<void> fetchUserData() async {
    if (user != null) {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: user!.email)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final userData = snapshot.docs.first.data();
        setState(() {
          username = userData['username'] ?? '';
          email = userData['email'] ?? '';
          isPrimaryAccount = userData['isPrimary'] ?? true;
          familyCode = userData['familyCode'] ?? '';
        });
      }
    }
  }

  Future<void> updateUsername() async {
    if (_usernameController.text.isNotEmpty && user != null) {
      final uid = user!.uid;
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'username': _usernameController.text,
      });
      await fetchUserData();
      _usernameController.clear();
    }
  }

  void copyFamilyCode() {
    if (familyCode.isNotEmpty) {
      Clipboard.setData(ClipboardData(text: familyCode));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kode referral berhasil disalin!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void sendPasswordResetEmail() async {
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
          ),
          contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
          title: Text(
            'Email Terkirim!',
            style: TextStyle(fontFamily: 'OpenSans', fontSize: 19.sp),
          ),
          content: Text(
            'Link reset password telah dikirim ke alamat email Anda (Cek bagian spam).',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(foregroundColor: Colors.green),
              child: Text(
                'OK',
                style: TextStyle(fontFamily: 'OpenSans'),
              ),
            ),
          ],
        ),
      );
    } on FirebaseAuthException catch (e) {
      String message =
          'Terjadi kesalahan (hindari pengiriman reset password secara berulang-ulang).\nTunggulah beberapa menit ';
      if (e.code == 'user-not-found') {
        message = 'Email tidak ditemukan.';
      }

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
          ),
          contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
          title: Text(
            'Gagal Mengirim',
            style: TextStyle(fontFamily: 'OpenSans', fontSize: 20.sp),
          ),
          content: Text(
            message,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text(
                'TUTUP',
                style: TextStyle(fontFamily: 'OpenSans'),
              ),
            ),
          ],
        ),
      );
    }
  }

  void showEmptyFieldDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
        ),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
        content: SizedBox(
          height: 70.h,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Peringatan",
                style: TextStyle(
                  fontFamily: 'SfPro',
                  fontSize: 20.sp,
                ),
              ),
              SizedBox(height: 12.h),
              Text(
                "Tolong isi data terlebih dahulu.",
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(foregroundColor: Colors.green),
            child: Text(
              "OK",
              style: TextStyle(
                fontFamily: 'SfPro',
                fontSize: 13.sp,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

  void showUsernameConfirmationDialog() {
    final usernameInput = _usernameController.text.trim();

    if (usernameInput.isEmpty) {
      showEmptyFieldDialog();
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
        ),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
        content: SizedBox(
          height: 80.h,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Simpan Perubahan',
                style: TextStyle(
                  fontFamily: 'SfPro',
                  fontSize: 18.sp,
                ),
              ),
              SizedBox(height: 12.h),
              Text('Apakah Anda yakin ingin menyimpan perubahan username?'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(foregroundColor: Colors.grey),
            child: Text(
              'BATAL',
              style: TextStyle(
                fontFamily: 'SfPro',
                color: Colors.black,
                fontSize: 13.sp,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context).pop();
              final hasConnection = await hasInternetConnection();
              if (!hasConnection) {
                showError("Tidak ada koneksi internet. Coba lagi nanti.");
                return;
              }
              await updateUsername();

              if (context.mounted) {
                Navigator.of(context).pop();

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Username berhasil diperbarui'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            style: TextButton.styleFrom(foregroundColor: Colors.green),
            child: Text(
              'SIMPAN',
              style: TextStyle(
                fontFamily: 'SfPro',
                fontSize: 13.sp,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildFamilyCodeSection() {
    if (isPrimaryAccount) {
      // Primary account shows the family code
      return Column(
        children: [
          Container(
            padding: EdgeInsets.all(16.r),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(10.r),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.family_restroom,
                      color: Color(0xFF03346E),
                      size: 26.sp,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kode Referral Anda:',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Colors.grey.shade600,
                              fontFamily: 'OpenSans 1',
                            ),
                          ),
                          Text(
                            isCodeVisible ? familyCode : '**********',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Color(0xFF03346E),
                              fontFamily: 'OpenSans',
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          isCodeVisible = !isCodeVisible;
                        });
                      },
                      icon: Icon(
                        isCodeVisible ? Icons.visibility_off : Icons.visibility,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                SizedBox(
                  width: double.infinity,
                  height: 33.h,
                  child: ElevatedButton.icon(
                    onPressed: copyFamilyCode,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(0xFF03346E),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                    ),
                    icon: Icon(Icons.copy, color: Colors.white, size: 12),
                    label: Text(
                      'SALIN KODE',
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: Colors.white,
                        fontFamily: 'OpenSans',
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'Bagikan kode ini kepada keluarga/orang terdekat anda untuk bergabung ke akun bersama',
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: Colors.grey.shade600,
                    fontFamily: 'OpenSans 1',
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      return Column(
        children: [
          Container(
            padding: EdgeInsets.all(16.r),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(10.r),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.people,
                  color: Colors.blue.shade600,
                  size: 24.sp,
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Text(
                    'Akun Anda adalah akun bersama.',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.blue.shade800,
                      fontFamily: 'OpenSans',
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            'Anda menggunakan penyimpanan yang sama dengan akun UTAMA (akun ini akun bersama)',
            style: TextStyle(
              fontSize: 11.sp,
              color: Colors.grey.shade600,
              fontFamily: 'OpenSans 1',
            ),
            textAlign: TextAlign.center,
          ),
        ],
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "Detail Akun",
          style: TextStyle(
            fontFamily: 'OpenSans',
            color: Colors.white,
            fontSize: 22.sp,
          ),
        ),
        centerTitle: true,
        backgroundColor: Color(0xFF021526),
        shadowColor: Colors.black,
        elevation: 10,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back,
            color: Colors.white,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding: EdgeInsets.all(32.r),
                  child: Column(
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            height: 160.h,
                            child: Lottie.asset("assets/images/back.json"),
                          ),
                          CircleAvatar(
                            radius: 30.w,
                            backgroundColor: Colors.transparent,
                            child: Text(
                              username.isNotEmpty
                                  ? username[0].toUpperCase()
                                  : 'U',
                              style: TextStyle(
                                fontSize: 35.sp,
                                color: Colors.white,
                                fontFamily: 'OpenSans',
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        textAlign: TextAlign.center,
                        username,
                        style: TextStyle(
                          fontSize: 20.sp,
                          fontFamily: 'OpenSans',
                        ),
                      ),
                      Text(
                        email,
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: Colors.grey,
                          fontFamily: 'OpenSans 1',
                        ),
                      ),

                      // Account type indicator
                      Container(
                        margin: EdgeInsets.only(top: 8.h),
                        padding: EdgeInsets.symmetric(
                            horizontal: 12.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: isPrimaryAccount
                              ? Colors.green.shade100
                              : Colors.blue.shade100,
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: Text(
                          isPrimaryAccount ? 'Akun Utama' : 'Akun Bersama',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: isPrimaryAccount
                                ? Colors.green.shade700
                                : Colors.blue.shade700,
                            fontFamily: 'OpenSans',
                          ),
                        ),
                      ),

                      SizedBox(height: 45.h),

                      // Username
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Edit Username',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.black,
                            fontFamily: 'OpenSans',
                          ),
                        ),
                      ),
                      SizedBox(height: 12.h),
                      _buildTextField(
                        "Username baru",
                        _usernameController,
                      ),
                      SizedBox(height: 20.h),
                      SizedBox(
                        width: double.infinity,
                        height: 45.h,
                        child: ElevatedButton(
                          onPressed: showUsernameConfirmationDialog,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Color(0xFF03346E),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          child: Text(
                            "SIMPAN",
                            style: TextStyle(
                              fontFamily: 'OpenSans',
                              color: Colors.white,
                              fontSize: 16.sp,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 20.h),

                      Divider(height: 1.h),
                      SizedBox(height: 20.h),

                      SizedBox(
                        width: double.infinity,
                        height: 45.h,
                        child: ElevatedButton(
                          iconAlignment: IconAlignment.start,
                          onPressed: sendPasswordResetEmail,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          child: Text(
                            "UBAH PASSWORD",
                            style: TextStyle(
                              fontFamily: 'OpenSans',
                              color: Colors.white,
                              fontSize: 14.sp,
                            ),
                          ),
                        ),
                      ),

                      SizedBox(height: 8.h),

                      Align(
                        alignment: Alignment.center,
                        child: Text(
                          'Klik button jika ingin ubah password (lewat email)',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey.shade600,
                            fontFamily: 'OpenSans 1',
                          ),
                        ),
                      ),
                      SizedBox(height: 20.h),
                      Divider(height: 1.h),
                      SizedBox(height: 20.h),

                      buildFamilyCodeSection(),
                      SizedBox(height: 20.h),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTextField(String hint, TextEditingController controller) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        border: Border.all(color: Colors.grey),
        borderRadius: BorderRadius.circular(10),
      ),
      child: TextField(
        style: TextStyle(fontFamily: 'OpenSans 2', fontSize: 14.sp),
        controller: controller,
        decoration: InputDecoration(
          hintText: hint,
          contentPadding: EdgeInsets.symmetric(horizontal: 16.w),
          border: InputBorder.none,
        ),
      ),
    );
  }
}
