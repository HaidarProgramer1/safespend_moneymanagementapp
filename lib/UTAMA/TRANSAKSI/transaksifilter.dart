import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:safespend/UTAMA/PROFILE/CreateKategori/icon_map.dart';
import 'package:safespend/Tanggal/kalender.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class TransaksiFilter extends StatefulWidget {
  final List<Map<String, dynamic>> kategoriList;
  final String filterType;
  final List<String>? selectedKategoriNames;
  final DateTime? selectedDate;
  final DateTime? startDateRange;
  final DateTime? endDateRange;
  final String? searchQuery;

  final Function(String, List<String>?, DateTime?, DateTime?, DateTime?,
      String?, bool, bool) onFilterChanged;
  final bool isHutangCheckedInit;
  final bool isPiutangCheckedInit;

  const TransaksiFilter({
    super.key,
    required this.kategoriList,
    required this.filterType,
    required this.selectedKategoriNames,
    required this.selectedDate,
    required this.startDateRange,
    required this.endDateRange,
    this.searchQuery,
    required this.onFilterChanged,
    required this.isHutangCheckedInit,
    required this.isPiutangCheckedInit,
  });

  @override
  State<TransaksiFilter> createState() => _TransaksiFilterState();
}

class _TransaksiFilterState extends State<TransaksiFilter> {
  late String filterType;
  late List<String> selectedKategoriNamaList;
  bool isHutangChecked = false;
  bool isPiutangChecked = false;

  late DateTime? selectedDate;
  late DateTime? startDateRange;
  late DateTime? endDateRange;
  final TextEditingController searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    filterType = widget.filterType;
    selectedKategoriNamaList = widget.selectedKategoriNames ?? [];
    selectedDate = widget.selectedDate;
    startDateRange = widget.startDateRange;
    endDateRange = widget.endDateRange;
    searchController.text = widget.searchQuery ?? '';
    isHutangChecked = widget.isHutangCheckedInit;
    isPiutangChecked = widget.isPiutangCheckedInit;
  }

  void toggleKategori(String nama) {
    setState(() {
      if (selectedKategoriNamaList.contains(nama)) {
        selectedKategoriNamaList.remove(nama);
      } else {
        selectedKategoriNamaList.add(nama);
      }
    });
  }

  IconData getIconFromName(String name) {
    return iconMap[name.toLowerCase()] ?? FontAwesomeIcons.question;
  }

  Color getColorFromString(dynamic colorValue) {
    if (colorValue == null) {
      return Colors.grey;
    }

    if (colorValue is int) {
      return Color(colorValue);
    } else if (colorValue is String) {
      if (colorValue.isEmpty) {
        return Colors.grey;
      }

      try {
        String colorString = colorValue.trim();

        // Handle hex colors with #
        if (colorString.startsWith('#')) {
          String hex = colorString.replaceFirst('#', '');
          if (hex.length == 6) {
            return Color(int.parse('0xff$hex'));
          } else if (hex.length == 8) {
            return Color(int.parse('0x$hex'));
          }
        }
        // Handle colors that start with 0x
        else if (colorString.startsWith('0x')) {
          return Color(int.parse(colorString));
        }
        // Handle plain hex without prefix
        else if (colorString.length == 6) {
          return Color(int.parse('0xff$colorString'));
        } else if (colorString.length == 8) {
          return Color(int.parse('0x$colorString'));
        } else {
          int? colorInt = int.tryParse(colorString);
          if (colorInt != null) {
            return Color(colorInt);
          }
        }
      } catch (e) {
        print('Error parsing color "$colorValue": $e');
        return Colors.grey;
      }
    }

    return Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    print('ISI LENGKAP kategoriList:');
    for (var k in widget.kategoriList) {
      print(k);
    }
    List<Map<String, dynamic>> pemasukan =
        widget.kategoriList.where((k) => k['type'] == 'pemasukan').toList();
    List<Map<String, dynamic>> pengeluaran =
        widget.kategoriList.where((k) => k['type'] == 'pengeluaran').toList();

    return Container(
      color: Colors.white,
      height: MediaQuery.of(context).size.height * 0.8.h,
      child: Column(children: [
        Container(
          width: 40.w,
          height: 5.h,
          margin: const EdgeInsets.only(top: 10, bottom: 10),
          decoration: BoxDecoration(
            color: Colors.grey[600],
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(20.r),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Filter Transaksi',
                    style: TextStyle(fontSize: 21.sp, fontFamily: 'OpenSans')),
                SizedBox(height: 15.h),
                Wrap(
                  spacing: 6,
                  children: ['Semua', 'Harian', 'Bulanan', 'Tahunan'].map(
                    (label) {
                      final isSelected = filterType == label;
                      return ChoiceChip(
                        label: Text(
                          label,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: isSelected ? Colors.white : Colors.black,
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: Colors.blue[900],
                        backgroundColor: Colors.white,
                        checkmarkColor: Colors.white,
                        onSelected: (_) {
                          setState(() {
                            filterType = label;
                            selectedDate = null;
                            startDateRange = null;
                            endDateRange = null;
                          });
                        },
                      );
                    },
                  ).toList(),
                ),

                //Kalender
                ChoiceChip(
                  avatar: Icon(
                    Icons.calendar_month,
                    size: 18.sp,
                    color:
                        filterType == 'Kalender' ? Colors.white : Colors.black,
                  ),
                  label: Text(
                    selectedDate == null
                        ? 'Kalender'
                        : DateFormat('dd-MM-yyyy').format(selectedDate!),
                    style: TextStyle(
                      color: filterType == 'Kalender'
                          ? Colors.white
                          : Colors.black,
                    ),
                  ),
                  selected: filterType == 'Kalender',
                  selectedColor: Colors.blue[900],
                  backgroundColor: Colors.white,
                  showCheckmark: false,
                  onSelected: (_) async {
                    final selected = await Kalender(
                      context: context,
                      initialDate: selectedDate ?? DateTime.now(),
                    );
                    if (selected != null) {
                      setState(() {
                        selectedDate = selected;
                        filterType = 'Kalender';
                        startDateRange = null;
                        endDateRange = null;
                      });
                    }
                  },
                ),

                SizedBox(height: 25.h),

                Text('Pilih Rentang Tanggal',
                    style: TextStyle(fontSize: 16.sp, fontFamily: 'OpenSans')),
                SizedBox(height: 10.h),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: startDateRange == null
                              ? Colors.white
                              : Colors.blue[900],
                          border: Border.all(color: Colors.black),
                        ),
                        child: TextButton.icon(
                          onPressed: () async {
                            final selected = await Kalender(
                              context: context,
                              initialDate: startDateRange ?? DateTime.now(),
                            );
                            if (selected != null) {
                              setState(() {
                                startDateRange = selected;
                                filterType = 'Range';
                                if (endDateRange != null &&
                                    endDateRange!.isBefore(startDateRange!)) {
                                  endDateRange = startDateRange;
                                }
                              });
                            }
                          },
                          icon: Icon(
                            Icons.calendar_today,
                            color: startDateRange == null
                                ? Colors.black
                                : Colors.white,
                          ),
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
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: endDateRange == null
                              ? Colors.white
                              : Colors.blue[900],
                          border: Border.all(color: Colors.black),
                        ),
                        child: TextButton.icon(
                          onPressed: () async {
                            final selected = await Kalender(
                              context: context,
                              initialDate: endDateRange ??
                                  startDateRange ??
                                  DateTime.now(),
                              firstDate: startDateRange ?? DateTime(1900),
                            );
                            if (selected != null) {
                              setState(() {
                                endDateRange = selected;
                                filterType = 'Range';
                              });
                            }
                          },
                          icon: Icon(
                            Icons.calendar_today,
                            color: endDateRange == null
                                ? Colors.black
                                : Colors.white,
                          ),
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
                        ),
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 25.h),

                // Pemasukan
                Text(
                  "Pemasukan",
                  style: TextStyle(
                    fontFamily: 'OpenSans',
                    fontSize: 16.sp,
                  ),
                ),

                const Divider(),

                ...pemasukan.map((kategori) {
                  final iconName = kategori['icon'] ?? 'circle';
                  print(
                      'Kategori: ${kategori['nama']}, icon: ${kategori['icon']}, iconData: ${iconMap[kategori['icon']]}');

                  return ListTile(
                    leading: Container(
                      width: 40.w,
                      height: 40.h,
                      decoration: BoxDecoration(
                        color: getColorFromString(kategori['color']),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: FaIcon(
                          getIconFromName(iconName),
                          color: Colors.white,
                          size: 16.sp,
                        ),
                      ),
                    ),
                    title: Text(
                      kategori['nama'] ?? 'Unknown',
                      style:
                          TextStyle(fontFamily: 'OpenSans 2', fontSize: 15.sp),
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Checkbox(
                      value:
                          selectedKategoriNamaList.contains(kategori['nama']),
                      onChanged: (_) => toggleKategori(kategori['nama']),
                    ),
                  );
                }),

                SizedBox(height: 12.h),

                // Pengeluaran
                Text(
                  "Pengeluaran",
                  style: TextStyle(
                    fontFamily: 'OpenSans',
                    fontSize: 16.sp,
                  ),
                ),
                const Divider(),
                ...pengeluaran.map((kategori) {
                  final iconName = kategori['icon'] ?? 'circle';

                  return ListTile(
                    leading: Container(
                      width: 40.w,
                      height: 40.h,
                      decoration: BoxDecoration(
                        color: getColorFromString(kategori['color']),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: FaIcon(
                          getIconFromName(iconName),
                          color: Colors.white,
                          size: 16.sp,
                        ),
                      ),
                    ),
                    title: Text(
                      kategori['nama'] ?? 'Unknown',
                      style: TextStyle(
                        fontFamily: 'OpenSans 2',
                        fontSize: 15.sp,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Checkbox(
                      activeColor: Colors.blue[900],
                      value:
                          selectedKategoriNamaList.contains(kategori['nama']),
                      onChanged: (_) => toggleKategori(kategori['nama']),
                    ),
                  );
                }),
                SizedBox(height: 12.h),

                Text(
                  "Hutang / Piutang",
                  style: TextStyle(
                    fontFamily: 'OpenSans',
                    fontSize: 16.sp,
                  ),
                ),
                const Divider(),

                ListTile(
                  leading: Container(
                    width: 40.w,
                    height: 40.h,
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.move_to_inbox,
                        color: Colors.white, size: 16.sp),
                  ),
                  title: Text(
                    'Hutang',
                    style: TextStyle(fontSize: 15.sp, fontFamily: 'OpenSans 2'),
                  ),
                  trailing: Checkbox(
                    value: isHutangChecked,
                    onChanged: (bool? value) {
                      setState(() => isHutangChecked = value ?? false);
                    },
                    activeColor: Colors.green,
                  ),
                ),

                ListTile(
                  leading: Container(
                    width: 40.w,
                    height: 40.h,
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.outbox_rounded,
                        color: Colors.white, size: 16.sp),
                  ),
                  title: Text(
                    'Piutang',
                    style: TextStyle(fontSize: 15.sp, fontFamily: 'OpenSans 2'),
                  ),
                  trailing: Checkbox(
                    value: isPiutangChecked,
                    onChanged: (bool? value) {
                      setState(() => isPiutangChecked = value ?? false);
                    },
                    activeColor: Colors.red,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Bottom action buttons
        Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.2),
                spreadRadius: 1,
                blurRadius: 3,
                offset: const Offset(0, -1),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[900],
                    padding: EdgeInsets.symmetric(vertical: 5.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    widget.onFilterChanged(
                      filterType,
                      selectedKategoriNamaList,
                      selectedDate,
                      startDateRange,
                      endDateRange,
                      searchController.text.trim().isEmpty
                          ? null
                          : searchController.text.trim(),
                      isHutangChecked,
                      isPiutangChecked,
                    );

                    Navigator.pop(context);
                  },
                  child: Text(
                    'KONFIRMASI',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontFamily: 'OpenSans',
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 12.h),
            ],
          ),
        ),
      ]),
    );
  }
}
