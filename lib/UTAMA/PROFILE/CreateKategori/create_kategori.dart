import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:safespend/UTAMA/PROFILE/CreateKategori/icon_map.dart';
import 'package:safespend/floating.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/cekinternet.dart';
import 'package:safespend/LOGIN/user_helper.dart';

class CreateKategori extends StatefulWidget {
  final Map<String, dynamic>? kategoriData;
  final String? type; // Menambahkan parameter type untuk kategori

  const CreateKategori({Key? key, this.kategoriData, this.type})
      : super(key: key);

  @override
  State<CreateKategori> createState() => _CreateKategoriState();
}

class _CreateKategoriState extends State<CreateKategori>
    with FloatingButtonMixin {
  final TextEditingController _kategoriController = TextEditingController();
  IconData? selectedIcon;
  String? selectedIconName;
  Color? selectedColor;
  String? Type;
  String? kategoriId;
  String? originalType;
  bool isSubmitting = false;
  @override
  void initState() {
    super.initState();

    // Jika ada data kategori yang sudah ada, load data tersebut
    if (widget.kategoriData != null) {
      final data = widget.kategoriData!;
      _kategoriController.text = data['nama'] ?? '';
      selectedIconName = data['icon'];
      selectedIcon = iconMap[selectedIconName];
      selectedColor = Color(data['color'] ?? 0xFF000000);
      Type = data['type'];
      kategoriId = data['id'];
      originalType = widget.kategoriData!['type'];
    } else {
      // Jika tidak ada data kategori, menggunakan parameter 'type' atau default ke 'pemasukan'
      Type = widget.type ?? 'pemasukan';
    }
  }

  Future<bool> isDuplicateKategori(String nama, String type) async {
    final effectiveUid = await UserHelper.getEffectiveUserUid();
    if (effectiveUid == true || effectiveUid.isEmpty)
      return false; // atau true tergantung logikamu

    final snapshot = await FirebaseFirestore.instance
        .collection('kategori')
        .where('user_id', isEqualTo: effectiveUid)
        .where('nama', isEqualTo: nama)
        .get();

    // Jika sedang update, abaikan kategori dengan ID yang sama
    if (kategoriId != null) {
      return snapshot.docs.any((doc) => doc.id != kategoriId);
    }

    return snapshot.docs.isNotEmpty;
  }

  void showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

  Future<void> _simpanKategori() async {
    if (isSubmitting) return; // Cegah submit dobel
    setState(() => isSubmitting = true); // Mulai proses

    final hasConnection = await hasInternetConnection();
    if (!hasConnection) {
      showError("Tidak ada koneksi internet. Coba lagi nanti.");
      return;
    }
    final String namaKategori = _kategoriController.text.trim();
    final effectiveUid = await UserHelper.getEffectiveUserUid();
    if (effectiveUid == true || effectiveUid.isEmpty) {
      showError("Gagal mengambil data pengguna. Silakan login ulang.");
      setState(() => isSubmitting = false); // Reset tombol
      return;
    }

    if (namaKategori.isEmpty ||
        selectedIcon == null ||
        selectedColor == null ||
        Type == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Harap lengkapi semua kolom')),
      );
      setState(() => isSubmitting = false); // Reset tombol
      return;
    }

    if (await isDuplicateKategori(namaKategori.toLowerCase(), Type!)) {
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          content: Text(
            'Kategori dengan nama yang \nsama sudah tersedia.',
            style: TextStyle(
                fontSize: 16.sp, fontFamily: "OpenSans 1", color: Colors.red),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'OK',
                style: TextStyle(
                  fontFamily: 'OpenSans 1',
                  fontSize: 13.sp,
                  color: Colors.black,
                ),
              ),
            ),
          ],
        ),
      );
      return;
    }

    try {
      if (kategoriId != null) {
        // Cek apakah tipe berubah dari pengeluaran ke pemasukan
        final bool isTypeChangedFromPengeluaranToPemasukan =
            originalType == 'pengeluaran' && Type == 'pemasukan';

        if (isTypeChangedFromPengeluaranToPemasukan) {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (_) => AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero.r),
              contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              content: SizedBox(
                height: 110,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Warning Pada Anggaran!',
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontFamily: 'SfPro',
                        color: Colors.red,
                      ),
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      'Mengubah tipe kategori dari pengeluaran ke pemasukan akan menghapus anggaran terkait kategori ini (Jika Tersedia).',
                      style:
                          TextStyle(fontSize: 14.sp, fontFamily: "OpenSans 2"),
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
                    'LANJUTKAN',
                    style: TextStyle(
                      fontFamily: 'SfPro',
                      fontSize: 13.sp,
                    ),
                  ),
                ),
              ],
            ),
          );

          if (confirmed != true) {
            return; // User membatalkan perubahan
          }

          final anggaranSnapshot = await FirebaseFirestore.instance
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

          final batch = FirebaseFirestore.instance.batch();

          for (var anggaranDoc in anggaranToDelete) {
            batch.delete(anggaranDoc.reference);
          }

          await batch.commit();

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  '${anggaranToDelete.length} anggaran terkait telah dihapus'),
              backgroundColor: Colors.orange,
            ),
          );
        }

        // Update kategori yang sudah ada
        await FirebaseFirestore.instance
            .collection('kategori')
            .doc(kategoriId)
            .update({
          'nama': namaKategori,
          'icon': selectedIconName,
          'color': selectedColor!.value,
          'type': Type,
          'updated_at': FieldValue.serverTimestamp(),
        });

        // Update semua transaksi yang menggunakan kategori ini
        final transactionsSnapshot = await FirebaseFirestore.instance
            .collection('transactions')
            .where('kategori.id', isEqualTo: kategoriId)
            .get();

        for (var doc in transactionsSnapshot.docs) {
          await doc.reference.update({
            'kategori.nama': namaKategori,
            'kategori.icon': selectedIconName,
            'kategori.color': selectedColor!.value,
            'kategori.type': Type,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Kategori dan transaksi berhasil diperbarui')),
        );
      } else {
        // Tambah kategori baru
        final docRef =
            await FirebaseFirestore.instance.collection('kategori').add({
          'nama': namaKategori,
          'icon': selectedIconName,
          'color': selectedColor!.value,
          'type': Type,
          'created_at': FieldValue.serverTimestamp(),
          'user_id': effectiveUid,
        });
        await docRef.update({'id': docRef.id});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kategori berhasil disimpan')),
        );
      }
      Navigator.pop(context, true); // Kirim true sebagai hasil
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan: $e')),
      );
    }
  }

  void _selectType() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(bottom: 20.h),
          child: Container(
            height: 200.h,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              children: [
                SizedBox(height: 16.h),
                Text(
                  'Pilih Tipe Kategori',
                  style: TextStyle(fontSize: 16.sp),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.keyboard_double_arrow_up_sharp,
                      color: Colors.green),
                  title: const Text('Pemasukan'),
                  onTap: () {
                    setState(() {
                      Type = 'pemasukan';
                    });
                    Navigator.pop(context);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.keyboard_double_arrow_down_sharp,
                      color: Colors.red),
                  title: const Text('Pengeluaran'),
                  onTap: () {
                    setState(() {
                      Type = 'pengeluaran';
                    });
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset:
          false, // Agar tampilan tidak mengecil saat keyboard muncul
      appBar: AppBar(
        backgroundColor: Color(0xFF021526),
        title: Text(
          kategoriId != null ? 'Edit Kategori' : 'Tambah Kategori',
          style: TextStyle(
            fontFamily: 'OpenSans',
            fontSize: 22.sp,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context, true),
        ),
        elevation: 5,
        shadowColor: Colors.black,
      ),

      body: LayoutBuilder(
        builder: (context, constraints) {
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: 40.w, vertical: 20.h),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 20.h),
                  Text('Nama Kategori',
                      style:
                          TextStyle(fontSize: 16.sp, fontFamily: 'OpenSans')),
                  SizedBox(height: 8.h),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey, width: 1),
                    ),
                    child: TextFormField(
                      controller: _kategoriController,
                      decoration: InputDecoration(
                        hintText: 'Nama Kategori',
                        hintStyle: TextStyle(
                            color: Colors.black26, fontFamily: 'OpenSans 1'),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  SizedBox(height: 20.h),
                  Text('Tipe Kategori',
                      style:
                          TextStyle(fontSize: 16.sp, fontFamily: 'OpenSans')),
                  SizedBox(height: 8.h),
                  GestureDetector(
                    onTap: _selectType,
                    child: Container(
                      width: double.infinity,
                      height: 50.h,
                      padding: EdgeInsets.symmetric(horizontal: 16.w),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (Type != null)
                            Row(
                              children: [
                                Icon(
                                  Type == 'pemasukan'
                                      ? Icons.keyboard_double_arrow_up_sharp
                                      : Icons.keyboard_double_arrow_down_sharp,
                                  color: Type == 'pemasukan'
                                      ? Colors.green
                                      : Colors.red,
                                ),
                                SizedBox(width: 10.w),
                                Text(
                                  Type!.toUpperCase(),
                                  style: TextStyle(fontSize: 16.sp),
                                ),
                              ],
                            )
                          else
                            const Text('Pilih Kategori'),
                          const Icon(Icons.arrow_drop_down),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 24.h),
                  Row(
                    children: [
                      // Icon Display dan Picker
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text('Icon',
                                style: TextStyle(
                                    fontSize: 16.sp, fontFamily: 'OpenSans')),
                            SizedBox(height: 8.h),
                            GestureDetector(
                              onTap: () {
                                showIconPicker(
                                  context,
                                  selectedIconName: selectedIconName,
                                  selectedColor: selectedColor ?? Colors.grey,
                                  onIconSelected: (iconName) {
                                    setState(() {
                                      selectedIconName = iconName;
                                      selectedIcon = iconMap[iconName];
                                    });
                                  },
                                );
                              },
                              child: Container(
                                height: 70.h,
                                width: 70.w,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(200),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.grey.withOpacity(0.4),
                                      blurRadius: 2,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: selectedIcon != null
                                      ? Container(
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: selectedColor ?? Colors.grey,
                                          ),
                                          child: Icon(
                                            selectedIcon,
                                            size: 30,
                                            color: selectedColor == Colors.white
                                                ? Colors.black
                                                : Colors.white,
                                          ),
                                        )
                                      : const Text(
                                          'Pilih\nIcon',
                                          textAlign: TextAlign.center,
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 16.h),
                      // Color Display dan Picker
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text('Warna',
                                style: TextStyle(
                                    fontSize: 16.sp, fontFamily: 'OpenSans')),
                            SizedBox(height: 8.h),
                            GestureDetector(
                              onTap: () {
                                showColorPicker(
                                  context,
                                  selectedColor: selectedColor,
                                  onColorSelected: (color) {
                                    setState(() {
                                      selectedColor = color;
                                    });
                                  },
                                );
                              },
                              child: Container(
                                height: 70.h,
                                width: 70.w,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(200),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.grey.withOpacity(0.4),
                                      blurRadius: 2,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: selectedColor != null
                                      ? Container(
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: selectedColor,
                                            border: Border.all(
                                              color:
                                                  selectedColor == Colors.white
                                                      ? Colors.black
                                                      : Colors.transparent,
                                            ),
                                          ),
                                        )
                                      : const Text(
                                          'Pilih\nWarna',
                                          textAlign: TextAlign.center,
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 40.h),
                  SizedBox(
                    width: double.infinity,
                    height: 40.h,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF03346E),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: isSubmitting ? null : _simpanKategori,
                      child: isSubmitting
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Text(
                              kategoriId != null ? 'UPDATE' : 'SIMPAN',
                              style: TextStyle(
                                fontFamily: 'OpenSans',
                                color: Colors.white,
                                fontSize: 16.sp,
                                letterSpacing: 1,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// Fungsi untuk menampilkan icon picker menggunakan iconMap
void showIconPicker(
  BuildContext context, {
  required String? selectedIconName,
  required Color? selectedColor,
  required Function(String iconName) onIconSelected,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    builder: (_) => Container(
      padding: EdgeInsets.all(16.r),
      height: 600.h,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text('Pilih Icon',
              style: TextStyle(fontSize: 18.sp, fontFamily: 'OpenSans')),
          SizedBox(height: 16.h),
          Expanded(
            child: GridView.builder(
              itemCount: iconMap.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 5,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemBuilder: (context, index) {
                final iconName = iconMap.keys.elementAt(index);
                final iconData = iconMap[iconName]!;

                return GestureDetector(
                  onTap: () {
                    onIconSelected(iconName);
                    Navigator.pop(context);
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selectedColor ?? Colors.grey,
                          border: Border.all(
                            color: selectedIconName == iconName
                                ? Colors.black
                                : Colors.transparent,
                            width: 2.w,
                          ),
                        ),
                        padding: EdgeInsets.all(8.r),
                        child: Icon(
                          iconData,
                          size: 24,
                          color: selectedColor == Colors.white
                              ? Colors.black
                              : Colors.white,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        iconName,
                        style: TextStyle(fontSize: 10.sp),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

// Fungsi untuk menampilkan color picker
void showColorPicker(
  BuildContext context, {
  required Color? selectedColor,
  required Function(Color color) onColorSelected,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => SafeArea(
      child: Padding(
        padding: EdgeInsets.all(40.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pilih Warna',
                style: TextStyle(fontSize: 1.sp, fontFamily: 'OpenSans')),
            SizedBox(height: 16.h),
            Wrap(
              spacing: 20,
              runSpacing: 10,
              children: availableColors.map((color) {
                return GestureDetector(
                  onTap: () {
                    onColorSelected(color);
                    Navigator.pop(context);
                  },
                  child: Container(
                    width: 36.w,
                    height: 36.h,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                      border: Border.all(
                        color: selectedColor == color
                            ? Colors.black
                            : (color == Colors.white
                                ? Colors.black
                                : Colors.transparent),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    ),
  );
}

// Helper function untuk mendapatkan icon dari nama
IconData? getIconFromName(String? iconName) {
  if (iconName == null) return null;
  return iconMap[iconName];
}
