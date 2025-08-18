import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import 'package:safespend/Tanggal/formatdate.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/cekinternet.dart';
import 'package:safespend/LOGIN/user_helper.dart';
class CreateUtang extends StatefulWidget {
  final String type;
  const CreateUtang({super.key, required this.type});

  @override
  State<CreateUtang> createState() => _CreateUtangState();
}

class _CreateUtangState extends State<CreateUtang> {
  String currentType = "Hutang";
  int jumlah = 0;
  String nama = "";
  String catatan = "";
  bool isSubmitting = false;
  DateTime selectedDateTime = DateTime.now();
  DateTime selectedDueDateTime = DateTime.now().add(const Duration(days: 7));
  TimeOfDay selectedTime = TimeOfDay.now();
  TimeOfDay selectedDueTime = TimeOfDay.now();

  final TextEditingController jumlahController = TextEditingController();
  final TextEditingController namaController = TextEditingController();
  final TextEditingController catatanController = TextEditingController();

  @override
  void initState() {
    super.initState();
    initializeDateFormatting('id_ID', null);
    // Initialize time from current DateTime
    selectedTime = TimeOfDay.fromDateTime(selectedDateTime);
    selectedDueTime = TimeOfDay.fromDateTime(selectedDueDateTime);
  }

  // Format currency like in BayarHutang
  String _formatCurrency(double amount) {
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: '',
      decimalDigits: 0,
    );
    return formatter.format(amount);
  }

  // Date picker like in BayarHutang
  Future<void> _selectDate({required bool isDueDate}) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: isDueDate ? selectedDueDateTime : selectedDateTime,
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF1E3A8A),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        if (isDueDate) {
          selectedDueDateTime = DateTime(
            picked.year,
            picked.month,
            picked.day,
            selectedDueTime.hour,
            selectedDueTime.minute,
          );
        } else {
          selectedDateTime = DateTime(
            picked.year,
            picked.month,
            picked.day,
            selectedTime.hour,
            selectedTime.minute,
          );
        }
      });
    }
  }

  Future<void> _selectTime({required bool isDueTime}) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: isDueTime ? selectedDueTime : selectedTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Color(0xFF1E3A8A),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        if (isDueTime) {
          selectedDueTime = picked;
          selectedDueDateTime = DateTime(
            selectedDueDateTime.year,
            selectedDueDateTime.month,
            selectedDueDateTime.day,
            picked.hour,
            picked.minute,
          );
        } else {
          selectedTime = picked;
          selectedDateTime = DateTime(
            selectedDateTime.year,
            selectedDateTime.month,
            selectedDateTime.day,
            picked.hour,
            picked.minute,
          );
        }
      });
    }
  }

  void showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

  Future<void> submitTransaction() async {
    if (isSubmitting) return; // Cegah submit dobel
    setState(() => isSubmitting = true); // Mulai proses

    final hasConnection = await hasInternetConnection();
    if (!hasConnection) {
      showError("Tidak ada koneksi internet, silakan coba lagi.");
      return;
    }

    final effectiveUid = await UserHelper.getEffectiveUserUid();
    if (effectiveUid == true || jumlah <= 0 || nama.isEmpty) {
      showError("Pastikan nama dan jumlah terisi");
      setState(() => isSubmitting = false); // Reset tombol
      return;
    }

    // DELAY SEDIKIT
    await Future.delayed(Duration(milliseconds: 300));

    final transactionId = const Uuid().v4();
    final doc = {
      'nama': nama,
      'jumlah': jumlah,
      'catatan': catatan,
      'tanggal_awal': Timestamp.fromDate(selectedDateTime),
      'tanggal_akhir': Timestamp.fromDate(selectedDueDateTime),
      'user_id': effectiveUid,
    };

    String collectionName = currentType == "Hutang" ? 'hutang' : 'piutang';

    try {
      await FirebaseFirestore.instance
          .collection(collectionName)
          .doc(transactionId)
          .set(doc);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Transaksi berhasil ditambahkan")),
      );
      // Tunggu sebentar sebelum keluar agar terlihat
      await Future.delayed(Duration(milliseconds: 700));

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      showError("Gagal menambahkan transaksi.");
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          'TAMBAH ${currentType.toUpperCase()}',
          style: TextStyle(
            fontFamily: 'OpenSans',
            fontSize: 20.sp,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xFF021526),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final screenWidth = constraints.maxWidth;
          return SingleChildScrollView(
            padding: EdgeInsets.all(30.r),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: screenWidth > 600 ? 500 : double.infinity.w,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ToggleButtons(
                      isSelected: [
                        currentType == "Hutang",
                        currentType == "Piutang"
                      ],
                      onPressed: (index) {
                        setState(() {
                          currentType = index == 0 ? "Hutang" : "Piutang";
                        });
                      },
                      borderRadius: BorderRadius.circular(20),
                      selectedColor: Colors.white,
                      fillColor: const Color(0xFF03346E),
                      color: Colors.grey,
                      constraints: BoxConstraints.expand(
                        width:
                            (screenWidth > 600 ? 250 : screenWidth / 2) - 35.w,
                        height: 50.h,
                      ),
                      children: [
                        Text("Hutang",
                            style: TextStyle(
                              fontFamily: 'OpenSans 1',
                              fontSize: 15.sp,
                            )),
                        Text("Piutang",
                            style: TextStyle(
                              fontFamily: 'OpenSans 1',
                              fontSize: 15.sp,
                            )),
                      ],
                    ),
                    SizedBox(height: 40.h),

                    buildLabel("Nama"),
                    SizedBox(height: 5.h),

                    buildInputContainer(
                      child: TextFormField(
                        style: TextStyle(
                            fontFamily: 'OpenSans 2', color: Colors.black),
                        controller: namaController,
                        decoration: InputDecoration(
                          hintText: "Nama",
                          hintStyle: TextStyle(
                            fontFamily: 'OpenSans 2',
                            color: Colors.grey,
                            fontSize: 15.sp,
                          ),
                          border: InputBorder.none,
                        ),
                        onChanged: (val) => nama = val,
                      ),
                    ),
                    SizedBox(height: 20.h),

                    buildLabel("Jumlah"),
                    SizedBox(height: 5.h),

                    buildInputContainer(
                      child: TextFormField(
                        style: TextStyle(fontFamily: 'OpenSans 2'),
                        controller: jumlahController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          hintText: "Nominal",
                          hintStyle: TextStyle(
                            fontFamily: 'OpenSans 2',
                            color: Colors.grey,
                            fontSize: 15.sp,
                          ),
                          border: InputBorder.none,
                        ),
                        onChanged: (value) {
                          // Format angka dengan titik pemisah ribuan seperti di BayarHutang
                          String formatted = value.replaceAll('.', '');
                          if (formatted.isNotEmpty) {
                            double amount = double.tryParse(formatted) ?? 0;
                            jumlah = amount.toInt();
                            String formattedAmount = _formatCurrency(amount);

                            jumlahController.value = TextEditingValue(
                              text: formattedAmount,
                              selection: TextSelection.collapsed(
                                offset: formattedAmount.length,
                              ),
                            );
                          } else {
                            jumlah = 0;
                          }
                        },
                      ),
                    ),
                    SizedBox(height: 20.h),

                    buildLabel("Catatan"),
                    SizedBox(height: 5.h),

                    buildInputContainer(
                      child: TextFormField(
                        style: TextStyle(fontFamily: 'OpenSans 2'),
                        controller: catatanController,
                        decoration: InputDecoration(
                          hintText: "Tambah Catatan (Opsional)",
                          hintStyle: TextStyle(
                            fontFamily: 'OpenSans 2',
                            color: Colors.grey,
                            fontSize: 15.sp,
                          ),
                          border: InputBorder.none,
                        ),
                        onChanged: (val) => catatan = val,
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // Pilih tanggal & jam awal dengan design seperti BayarHutang
                    buildLabel("Tanggal Awal"),
                    SizedBox(height: 5.h),
                    Row(
                      children: [
                        // Tanggal
                        Expanded(
                          flex: 2,
                          child: GestureDetector(
                            onTap: () => _selectDate(isDueDate: false),
                            child: Container(
                              padding: EdgeInsets.all(10.r),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey),
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.calendar_today,
                                    color: Colors.black,
                                    size: 20.sp,
                                  ),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: Text(
                                      formatDate(selectedDateTime),
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        SizedBox(width: 12.w),

                        // Waktu
                        Expanded(
                          flex: 1,
                          child: GestureDetector(
                            onTap: () => _selectTime(isDueTime: false),
                            child: Container(
                              padding: EdgeInsets.all(10.r),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey),
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.access_time,
                                    color: Colors.black,
                                    size: 20.sp,
                                  ),
                                  SizedBox(width: 8.w),
                                  Text(
                                    formatTimeOfDay(selectedTime),
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      color: Colors.black,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 20.h),

                    // Pilih tanggal & jam jatuh tempo dengan design seperti BayarHutang
                    buildLabel("Tanggal Jatuh Tempo"),
                    SizedBox(height: 5.h),

                    Row(
                      children: [
                        // Tanggal
                        Expanded(
                          flex: 2,
                          child: GestureDetector(
                            onTap: () => _selectDate(isDueDate: true),
                            child: Container(
                              padding: EdgeInsets.all(10.r),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey),
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.calendar_month,
                                    color: Colors.black,
                                    size: 20.sp,
                                  ),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: Text(
                                      formatDate(selectedDueDateTime),
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        SizedBox(width: 12.w),

                        // Waktu
                        Expanded(
                          flex: 1,
                          child: GestureDetector(
                            onTap: () => _selectTime(isDueTime: true),
                            child: Container(
                              padding: EdgeInsets.all(10.r),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey),
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.access_time_outlined,
                                    color: Colors.black,
                                    size: 20.sp,
                                  ),
                                  SizedBox(width: 8.w),
                                  Text(
                                    formatTimeOfDay(selectedDueTime),
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      color: Colors.black,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 30.h),

                    ElevatedButton(
                        onPressed: isSubmitting ? null : submitTransaction,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF03346E),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          padding: EdgeInsets.all(12.r),
                        ),
                        child: SizedBox(
                          height: 20.h,
                          child: Center(
                            child: isSubmitting
                                ? SizedBox(
                                    width: 20.w,
                                    height: 20.h,
                                    child: const CircularProgressIndicator(
                                        color: Colors.white))
                                : Text("Tambah",
                                    style: TextStyle(
                                      fontFamily: 'OpenSans',
                                      fontSize: 16.sp,
                                      color: Colors.white,
                                    )),
                          ),
                        ))
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget buildLabel(String title) => Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: TextStyle(fontSize: 16.sp, fontFamily: 'OpenSans'),
        ),
      );

  Widget buildInputContainer({required Widget child}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey),
        boxShadow: const [
          BoxShadow(color: Colors.black12, offset: Offset(0, 1))
        ],
      ),
      child: child,
    );
  }
}
