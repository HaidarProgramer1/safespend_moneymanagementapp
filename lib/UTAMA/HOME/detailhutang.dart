import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:safespend/UTAMA/HOME/bayarhutang.dart';
import 'package:safespend/UTAMA/HOME/edithutang.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/floating.dart';
import 'package:safespend/cekinternet.dart';

class Detailhutang extends StatefulWidget {
  final Map<String, dynamic> transactionData;
  final String jenisTransaksi;

  const Detailhutang({
    Key? key,
    required this.transactionData,
    required this.jenisTransaksi,
  }) : super(key: key);

  @override
  State<Detailhutang> createState() => _DetailHutangPageState();
}

class _DetailHutangPageState extends State<Detailhutang>
    with FloatingButtonMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GlobalKey<RefreshIndicatorState> _refreshIndicatorKey =
      GlobalKey<RefreshIndicatorState>();

  Map<String, dynamic> transactionData = {};
  bool isLoading = true;
  List<Map<String, dynamic>> paymentHistory = [];

  @override
  void initState() {
    super.initState();
    transactionData = widget.transactionData;
    fetchLatestData();
  }

  int safeToInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  double safeToDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  void showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

  Future<void> HapusHistoryFungsi(String paymentField) async {
    final hasConnection = await hasInternetConnection();
    if (!hasConnection) {
      showError("Tidak ada koneksi internet. Coba lagi nanti.");
      return;
    }
    try {
      //FUNGSI UNTUK MENCARI HISTORY APAKAH ADA ATAU TIDAK

      DocumentSnapshot doc = await _firestore
          .collection(widget.jenisTransaksi)
          .doc(transactionData['id'])
          .get();

      if (!doc.exists) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dokumen tidak ditemukan')),
        );
        return;
      }

      Map<String, dynamic> currentData = doc.data() as Map<String, dynamic>;

      if (!currentData.containsKey(paymentField)) {
        Navigator.of(context).pop(); // Close loading
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pembayaran tidak ditemukan')),
        );
        return;
      }

      // iapkan data update dan cek status lunas
      Map<String, dynamic> updateData = {
        paymentField: FieldValue.delete(), // Hapus field payment tertentu
      };

      // CEK DAN HAPUS STATUS LUNAS JIKA ADA
      if (currentData.containsKey('status') &&
          currentData['status'] == 'lunas') {
        // Hitung total pembayaran setelah penghapusan
        double totalPaymentsAfterDelete = 0.0;
        double jumlahAwal = (currentData['jumlah'] ?? 0).toDouble();

        // Hitung total dari semua pembayaran kecuali yang akan dihapus
        currentData.forEach((key, value) {
          if (key.startsWith('bayar') && key != paymentField && value is Map) {
            totalPaymentsAfterDelete += (value['jumlah'] ?? 0).toDouble();
          }
        });

        // Jika setelah penghapusan total pembayaran < jumlah awal, hapus status lunas
        if (totalPaymentsAfterDelete < jumlahAwal) {
          updateData['status'] = FieldValue.delete();
        }
      }

      await _firestore
          .collection(widget.jenisTransaksi)
          .doc(transactionData['id'])
          .update(updateData);

      await fetchLatestData();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.green,
          content: Text('Pembayaran berhasil dihapus'),
        ),
      );
    } catch (e) {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }

      print('Error deleting payment: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error menghapus pembayaran: $e')),
      );
    }
  }

  void HapusHistory(String paymentField, double amount) {
    showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
          ),
          contentPadding: EdgeInsets.fromLTRB(24, 20, 24, 0.r),
          content: SizedBox(
            height: 80.h,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hapus Pembayaran',
                  style: TextStyle(
                    fontFamily: 'SfPro',
                    fontSize: 20.sp,
                  ),
                ),
                SizedBox(height: 12.h),
                const Text(
                  'Apakah anda yakin ingin menghapus history pembayaran ini?',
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
              onPressed: () {
                Navigator.pop(context, true);
              },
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
        );
      },
    ).then((confirmed) {
      if (confirmed == true) {
        HapusHistoryFungsi(paymentField);
      }
    });
  }

  Future<void> fetchLatestData() async {
    setState(() {
      isLoading = true;
    });

    try {
      DocumentSnapshot doc = await _firestore
          .collection(widget.jenisTransaksi)
          .doc(transactionData['id'])
          .get();

      if (doc.exists) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

        List<Map<String, dynamic>> history = [];
        data.forEach((key, value) {
          if (key.startsWith('bayar') && key != 'bayar' && value is Map) {
            history.add({
              'field': key,
              'jumlah': value['jumlah'] ?? 0,
              'tanggal': value['tanggal'],
            });
          }
        });

        // Sort bayar number (bayar1, bayar2, dll.)
        history.sort((a, b) {
          int aNum = int.tryParse(a['field'].substring(5)) ?? 0;
          int bNum = int.tryParse(b['field'].substring(5)) ?? 0;
          return aNum.compareTo(bNum);
        });

        setState(() {
          transactionData = {
            'id': doc.id,
            ...data,
          };
          paymentHistory = history;
          isLoading = false;
        });
      }
    } catch (e) {
      print('Error fetching latest data: $e');
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _handleRefresh() async {
    await fetchLatestData();
  }

  String formatCurrency(dynamic amount) {
    final int intAmount = (amount is double) ? amount.toInt() : (amount ?? 0);
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp.',
      decimalDigits: 0,
    );
    return formatter.format(intAmount).replaceAll(',', '.');
  }

  String formatDate(dynamic timestamp) {
    if (timestamp == null) return '';

    DateTime date;
    if (timestamp is Timestamp) {
      date = timestamp.toDate();
    } else if (timestamp is String) {
      date = DateTime.parse(timestamp);
    } else {
      return '';
    }

    return DateFormat('EEEE, dd MMMM yyyy HH:mm', 'id_ID').format(date);
  }

  Widget getStatusWidget(double screenWidth) {
    final int jumlahAwal = transactionData['jumlah'] ?? 0;
    final double terbayar = paymentHistory.fold(0.0, (sum, payment) {
      return sum + (payment['jumlah'] ?? 0).toDouble();
    });

    DateTime? tanggalAkhir = transactionData['tanggal_akhir'] != null
        ? (transactionData['tanggal_akhir'] is Timestamp
            ? (transactionData['tanggal_akhir'] as Timestamp).toDate()
            : DateTime.parse(transactionData['tanggal_akhir']))
        : null;

    // Sudah lunas
    if (terbayar >= jumlahAwal) {
      return buildStatusBadge(
          screenWidth, 'Lunas', Colors.green, Icons.check_circle_sharp);
    }

    // Masih ada hutang
    if (tanggalAkhir != null) {
      final DateTime now = DateTime.now();
      final Duration difference = tanggalAkhir.difference(now);

      if (difference.inDays <= 1) {
        // WARNING jika tinggal 1 hari atau sudah lewat
        return buildStatusBadge(screenWidth, 'Warning Belum Lunas', Colors.red,
            Icons.warning_rounded);
      }
    }

    // Aman (masih ada sisa waktu)
    return buildStatusBadge(
        screenWidth, 'Belum Lunas', Colors.orange, Icons.timer);
  }

  Widget buildStatusBadge(
      double screenWidth, String text, Color color, IconData icon) {
    return Container(
      padding: EdgeInsets.all(8.r),
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 1,
            offset: Offset(0, 2),
          ),
        ],
        color: color,
        borderRadius: BorderRadius.circular(15.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 15.sp),
          SizedBox(width: 4.w),
          Text(
            text,
            style: TextStyle(
                color: Colors.white, fontSize: 12.sp, fontFamily: 'Montserrat'),
          ),
        ],
      ),
    );
  }

  double getProgressPercentage() {
    // Gunakan jumlah sebagai jumlah awal (karena jumlah tidak berubah saat hapus pembayaran)
    final double jumlahAwal = (transactionData['jumlah'] ?? 0).toDouble();

    if (jumlahAwal == 0) return 0.0;

    double totalPayments = 0.0;
    paymentHistory.forEach((payment) {
      totalPayments += (payment['jumlah'] ?? 0).toDouble();
    });

    return totalPayments / jumlahAwal;
  }

  Future<void> HapusHutangPiutang() async {
    final hasConnection = await hasInternetConnection();
    if (!hasConnection) {
      showError("Tidak ada koneksi internet. Coba lagi nanti.");
      return;
    }
    try {
      await _firestore
          .collection(widget.jenisTransaksi)
          .doc(transactionData['id'])
          .delete();

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error menghapus transaksi: $e')),
      );
    }
  }

  void DeleteHutang() {
    showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
          ),
          contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
          content: SizedBox(
            height: MediaQuery.of(context).size.height * 0.09,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hapus Transaksi',
                  style: TextStyle(
                    fontFamily: 'SfPro',
                    fontSize: 20.sp,
                  ),
                ),
                SizedBox(height: 12.h),
                Text(
                  'Apakah anda yakin ingin menghapus transaksi ini?',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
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
              onPressed: () => Navigator.of(context).pop(true),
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
        );
      },
    ).then((confirmed) {
      if (confirmed == true) {
        HapusHutangPiutang();
      }
    });
  }

  Widget buildPaymentHistory(
    double screenWidth,
  ) {
    if (paymentHistory.isEmpty) {
      return SizedBox.shrink();
    }

    Map<String, List<Map<String, dynamic>>> groupedPayments = {};

    for (var payment in paymentHistory) {
      DateTime paymentDate;
      if (payment['tanggal'] is Timestamp) {
        paymentDate = (payment['tanggal'] as Timestamp).toDate();
      } else if (payment['tanggal'] is String) {
        paymentDate = DateTime.parse(payment['tanggal']);
      } else {
        paymentDate = DateTime.now();
      }

      String dateKey = DateFormat('yyyy-MM-dd').format(paymentDate);
      if (!groupedPayments.containsKey(dateKey)) {
        groupedPayments[dateKey] = [];
      }
      groupedPayments[dateKey]!.add(payment);
    }

    // Sort dates descending (newest first)
    List<String> sortedDates = groupedPayments.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    List<Widget> containers = [];

    for (String dateKey in sortedDates) {
      DateTime date = DateTime.parse(dateKey);
      List<Map<String, dynamic>> dayPayments = groupedPayments[dateKey]!;

      containers.add(Container(
        margin: EdgeInsets.only(bottom: 18.h),
        padding: EdgeInsets.all(18.r),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey, width: 0.3),
          color: Colors.white,
          borderRadius: BorderRadius.circular(12.r),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              spreadRadius: 1,
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header dengan tanggal
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(10.r),
              child: Text(
                DateFormat('EEEE', 'id_ID').format(date),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 16.sp,
                    color: Colors.black87,
                    fontFamily: 'Montserrat'),
              ),
            ),

            const Divider(
              height: 1,
              thickness: 1,
              color: Color(0xFFEEEEEE),
            ),

            SizedBox(height: 13.h),

            Text(
              DateFormat('dd MMM yyyy', 'id_ID').format(date),
              style: TextStyle(
                  fontSize: 13.sp, color: Colors.grey, fontFamily: 'OpenSans'),
            ),

            // Payment for this day
            ...dayPayments.map((payment) {
              DateTime paymentDateTime;
              if (payment['tanggal'] is Timestamp) {
                paymentDateTime = (payment['tanggal'] as Timestamp).toDate();
              } else if (payment['tanggal'] is String) {
                paymentDateTime = DateTime.parse(payment['tanggal']);
              } else {
                paymentDateTime = DateTime.now();
              }

              String timeString = DateFormat('HH:mm').format(paymentDateTime);

              bool isHutang = widget.jenisTransaksi == 'hutang';
              String paymentText =
                  isHutang ? 'Bayar Hutang' : ' Piutang Terbayar';
              String amountPrefix = isHutang ? '- ' : '+ ';
              Color amountColor = isHutang ? Colors.red : Colors.green;

              return Container(
                padding: EdgeInsets.symmetric(
                  vertical: 10.h,
                  horizontal: 5.w,
                ),
                child: Row(
                  children: [
                    // Icon
                    Container(
                      width: 32.w,
                      height: 32.h,
                      decoration: BoxDecoration(
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 1,
                            offset: Offset(0, 1),
                          ),
                        ],
                        color: Colors.orange,
                        borderRadius: BorderRadius.circular(6.r),
                      ),
                      child: Center(
                        child: Text(
                          '\$',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15.sp,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 9.w),

                    // Payment info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            paymentText,
                            style: TextStyle(
                                fontSize: 13.sp,
                                color: Colors.black87,
                                fontFamily: 'OpenSans 1'),
                          ),
                        ],
                      ),
                    ),

                    // Amount and time
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$amountPrefix${formatCurrency(payment['jumlah'])}',
                          style: TextStyle(
                              fontSize: 13.sp,
                              color: amountColor,
                              fontFamily: 'Lato'),
                        ),
                        Text(
                          timeString,
                          style: TextStyle(
                            fontSize: 11.sp,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),

                    SizedBox(width: 9.w),

                    // Delete Icon Button
                    GestureDetector(
                      onTap: () {
                        // Show delete confirmation
                        dynamic paymentAmount = payment['jumlah'] ?? 0;
                        HapusHistory(
                          payment['field'],
                          paymentAmount,
                        );
                      },
                      child: Container(
                        padding: EdgeInsets.all(9.r),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                          size: 17.sp,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ],
        ),
      ));
    }

    return Column(children: containers);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;

        if (isLoading) {
          return Scaffold(
            backgroundColor: Colors.grey[50],
            body: const Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        final int jumlahAwal =
            transactionData['jumlah_awal'] ?? transactionData['jumlah'] ?? 0;
        final int sisaHutang = transactionData['jumlah'] ?? 0;

        double terbayar = 0.0;
        transactionData.forEach((key, value) {
          if (key.startsWith('bayar') && value is Map) {
            terbayar +=
                (value['jumlah'] ?? 0).toDouble(); // Sum all payment jumlah
          }
        });

        final double percentage = getProgressPercentage();

        return Scaffold(
          backgroundColor: Colors.grey[50],
          appBar: AppBar(
              backgroundColor: Color(0xFF021526),
              leading: IconButton(
                icon: Icon(Icons.arrow_back, color: Colors.white, size: 24.sp),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: Text(
                'Detail ${widget.jenisTransaksi == 'hutang' ? 'Hutang' : 'Piutang'}',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20.sp,
                  fontFamily: 'OpenSans',
                ),
              ),
              actions: [
                IconButton(
                  icon: Icon(Icons.delete, color: Colors.red, size: 24.sp),
                  onPressed: DeleteHutang,
                ),
                IconButton(
                  icon: Icon(Icons.edit, color: Colors.white, size: 24.sp),
                  onPressed: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => EditHutang(
                          documentId: transactionData['id'],
                          jenisTransaksi: widget.jenisTransaksi,
                        ),
                      ),
                    );

                    if (result == true) {
                      await fetchLatestData(); // Auto refresh after edit
                    }
                  },
                ),
              ]),
          body: Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  key: _refreshIndicatorKey,
                  onRefresh: _handleRefresh,
                  color: Color(0xFF03346E),
                  backgroundColor: Colors.white,
                  child: SingleChildScrollView(
                    physics:
                        AlwaysScrollableScrollPhysics(), // Penting untuk pull-to-refresh
                    padding: EdgeInsets.all(16.r),
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(20.r),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey, width: 0.3),
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16.r),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.grey.withOpacity(0.1),
                                spreadRadius: 1,
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  getStatusWidget(screenWidth),
                                ],
                              ),
                              SizedBox(height: 35.h),

                              // Profile Icon
                              Center(
                                child: Container(
                                  padding: EdgeInsets.all(16.r),
                                  decoration: BoxDecoration(
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.2),
                                        blurRadius: 3,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(50.r),
                                  ),
                                  child: Icon(
                                    widget.jenisTransaksi == 'hutang'
                                        ? Icons.move_to_inbox
                                        : Icons.outbox_rounded,
                                    size: 40.w,
                                    color: widget.jenisTransaksi == 'hutang'
                                        ? Colors.green
                                        : Colors.red,
                                  ),
                                ),
                              ),
                              SizedBox(height: 13.h),
                              Center(
                                child: Text(
                                  widget.jenisTransaksi == 'hutang'
                                      ? 'HUTANG'
                                      : 'PIUTANG',
                                  style: TextStyle(
                                    fontSize: 16.sp,
                                    color: widget.jenisTransaksi == 'hutang'
                                        ? Colors.green
                                        : Colors.red,
                                    fontFamily: 'OpenSans',
                                  ),
                                ),
                              ),
                              SizedBox(height: 30.h),
                              Text(
                                'Nama',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.black54,
                                  fontFamily: 'OpenSans 1',
                                ),
                              ),

                              Text(
                                transactionData['nama'] ?? '',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.black,
                                  fontFamily: 'OpenSans',
                                ),
                              ),
                              SizedBox(height: 18.h),

                              // Tanggal Hutang
                              Text(
                                'Tanggal Hutang',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.black54,
                                  fontFamily: 'OpenSans 1',
                                ),
                              ),

                              Text(
                                formatDate(transactionData['tanggal_awal']),
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.black,
                                  fontFamily: 'OpenSans',
                                ),
                              ),
                              SizedBox(height: 18.h),

                              // Tanggal Jatuh Tempo
                              Text(
                                'Tanggal Jatuh Tempo',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.black54,
                                  fontFamily: 'OpenSans 1',
                                ),
                              ),

                              Text(
                                formatDate(transactionData['tanggal_akhir']),
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.black,
                                  fontFamily: 'OpenSans',
                                ),
                              ),
                              SizedBox(height: 18.h),

                              // Catatan
                              Text(
                                'Catatan',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.black54,
                                  fontFamily: 'OpenSans 1',
                                ),
                              ),

                              Text(
                                transactionData['catatan']?.isEmpty == true ||
                                        transactionData['catatan'] == null
                                    ? '-'
                                    : transactionData['catatan'],
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.black,
                                  fontFamily: 'OpenSans',
                                ),
                              ),
                              SizedBox(height: 18.h),

                              // Jumlah
                              Text(
                                'Jumlah',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.black54,
                                  fontFamily: 'OpenSans 1',
                                ),
                              ),

                              Text(
                                formatCurrency(jumlahAwal),
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.black,
                                  fontFamily: 'OpenSans',
                                ),
                              ),
                              SizedBox(height: 28.h),

                              // Progress info
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.jenisTransaksi == 'piutang'
                                            ? 'Dibayar'
                                            : 'Terbayar',
                                        style: TextStyle(
                                          fontSize: 14.sp,
                                          color: Colors.black54,
                                          fontFamily: 'OpenSans 1',
                                        ),
                                      ),
                                      Text(
                                        formatCurrency(terbayar),
                                        style: TextStyle(
                                          fontSize: 14.sp,
                                          color: Colors.green,
                                          fontFamily: 'OpenSans',
                                        ),
                                      ),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        widget.jenisTransaksi == 'piutang'
                                            ? 'Belum Dibayar'
                                            : 'Belum Terbayar',
                                        style: TextStyle(
                                          fontSize: 14.sp,
                                          color: Colors.black54,
                                          fontFamily: 'OpenSans 1',
                                        ),
                                      ),
                                      Text(
                                        formatCurrency(jumlahAwal - terbayar),
                                        style: TextStyle(
                                          fontSize: 14.sp,
                                          color: (jumlahAwal - terbayar) > 0
                                              ? Colors.red
                                              : Colors.green,
                                          fontFamily: 'OpenSans',
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              SizedBox(height: 10.h),

                              // Progress Bar
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14.r),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.4),
                                      blurRadius: 1,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: LinearPercentIndicator(
                                  padding: EdgeInsets.zero,
                                  lineHeight: 31.w,
                                  percent: percentage > 1.0 ? 1.0 : percentage,
                                  backgroundColor: Colors.grey[300],
                                  progressColor: const Color(0xFF03346E),
                                  barRadius: Radius.circular(14.r),
                                  animation: true,
                                  animationDuration: 500,
                                ),
                              ),
                              SizedBox(height: 10.h),

                              // Progress Percentage Text
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Progress ${((percentage) * 100).toStringAsFixed(0)}%',
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      color: percentage >= 1.0
                                          ? Colors.green
                                          : Colors.orange,
                                      fontFamily: 'OpenSans',
                                    ),
                                  ),
                                  Text(
                                    'Total ${formatCurrency(jumlahAwal)}',
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      color: Colors.black,
                                      fontFamily: 'OpenSans',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 20.h),
                        buildPaymentHistory(
                          screenWidth,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (sisaHutang > 0)
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.3),
                        spreadRadius: 1,
                        blurRadius: 10,
                        offset: const Offset(0, -3),
                      ),
                    ],
                  ),
                  padding: EdgeInsets.only(
                    left: 14.w,
                    right: 14.w,
                    top: 16.h,
                    bottom: MediaQuery.of(context).padding.bottom + 16.h,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50.h,
                    child: ElevatedButton(
                      onPressed: () {
                        // Check if total payments exceed the initial amount
                        if (terbayar >= jumlahAwal) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: Colors.green,
                              content: Text('Pembayaran Telah LUNAS.'),
                            ),
                          );
                          return;
                        }

                        // Proceed to payment
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => BayarHutang(
                              documentId: transactionData['id'],
                              jenisTransaksi: widget.jenisTransaksi,
                              totalSaldo: sisaHutang.toDouble(),
                              namaTransaksi: transactionData['nama'] ?? '',
                            ),
                          ),
                        ).then((result) {
                          if (result == true) {
                            fetchLatestData();
                          }
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF03346E),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        // PERBAIKAN: Ubah teks button berdasarkan jenis transaksi
                        widget.jenisTransaksi == 'hutang'
                            ? 'Bayar Sekarang'
                            : 'Pengembalian',
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontFamily: 'OpenSans',
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
