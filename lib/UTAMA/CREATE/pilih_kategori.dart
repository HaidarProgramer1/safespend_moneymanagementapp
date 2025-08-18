import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:safespend/UTAMA/PROFILE/CreateKategori/icon_map.dart';
import 'package:safespend/UTAMA/PROFILE/CreateKategori/create_kategori.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/LOGIN/user_helper.dart';

class PilihKategori extends StatefulWidget {
  final String type;

  const PilihKategori({Key? key, required this.type}) : super(key: key);

  @override
  _PilihKategoriState createState() => _PilihKategoriState();
}

class _PilihKategoriState extends State<PilihKategori> {
  String effectiveUid = '';
  @override
  void initState() {
    super.initState();
    _initializeUser();
  }

  // Tambahkan method untuk inisialisasi user
  Future<void> _initializeUser() async {
    try {
      final uid = await UserHelper.getEffectiveUserUid();
      if (mounted) {
        setState(() {
          effectiveUid = uid;
        });
      }
    } catch (e) {
      print('Error initializing user: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPemasukan = widget.type == 'pemasukan';
    final appBarTitle = isPemasukan ? 'PEMASUKAN' : 'PENGELUARAN';
    final appBarColor = isPemasukan
        ? const Color.fromARGB(255, 4, 155, 92)
        : const Color.fromARGB(255, 245, 184, 51);

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: appBarColor,
            elevation: 100,
            title: Text(
              appBarTitle,
              style: TextStyle(
                color: Colors.white,
                fontFamily: 'OpenSans',
                fontSize: 18.sp,
              ),
            ),
            centerTitle: true,
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                icon: const Icon(Icons.add_circle_outline_sharp,
                    color: Colors.white),
                onPressed: () async {
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CreateKategori(type: widget.type),
                    ),
                  );
                  if (result == true) {}
                },
              ),
            ],
          ),
          body: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('kategori')
                .where('user_id', isEqualTo: effectiveUid)
                .where('type', isEqualTo: widget.type)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final docs = snapshot.data?.docs ?? [];

              if (docs.isEmpty) {
                return buildEmptyMessage();
              }

              final kategoriList = docs.map((doc) {
                final iconName = doc['icon'] ?? 'circle';
                final iconColor = Color(doc['color'] ?? 0xFF000000);
                return {
                  'id': doc.id,
                  'label': doc['nama'],
                  'icon': iconName,
                  'iconWidget': iconMap[iconName] ?? FontAwesomeIcons.circle,
                  'color': iconColor,
                  'type': doc['type'],
                };
              }).toList();

              return buildKategoriList(kategoriList, screenWidth);
            },
          ),
        );
      },
    );
  }

  Widget buildEmptyMessage() {
    return Center(
        child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.category_outlined,
          size: 90.sp,
          color: Colors.black12,
        ),
        SizedBox(height: 16.h),
        Text(
          'Kategori transaksi Anda kosong,\nmohon tambahkan terlebih dahulu.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16.sp,
            fontFamily: 'OpenSans 1',
            color: Colors.black12,
          ),
        ),
      ],
    ));
  }

  Widget buildKategoriList(
      List<Map<String, dynamic>> data, double screenWidth) {
    return ListView.separated(
      itemCount: data.length,
      separatorBuilder: (context, index) => Divider(
        thickness: 1,
        color: Colors.grey[300],
      ),
      itemBuilder: (context, index) {
        final item = data[index];
        return InkWell(
          onTap: () {
            Navigator.pop(context, {
              'id': item['id'],
              'label': item['label'],
              'iconName': item['icon'],
              'iconWidget': item['iconWidget'],
              'color': item['color'],
              'type': item['type'],
            });
          },
          child: Container(
            padding: EdgeInsets.all(16.r),
            child: Row(
              children: [
                Container(
                  width: 50.w,
                  height: 50.h,
                  decoration: BoxDecoration(
                    color: item['color'],
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.4),
                        blurRadius: 5,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Center(
                    child: FaIcon(
                      item['iconWidget'],
                      color: Colors.white,
                      size: 20.sp,
                    ),
                  ),
                ),
                SizedBox(width: 14.w),
                Expanded(
                  child: Text(
                    item['label'],
                    style: TextStyle(
                      fontFamily: 'OpenSans 1',
                      fontSize: 16.sp,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
