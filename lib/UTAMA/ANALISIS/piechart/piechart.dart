import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:safespend/UTAMA/ANALISIS/piechart/detailpie.dart';
import 'dart:async';
import 'package:safespend/Tanggal/bulantahun.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/LOGIN/user_helper.dart';

class Piechart extends StatefulWidget {
  @override
  _PieChartState createState() => _PieChartState();
}

class _PieChartState extends State<Piechart> {
  List<Map<String, dynamic>> transaksiList = [];
  String selectedDateFilter = 'yyyy-mm-dd';
  DateTime? startDate;
  DateTime? endDate;
  bool isLoading = false;
  StreamSubscription<QuerySnapshot>? _transactionStream;

  @override
  void initState() {
    super.initState();
    selectedDateFilter = 'yyyy-mm';
    final now = DateTime.now();
    startDate = DateTime(now.year, now.month, 1);
    endDate = DateTime(now.year, now.month + 1, 0);

    fetchData();
    _listenToTransactionChanges(); 
  }

  void _listenToTransactionChanges() {
    final effectiveUid =    UserHelper.getEffectiveUserUid();
    if (effectiveUid != true) {
      _transactionStream = FirebaseFirestore.instance
          .collection('transactions')
          .where('user_id', isEqualTo: effectiveUid)
          .snapshots()
          .listen((snapshot) {
        if (mounted) {
          fetchData(); // Refresh data ketika ada perubahan
        }
      });
    }
  }

  @override
  void dispose() {
    _transactionStream?.cancel();
    super.dispose();
  }

  Future<void> fetchData() async {
    if (startDate == null || endDate == null) return;

    setState(() {
      isLoading = true;
    });

   final effectiveUid = await UserHelper.getEffectiveUserUid();
    if (effectiveUid == true) {
      setState(() {
        isLoading = false;
      });
      return;
    }

    try {
      DateTime queryStartDate = startDate!;
      DateTime queryEndDate;

      if (startDate!.year == endDate!.year &&
          startDate!.month == endDate!.month &&
          startDate!.day == endDate!.day) {
        queryStartDate = DateTime(
            startDate!.year, startDate!.month, startDate!.day, 0, 0, 0);
        queryEndDate = DateTime(
            startDate!.year, startDate!.month, startDate!.day, 23, 59, 59);
      } else {
        queryStartDate = DateTime(
            startDate!.year, startDate!.month, startDate!.day, 0, 0, 0);
        queryEndDate =
            DateTime(endDate!.year, endDate!.month, endDate!.day, 23, 59, 59);
      }

      final snapshot = await FirebaseFirestore.instance
          .collection('transactions')
          .where('user_id', isEqualTo: effectiveUid)
          .where('waktu',
              isGreaterThanOrEqualTo: Timestamp.fromDate(queryStartDate))
          .where('waktu', isLessThanOrEqualTo: Timestamp.fromDate(queryEndDate))
          .orderBy('waktu', descending: true)
          .get();

      print("Jumlah transaksi ditemukan: ${snapshot.docs.length}");
      print(
          "Query range: ${DateFormat('yyyy-MM-dd HH:mm:ss').format(queryStartDate)} - ${DateFormat('yyyy-MM-dd HH:mm:ss').format(queryEndDate)}");

      setState(() {
        transaksiList = snapshot.docs.map((doc) {
          var data = doc.data();
          data['id'] = doc.id;
          return data;
        }).toList();
        isLoading = false;
      });
    } catch (e) {
      print("Error mengambil data: $e");
      setState(() {
        isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error mengambil data: $e')),
      );
    }
  }

  Map<String, double> calculateTypeBasedTotals() {
    Map<String, double> totals = {'pemasukan': 0, 'pengeluaran': 0.0};

    for (var item in transaksiList) {
      final jumlah = (item['jumlah'] as num?)?.toDouble() ?? 0.0;
      final type = item['type']?.toString() ?? '';

      if (type == 'pemasukan' || type == 'pengeluaran') {
        totals[type] = (totals[type] ?? 0) + jumlah;
      }
    }

    return totals;
  }

  String formatCurrency(double amount) {
    if (amount >= 1000000000000) {
      // Triliun
      double triliun = amount / 1000000000000;
      return 'Rp ${triliun.toStringAsFixed(triliun.truncateToDouble() == triliun ? 0 : 0)} Triliun';
    } else if (amount >= 1000000000) {
      // Miliar
      double miliar = amount / 1000000000;
      return 'Rp ${miliar.toStringAsFixed(miliar.truncateToDouble() == miliar ? 0 : 0)} Miliar';
    } else {
      // Di bawah ribu, tampilkan normal
      final formatter = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      );
      return formatter.format(amount);
    }
  }

  void showDateFilterModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DateFilterModal(
        selectedFilter: selectedDateFilter,
        startDate: startDate,
        endDate: endDate,
        onApply: (filter, start, end) {
          setState(() {
            selectedDateFilter = filter;
            startDate = start;
            endDate = end;
          });

          fetchData();
        },
      ),
    );
  }

  String getDateRangeText() {
    if (startDate == null || endDate == null) return 'Pilih Periode';

    switch (selectedDateFilter) {
      case 'yyyy-mm-dd':
        if (startDate!.isAtSameMomentAs(endDate!)) {
          return DateFormat('dd MMM yyyy').format(startDate!);
        }
        return '${DateFormat('dd MMM').format(startDate!)} - ${DateFormat('dd MMM yyyy').format(endDate!)}';
      case 'yyyy-mm':
        final now = DateTime.now();

        if (startDate!.year == now.year && startDate!.month == now.month) {
          return '${DateFormat('MMMM yyyy', 'id_ID').format(startDate!)} (Bulan Ini)';
        }
        // Jika single month
        if (startDate!.year == endDate!.year &&
            startDate!.month == endDate!.month) {
          return DateFormat('MMMM yyyy', 'id_ID').format(startDate!);
        }
        return '${DateFormat('MMM yyyy').format(startDate!)} - ${DateFormat('MMM yyyy').format(endDate!)}';
      case 'yyyy':
        if (startDate!.year == endDate!.year) {
          return DateFormat('yyyy').format(startDate!);
        }
        return '${DateFormat('yyyy').format(startDate!)} - ${DateFormat('yyyy').format(endDate!)}';
      default:
        return DateFormat('dd MMM yyyy').format(startDate!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final typeBasedTotals = calculateTypeBasedTotals();
    final totalPemasukan = typeBasedTotals['pemasukan'] ?? 0.0;
    final totalPengeluaran = typeBasedTotals['pengeluaran'] ?? 0.0;
    final grandTotal = totalPemasukan + totalPengeluaran;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Container utama berisi pie chart dan rangkuman
        InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => DetailPie()),
            );
          },
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey[300]!),
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            padding: EdgeInsets.all(20.r),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header dan ikon kalender simpel
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Laporan Transaksi',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontFamily: 'OpenSans',
                        color: Colors.black,
                      ),
                    ),
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                      decoration: BoxDecoration(
                        color: Color(0xFF03346E),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Text(
                            'Detail',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.sp,
                            ),
                          ),
                          SizedBox(width: 2.w),
                          Icon(
                            Icons.chevron_right,
                            color: Colors.white,
                            size: 16.sp,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                Divider(height: 32.h, thickness: 1, color: Colors.grey),

                InkWell(
                  onTap: showDateFilterModal,
                  child: Container(
                    padding: EdgeInsets.all(10.r),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[350]!),
                      borderRadius: BorderRadius.circular(8),
                      color: Colors.white,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.calendar_month,
                            size: 16.sp, color: Colors.black87),
                        SizedBox(width: 8.w),
                        Text(
                          '${getDateRangeText()}',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontFamily: 'OpenSans',
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (isLoading)
                  Container(
                      height: 200.h,
                      child: Center(child: CircularProgressIndicator()))
                else if (grandTotal == 0)
                  Container(
                    height: 200.h,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.analytics_outlined,
                              size: 64.sp, color: Colors.grey[400]),
                          SizedBox(height: 16.h),
                          Text("Tidak ada data transaksi",
                              style: TextStyle(
                                  fontSize: 16.sp, color: Colors.grey[600])),
                        ],
                      ),
                    ),
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
  
                      Expanded(
                        child: Column(
                          children: [
                            // Box Pemasukan
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.all(12.r),
                              decoration: BoxDecoration(
                                  color: Color(0xFFB9E3C4),
                                  border: Border.all(
                                    color: Colors.grey[300]!,
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(12)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(formatCurrency(totalPemasukan),
                                      style: TextStyle(
                                          fontSize: 14.sp,
                                          color: Color(0xFF006A67),
                                          fontFamily: 'SfPro')),
                                  SizedBox(height: 4.h),
                                  Text('Pemasukan',
                                      style: TextStyle(
                                          fontSize: 12.sp,
                                          color: Color(0xFF006A67),
                                          fontFamily: 'OpenSans 2')),
                                ],
                              ),
                            ),
                            SizedBox(height: 12.h),
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.all(12.r),
                              decoration: BoxDecoration(
                                  color: Color(0xFFEFE4D2),
                                  border: Border.all(
                                    color: Colors.grey[300]!,
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(12)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(formatCurrency(totalPengeluaran),
                                      style: TextStyle(
                                          fontSize: 14.sp,
                                          color: Color(0xFF5F5F28),
                                          fontFamily: 'SfPro')),
                                  SizedBox(height: 4.h),
                                  Text('Pengeluaran',
                                      style: TextStyle(
                                          fontSize: 12.sp,
                                          color: Color(0xFF5F5F28),
                                          fontFamily: 'OpenSans 2')),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      SizedBox(width: 20.w),

                      // Kanan: Pie Chart
                      Expanded(
                        flex: 1,
                        child: Container(
                          height: 190.h,
                          child: Stack(
                            children: [
                              PieChart(
                                PieChartData(
                                  sections: [
                                    if (totalPemasukan > 0)
                                      PieChartSectionData(
                                          value: totalPemasukan,
                                          title: '',
                                          color: Color(0xFF7FB08C),
                                          radius: 40),
                                    if (totalPengeluaran > 0)
                                      PieChartSectionData(
                                          value: totalPengeluaran,
                                          title: '',
                                          color: Color(0xFFEFE4D2),
                                          radius: 40),
                                  ],
                                  sectionsSpace: 2,
                                  centerSpaceRadius: 25,
                                  startDegreeOffset: -90,
                                ),
                              ),
                              Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (totalPemasukan > 0)
                                      Text(
                                        '${((totalPemasukan / grandTotal) * 100).toStringAsFixed(0)}%',
                                        style: TextStyle(
                                          fontSize: 12.sp,
                                          color: Color(0xFF254D70),
                                        ),
                                      ),
                                    if (totalPengeluaran > 0)
                                      Text(
                                        '${((totalPengeluaran / grandTotal) * 100).toStringAsFixed(0)}%',
                                        style: TextStyle(
                                          fontSize: 12.sp,
                                          color: Color(0xFF5F5F28),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        )
      ],
    );
  }
}

// Date Filter Modal Widget
class DateFilterModal extends StatefulWidget {
  final String selectedFilter;
  final DateTime? startDate;
  final DateTime? endDate;
  final Function(String, DateTime, DateTime) onApply;

  const DateFilterModal({
    required this.selectedFilter,
    required this.startDate,
    required this.endDate,
    required this.onApply,
    super.key,
  });

  @override
  _DateFilterModalState createState() => _DateFilterModalState();
}

class _DateFilterModalState extends State<DateFilterModal> {
  late String selectedFilter;
  DateTime? tempStartDate;
  DateTime? tempEndDate;
  DateTime? singleDate;
  bool useSingleDate = false;

  @override
  void initState() {
    super.initState();
    selectedFilter = widget.selectedFilter;
    tempStartDate = widget.startDate;
    tempEndDate = widget.endDate;
 
    useSingleDate = true;
    singleDate = DateTime.now();
  }

  Future<void> selectDate(bool isStartDate) async {
    DateTime? pickedDate;

    switch (selectedFilter) {
      case 'yyyy-mm-dd':
        pickedDate = await showDatePicker(
          context: context,
          initialDate: isStartDate
              ? (tempStartDate ?? DateTime.now())
              : (tempEndDate ?? DateTime.now()),
          firstDate: DateTime(2020),
          lastDate: DateTime.now(),
          builder: (context, child) {
            return Theme(
              data: Theme.of(context).copyWith(
                dialogBackgroundColor: Colors.white,
                colorScheme: ColorScheme.light(
                  primary: Color(0xFF03346E), 
                  onPrimary: Colors.white,
                  surface: Colors.white,
                  onSurface: Colors.black,
                ),
              ),
              child: child!,
            );
          },
        );
        break;
      case 'yyyy-mm':
        pickedDate = await showBulanTahunPicker(
          context: context,
          initialDate: isStartDate
              ? (tempStartDate ?? DateTime.now())
              : (tempEndDate ?? DateTime.now()),
        );
        break;

      case 'yyyy':
        pickedDate = await showYearPicker(context, isStartDate);
        break;
    }

    if (pickedDate != null) {
      setState(() {
        if (isStartDate) {
          tempStartDate = pickedDate;
        } else {
          tempEndDate = pickedDate;
        }
      });
    }
  }

  Future<void> selectSingleDate() async {
    DateTime? pickedDate;

    switch (selectedFilter) {
      case 'yyyy-mm-dd':
        pickedDate = await showDatePicker(
          context: context,
          initialDate: singleDate ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime.now(),
          builder: (context, child) {
            return Theme(
              data: Theme.of(context).copyWith(
                dialogBackgroundColor: Colors.white,
                colorScheme: ColorScheme.light(
                  primary: Color(0xFF03346E),  
                  onPrimary: Colors.white,
                  surface: Colors.white,
                  onSurface: Colors.black,
                ),
              ),
              child: child!,
            );
          },
        );
        break;
      case 'yyyy-mm':
        pickedDate = await showBulanTahunPicker(
          context: context,
          initialDate: singleDate ?? DateTime.now(),
        );
        break;

      case 'yyyy':
        pickedDate = await showYearPicker(context, true);
        break;
    }

    if (pickedDate != null) {
      setState(() {
        singleDate = pickedDate;
      });
    }
  }

  Future<DateTime?> showYearPicker(
      BuildContext context, bool isStartDate) async {
    final initialDate = isStartDate
        ? (tempStartDate ?? DateTime.now())
        : (tempEndDate ?? DateTime.now());

    int selectedYear = initialDate.year;
    final currentYear = DateTime.now().year;
 
    final ScrollController scrollController = ScrollController();
 
    void scrollToYear(int targetYear) {
      if (scrollController.hasClients) {
        final indexOfTargetYear = targetYear - 1900;
        final itemHeight = 56.h;  
        final targetOffset =
            indexOfTargetYear * itemHeight - 200.h;  
        scrollController.animateTo(
          targetOffset.clamp(0.0, scrollController.position.maxScrollExtent),
          duration: Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    }

    return await showDialog<DateTime>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
     
          WidgetsBinding.instance.addPostFrameCallback((_) {
            scrollToYear(selectedYear);
          });

          return AlertDialog(
            backgroundColor: Colors.white,
            title: Text(
              isStartDate ? 'Pilih Tahun' : 'Pilih Tahun Akhir',
              style: TextStyle(
                fontSize: 18.sp,
              ),
            ),
            content: Container(
              height: 350.h,
              width: 250.w,
              child: Column(
                children: [
                  SizedBox(height: 12.h),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollController,
                      itemCount: 2100 - 1900 + 1,
                      itemBuilder: (context, index) {
                        final year = 1900 + index;
                        final isSelected = selectedYear == year;
                        final isCurrentYear = year == currentYear;

                        return Container(
                          margin: EdgeInsets.symmetric(vertical: 2),
                          child: InkWell(
                            onTap: () {
                              setDialogState(() {
                                selectedYear = year;
                              });

                              Future.delayed(Duration(milliseconds: 100), () {
                                scrollToYear(year);
                              });
                            },
                            child: Container(
                              height: 52.h,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Color(0xFF03346E)  
                                    : isCurrentYear
                                        ? Color(0xFF03346E)
                                            .withOpacity(0.1)  
                                        : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected
                                      ? Color(0xFF03346E)  
                                      : isCurrentYear
                                          ? Color(0xFF03346E)
                                              .withOpacity(0.3)  
                                          : Colors.grey[300]!,
                                ),
                              ),
                              child: Center(
                                child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        year.toString(),
                                        style: TextStyle(
                                          fontSize: 16.sp,
                                          color: isSelected
                                              ? Colors.white
                                              : isCurrentYear
                                                  ? Color(
                                                      0xFF03346E)  
                                                  : Colors.black87,
                                        ),
                                      ),
                                    ]),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Batal',
                  style: TextStyle(
                    color: Colors.red,  
                    fontSize: 14.sp,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, DateTime(selectedYear)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFF03346E),  
                  foregroundColor: Colors.white,
                  padding:
                      EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                child: Text(
                  'Pilih',
                  style: TextStyle(
                    fontSize: 14.sp,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String formatDateForDisplay(DateTime? date) {
    if (date == null) return 'Pilih Tanggal';

    switch (selectedFilter) {
      case 'yyyy-mm-dd':
        return DateFormat('dd MMM yyyy').format(date);
      case 'yyyy-mm':
        return DateFormat('MMM yyyy').format(date);
      case 'yyyy':
        return DateFormat('yyyy').format(date);
      default:
        return DateFormat('dd MMM yyyy').format(date);
    }
  }

  String getSingleDateLabel() {
    switch (selectedFilter) {
      case 'yyyy-mm-dd':
        return 'Tanggal Sesuaikan';
      case 'yyyy-mm':
        return 'Bulan Sesuaikan';
      case 'yyyy':
        return 'Tahun Sesuaikan';
      default:
        return 'Pilih Tanggal';
    }
  }

  String getRangeLabel() {
    switch (selectedFilter) {
      case 'yyyy-mm-dd':
        return 'Rentang Tanggal';
      case 'yyyy-mm':
        return 'Rentang Bulan';
      case 'yyyy':
        return 'Rentang Tahun';
      default:
        return 'Rentang Tanggal';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.all(20.r),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Filter Tanggal',
                style: TextStyle(fontSize: 18.sp, fontFamily: 'OpenSans'),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close),
              ),
            ],
          ),

          SizedBox(height: 10.h),

          Text(
            'Tipe Filter',
            style: TextStyle(
                fontSize: 15.sp, color: Colors.black, fontFamily: 'Roboto'),
          ),
          SizedBox(height: 10.h),

          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey[300]!),
              borderRadius: BorderRadius.circular(8),
            ),
            child: DropdownButtonFormField<String>(
              value: selectedFilter,
              decoration: InputDecoration(
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(12.r),
              ),
              items: [
                DropdownMenuItem(
                    value: 'yyyy-mm-dd',
                    child: Text(
                      'Harian',
                      style: TextStyle(
                          fontSize: 14.sp,
                          fontFamily: 'Roboto',
                          color: Colors.grey[700]),
                    )),
                DropdownMenuItem(
                    value: 'yyyy-mm',
                    child: Text(
                      'Bulanan',
                      style: TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 15.sp,
                          color: Colors.grey[700]),
                    )),
                DropdownMenuItem(
                    value: 'yyyy',
                    child: Text(
                      'Tahunan',
                      style: TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 15.sp,
                          color: Colors.grey[700]),
                    )),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    selectedFilter = value;
                    // Reset dates when filter changes
                    tempStartDate = null;
                    tempEndDate = null;
                    singleDate = null;
                    useSingleDate = false;
                  });
                }
              },
            ),
          ),

          SizedBox(height: 20.h),

          // Date Selection Mode Toggle
          Container(
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        useSingleDate = false;
                        singleDate = null;
                      });
                    },
                    child: Container(
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      decoration: BoxDecoration(
                        color: !useSingleDate
                            ? Color(0xFF1E3A5F)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        getRangeLabel(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: !useSingleDate
                                ? Colors.white
                                : Colors.grey[700],
                            fontFamily: 'OpenSans',
                            fontSize: 13.sp),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        useSingleDate = true;
                        tempStartDate = null;
                        tempEndDate = null;
                      });
                    },
                    child: Container(
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      decoration: BoxDecoration(
                        color: useSingleDate
                            ? Color(0xFF1E3A5F)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        getSingleDateLabel(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color:
                              useSingleDate ? Colors.white : Colors.grey[700],
                          fontFamily: 'OpenSans',
                          fontSize: 13.sp,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: 20.h),

          // Date Selection UI
          if (useSingleDate) ...[
            // Single Date Selection
            Text(
              getSingleDateLabel(),
              style: TextStyle(
                fontSize: 14.sp,
                fontFamily: 'Roboto',
                color: Colors.black,
              ),
            ),
            SizedBox(height: 8.h),
            InkWell(
              onTap: selectSingleDate,
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.all(12.r),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey[300]!),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      formatDateForDisplay(singleDate),
                      style: TextStyle(
                        color: singleDate == null
                            ? Colors.grey[500]
                            : Colors.black87,
                      ),
                    ),
                    Icon(Icons.calendar_today,
                        size: 16.sp, color: Colors.grey[600]),
                  ],
                ),
              ),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tanggal Awal',
                        style: TextStyle(
                            fontSize: 14.sp,
                            color: Colors.black,
                            fontFamily: 'Roboto'),
                      ),
                      SizedBox(height: 8.h),
                      InkWell(
                        onTap: () => selectDate(true),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(12.r),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey[300]!),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                formatDateForDisplay(tempStartDate),
                                style: TextStyle(
                                  color: tempStartDate == null
                                      ? Colors.grey[500]
                                      : Colors.black87,
                                ),
                              ),
                              Icon(Icons.calendar_today,
                                  size: 16.sp, color: Colors.grey[600]),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tanggal Akhir',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontFamily: 'Roboto',
                          color: Colors.black,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      InkWell(
                        onTap: () => selectDate(false),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(12.r),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey[300]!),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                formatDateForDisplay(tempEndDate),
                                style: TextStyle(
                                  color: tempEndDate == null
                                      ? Colors.grey[500]
                                      : Colors.black87,
                                ),
                              ),
                              Icon(Icons.calendar_today,
                                  size: 16.sp, color: Colors.grey[600]),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],

          SizedBox(height: 30.h),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: (useSingleDate
                      ? singleDate != null
                      : (tempStartDate != null && tempEndDate != null))
                  ? () {
                      DateTime finalStartDate;
                      DateTime finalEndDate;

                      if (useSingleDate) {
                        finalStartDate = singleDate!;
                        finalEndDate = singleDate!;
                      } else {
                        finalStartDate = tempStartDate!;
                        finalEndDate = tempEndDate!;
                      }

                      // Adjust dates based on filter type
                      switch (selectedFilter) {
                        case 'yyyy-mm':
                          if (useSingleDate) {
                            finalStartDate = DateTime(
                                singleDate!.year, singleDate!.month, 1);
                            finalEndDate = DateTime(
                                singleDate!.year, singleDate!.month + 1, 0);
                          } else {
                            finalStartDate = DateTime(
                                tempStartDate!.year, tempStartDate!.month, 1);
                            finalEndDate = DateTime(
                                tempEndDate!.year, tempEndDate!.month + 1, 0);
                          }
                          break;
                        case 'yyyy':
                          if (useSingleDate) {
                            finalStartDate = DateTime(singleDate!.year, 1, 1);
                            finalEndDate = DateTime(singleDate!.year, 12, 31);
                          } else {
                            finalStartDate =
                                DateTime(tempStartDate!.year, 1, 1);
                            finalEndDate = DateTime(tempEndDate!.year, 12, 31);
                          }
                          break;
                        case 'yyyy-mm-dd':
                          if (useSingleDate) {
                            finalStartDate = singleDate!;
                            finalEndDate = singleDate!;
                          }
                          break;
                      }

                      widget.onApply(
                          selectedFilter, finalStartDate, finalEndDate);
                      Navigator.pop(context);
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E3A5F),
                foregroundColor: Colors.white,
                padding: EdgeInsets.all(12.r),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Terapkan Filter',
                style: TextStyle(fontSize: 15.sp, fontFamily: 'OpenSans'),
              ),
            ),
          ),
          SizedBox(height: 30.h),
        ],
      ),
    );
  }
}
