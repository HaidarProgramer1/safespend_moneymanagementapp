import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/LOGIN/user_helper.dart';

class Linechart extends StatefulWidget {
  @override
  _LineChartWidgetState createState() => _LineChartWidgetState();
}

class _LineChartWidgetState extends State<Linechart> {
  List<FlSpot> lineChartData = [];
  List<DateTime> periodDates = [];
  List<double> saldoData = [];
  String selectedPointValue = '-';
  String selectedPointDate = '-';
  bool showSelectedPoint = true;
  bool isLoading = true;
  StreamSubscription<QuerySnapshot>? _transactionSubscription;
  @override
  void initState() {
    super.initState();
    fetchLineChartData();
    _setupAutoRefresh();
  }

  void _setupAutoRefresh() {
    final effectiveUid =   UserHelper.getEffectiveUserUid();
    if (effectiveUid != true) {
      _transactionSubscription = FirebaseFirestore.instance
          .collection('transactions')
          .where('user_id', isEqualTo: effectiveUid)
          .snapshots()
          .listen(
        (snapshot) {
          if (mounted && !isLoading) {
            // tambahkan !isLoading
            fetchLineChartData();
          }
        },
      );
    }
  }

  @override
  void dispose() {
    _transactionSubscription?.cancel();
    super.dispose();
  }

  Future<void> fetchLineChartData() async {
    final effectiveUid = await UserHelper.getEffectiveUserUid();
    if (effectiveUid == true) {
      print('User belum login');
      return;
    }

    setState(() {
      isLoading = true;
    });

    // Tanggal hari ini
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Tanggal 30 hari yang lalu (titik awal)
    final startDate = today.subtract(Duration(days: 30));

    // Bersihkan data sebelumnya
    periodDates.clear();
    lineChartData.clear();
    saldoData.clear();
    selectedPointValue = '-';
    selectedPointDate = '-';
    // Definisi periode: 7, 7, 8, 8 hari
    List<int> periodDurations = [7, 7, 8, 8];
    DateTime currentDate = startDate;
    List<DateTime> periodEndDates = [];

    // Buat array tanggal akhir periode untuk setiap titik
    for (int i = 0; i < 5; i++) {
      DateTime periodStart = currentDate;
      DateTime periodEnd;

      if (i == 0) {
        // Titik pertama: mulai dari startDate
        periodDates.add(periodStart);
        periodEndDates.add(
            periodStart); // Titik 1 hanya menampilkan data sampai tanggal start
      } else if (i == 4) {
        // Titik terakhir: sampai hari ini
        periodEnd = today;
        periodDates.add(periodEnd);
        periodEndDates.add(periodEnd);
      } else {
        // Titik tengah
        periodEnd = currentDate.add(Duration(days: periodDurations[i - 1] - 1));
        periodDates.add(periodEnd);
        periodEndDates.add(periodEnd);
        currentDate = periodEnd.add(Duration(days: 1));
      }
    }

    double cumulativeSaldo = 0.0;

    for (int i = 0; i < 5; i++) {
      try {
        DateTime queryStart;
        DateTime queryEnd = periodEndDates[i];

        if (i == 0) {
          queryStart = startDate;
          queryEnd = startDate;
        } else {
          queryStart = periodEndDates[i - 1].add(Duration(days: 1));
        }

        final queryEndWithTime =
            DateTime(queryEnd.year, queryEnd.month, queryEnd.day, 23, 59, 59);

        Query query = FirebaseFirestore.instance
            .collection('transactions')
            .where('user_id', isEqualTo: effectiveUid)
            .where('waktu',
                isGreaterThanOrEqualTo: Timestamp.fromDate(queryStart))
            .where('waktu',
                isLessThanOrEqualTo: Timestamp.fromDate(queryEndWithTime));

        final snapshot = await query.get();

        double pemasukan = 0.0;
        double pengeluaran = 0.0;

        for (var doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final jumlah = (data['jumlah'] as num?)?.toDouble() ?? 0.0;
          final type = data['type']?.toString().toLowerCase() ?? '';

          if (type == 'pemasukan') {
            pemasukan += jumlah;
          } else if (type == 'pengeluaran') {
            pengeluaran += jumlah;
          }
        }

        final hutangPiutang =
            await TotalHutangPiutang(effectiveUid, queryStart, queryEndWithTime);
        final periodSaldo = pemasukan - pengeluaran + hutangPiutang;

        cumulativeSaldo += periodSaldo;

        saldoData.add(cumulativeSaldo);
        lineChartData.add(FlSpot(i.toDouble(), cumulativeSaldo));
      } catch (e) {
        saldoData.add(cumulativeSaldo);
        lineChartData.add(FlSpot(i.toDouble(), cumulativeSaldo));
      }
    }

    setState(() {
      isLoading = false;
    });

    setDefaultSelectedPoint();
  }

  void setDefaultSelectedPoint() {
    if (lineChartData.isNotEmpty && periodDates.isNotEmpty) {
      // Ambil data terakhir (index 4 = hari ini)
      final lastIndex = lineChartData.length - 1;
      final lastSpot = lineChartData[lastIndex];

      setState(() {
        selectedPointValue = formatCurrency(lastSpot.y);
        selectedPointDate =
            'Periode ${formatPeriodDate(periodDates[lastIndex])}';
        showSelectedPoint = true;
      });
    }
  }

  String formatPeriodDate(DateTime date) {
    return DateFormat('d MMM').format(date);
  }

  String formatCurrency(double amount) {
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    return formatter.format(amount);
  }

  Future<double> TotalHutangPiutang(
      String userId, DateTime start, DateTime end) async {
    double total = 0.0;
    final firestore = FirebaseFirestore.instance;

    // Ambil Hutang
    final hutangSnapshot = await firestore
        .collection('hutang')
        .where('user_id', isEqualTo: userId)
        .get();

    for (var doc in hutangSnapshot.docs) {
      final data = doc.data();
      final tanggalAwal = (data['tanggal_awal'] as Timestamp?)?.toDate();
      if (tanggalAwal == null ||
          tanggalAwal.isBefore(start) ||
          tanggalAwal.isAfter(end)) continue;

      total += (data['jumlah'] ?? 0).toDouble();

      // Kurangi bayar1, bayar2, ...
      data.forEach((key, value) {
        if (key.startsWith('bayar') && value is Map) {
          total -= (value['jumlah'] ?? 0).toDouble();
        }
      });
    }

    // Ambil Piutang
    final piutangSnapshot = await firestore
        .collection('piutang')
        .where('user_id', isEqualTo: userId)
        .get();

    for (var doc in piutangSnapshot.docs) {
      final data = doc.data();
      final tanggalAwal = (data['tanggal_awal'] as Timestamp?)?.toDate();
      if (tanggalAwal == null ||
          tanggalAwal.isBefore(start) ||
          tanggalAwal.isAfter(end)) continue;

      total -= (data['jumlah'] ?? 0).toDouble();

      // Tambahkan bayar1, bayar2, ...
      data.forEach((key, value) {
        if (key.startsWith('bayar') && value is Map) {
          total += (value['jumlah'] ?? 0).toDouble();
        }
      });
    }

    return total;
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey[300]!),
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(20.r),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.line_axis_rounded,
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    'Tren Saldo 1 Bulan Terakhir',
                    style: TextStyle(
                      fontSize: 17.sp,
                      color: Color(0xFF021526),
                      fontFamily: 'OpenSans',
                    ),
                  ),
                ],
              ),

              SizedBox(height: 5.h),

              Container(
                padding: EdgeInsets.all(12.r),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.black, width: 1.w),
                  color: Color(0xFF03346E),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 20.sp, color: Colors.white),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Saldo: $selectedPointValue',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.white,
                              fontFamily: 'OpenSans',
                            ),
                          ),
                          Text(
                            selectedPointDate,
                            style: TextStyle(
                              fontSize: 11.sp,
                              color: Colors.white,
                              fontFamily: 'OpenSans 2',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 15.h),

              // Line Chart
              if (isLoading)
                Container(
                  height: 200.h,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(
                          color: Color(0xFF021526),
                        ),
                        SizedBox(height: 12.h),
                        Text(
                          "Memuat data tren saldo...",
                          style: TextStyle(
                              fontSize: 14.sp, color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 240.h,
                  width: double.infinity,
                  child: Container(
                    height: 200.h,
                    child: LineChart(
                      LineChartData(
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: true,
                          drawHorizontalLine: true,
                          horizontalInterval: null,
                          verticalInterval: 1,
                          getDrawingHorizontalLine: (value) {
                            return FlLine(
                              color: value == 0
                                  ? Colors.red.withOpacity(0.5)
                                  : Colors.grey[300]!,
                              strokeWidth: value == 0 ? 1.5 : 0.5,
                              dashArray: value == 0 ? null : [5, 5],
                            );
                          },
                          getDrawingVerticalLine: (value) {
                            return FlLine(
                              color: Colors.grey[300]!,
                              strokeWidth: 0.5,
                              dashArray: [5, 5],
                            );
                          },
                        ),
                        titlesData: FlTitlesData(
                          show: true,
                          rightTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          topTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: null,
                              getTitlesWidget: (value, meta) {
                                if (value == 0) {
                                  return Text(
                                    'Rp.0',
                                    style: TextStyle(
                                      color: Colors.red[600],
                                      fontSize: 10.sp,
                                    ),
                                  );
                                }
                                final absValue = value.abs();
                                final sign = value < 0 ? '-' : '';
                                return Text(
                                  '$sign${absValue >= 1000000 ? 'Rp.${(absValue / 1000000).toStringAsFixed(1)}M' : 'Rp.${(absValue / 1000).toStringAsFixed(0)}K'}',
                                  style: TextStyle(
                                    color: value < 0
                                        ? Colors.red[600]
                                        : Colors.green[600],
                                    fontSize: 9.sp,
                                  ),
                                );
                              },
                              reservedSize: 50,
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (value, meta) {
                                int index = value.toInt();
                                if (index >= 0 && index < periodDates.length) {
                                  return Padding(
                                    padding: EdgeInsets.only(top: 8.h),
                                    child: Text(
                                      formatPeriodDate(periodDates[index]),
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: 10.sp,
                                      ),
                                    ),
                                  );
                                }
                                return Text('');
                              },
                              interval: 1,
                              reservedSize: 30,
                            ),
                          ),
                        ),
                        borderData: FlBorderData(
                          show: true,
                          border: Border.all(
                            color: Colors.grey[300]!,
                            width: 1.w,
                          ),
                        ),
                        minX: 0,
                        maxX: 4,
                        minY: null,
                        maxY: null,
                        lineBarsData: [
                          LineChartBarData(
                            spots: List<FlSpot>.from(lineChartData),
                            isCurved: false,
                            color: Color(0xFF021526),
                            barWidth: 3,
                            isStrokeCapRound: true,
                            dotData: FlDotData(
                              show: true,
                              getDotPainter: (spot, percent, barData, index) {
                                final isNegative = spot.y < 0;
                                return FlDotCirclePainter(
                                  radius: 4,
                                  color: isNegative
                                      ? Colors.red
                                      : Color(0xFF021526),
                                  strokeWidth: 2,
                                  strokeColor: Colors.white,
                                );
                              },
                            ),
                            belowBarData: BarAreaData(
                              show: true,
                              color: Color(0xFF021526).withOpacity(0.1),
                            ),
                          ),
                        ],
                        lineTouchData: LineTouchData(
                          enabled: true,
                          touchCallback: (FlTouchEvent event,
                              LineTouchResponse? touchResponse) {
                            if (touchResponse != null &&
                                touchResponse.lineBarSpots != null &&
                                touchResponse.lineBarSpots!.isNotEmpty) {
                              final spot = touchResponse.lineBarSpots!.first;
                              final value = spot.y;
                              final index = spot.x.toInt();

                              if (index >= 0 && index < periodDates.length) {
                                setState(() {
                                  selectedPointValue = formatCurrency(value);
                                  selectedPointDate =
                                      'Periode ${formatPeriodDate(periodDates[index])}';
                                  showSelectedPoint = true;
                                });
                              }
                            }
                          },
                          touchTooltipData: LineTouchTooltipData(
                            getTooltipItems:
                                (List<LineBarSpot> touchedBarSpots) {
                              return touchedBarSpots.map((barSpot) {
                                return LineTooltipItem(
                                  formatCurrency(barSpot.y),
                                  TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.sp,
                                  ),
                                );
                              }).toList();
                            },
                            tooltipBorder:
                                BorderSide(color: Colors.white, width: 1.w),
                            tooltipRoundedRadius: 8,
                            tooltipPadding: EdgeInsets.all(8.r),
                            tooltipMargin: 16,
                          ),
                          getTouchedSpotIndicator: (LineChartBarData barData,
                              List<int> spotIndexes) {
                            return spotIndexes.map((spotIndex) {
                              final spot = lineChartData[spotIndex];
                              final isNegative = spot.y < 0;

                              return TouchedSpotIndicatorData(
                                FlLine(
                                  color: isNegative
                                      ? Colors.red
                                      : Color(0xFF021526),
                                  strokeWidth: 2,
                                  dashArray: [5, 5],
                                ),
                                FlDotData(
                                  getDotPainter:
                                      (spot, percent, barData, index) {
                                    return FlDotCirclePainter(
                                      radius: 6,
                                      color: isNegative
                                          ? Colors.red
                                          : Color(0xFF021526),
                                      strokeWidth: 3,
                                      strokeColor: Colors.white,
                                    );
                                  },
                                ),
                              );
                            }).toList();
                          },
                        ),
                      ),
                    ),
                  ),
                )
            ],
          ),
        ),
      ),
    );
  }
}
