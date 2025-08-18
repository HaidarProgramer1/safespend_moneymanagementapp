import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:safespend/UTAMA/PROFILE/CreateKategori/create_kategori.dart';
import 'package:safespend/UTAMA/PROFILE/CreateKategori/icon_map.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/cekinternet.dart';
import 'package:safespend/LOGIN/user_helper.dart';

class KategoriPage extends StatefulWidget {
  @override
  _KategoriPageState createState() => _KategoriPageState();
}

class _KategoriPageState extends State<KategoriPage> {
  List<Map<String, dynamic>> pemasukanKategori = [];
  List<Map<String, dynamic>> pengeluaranKategori = [];
  String effectiveUid = '';

  @override
  void initState() {
    super.initState();
    _initEffectiveUid();
  }

  Future<void> _initEffectiveUid() async {
    effectiveUid = await UserHelper.getEffectiveUserUid();
    _loadKategoriData(); // Load data setelah UID siap
  }

  void showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

  Future<void> DeleteKategori(
      BuildContext context, String kategoriId, VoidCallback onSuccess) async {
    final hasConnection = await hasInternetConnection();
    if (!hasConnection) {
      showError("Tidak ada koneksi internet. Coba lagi nanti.");
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
        content: SizedBox(
          height: 100.h,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hapus Kategori',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontFamily: 'SfPro',
                ),
              ),
              SizedBox(height: 12.h),
              Text(
                'Apakah anda yakin ingin menghapus kategori ini? Jika pengeluaran maka anggaran akan terhapus.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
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
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(
              'HAPUS',
              style: TextStyle(
                fontFamily: 'SfPro',
                fontSize: 13.sp,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final firestore = FirebaseFirestore.instance;

        // Hapus semua anggaran yang menggunakan kategori ini
        final anggaranSnapshot = await firestore
            .collection('anggarans')
            .where('user_id', isEqualTo: effectiveUid)
            .get();

        // Filter anggaran yang memiliki kategori.id yang sama dengan kategoriId
        final anggaranToDelete = anggaranSnapshot.docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final kategoriData = data['kategori'];
          if (kategoriData != null && kategoriData is Map<String, dynamic>) {
            return kategoriData['id'] == kategoriId;
          }
          return false;
        }).toList();

        // Hapus anggaran dalam batch
        final batch = firestore.batch();

        for (var anggaranDoc in anggaranToDelete) {
          batch.delete(anggaranDoc.reference);
        }

        // Hapus kategori
        batch.delete(firestore.collection('kategori').doc(kategoriId));

        await batch.commit();

        onSuccess();
      } catch (e) {
        // Tampilkan pesan error ke user jika diperlukan
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus kategori: $e')),
        );
      }
    }
  }

  Future<void> _loadKategoriData() async {
    try {
      final pemasukanSnapshot = await FirebaseFirestore.instance
          .collection('kategori')
          .where('user_id', isEqualTo: effectiveUid)
          .where('type', isEqualTo: 'pemasukan')
          .get();

      final pemasukanList = pemasukanSnapshot.docs.map((doc) {
        String iconName = doc['icon'];
        return {
          'id': doc.id, // Untuk keperluan edit/delete
          'label': doc['nama'],
          'icon': iconMap[iconName] ?? FontAwesomeIcons.circle,
          'color': Color(doc['color']),
          'iconName': iconName,
          'type': 'pemasukan',
        };
      }).toList();

      final pengeluaranSnapshot = await FirebaseFirestore.instance
          .collection('kategori')
          .where('user_id', isEqualTo: effectiveUid)
          .where('type', isEqualTo: 'pengeluaran')
          .get();

      final pengeluaranList = pengeluaranSnapshot.docs.map((doc) {
        String iconName = doc['icon'];
        return {
          'id': doc.id,
          'label': doc['nama'],
          'icon': iconMap[iconName] ?? FontAwesomeIcons.circle,
          'color': Color(doc['color']),
          'iconName': iconName,
          'type': 'pengeluaran',
        };
      }).toList();

      setState(() {
        pemasukanKategori = pemasukanList;
        pengeluaranKategori = pengeluaranList;
      });
    } catch (e) {
      print('Gagal mengambil kategori: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return DefaultTabController(
          length: 2,
          child: Scaffold(
            backgroundColor: Colors.white,
            appBar: AppBar(
              backgroundColor: Color(0xFF021526),
              title: Text('Kategori',
                  style: TextStyle(
                    color: Colors.white,
                    fontFamily: 'OpenSans',
                    fontSize: 22.sp,
                  )),
              foregroundColor: Colors.white,
              actions: [
                Builder(
                  builder: (innerContext) => IconButton(
                    icon: Icon(Icons.add_circle_outline_sharp,
                        color: Colors.white),
                    onPressed: () async {
                      final currentIndex =
                          DefaultTabController.of(innerContext).index;
                      final type =
                          currentIndex == 0 ? 'pemasukan' : 'pengeluaran';

                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => CreateKategori(type: type),
                        ),
                      );

                      _loadKategoriData();
                    },
                  ),
                ),
              ],
              bottom: PreferredSize(
                preferredSize: Size.fromHeight(55.h),
                child: Container(
                  color: Color(0xffF1F2F3),
                  child: TabBar(
                    indicator: UnderlineTabIndicator(
                      borderSide:
                          BorderSide(width: 2.w, color: Color(0xFF03346E)),
                      insets: EdgeInsets.symmetric(horizontal: 130.w),
                    ),
                    labelColor: Colors.black,
                    tabs: [
                      Tab(
                          child: Text('Pemasukan',
                              style: TextStyle(fontFamily: 'OpenSans 1'))),
                      Tab(
                          child: Text('Pengeluaran',
                              style: TextStyle(fontFamily: 'OpenSans 1'))),
                    ],
                  ),
                ),
              ),
            ),
            body: TabBarView(
              children: [
                buildKategoriList(pemasukanKategori),
                buildKategoriList(pengeluaranKategori),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget buildKategoriList(List<Map<String, dynamic>> data) {
    return ListView.separated(
      itemCount: data.length,
      separatorBuilder: (context, index) => Divider(),
      itemBuilder: (context, index) {
        final item = data[index];
        return Container(
          padding: EdgeInsets.all(15.r),
          child: Row(
            children: [
              SizedBox(width: 6.w),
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
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Center(
                  child: FaIcon(
                    item['icon'],
                    color: Colors.white,
                    size: 18.w,
                  ),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Text(
                  item['label'],
                  style: TextStyle(
                    fontFamily: 'OpenSans 1',
                    fontSize: 16.sp,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.edit, color: Colors.grey),
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CreateKategori(
                        kategoriData: {
                          'id': item['id'],
                          'nama': item['label'],
                          'icon': item['iconName'],
                          'color': item['color'].value,
                          'type': item['type'],
                        },
                      ),
                    ),
                  );
                  _loadKategoriData();
                },
              ),
              IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () {
                  DeleteKategori(context, item['id'], _loadKategoriData);
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
