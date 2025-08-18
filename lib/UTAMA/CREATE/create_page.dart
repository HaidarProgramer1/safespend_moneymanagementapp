import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:safespend/UTAMA/CREATE/pilih_kategori.dart';
import 'package:uuid/uuid.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:safespend/UTAMA/PROFILE/CreateKategori/icon_map.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/cekinternet.dart';
import 'package:safespend/LOGIN/user_helper.dart';

class CreatePage extends StatefulWidget {
  final String type;
  const CreatePage({super.key, required this.type});

  @override
  State<CreatePage> createState() => _CreatePageState();
}

class _CreatePageState extends State<CreatePage> {
  late String currentType;
  String? selectedKategoriId;
  Map<String, dynamic>? selectedKategori;
  bool isSubmitting = false;

  double jumlah = 0;
  String catatan = "";
  DateTime selectedDateTime = DateTime.now();
  TimeOfDay selectedTime = TimeOfDay.now();
  final TextEditingController jumlahController = TextEditingController();
  final TextEditingController catatanController = TextEditingController();

  @override
  void initState() {
    super.initState();
    currentType = widget.type;
    initializeDateFormatting('id_ID', null);
    selectedTime = TimeOfDay.fromDateTime(selectedDateTime);
  }

  @override
  void dispose() {
    jumlahController.dispose();
    catatanController.dispose();
    super.dispose();
  }

  Future<bool> checkBudgetingLimit() async {
    final effectiveUid = await UserHelper.getEffectiveUserUid();
    if (effectiveUid == true ||
        selectedKategori == null ||
        currentType != "pengeluaran") {
      return true; // Lanjutkan jika tidak ada user, kategori, atau bukan pengeluaran
    }

    try {
      // Ambil budgeting untuk kategori dan bulan ini
      final currentMonth = selectedDateTime.month;
      final currentYear = selectedDateTime.year;

      final budgetQuery = await FirebaseFirestore.instance
          .collection('budgeting')
          .where('user_id', isEqualTo: effectiveUid)
          .where('kategori.id', isEqualTo: selectedKategori!['id'])
          .where('bulan', isEqualTo: currentMonth)
          .where('tahun', isEqualTo: currentYear)
          .get();

      if (budgetQuery.docs.isEmpty) {
        return true; // Tidak ada budgeting, lanjutkan
      }

      final budgetData = budgetQuery.docs.first.data();
      final budgetLimit = budgetData['jumlah_target'] as double;

      // Hitung total pengeluaran bulan ini untuk kategori yang sama
      final startOfMonth = DateTime(currentYear, currentMonth, 1);
      final endOfMonth = DateTime(currentYear, currentMonth + 1, 0, 23, 59, 59);

      final transactionsQuery = await FirebaseFirestore.instance
          .collection('transactions')
          .where('user_id', isEqualTo: effectiveUid)
          .where('type', isEqualTo: 'pengeluaran')
          .where('kategori.id', isEqualTo: selectedKategori!['id'])
          .where('waktu',
              isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth))
          .where('waktu', isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth))
          .get();

      double totalPengeluaran = 0;
      for (var doc in transactionsQuery.docs) {
        totalPengeluaran += (doc.data()['jumlah'] as num).toDouble();
      }

      // Cek apakah transaksi baru akan melebihi budget
      if (totalPengeluaran + jumlah > budgetLimit) {
        return await showBudgetWarningDialog(totalPengeluaran, budgetLimit);
      }

      return true;
    } catch (e) {
      return true;
    }
  }

  Future<bool> showBudgetWarningDialog(
      double currentSpent, double budgetLimit) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        final formatter = NumberFormat.currency(
            locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
        final newTotal = currentSpent + jumlah;
        final percentage = ((newTotal / budgetLimit) * 100).round();

        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded,
                  color: Colors.orange, size: 28.sp),
              SizedBox(width: 10.w),
              Text(
                'Peringatan Budget',
                style: TextStyle(
                  fontSize: 18.sp,
                  color: Colors.orange[800],
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Transaksi Anda melebihi budgeting!',
                style: TextStyle(fontSize: 16.sp),
              ),
              SizedBox(height: 15.h),
              Container(
                padding: EdgeInsets.all(12.r),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red[200]!),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Budget Limit:',
                            style: TextStyle(fontSize: 14.sp)),
                        Text(formatter.format(budgetLimit),
                            style: TextStyle(fontSize: 14)),
                      ],
                    ),
                    SizedBox(height: 5.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total Setelah Transaksi:',
                            style: TextStyle(fontSize: 14.sp)),
                        Text(formatter.format(newTotal),
                            style:
                                TextStyle(fontSize: 14.sp, color: Colors.red)),
                      ],
                    ),
                    SizedBox(height: 5.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Persentase:', style: TextStyle(fontSize: 14.sp)),
                        Text('$percentage%',
                            style:
                                TextStyle(fontSize: 14.sp, color: Colors.red)),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: 15.h),
              Text(
                'Apakah Anda yakin tetap ingin menambah transaksi?',
                style: TextStyle(fontSize: 14.sp, color: Colors.grey[700]),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Batal',
                style: TextStyle(color: Colors.grey[600], fontSize: 16.sp),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(
                'Lanjutkan',
                style: TextStyle(color: Colors.white, fontSize: 16.sp),
              ),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDateTime,
      firstDate: DateTime(1950),
      lastDate: DateTime(2100),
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
        selectedDateTime = DateTime(
          picked.year,
          picked.month,
          picked.day,
          selectedTime.hour,
          selectedTime.minute,
        );
      });
    }
  }

  Future<void> _selectTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: selectedTime,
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
        selectedTime = picked;
        selectedDateTime = DateTime(
          selectedDateTime.year,
          selectedDateTime.month,
          selectedDateTime.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  void showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

  Future<void> submitTransaction() async {
    if (isSubmitting) return;
    setState(() => isSubmitting = true);

    // Cek internet
    final hasConnection = await hasInternetConnection();
    if (!hasConnection) {
      showError("Tidak ada koneksi internet, silakan coba lagi.");
      return;
    }

    final effectiveUid = await UserHelper.getEffectiveUserUid();
    if (effectiveUid == true || selectedKategori == null || jumlah <= 0) {
      showError("Isi semua data dengan benar.");
      setState(() => isSubmitting = false); //RESET TOMBOL MENJADI TIDAK LOADING
      return;
    }

    // Validasi budgeting
    final canProceed = await checkBudgetingLimit();
    if (!canProceed) {
      setState(() => isSubmitting = false);
      return;
    }

    // DELAY SEDIKIT
    await Future.delayed(Duration(milliseconds: 300));

    final transactionId = const Uuid().v4();
    final doc = {
      'id': transactionId,
      'user_id': effectiveUid,
      'type': currentType,
      'kategori': {
        'id': selectedKategori!['id'],
        'nama': selectedKategori!['label'],
        'icon': selectedKategori!['iconName'] ?? '',
        'type': currentType,
        'color': (selectedKategori!['color'] as Color).value,
      },
      'jumlah': jumlah,
      'catatan': catatan,
      'waktu': Timestamp.fromDate(selectedDateTime),
      'createdAt': Timestamp.now(),
      'updatedAt': Timestamp.now(),
    };

    try {
      // Kirim data
      await FirebaseFirestore.instance
          .collection('transactions')
          .doc(transactionId)
          .set(doc);

      if (!mounted) return;

      // Tampilkan snackbar & tunggu animasinya sebentar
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
    final formattedDate =
        DateFormat("EEEE, d MMMM yyyy", "id_ID").format(selectedDateTime);
    final formattedTime = DateFormat("HH:mm").format(selectedDateTime);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          "TAMBAH TRANSAKSI",
          style: TextStyle(
              fontFamily: 'OpenSans', fontSize: 20.sp, color: Colors.white),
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
                        currentType == "pemasukan",
                        currentType == "pengeluaran",
                      ],
                      onPressed: (index) {
                        setState(() {
                          currentType =
                              index == 0 ? "pemasukan" : "pengeluaran";
                          selectedKategoriId = null;
                          selectedKategori = null;
                          jumlahController.clear();
                        });
                      },
                      borderRadius: BorderRadius.circular(15),
                      selectedColor: Colors.white,
                      fillColor: const Color(0xFF03346E),
                      color: Colors.grey,
                      constraints: BoxConstraints.expand(
                        width:
                            (screenWidth > 600 ? 250 : screenWidth / 2) - 35.w,
                        height: 50.h,
                      ),
                      children: [
                        Text("Pemasukan",
                            style: TextStyle(
                                fontSize: 15.sp, fontFamily: 'OpenSans 1')),
                        Text("Pengeluaran",
                            style: TextStyle(
                                fontSize: 15.sp, fontFamily: 'OpenSans 1')),
                      ],
                    ),
                    SizedBox(height: 40.h),
                    buildLabel("Kategori"),
                    SizedBox(height: 8.h),
                    Container(
                      height: 65.h,
                      padding: EdgeInsets.symmetric(horizontal: 12.w),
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
                      child: InkWell(
                        onTap: () async {
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PilihKategori(type: currentType),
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
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: () {
                            if (selectedKategori != null) {
                              final iconName = selectedKategori!['iconName'];
                              final iconData =
                                  iconMap[iconName] ?? FontAwesomeIcons.circle;
                              final iconColor =
                                  selectedKategori!['color'] ?? Colors.blue;

                              return [
                                Container(
                                  width: 35.w,
                                  height: 35.h,
                                  decoration: BoxDecoration(
                                    color: iconColor,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Center(
                                    child: FaIcon(iconData,
                                        color: Colors.white, size: 16.sp),
                                  ),
                                ),
                                SizedBox(width: 16.w),
                                Expanded(
                                  child: Text(
                                    selectedKategori!['label'] ?? '',
                                    style: TextStyle(
                                      fontSize: 16.sp,
                                      fontFamily: 'OpenSans 2',
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                ),
                              ];
                            } else {
                              return [
                                SizedBox(width: 5.w),
                                Text(
                                  "Pilih Kategori",
                                  style: TextStyle(
                                      fontSize: 15.sp,
                                      color: Colors.grey,
                                      fontFamily: 'OpenSans 2'),
                                ),
                                const Spacer(),
                                Icon(Icons.category_rounded,
                                    size: 24.sp, color: Colors.black),
                              ];
                            }
                          }(),
                        ),
                      ),
                    ),
                    SizedBox(height: 20.h),
                    buildLabel("Jumlah"),
                    SizedBox(height: 8.h),
                    buildInputContainer(
                      child: TextFormField(
                        style: TextStyle(
                            fontFamily: 'opensans 2',
                            color: Colors.black,
                            fontSize: 15.sp),
                        controller: jumlahController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [CurrencyInputFormatter()],
                        decoration: InputDecoration(
                            hintText: "Nominal",
                            hintStyle: TextStyle(
                              fontFamily: 'OpenSans 2',
                              color: Colors.grey,
                              fontSize: 15.sp,
                            ),
                            border: InputBorder.none),
                        onChanged: (val) {
                          final cleanVal =
                              val.replaceAll(RegExp(r'[^0-9]'), '');
                          setState(() {
                            jumlah = double.tryParse(cleanVal) ?? 0;
                          });
                        },
                      ),
                    ),
                    SizedBox(height: 20.h),
                    buildLabel("Catatan"),
                    SizedBox(height: 8.h),
                    buildInputContainer(
                      child: TextFormField(
                        style: TextStyle(
                          fontFamily: 'OpenSans 2',
                          fontSize: 15.sp,
                          color: Colors.black,
                        ),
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
                    buildLabel("Tanggal"),
                    SizedBox(height: 8.h),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _selectDate,
                            icon: Icon(Icons.calendar_today,
                                size: 15.sp, color: Colors.black),
                            label: Text(formattedDate,
                                style: const TextStyle(color: Colors.black)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.grey[50],
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                              side: const BorderSide(color: Colors.grey),
                            ),
                          ),
                        ),
                        SizedBox(width: 10.w),
                        ElevatedButton.icon(
                          onPressed: _selectTime,
                          icon: Icon(Icons.access_time,
                              size: 15.sp, color: Colors.black),
                          label: Text(formattedTime,
                              style: const TextStyle(color: Colors.black)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.grey[50],
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                            side: const BorderSide(color: Colors.grey),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 20.h),
                    ElevatedButton(
                      onPressed: isSubmitting ? null : submitTransaction,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF03346E),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                      ),
                      child: SizedBox(
                        height: 20.h,
                        child: Center(
                          child: isSubmitting
                              ? SizedBox(
                                  width: 15.w,
                                  height: 15.h,
                                  child: const CircularProgressIndicator(
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  "Tambah",
                                  style: TextStyle(
                                    fontSize: 16.sp,
                                    color: Colors.white,
                                    fontFamily: 'OpenSans',
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget buildLabel(String text) {
    return Align(
      alignment: Alignment.centerLeft,
      child:
          Text(text, style: TextStyle(fontSize: 16.sp, fontFamily: 'OpenSans')),
    );
  }

  Widget buildInputContainer({required Widget child}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 4.h),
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
      child: child,
    );
  }
}

// Formatter untuk format input ke bentuk mata uang Rupiah
class CurrencyInputFormatter extends TextInputFormatter {
  final NumberFormat _formatter =
      NumberFormat.currency(locale: 'id_ID', symbol: '', decimalDigits: 0);

  @override
  TextEditingValue formatEditUpdate(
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
}
