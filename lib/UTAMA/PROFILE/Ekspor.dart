import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:safespend/Tanggal/kalender.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/LOGIN/user_helper.dart';

class ExportDataPage extends StatefulWidget {
  @override
  _ExportDataPageState createState() => _ExportDataPageState();
}

class _ExportDataPageState extends State<ExportDataPage> {
  int selectedYear = DateTime.now().year;
  int? selectedMonth;
  DateTime? startDateRange;
  DateTime? endDateRange;

  late FixedExtentScrollController yearScrollController;
  String? userId; // Ubah dari langsung ambil FirebaseAuth
  final currencyFormatter =
      NumberFormat.currency(locale: 'id', symbol: 'Rp. ', decimalDigits: 0);
  final dateFormatter = DateFormat('yyyy-MM-dd');

  @override
  void initState() {
    super.initState();
    yearScrollController =
        FixedExtentScrollController(initialItem: selectedYear - 1900);
    _initializeUserId(); // Initialize userId menggunakan UserHelper
  }

  // Method baru untuk initialize userId
  Future<void> _initializeUserId() async {
    try {
      final effectiveUid = await UserHelper.getEffectiveUserUid();
      setState(() {
        userId = effectiveUid;
      });
    } catch (e) {
      print('Error initializing user ID: $e');
      // Fallback ke current user jika error
      setState(() {
        userId = FirebaseAuth.instance.currentUser?.uid;
      });
    }
  }

  double parseDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is int) return value.toDouble();
    if (value is double) return value;
    return double.tryParse(value.toString()) ?? 0.0;
  }

  String formatCurrency(double value) {
    return 'Rp. ${NumberFormat("#,###", "id").format(value)}';
  }

  bool isInRange(DateTime target, DateTime start, DateTime end) {
    return !target.isBefore(start) && !target.isAfter(end);
  }

  Future<void> exportData() async {
    // Pastikan userId sudah terinisialisasi
    if (userId == null || userId!.isEmpty) {
      await _initializeUserId();
      if (userId == null || userId!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: User tidak terdeteksi')),
        );
        return;
      }
    }

    if (startDateRange == null || endDateRange == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('Silakan pilih Tanggal Awal dan Akhir terlebih dahulu')),
      );
      return;
    }

    DateTime adjustedStart = DateTime(
        startDateRange!.year, startDateRange!.month, startDateRange!.day);
    DateTime adjustedEnd = DateTime(
        endDateRange!.year, endDateRange!.month, endDateRange!.day, 23, 59, 59);

    bool hasPermission = await requestStoragePermission();
    if (!hasPermission) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Izin penyimpanan ditolak')),
      );
      return;
    }

    try {
      var excel = Excel.createExcel();
      excel.delete('Sheet1');

      Sheet transaksiSheet = excel['Transaksi'];
      Sheet hutangPiutangSheet = excel['HutangPiutang'];

      CellStyle headerStyle = CellStyle(
        backgroundColorHex: "#0xFF0074D9",
        fontColorHex: "#0xFFFFFFFF",
        bold: true,
        horizontalAlign: HorizontalAlign.Left,
      );
      CellStyle contentStyle = CellStyle(horizontalAlign: HorizontalAlign.Left);

      // Ambil semua data sekaligus
      List<Map<String, dynamic>> transaksiList =
          await getTransaksi(adjustedStart, adjustedEnd);
      List<Map<String, dynamic>> hutangList = await getHutangPiutang('hutang');
      List<Map<String, dynamic>> piutangList =
          await getHutangPiutang('piutang');

      if (transaksiList.isEmpty && hutangList.isEmpty && piutangList.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Tidak ada transaksi pada tanggal tersebut')),
        );
        return;
      }

      // ================= Transaksi Sheet =================
      if (transaksiList.isNotEmpty) {
        transaksiSheet.appendRow([
          "Laporan Transaksi Tanggal ${DateFormat('dd MMMM yyyy', 'id').format(adjustedStart)} - ${DateFormat('dd MMMM yyyy', 'id').format(adjustedEnd)}"
        ]);

        transaksiSheet.appendRow(
            ['No', 'Tanggal', 'Kategori', 'Pemasukan', 'Pengeluaran']);
        transaksiSheet.row(1).forEach((cell) => cell?.cellStyle = headerStyle);

        transaksiList.sort((a, b) => b['tanggal'].compareTo(a['tanggal']));
        int no = 1;
        double totalPemasukan = 0;
        double totalPengeluaran = 0;
        String? currentMonthYear;

        for (var data in transaksiList) {
          String monthYear =
              DateFormat('MMMM yyyy', 'id').format(data['tanggal']);
          if (currentMonthYear != null && currentMonthYear != monthYear) {
            transaksiSheet.appendRow([]);
          }
          currentMonthYear = monthYear;

          double pemasukan = parseDouble(data['pemasukan']);
          double pengeluaran = parseDouble(data['pengeluaran']);
          totalPemasukan += pemasukan;
          totalPengeluaran += pengeluaran;

          transaksiSheet.appendRow([
            no++,
            dateFormatter.format(data['tanggal']),
            data['kategori'],
            pemasukan > 0 ? formatCurrency(pemasukan) : '-',
            pengeluaran > 0 ? formatCurrency(pengeluaran) : '-',
          ]);
        }

        transaksiSheet.appendRow([]);
        transaksiSheet.appendRow([
          '',
          '',
          'TOTAL',
          formatCurrency(totalPemasukan),
          formatCurrency(totalPengeluaran)
        ]);
        transaksiSheet.appendRow([
          '',
          '',
          'Saldo Selama Rentang Tanggal',
          '',
          formatCurrency(totalPemasukan - totalPengeluaran)
        ]);

        for (var row in transaksiSheet.rows) {
          for (var cell in row) {
            cell?.cellStyle = contentStyle;
          }
        }
      }

      // ================= Hutang Piutang Sheet =================
      hutangPiutangSheet.appendRow([
        'No',
        'Nama',
        'Catatan',
        'Jumlah',
        'Tanggal Awal',
        'Tanggal Akhir',
        'Tipe',
        'Pembayaran'
      ]);
      hutangPiutangSheet
          .row(0)
          .forEach((cell) => cell?.cellStyle = headerStyle);

      await _tulisHutangPiutangSheet(
          hutangPiutangSheet, hutangList, 'Hutang', adjustedStart, adjustedEnd);
      await _tulisHutangPiutangSheet(hutangPiutangSheet, piutangList, 'Piutang',
          adjustedStart, adjustedEnd);

      for (var row in hutangPiutangSheet.rows) {
        for (var cell in row) {
          cell?.cellStyle = contentStyle;
        }
      }

      // Simpan file
      Directory directory;
      if (Platform.isAndroid) {
        directory = Directory('/storage/emulated/0/Download');
      } else {
        directory = await getApplicationDocumentsDirectory();
      }

      String filePath = '${directory.path}/FullExportExcel.xlsx';
      File(filePath)
        ..createSync(recursive: true)
        ..writeAsBytesSync(excel.encode()!);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Berhasil disimpan di: $filePath')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal ekspor data: $e')),
      );
    }
  }

  Future<void> _tulisHutangPiutangSheet(
    Sheet sheet,
    List<Map<String, dynamic>> dataList,
    String tipe,
    DateTime start,
    DateTime end,
  ) async {
    int no = sheet.maxRows;

    for (var data in dataList) {
      DateTime tanggalAwal = (data['tanggal_awal'] as Timestamp).toDate();
      DateTime? tanggalAkhir = data['tanggal_akhir'] is Timestamp
          ? (data['tanggal_akhir'] as Timestamp).toDate()
          : null;

      bool inAwal = isInRange(tanggalAwal, start, end);
      bool inAkhir =
          tanggalAkhir != null && isInRange(tanggalAkhir, start, end);

      List<String> pembayaranList = [];
      bool adaPembayaranDalamRange = false;

      data.forEach((key, value) {
        if (key.startsWith('bayar') && value is Map<String, dynamic>) {
          if (value['tanggal'] is Timestamp) {
            DateTime bayarTanggal = (value['tanggal'] as Timestamp).toDate();
            if (isInRange(bayarTanggal, start, end)) {
              adaPembayaranDalamRange = true;
              double bayarJumlah = parseDouble(value['jumlah']);
              pembayaranList.add(
                  "${dateFormatter.format(bayarTanggal)} : ${formatCurrency(bayarJumlah)}");
            }
          }
        }
      });

      if (!(inAwal || inAkhir || adaPembayaranDalamRange)) continue;

      sheet.appendRow([
        no++,
        data['nama'] ?? '',
        data['catatan'] ?? '',
        formatCurrency(parseDouble(data['jumlah'])),
        dateFormatter.format(tanggalAwal),
        tanggalAkhir != null ? dateFormatter.format(tanggalAkhir) : '-',
        tipe,
        pembayaranList.isNotEmpty ? pembayaranList.join(', ') : '-',
      ]);
    }
  }

  Future<List<Map<String, dynamic>>> getHutangPiutang(String collection) async {
    List<Map<String, dynamic>> list = [];

    QuerySnapshot snapshot = await FirebaseFirestore.instance
        .collection(collection)
        .where('user_id', isEqualTo: userId)
        .orderBy('tanggal_awal', descending: true)
        .get();

    for (var doc in snapshot.docs) {
      var data = doc.data() as Map<String, dynamic>;
      if (data['tanggal_awal'] is Timestamp) {
        DateTime tanggalAwal = (data['tanggal_awal'] as Timestamp).toDate();
        if (tanggalAwal.isBefore(startDateRange!) ||
            tanggalAwal.isAfter(endDateRange!)) {
          // Cek apakah ada cicilan dalam rentang tanggal
          bool adaPembayaranDalamRange = false;
          data.forEach((key, value) {
            if (key.startsWith('bayar') && value is Map<String, dynamic>) {
              if (value['tanggal'] is Timestamp) {
                DateTime bayarTanggal =
                    (value['tanggal'] as Timestamp).toDate();
                if (!bayarTanggal.isBefore(startDateRange!) &&
                    !bayarTanggal.isAfter(endDateRange!)) {
                  adaPembayaranDalamRange = true;
                }
              }
            }
          });

          if (!adaPembayaranDalamRange) continue;
        }

        // Cek apakah ada cicilan dalam range
        bool adaPembayaranDalamRange = false;
        data.forEach((key, value) {
          if (key.startsWith('bayar') && value is Map<String, dynamic>) {
            if (value['tanggal'] is Timestamp) {
              DateTime bayarTanggal = (value['tanggal'] as Timestamp).toDate();
              if (!bayarTanggal.isBefore(startDateRange!) &&
                  !bayarTanggal.isAfter(endDateRange!)) {
                adaPembayaranDalamRange = true;
              }
            }
          }
        });

        if (!adaPembayaranDalamRange && tanggalAwal.isAfter(endDateRange!))
          continue;

        list.add(data);
      }
    }
    return list;
  }

  Future<List<Map<String, dynamic>>> getTransaksi(
      DateTime start, DateTime end) async {
    List<Map<String, dynamic>> transaksiList = [];

    QuerySnapshot snapshot = await FirebaseFirestore.instance
        .collection('transactions')
        .where('user_id', isEqualTo: userId)
        .get();

    for (var doc in snapshot.docs) {
      var data = doc.data() as Map<String, dynamic>;
      if (data['waktu'] is Timestamp) {
        DateTime tanggal = (data['waktu'] as Timestamp).toDate();
        if (!isInRange(tanggal, start, end)) continue;

        String kategori = data['kategori']?['nama'] ?? '';
        double jumlah = parseDouble(data['jumlah']);
        String type = data['type'] ?? '';

        transaksiList.add({
          'tanggal': tanggal,
          'kategori': kategori,
          'pemasukan': type == 'pemasukan' ? jumlah : 0,
          'pengeluaran': type == 'pengeluaran' ? jumlah : 0,
        });
      }
    }
    return transaksiList;
  }

  Future<void> generateHutangPiutangSheet(Sheet sheet, String collection,
      String tipe, DateTime start, DateTime end) async {
    int no = sheet.maxRows;
    QuerySnapshot snapshot = await FirebaseFirestore.instance
        .collection(collection)
        .where('user_id', isEqualTo: userId)
        .orderBy('tanggal_awal', descending: true)
        .get();

    for (var doc in snapshot.docs) {
      var data = doc.data() as Map<String, dynamic>;
      if (data['tanggal_awal'] is! Timestamp) continue;
      DateTime tanggalAwal = (data['tanggal_awal'] as Timestamp).toDate();

      DateTime? tanggalAkhir = data['tanggal_akhir'] is Timestamp
          ? (data['tanggal_akhir'] as Timestamp).toDate()
          : null;
      bool inAwal = isInRange(tanggalAwal, start, end);
      bool inAkhir =
          tanggalAkhir != null && isInRange(tanggalAkhir, start, end);

      List<String> pembayaranList = [];
      bool adaPembayaranDalamRange = false;

      data.forEach((key, value) {
        if (key.startsWith('bayar') && value is Map<String, dynamic>) {
          if (value['tanggal'] is Timestamp) {
            DateTime bayarTanggal = (value['tanggal'] as Timestamp).toDate();
            if (isInRange(bayarTanggal, start, end)) {
              adaPembayaranDalamRange = true;
              double bayarJumlah = parseDouble(value['jumlah']);
              pembayaranList.add(
                  "${dateFormatter.format(bayarTanggal)} : ${formatCurrency(bayarJumlah)}");
            }
          }
        }
      });

      if (!(inAwal || inAkhir || adaPembayaranDalamRange)) continue;

      sheet.appendRow([
        no++,
        data['nama'] ?? '',
        data['catatan'] ?? '',
        formatCurrency(parseDouble(data['jumlah'])),
        dateFormatter.format(tanggalAwal),
        tanggalAkhir != null ? dateFormatter.format(tanggalAkhir) : '-',
        tipe,
        pembayaranList.isNotEmpty ? pembayaranList.join(', ') : '-',
      ]);
    }
  }

  Future<bool> requestStoragePermission() async {
    if (Platform.isAndroid) {
      PermissionStatus status =
          await Permission.manageExternalStorage.request();
      if (status.isGranted) return true;
      status = await Permission.storage.request();
      return status.isGranted;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          "Ekspor Data",
          style: TextStyle(
            color: Colors.white,
            fontSize: 20.sp,
            fontFamily: 'OpenSans',
          ),
        ),
        backgroundColor: Color(0xFF021526),
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: Center(
        child: Padding(
            padding: EdgeInsets.all(20.r),
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(
                width: double.infinity,
                child: Column(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Tanggal Awal
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: startDateRange == null
                                ? Colors.white
                                : Colors.blue[900],
                          ),
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              DateTime? date = await Kalender(
                                context: context,
                                initialDate: DateTime.now(),
                                firstDate: DateTime(1900),
                                lastDate: DateTime(2100),
                              );
                              if (date != null) {
                                setState(() {
                                  startDateRange = date;
                                  if (endDateRange != null &&
                                      endDateRange!.isBefore(date)) {
                                    endDateRange = date;
                                  }
                                });
                              }
                            },
                            icon: Icon(Icons.calendar_today,
                                color: startDateRange == null
                                    ? Colors.black
                                    : Colors.white),
                            label: Text(
                              startDateRange == null
                                  ? 'Tanggal Awal'
                                  : DateFormat('dd-MM-yyyy')
                                      .format(startDateRange!),
                              style: TextStyle(
                                color: startDateRange == null
                                    ? Colors.black
                                    : Colors.white,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: Colors.grey[400]!),
                              backgroundColor: startDateRange == null
                                  ? Colors.grey[200]
                                  : Colors.blue[900],
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: EdgeInsets.all(14.r),
                            ),
                          ),
                        ),
                        SizedBox(height: 15.h),

                        // Tanggal Akhir
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: endDateRange == null
                                ? Colors.white
                                : Colors.blue[900],
                          ),
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              DateTime? date = await Kalender(
                                context: context,
                                initialDate: startDateRange ?? DateTime.now(),
                                firstDate: startDateRange ?? DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (date != null) {
                                setState(() {
                                  endDateRange = date;
                                });
                              }
                            },
                            icon: Icon(Icons.calendar_today,
                                color: endDateRange == null
                                    ? Colors.black
                                    : Colors.white),
                            label: Text(
                              endDateRange == null
                                  ? 'Tanggal Akhir'
                                  : DateFormat('dd-MM-yyyy')
                                      .format(endDateRange!),
                              style: TextStyle(
                                color: endDateRange == null
                                    ? Colors.black
                                    : Colors.white,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: Colors.grey[400]!),
                              backgroundColor: endDateRange == null
                                  ? Colors.grey[200]
                                  : Colors.blue[900],
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: EdgeInsets.all(14.r),
                            ),
                          ),
                        ),

                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () {
                              setState(() {
                                startDateRange = null;
                                endDateRange = null;
                                selectedMonth = null;
                                selectedYear = DateTime.now().year;
                                yearScrollController
                                    .jumpToItem(selectedYear - 1900);
                              });
                            },
                            icon: Icon(Icons.refresh,
                                size: 18.sp, color: Colors.red),
                            label: Text(
                              "Reset Filter",
                              style:
                                  TextStyle(color: Colors.red, fontSize: 14.sp),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: 20.h),
              Container(
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: exportData,
                    icon: Icon(
                      Icons.download,
                      color: Colors.white,
                      size: 18.sp,
                    ),
                    label: Text("EKSPOR EXCEL",
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 15.sp,
                            fontFamily: 'OpenSans')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(0xFF03346E),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
            ])),
      ),
    );
  }
}