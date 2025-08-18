import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:safespend/UTAMA/CREATE/pilih_kategori.dart';
import 'package:uuid/uuid.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:safespend/UTAMA/PROFILE/CreateKategori/icon_map.dart';
import 'package:safespend/Tanggal/bulantahun.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/cekinternet.dart';
import 'package:safespend/LOGIN/user_helper.dart';
class CreateAnggaran extends StatefulWidget {
  const CreateAnggaran({super.key});

  @override
  State<CreateAnggaran> createState() => _CreateAnggaranPageState();
}

class _CreateAnggaranPageState extends State<CreateAnggaran> {
  String? selectedKategoriId;
  Map<String, dynamic>? selectedKategori;

  bool isSubmitting = false;

  double jumlah = 0;
  DateTime Selected = DateTime.now();

  final TextEditingController jumlahController = TextEditingController();
  final NumberFormat _formatter =
      NumberFormat.currency(locale: 'id_ID', symbol: '', decimalDigits: 0);

  //METHOD MEMANGGIL RP FORMAT RUPIAH
  TextEditingValue formatCurrency(
      TextEditingValue oldValue, TextEditingValue newValue) {
    String newText = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (newText.isEmpty) return newValue.copyWith(text: '');

    final number = int.parse(newText);
    final newFormatted = _formatter.format(number);

    return TextEditingValue(
      text: newFormatted,
      selection: TextSelection.collapsed(offset: newFormatted.length),
    );
  }
  //HINGGA INI

  @override
  void initState() {
    super.initState();
    initializeDateFormatting('id_ID', null);
    // Set default month to current month
    Selected = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      1, // Set tanggal ke 1 untuk konsistensi
    );
  }

  @override
  void dispose() {
    jumlahController.dispose();
    super.dispose();
  }

  // Fungsi untuk membuat Timestamp dari bulan dan tahun
  Timestamp createPeriodeTimestamp(DateTime dateTime) {
    // Buat DateTime dengan tanggal 1 untuk konsistensi
    final periodeDate = DateTime(dateTime.year, dateTime.month, 1);
    return Timestamp.fromDate(periodeDate);
  }

  void showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

  Future<void> submitAnggaran() async {
    if (isSubmitting) return; // Cegah submit dobel
    setState(() => isSubmitting = true); // Mulai loading baru disini

    final hasConnection = await hasInternetConnection();
    if (!hasConnection) {
      showError("Tidak ada koneksi internet. Coba lagi nanti.");
      return;
    }

    final effectiveUid = await UserHelper.getEffectiveUserUid();
    if (effectiveUid == true || selectedKategori == null || jumlah <= 0) {
      showError("Isi semua data dengan benar.");
      setState(() => isSubmitting = false);
      return;
    }

    // Buat Timestamp untuk periode (bulan-tahun)
    final periodeTimestamp = createPeriodeTimestamp(Selected);

    // Check if budget already exists for this category and periode
    final existingAnggaran = await FirebaseFirestore.instance
        .collection('anggarans')
        .where('user_id', isEqualTo: effectiveUid)
        .where('kategori_id', isEqualTo: selectedKategori!['id'])
        .where('periode', isEqualTo: periodeTimestamp)
        .get();

    if (existingAnggaran.docs.isNotEmpty) {
      showError("Anggaran kategori ini di periode yang sama sudah tersedia.");
      setState(() => isSubmitting = false); // Reset tombol
      return;
    }
    // DELAY SEDIKIT
    await Future.delayed(Duration(milliseconds: 300));

    final anggaranId = const Uuid().v4();
    final doc = {
      'id': anggaranId,
      'user_id': effectiveUid,
      'kategori_id': selectedKategori!['id'],
      'kategori': {
        'id': selectedKategori!['id'],
        'nama': selectedKategori!['label'],
        'icon': selectedKategori!['iconName'] ?? '',
        'color': (selectedKategori!['color'] as Color).value,
      },
      'jumlah_target': jumlah,
      'periode': periodeTimestamp,
      'createdAt': Timestamp.now(),
      'updatedAt': Timestamp.now(),
    };

    try {
      await FirebaseFirestore.instance
          .collection('anggarans')
          .doc(anggaranId)
          .set(doc);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Anggaran berhasil ditambahkan")),
      );
      // DELAY SEDIKIT
      await Future.delayed(Duration(milliseconds: 700));
      Navigator.pop(context, true);
    } catch (e) {
      showError("Gagal menambahkan anggaran, coba lagi nanti");
    }
  }

  @override
  Widget build(BuildContext context) {
    final formattedMonth = DateFormat("MMMM yyyy", "id_ID").format(Selected);
    return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: const Text(
            "TAMBAH ANGGARAN",
            style: TextStyle(
              fontFamily: 'OpenSans',
              fontSize: 20,
              color: Colors.white,
            ),
          ),
          centerTitle: true,
          foregroundColor: Colors.white,
          backgroundColor: const Color(0xFF021526),
        ),
        body: LayoutBuilder(builder: (context, constraints) {
          final screenWidth = constraints.maxWidth;
          return SingleChildScrollView(
              padding: EdgeInsets.all(30.r),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: screenWidth > 600 ? 500 : double.infinity.w,
                  ),
                  child: Column(
                    children: [
                      SizedBox(height: 20.h),
                      // Kategori Section
                      buildLabel("Kategori"),
                      SizedBox(height: 12.h),
                      Container(
                        padding: EdgeInsets.all(3.r),
                        width: double.infinity,
                        height: 65,
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey, width: 1),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black12,
                              blurRadius: 1,
                              offset: Offset(0, 2),
                            )
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () async {
                              final result = await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      PilihKategori(type: "pengeluaran"),
                                ),
                              );
                              if (result != null &&
                                  result is Map<String, dynamic>) {
                                setState(() {
                                  selectedKategoriId = result['id'];
                                  selectedKategori = result;
                                });
                              }
                            },
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 13.w),
                              child: Row(
                                children: [
                                  if (selectedKategori != null) ...[
                                    Container(
                                      width: 35.w,
                                      height: 35.h,
                                      decoration: BoxDecoration(
                                        color: selectedKategori!['color'] ??
                                            Colors.blue,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Center(
                                        child: FaIcon(
                                          iconMap[selectedKategori![
                                                  'iconName']] ??
                                              FontAwesomeIcons.circle,
                                          color: Colors.white,
                                          size: 16.sp,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 12.h),
                                    Expanded(
                                      child: Text(
                                        selectedKategori!['label'] ?? '',
                                        style: TextStyle(
                                          fontSize: 16.sp,
                                          fontFamily: 'OpenSans 2',
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ] else ...[
                                    Expanded(
                                      child: Text(
                                        "Pilih Kategori",
                                        style: TextStyle(
                                          fontSize: 15.sp,
                                          fontFamily: 'OpenSans 2',
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Icon(Icons.category_rounded,
                                        size: 24.sp, color: Colors.black),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      SizedBox(height: 24.h),

                      // Jumlah Section
                      buildLabel("Jumlah"),
                      SizedBox(height: 12.h),
                      Container(
                        padding: EdgeInsets.all(4.r),
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey, width: 1),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black12,
                              blurRadius: 1,
                              offset: Offset(0, 2),
                            )
                          ],
                        ),
                        child: TextFormField(
                          controller: jumlahController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            TextInputFormatter.withFunction(formatCurrency)
                          ],
                          style: TextStyle(
                            fontFamily: 'OpenSans 2',
                            fontSize: 15.sp,
                            color: Colors.black,
                          ),
                          decoration: InputDecoration(
                              hintText: "Nominal",
                              hintStyle: TextStyle(
                                color: Colors.grey,
                                fontFamily: 'OpenSans 2',
                                fontSize: 15.sp,
                              ),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.all(16.r)),
                          onChanged: (val) {
                            final cleanVal =
                                val.replaceAll(RegExp(r'[^0-9]'), '');
                            setState(() {
                              jumlah = double.tryParse(cleanVal) ?? 0;
                            });
                          },
                        ),
                      ),

                      SizedBox(height: 24.h),

                      // Periode (Bulan-Tahun) Section
                      buildLabel("Periode"),
                      SizedBox(height: 12.h),
                      Container(
                        padding: EdgeInsets.all(4.r),
                        width: double.infinity,
                        height: 65.h,
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey, width: 1),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black12,
                              blurRadius: 1,
                              offset: Offset(0, 2),
                            )
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () async {
                              final result = await showBulanTahunPicker(
                                context: context,
                                initialDate: Selected,
                              );

                              if (result != null) {
                                setState(() {
                                  Selected = result;
                                });
                              }
                            },
                            child: Padding(
                              padding: EdgeInsets.all(16.r),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      formattedMonth,
                                      style: TextStyle(
                                        fontSize: 15.sp,
                                        fontFamily: 'OpenSans 2',
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.keyboard_arrow_down,
                                    color: Colors.black87,
                                    size: 24.sp,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      SizedBox(height: 40.h),

                      // Tambah Button
                      ElevatedButton(
                          onPressed: isSubmitting ? null : submitAnggaran,
                          style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF03346E),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: EdgeInsets.all(12.r)),
                          child: SizedBox(
                            height: 20.h,
                            child: Center(
                              child: isSubmitting
                                  ? SizedBox(
                                      width: 20.w,
                                      height: 20.h,
                                      child: const CircularProgressIndicator(
                                          color: Colors.white))
                                  : Text(
                                      "Tambah",
                                      style: TextStyle(
                                          fontSize: 16.sp,
                                          fontFamily: 'OpenSans',
                                          color: Colors.white),
                                    ),
                            ),
                          ))
                    ],
                  ),
                ),
              ));
        }));
  }

  Widget buildLabel(String text) {
    return Align(
        alignment: Alignment.topLeft,
        child: Text(
          text,
          style: TextStyle(
            fontSize: 16.sp,
            fontFamily: 'OpenSans',
            color: Colors.black,
          ),
        ));
  }
}
