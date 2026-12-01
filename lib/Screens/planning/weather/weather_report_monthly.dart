import 'dart:typed_data';
import 'package:excel/excel.dart';

import 'package:data_table_2/data_table_2.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart' hide Border;
import 'package:intl/intl.dart';
import 'package:flutter/painting.dart' as painting;

import 'package:oro_drip_irrigation/Screens/planning/weather/weather_report_model.dart';
import 'package:oro_drip_irrigation/Screens/planning/weather/weather_report_sensor_modelGsm.dart';
import 'package:oro_drip_irrigation/Screens/planning/weather/widgets/weather_excel_download_io.dart'
if (dart.library.html) 'package:oro_drip_irrigation/Screens/planning/weather/widgets/weather_excel_download_web.dart' as excelDownloader;

import '../../../repository/repository.dart';
import '../../../services/http_service.dart';

enum ReportType {
  today,
  weekly,
  monthly,
}

class SensorDailyReport {
  final String date;

  // Kept internally only for average calculation.
  // Not shown in weekly/monthly UI.
  final double totalValue;

  final double minValue;
  final double maxValue;
  final double averageValue;
  final int validHours;
  final String? wetHours;

  const SensorDailyReport({
    required this.date,
    required this.totalValue,
    required this.minValue,
    required this.maxValue,
    required this.averageValue,
    required this.validHours,
    this.wetHours,
  });
}

class SensorHourlyReportPage extends StatefulWidget {
  final String deviceSrNo;
  final String sensorSrNo;
  final String sensorName;
  final String userId;
  final String unit;
  final String controllerId;

  const SensorHourlyReportPage({
    super.key,
    required this.deviceSrNo,
    required this.sensorSrNo,
    required this.sensorName,
    required this.userId,
    required this.controllerId,
    required this.unit,
  });

  @override
  State<SensorHourlyReportPage> createState() =>
      _SensorHourlyReportPageState();
}

class _SensorHourlyReportPageState
    extends State<SensorHourlyReportPage> {
  final Repository repository = Repository(HttpService());

  ReportType selectedReportType = ReportType.today;

  DateTime selectedDate = DateTime.now();

  bool isLoading = false;
  bool isGraphView = true;
  bool isDownloading = false;

  List<SensorHourReportGsm> hourlyReport = [];
  List<SensorDailyReport> dailyReport = [];

  bool get _isLeafWetness =>
      ((double.tryParse(widget.sensorSrNo) ?? -1) * 1000).round() == 37001;

  // Device encodes wet duration as HH.MM (hours and minutes),
  // not a decimal number: 06.49 -> 06:49, 27.40 -> 27:40.
  int? _wetMinutes(String? raw) {
    if (raw == null || raw.trim().isEmpty || raw.trim().toUpperCase() == 'NA') {
      return null;
    }
    final parts = raw.trim().split(RegExp(r'[.:]'));
    if (parts.length != 2) return null;
    final hours = int.tryParse(parts[0]);
    final minutes = int.tryParse(parts[1]);
    if (hours == null || hours < 0 || minutes == null ||
        minutes < 0 || minutes >= 60) return null;
    return hours * 60 + minutes;
  }

  String formatWetHours(String? raw) {
    return _formatWetMinutes(_wetMinutes(raw));
  }

  String _wetDuration(String? raw) => formatWetHours(raw);

  // Daily readings are cumulative. Add only increases; after a reset,
  // start accumulating from the new reading rather than summing snapshots.
  int? _periodWetTotalMinutes(List<SensorDailyReport> reports) {
    final sorted = List<SensorDailyReport>.from(reports)
      ..sort((a, b) => a.date.compareTo(b.date));
    int? previous;
    int total = 0;
    for (final day in sorted) {
      final current = _wetMinutes(day.wetHours);
      if (current == null) continue;
      total += previous == null || current < previous
          ? current
          : current - previous;
      previous = current;
    }
    return previous == null ? null : total;
  }

  // Convert cumulative wet duration into per-hour increments.
  // The first available reading is used as the baseline; a counter reset
  // starts a new accumulation. Missing readings are not treated as zero.
  Map<String, int> _hourlyWetMinutes(List<SensorHourReportGsm> reports) {
    final sorted = List<SensorHourReportGsm>.from(reports)
      ..sort((a, b) => a.hour.compareTo(b.hour));
    final increments = <String, int>{};
    int? previous;
    for (final item in sorted) {
      final current = _wetMinutes(item.wetHours);
      if (current == null) continue;
      increments[item.hour] = previous == null || current < previous
          ? current
          : current - previous;
      previous = current;
    }
    return increments;
  }

  // Leaf wetness value from the device is a level code (0-4), not a %.
  // Levels used for display: 1 = Dry, 2 = Slightly Dry, 3 = Slightly Wet, 4 = Wet.
  static const List<String> _leafLevelNames = [
    '',
    'Dry',
    'Slightly Dry',
    'Slightly Wet',
    'Wet',
  ];

  static const List<Color> _leafLevelColors = [
    Colors.transparent,
    Color(0xFFE6A23C), // Dry - amber
    Color(0xFFF3D27A), // Slightly Dry - light amber
    Color(0xFF7CC4E8), // Slightly Wet - light blue
    Color(0xFF1E78D2), // Wet - blue
  ];

  int? _leafRawValue(String raw) {
    final String v = raw.trim();
    if (v.isEmpty || v.toUpperCase() == 'NA') return null;
    return int.tryParse(v) ?? double.tryParse(v)?.round();
  }

  int? _leafLevel(String raw) {
    final int? parsedValue = _leafRawValue(raw);
    if (parsedValue == null) return null;
    switch (parsedValue) {
      case 0:
      case 1:
        return 1;
      case 2:
        return 2;
      case 3:
        return 3;
      case 4:
        return 4;
      default:
        return 1;
    }
  }

  String _leafWetnessLabel(String raw) {
    final int? parsedValue = _leafRawValue(raw);
    final int? level = _leafLevel(raw);
    if (parsedValue == null || level == null) return 'NA';
    return '$parsedValue - ${_leafLevelNames[level]}';
  }

  String _formatWetMinutes(int? minutes) {
    if (minutes == null) return 'NA';
    return '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
        '${(minutes % 60).toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    fetchReport();
  }

  double _parseHour(String timeString) {
    return double.tryParse(timeString.split(':').first) ?? 0.0;
  }

  // =========================================================
  // CHECK WHETHER SELECTED DATE IS TODAY
  // =========================================================

  bool _isSelectedDateToday() {
    final now = DateTime.now();

    final today = DateFormat('yyyy-MM-dd').format(now);

    return selectedDate.year == now.year &&
        selectedDate.month == now.month &&
        selectedDate.day == now.day;
  }

  // =========================================================
  // CHECK WHETHER HOUR CAN BE DISPLAYED
  // =========================================================

  bool _canShowHour(String hour) {
    // For previous dates show all available data.
    if (!_isSelectedDateToday()) {
      return true;
    }

    final now = DateTime.now();

    final int reportHour =
        int.tryParse(hour.split(':').first) ?? 0;

    return reportHour <= now.hour;
  }

  // ============================================================
  // MAIN FETCH
  // ============================================================

  Future<void> fetchReport() async {
    switch (selectedReportType) {
      case ReportType.today:
        await fetchTodayReport();
        break;

      case ReportType.weekly:
        await fetchWeeklyReport();
        break;

      case ReportType.monthly:
        await fetchMonthlyReport();
        break;
    }
  }

  // ============================================================
  // TODAY REPORT
  // ============================================================

  Future<void> fetchTodayReport() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      hourlyReport = [];
      dailyReport = [];
    });

    try {
      final String date =
      DateFormat('yyyy-MM-dd').format(selectedDate);

      final response = await repository.getweatherReport({
        "userId": widget.userId,
        "controllerId": widget.controllerId,
        "fromDate": date,
        "toDate": date,
      });

      debugPrint('API Status Code: ${response.statusCode}');
      debugPrint('API Response Body: ${response.body}');

      final WeatherReportModel model =
      weatherReportModelFromJson(
        response.body,
      );

      final List<SensorHourReportGsm> temp = [];

      for (final datum in model.data) {
        final Map<String, String> hours =
        _getHours(datum);

        for (final entry in hours.entries) {
          final String hour = entry.key;
          final String raw = entry.value;

          if (!_canUseHour(
            date: datum.date,
            hour: hour,
          )) {
            continue;
          }

          final SensorHourReportGsm? parsed =
          parseSensorHourData(
            raw: raw,
            hour: hour,
            deviceSrNo: widget.deviceSrNo,
            targetSensor: widget.sensorSrNo,
          );

          if (parsed != null) {
            temp.add(parsed);
          }
        }
      }

      temp.sort((a, b) {
        final int aHour =
            int.tryParse(
              a.hour.split(':').first,
            ) ??
                0;

        final int bHour =
            int.tryParse(
              b.hour.split(':').first,
            ) ??
                0;

        return aHour.compareTo(bHour);
      });

      if (!mounted) return;

      setState(() {
        hourlyReport = temp;
      });
    } catch (e, stackTrace) {
      debugPrint(
        'Today report error: $e',
      );
      debugPrint(
        '$stackTrace',
      );

      if (mounted) {
        _showError(
          'Unable to load today report',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // ============================================================
  // WEEKLY REPORT
  // LAST 7 DAYS INCLUDING SELECTED DATE
  // ============================================================

  Future<void> fetchWeeklyReport() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      hourlyReport = [];
      dailyReport = [];
    });

    try {
      DateTime endDate =
      _dateOnly(selectedDate);

      final DateTime today =
      _dateOnly(DateTime.now());

      // Never request future date.
      if (endDate.isAfter(today)) {
        endDate = today;
      }

      // Last 7 days including selected date.
      final DateTime startDate =
      endDate.subtract(
        const Duration(days: 6),
      );

      final String fromDate =
      DateFormat('yyyy-MM-dd').format(
        startDate,
      );

      final String toDate =
      DateFormat('yyyy-MM-dd').format(
        endDate,
      );

      debugPrint(
        'Weekly report: $fromDate -> $toDate',
      );

      final response =
      await repository.getweatherReport({
        "userId": widget.userId,
        "controllerId": widget.controllerId,
        "fromDate": fromDate,
        "toDate": toDate,
      });

      debugPrint('API Status Code: ${response.statusCode}');
      debugPrint('API Response Body: ${response.body}');

      final WeatherReportModel model =
      weatherReportModelFromJson(
        response.body,
      );

      final List<SensorDailyReport> result =
      calculateDailyReport(
        model,
      );

      if (!mounted) return;

      setState(() {
        dailyReport = result;
      });
    } catch (e, stackTrace) {
      debugPrint(
        'Weekly report error: $e',
      );
      debugPrint(
        '$stackTrace',
      );

      if (mounted) {
        _showError(
          'Unable to load weekly report',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // ============================================================
  // MONTHLY REPORT
  // ============================================================
  Future<void> fetchMonthlyReport() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      hourlyReport = [];
      dailyReport = [];
    });

    try {
      DateTime endDate = _dateOnly(selectedDate);

      final DateTime today =
      _dateOnly(DateTime.now());

      // Do not allow future end date.
      if (endDate.isAfter(today)) {
        endDate = today;
      }


      final DateTime startDate =
      endDate.subtract(
        const Duration(days: 29),
      );

      final String fromDate =
      DateFormat('yyyy-MM-dd').format(
        startDate,
      );

      final String toDate =
      DateFormat('yyyy-MM-dd').format(
        endDate,
      );

      debugPrint(
        'Last 30 Days report: $fromDate -> $toDate',
      );

      final response =
      await repository.getweatherReport({
        "userId": widget.userId,
        "controllerId": widget.controllerId,
        "fromDate": fromDate,
        "toDate": toDate,
      });

      debugPrint('API Status Code: ${response.statusCode}');
      debugPrint('API Response Body: ${response.body}');

      final WeatherReportModel model =
      weatherReportModelFromJson(
        response.body,
      );

      final List<SensorDailyReport> result =
      calculateDailyReport(
        model,
      );

      if (!mounted) return;

      setState(() {
        dailyReport = result;
      });
    } catch (e, stackTrace) {
      debugPrint(
        'Last 30 Days report error: $e',
      );

      debugPrint(
        '$stackTrace',
      );

      if (mounted) {
        _showError(
          'Unable to load last 30 days report',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  List<SensorDailyReport> calculateDailyReport(
      WeatherReportModel model,
      ) {
    if (model.data.isEmpty) return [];
    final List<SensorDailyReport> result = [];

    for (final datum in model.data) {
      final Map<String, String> hours =
      _getHours(datum);

      final List<double> validValues = [];
      String? lastWetHours;
      int lastWetHour = -1;

      for (final entry in hours.entries) {
        final String hour = entry.key;
        final String raw = entry.value;

        // Today -> do not include future hours.
        if (!_canUseHour(
          date: datum.date,
          hour: hour,
        )) {
          continue;
        }

        // Empty API hour is not valid.
        if (raw.trim().isEmpty) {
          continue;
        }

        final SensorHourReportGsm? parsed =
        parseSensorHourData(
          raw: raw,
          hour: hour,
          deviceSrNo: widget.deviceSrNo,
          targetSensor: widget.sensorSrNo,
        );

        if (parsed == null) {
          continue;
        }

        if (parsed.value.trim().isEmpty ||
            parsed.value == 'NA') {
          continue;
        }

        final double? value =
        double.tryParse(
          parsed.value,
        );

        if (value == null) {
          continue;
        }

        validValues.add(value);
        if (_isLeafWetness && _wetMinutes(parsed.wetHours) != null) {
          final hourIndex = int.tryParse(hour.split(':').first) ?? -1;
          if (hourIndex > lastWetHour) {
            lastWetHour = hourIndex;
            lastWetHours = parsed.wetHours;
          }
        }
      }

      // No valid hour.
      if (validValues.isEmpty) {
        result.add(
          SensorDailyReport(
            date: datum.date,
            totalValue: 0,
            minValue: 0,
            maxValue: 0,
            averageValue: 0,
            validHours: 0,
            wetHours: null,
          ),
        );

        continue;
      }

      double total = 0;

      for (final value in validValues) {
        total += value;
      }

      final int validHours =
          validValues.length;

      final double averageValue =
      validHours > 0
          ? total / validHours
          : 0;

      final double minValue =
      validValues.reduce(
            (a, b) => a < b ? a : b,
      );

      final double maxValue =
      validValues.reduce(
            (a, b) => a > b ? a : b,
      );

      result.add(
        SensorDailyReport(
          date: datum.date,
          totalValue: total,
          minValue: minValue,
          maxValue: maxValue,
          averageValue: averageValue,
          validHours: validHours,
          wetHours: lastWetHours,
        ),
      );
    }

    result.sort(
          (a, b) => a.date.compareTo(b.date),
    );

    return result;
  }

  Map<String, String> _getHours(
      Datum datum,
      ) {
    return {
      "00:00": datum.the0000,
      "01:00": datum.the0100,
      "02:00": datum.the0200,
      "03:00": datum.the0300,
      "04:00": datum.the0400,
      "05:00": datum.the0500,
      "06:00": datum.the0600,
      "07:00": datum.the0700,
      "08:00": datum.the0800,
      "09:00": datum.the0900,
      "10:00": datum.the1000,
      "11:00": datum.the1100,
      "12:00": datum.the1200,
      "13:00": datum.the1300,
      "14:00": datum.the1400,
      "15:00": datum.the1500,
      "16:00": datum.the1600,
      "17:00": datum.the1700,
      "18:00": datum.the1800,
      "19:00": datum.the1900,
      "20:00": datum.the2000,
      "21:00": datum.the2100,
      "22:00": datum.the2200,
      "23:00": datum.the2300,
    };
  }

  bool _canUseHour({
    required String date,
    required String hour,
  }) {
    final DateTime now = DateTime.now();

    DateTime reportDate;

    try {
      reportDate =
          DateFormat(
            'yyyy-MM-dd',
          ).parse(
            date,
          );
    } catch (_) {
      return true;
    }

    final DateTime today =
    _dateOnly(now);

    final DateTime currentDate =
    _dateOnly(reportDate);

    if (currentDate.isBefore(today)) {
      return true;
    }

    if (currentDate.isAfter(today)) {
      return false;
    }

    final int reportHour =
        int.tryParse(
          hour.split(':').first,
        ) ??
            0;

    return reportHour <= now.hour;
  }

  DateTime _dateOnly(
      DateTime date,
      ) {
    return DateTime(
      date.year,
      date.month,
      date.day,
    );
  }

  Future<void> changeReportType(
      ReportType type,
      ) async {
    if (selectedReportType == type) {
      return;
    }

    setState(() {
      selectedReportType = type;
    });

    await fetchReport();
  }

  Future<void> selectDate() async {
    final DateTime? picked =
    await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );

    if (picked == null) {
      return;
    }

    setState(() {
      selectedDate = picked;
    });

    await fetchReport();
  }

  String _getHeaderDate() {
    switch (selectedReportType) {
      case ReportType.today:
        return DateFormat(
          'dd MMM yyyy',
        ).format(
          selectedDate,
        );

      case ReportType.weekly:
        DateTime endDate =
        _dateOnly(selectedDate);

        final DateTime today =
        _dateOnly(DateTime.now());

        if (endDate.isAfter(today)) {
          endDate = today;
        }

        final DateTime startDate =
        endDate.subtract(
          const Duration(days: 6),
        );

        return '${DateFormat('dd MMM').format(startDate)}'
            ' - '
            '${DateFormat('dd MMM yyyy').format(endDate)}';

      case ReportType.monthly:
        DateTime endDate =
        _dateOnly(selectedDate);

        final DateTime today =
        _dateOnly(DateTime.now());

        if (endDate.isAfter(today)) {
          endDate = today;
        }

        final DateTime startDate =
        endDate.subtract(
          const Duration(days: 29),
        );

        return '${DateFormat('dd MMM').format(startDate)}'
            ' - '
            '${DateFormat('dd MMM yyyy').format(endDate)}';
    }
  }

  Future<WeatherReportModel> _fetchExportModel(DateTime from, DateTime to) async {
    final response = await repository.getweatherReport({
      'userId': widget.userId,
      'controllerId': widget.controllerId,
      'fromDate': DateFormat('yyyy-MM-dd').format(from),
      'toDate': DateFormat('yyyy-MM-dd').format(to),
    });
    debugPrint('API Status Code: ${response.statusCode}');
    debugPrint('API Response Body: ${response.body}');
    if (response.statusCode != 200) {
      throw Exception('Weather report request failed: ${response.statusCode}');
    }
    return weatherReportModelFromJson(response.body);
  }

  CellValue _excelCell(String value) {
    final number = double.tryParse(value.trim());
    return number == null || !number.isFinite
        ? TextCellValue(value)
        : DoubleCellValue(number);
  }

  void _writeDailyExcelSheet(Sheet sheet, WeatherReportModel model) {
    sheet.appendRow([
      TextCellValue('Date'),
      TextCellValue(_isLeafWetness ? 'Wet Duration (HH:MM)' : 'Average (${widget.unit})'),
      TextCellValue('Min (${widget.unit})'),
      TextCellValue('Max (${widget.unit})'),
    ]);
    for (final day in calculateDailyReport(model)) {
      final valid = day.validHours > 0;
      sheet.appendRow([
        TextCellValue(day.date),
        _isLeafWetness ? TextCellValue(_wetDuration(day.wetHours)) : (valid ? DoubleCellValue(day.averageValue) : TextCellValue('NA')),
        _isLeafWetness ? TextCellValue('NA') : (valid ? DoubleCellValue(day.minValue) : TextCellValue('NA')),
        _isLeafWetness ? TextCellValue('NA') : (valid ? DoubleCellValue(day.maxValue) : TextCellValue('NA')),
      ]);
    }
  }

  Future<void> downloadWeatherExcel() async {
    if (isDownloading) return;
    setState(() => isDownloading = true);
    try {
      final now = DateTime.now();
      final today = _dateOnly(now);
      final chosen = _dateOnly(selectedDate);
      final end = chosen.isAfter(today) ? today : chosen;
      final models = await Future.wait([
        _fetchExportModel(end, end),
        _fetchExportModel(end.subtract(const Duration(days: 6)), end),
        _fetchExportModel(end.subtract(const Duration(days: 29)), end),
      ]);

      final workbook = Excel.createExcel();
      final todaySheet = workbook['Today'];
      todaySheet.appendRow(_isLeafWetness
          ? [
        TextCellValue('Hour'),
        TextCellValue('Leaf Wetness'),
        TextCellValue('Wet Duration (HH:MM)'),
      ]
          : [
        TextCellValue('Hour'),
        TextCellValue('Value (${widget.unit})'),
        TextCellValue('Min (${widget.unit})'),
        TextCellValue('Max (${widget.unit})'),
        TextCellValue('Avg (${widget.unit})'),
        TextCellValue('Status'),
      ]);
      final hourly = <SensorHourReportGsm>[];
      for (final datum in models[0].data) {
        for (final entry in _getHours(datum).entries) {
          if (!_canUseHour(date: datum.date, hour: entry.key)) continue;
          if (entry.value.trim().isEmpty) continue;
          final item = parseSensorHourData(
            raw: entry.value,
            hour: entry.key,
            deviceSrNo: widget.deviceSrNo,
            targetSensor: widget.sensorSrNo,
          );
          if (item != null) hourly.add(item);
        }
      }
      hourly.sort((a, b) => a.hour.compareTo(b.hour));
      final exportWetByHour = _isLeafWetness
          ? _hourlyWetMinutes(hourly)
          : <String, int>{};
      for (final item in hourly) {
        if (_isLeafWetness) {
          todaySheet.appendRow([
            TextCellValue(item.hour),
            TextCellValue(_leafWetnessLabel(item.value)),
            TextCellValue(_formatWetMinutes(exportWetByHour[item.hour])),
          ]);
          continue;
        }
        final status = item.errorCode == '255'
            ? 'Normal'
            : item.errorCode.trim().isEmpty || item.errorCode == 'NA'
            ? 'NA'
            : 'ERR-${item.errorCode}';
        todaySheet.appendRow([
          TextCellValue(item.hour),
          _excelCell(item.value),
          _excelCell(item.minValue),
          _excelCell(item.maxValue),
          _excelCell(item.averageValue),
          TextCellValue(status),
        ]);
      }
      _writeDailyExcelSheet(workbook['Weekly'], models[1]);
      _writeDailyExcelSheet(workbook['Monthly'], models[2]);
      if (workbook.sheets.containsKey('Sheet1')) workbook.delete('Sheet1');
      final encoded = workbook.encode();
      if (encoded == null) throw StateError('Excel encoding failed');
      final device = widget.deviceSrNo.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final timestamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(now);
      final fileName = 'Weather_Report_${device}_$timestamp.xlsx';
      final saveResult = await excelDownloader.saveWeatherExcel(
        Uint8List.fromList(encoded), fileName,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 8),
        backgroundColor: Colors.green.shade700,
        content: Text('${saveResult.message}\nFile: ${saveResult.fileName}\nLocation: ${saveResult.location}'),
      ));
    } catch (error, stack) {
      debugPrint('Excel export error: $error\n$stack');
      if (mounted) _showError('Excel download failed: $error');
    } finally {
      if (mounted) setState(() => isDownloading = false);
    }
  }

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor: Colors.white,

      appBar: AppBar(
        title: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.sensorName} Report',
            ),
            Text(
              _getHeaderDate(),
              style: const TextStyle(
                fontSize: 12,
              ),
            ),
          ],
        ),

        actions: [
          IconButton(
            tooltip: 'Download Weather Report',
            onPressed: isDownloading ? null : downloadWeatherExcel,
            icon: isDownloading
                ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
                : const Icon(Icons.file_download_outlined, color: Colors.white),
          ),
          IconButton(
            tooltip: isGraphView
                ? 'Table View'
                : 'Graph View',
            icon: Icon(
              isGraphView
                  ? Icons.table_chart
                  : Icons.show_chart,
            ),
            onPressed: () {
              setState(() {
                isGraphView =
                !isGraphView;
              });
            },
          ),

          IconButton(
            icon: const Icon(
              Icons.calendar_today,
            ),
            onPressed: selectDate,
          ),

          const SizedBox(width: 8),
        ],
      ),

      body: Column(
        children: [
          _buildReportSelector(),

          _buildDateCard(),

          Expanded(
            child: isLoading
                ? const Center(
              child:
              CircularProgressIndicator(),
            )
                : isGraphView
                ? _buildGraph()
                : selectedReportType ==
                ReportType.today
                ? _buildHourlyTable()
                : _buildDailyTable(),
          ),
        ],
      ),
    );
  }

  Widget _buildReportSelector() {
    return Padding(
      padding:
      const EdgeInsets.fromLTRB(
        12,
        12,
        12,
        4,
      ),
      child: Row(
        children: [
          Expanded(
            child: _reportButton(
              'Today',
              ReportType.today,
            ),
          ),

          const SizedBox(width: 8),

          Expanded(
            child: _reportButton(
              'Weekly',
              ReportType.weekly,
            ),
          ),

          const SizedBox(width: 8),

          Expanded(
            child: _reportButton(
              'Monthly',
              ReportType.monthly,
            ),
          ),
        ],
      ),
    );
  }

  Widget _reportButton(
      String title,
      ReportType type,
      ) {
    final bool selected =
        selectedReportType == type;

    return ElevatedButton(
      onPressed: () {
        changeReportType(type);
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: selected
            ? Colors.teal
            : Colors.grey.shade100,
        foregroundColor: selected
            ? Colors.white
            : Colors.black87,
        elevation: selected ? 2 : 0,
        shape: RoundedRectangleBorder(
          borderRadius:
          BorderRadius.circular(8),
          side: BorderSide(
            color: selected
                ? Colors.teal
                : Colors.grey.shade300,
          ),
        ),
      ),
      child: Text(title),
    );
  }

  Widget _buildDateCard() {
    return Padding(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 6,
      ),
      child: InkWell(
        onTap: selectDate,
        borderRadius:
        BorderRadius.circular(8),
        child: Container(
          width: double.infinity,
          padding:
          const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            borderRadius:
            BorderRadius.circular(8),
            border: painting.Border.all(
              color:
              Colors.grey.shade300,
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.calendar_month,
                size: 20,
                color: Colors.teal,
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  _getHeaderDate(),
                  style:
                  const TextStyle(
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),
              ),

              const Icon(
                Icons.arrow_drop_down,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGraph() {
    if (selectedReportType ==
        ReportType.today) {
      return _isLeafWetness
          ? _buildLeafWetnessTodayGraph()
          : _buildTodayLineGraph();
    }

    return _buildDailyLineGraph();
  }

  Widget _buildTodayLineGraph() {
    final wetByHour = _isLeafWetness
        ? _hourlyWetMinutes(hourlyReport)
        : <String, int>{};
    final List<SensorHourReportGsm> valid =
    hourlyReport.where(
          (item) {
        if (item.value == 'NA' ||
            item.value.trim().isEmpty) {
          return false;
        }

        return _isLeafWetness
            ? wetByHour.containsKey(item.hour)
            : double.tryParse(item.value) != null;
      },
    ).toList();

    valid.sort((a, b) {
      final int aHour =
          int.tryParse(
            a.hour.split(':').first,
          ) ??
              0;

      final int bHour =
          int.tryParse(
            b.hour.split(':').first,
          ) ??
              0;

      return aHour.compareTo(bHour);
    });

    final List<FlSpot> spots = [];

    for (final item in valid) {
      final int hour =
          int.tryParse(
            item.hour.split(':').first,
          ) ??
              0;

      final double? value = _isLeafWetness
          ? (wetByHour[item.hour]?.toDouble() ?? double.nan) / 60.0
          : double.tryParse(item.value);

      if (value == null) {
        continue;
      }

      spots.add(
        FlSpot(
          hour.toDouble(),
          value,
        ),
      );
    }

    if (spots.isEmpty) {
      return const Center(
        child: Text(
          'No graph data available',
        ),
      );
    }

    final List<double> values =
    spots.map(
          (spot) => spot.y,
    ).toList();

    final double actualMin =
    values.reduce(
          (a, b) => a < b ? a : b,
    );

    final double actualMax =
    values.reduce(
          (a, b) => a > b ? a : b,
    );

    final Map<String, double> limits =
    _calculateYLimits(
      actualMin,
      actualMax,
    );

    double maxX = 23;

    if (DateUtils.isSameDay(
      selectedDate,
      DateTime.now(),
    )) {
      maxX =
          DateTime.now().hour.toDouble();
    }

    return _graphCard(
      title: widget.sensorName,
      subTitle: DateFormat(
        'dd MMM yyyy',
      ).format(
        selectedDate,
      ),
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: maxX,
          minY: limits['min']!,
          maxY: limits['max']!,

          gridData: const FlGridData(
            show: true,
            drawVerticalLine: false,
          ),

          borderData:
          _graphBorder(),

          titlesData:
          FlTitlesData(
            rightTitles:
            const AxisTitles(
              sideTitles:
              SideTitles(
                showTitles: false,
              ),
            ),

            topTitles:
            const AxisTitles(
              sideTitles:
              SideTitles(
                showTitles: false,
              ),
            ),

            leftTitles:
            AxisTitles(
              axisNameWidget:
              Text(
                _isLeafWetness ? 'HH:MM' : widget.unit,
              ),

              sideTitles:
              SideTitles(
                showTitles: true,
                reservedSize: 50,

                getTitlesWidget:
                    (
                    value,
                    meta,
                    ) {
                  return Text(
                    value.toStringAsFixed(
                      1,
                    ),
                    style:
                    const TextStyle(
                      fontSize: 10,
                    ),
                  );
                },
              ),
            ),

            bottomTitles:
            AxisTitles(
              axisNameWidget:
              const Text(
                'Hour',
              ),

              sideTitles:
              SideTitles(
                showTitles: true,
                reservedSize: 35,
                interval: 1,

                getTitlesWidget:
                    (
                    value,
                    meta,
                    ) {
                  if (value !=
                      value.toInt()) {
                    return const SizedBox
                        .shrink();
                  }

                  final int hour =
                  value.toInt();

                  if (hour < 0 ||
                      hour > maxX) {
                    return const SizedBox
                        .shrink();
                  }

                  if (hour % 3 != 0 &&
                      hour !=
                          maxX.toInt()) {
                    return const SizedBox
                        .shrink();
                  }

                  return Padding(
                    padding:
                    const EdgeInsets.only(
                      top: 8,
                    ),
                    child: Text(
                      '${hour.toString().padLeft(2, '0')}:00',
                      style:
                      const TextStyle(
                        fontSize: 10,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          lineTouchData:
          LineTouchData(
            touchTooltipData:
            LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems:
                  (
                  touchedSpots,
                  ) {
                return touchedSpots
                    .map(
                      (spot) {
                    final int spotHourInt =
                    spot.x
                        .toInt();
                    final String hour =
                    spotHourInt
                        .toString()
                        .padLeft(
                      2,
                      '0',
                    );

                    final matchedReport =
                    valid.firstWhere(
                          (item) =>
                      (int.tryParse(
                          item.hour
                              .split(
                            ':',
                          )
                              .first) ??
                          -1) ==
                          spotHourInt,
                      orElse: () =>
                      valid.first,
                    );

                    final String? ts =
                        matchedReport.timeStamp;
                    final String tooltipText =
                    (ts != null &&
                        ts.isNotEmpty)
                        ? '$ts\n${_isLeafWetness ? _formatWetMinutes(wetByHour[matchedReport.hour]) : spot.y.toStringAsFixed(2)} ${_isLeafWetness ? 'HH:MM' : widget.unit}'
                        : '$hour:00:00\n${_isLeafWetness ? _formatWetMinutes(wetByHour[matchedReport.hour]) : spot.y.toStringAsFixed(2)} ${_isLeafWetness ? 'HH:MM' : widget.unit}';

                    return LineTooltipItem(
                      tooltipText,
                      const TextStyle(
                        color:
                        Colors.white,
                        fontWeight:
                        FontWeight.bold,
                      ),
                    );
                  },
                ).toList();
              },
            ),
          ),

          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              barWidth: 3,
              color: Colors.teal,
              isStrokeCapRound: true,

              dotData: FlDotData(
                show: true,
                getDotPainter:
                    (
                    spot,
                    percent,
                    barData,
                    index,
                    ) {
                  return FlDotCirclePainter(
                    radius: 4,
                    color: Colors.teal,
                    strokeWidth: 2,
                    strokeColor:
                    Colors.white,
                  );
                },
              ),

              belowBarData:
              BarAreaData(
                show: true,
                gradient:
                LinearGradient(
                  colors: [
                    Colors.teal
                        .withOpacity(
                      0.25,
                    ),
                    Colors.teal
                        .withOpacity(
                      0.02,
                    ),
                  ],
                  begin:
                  Alignment.topCenter,
                  end:
                  Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyLineGraph() {
    if (dailyReport.isEmpty) {
      return const Center(
        child: Text(
          'No graph data available',
        ),
      );
    }

    final List<SensorDailyReport> sorted =
    List<SensorDailyReport>.from(
      dailyReport,
    );

    sorted.sort(
          (a, b) =>
          a.date.compareTo(b.date),
    );

    final List<FlSpot> spots = [];

    for (int i = 0;
    i < sorted.length;
    i++) {
      final SensorDailyReport item =
      sorted[i];

      if (item.validHours == 0 ||
          (_isLeafWetness && _wetMinutes(item.wetHours) == null)) {
        continue;
      }

      spots.add(
        FlSpot(
          i.toDouble(),
          _isLeafWetness
              ? ((_wetMinutes(item.wetHours) ?? 0) / 60.0)
              : item.averageValue,
        ),
      );
    }

    if (spots.isEmpty) {
      return const Center(
        child: Text(
          'No valid sensor data',
        ),
      );
    }

    final List<double> values =
    spots.map(
          (spot) => spot.y,
    ).toList();

    final double actualMin =
    values.reduce(
          (a, b) => a < b ? a : b,
    );

    final double actualMax =
    values.reduce(
          (a, b) => a > b ? a : b,
    );

    final Map<String, double> limits =
    _calculateYLimits(
      actualMin,
      actualMax,
    );

    final bool weekly =
        selectedReportType ==
            ReportType.weekly;

    return _graphCard(
      title: widget.sensorName,

      subTitle: _isLeafWetness
          ? (weekly ? 'Weekly Total Wet Duration Trend' : 'Monthly Total Wet Duration Trend')
          : (weekly ? 'Weekly Average Trend' : 'Monthly Average Trend'),

      child: LineChart(
        LineChartData(
          minX: 0,
          maxX:
          (sorted.length - 1)
              .toDouble(),

          minY: limits['min']!,
          maxY: limits['max']!,

          gridData: const FlGridData(
            show: true,
            drawVerticalLine: false,
          ),

          borderData:
          _graphBorder(),

          titlesData:
          FlTitlesData(
            rightTitles:
            const AxisTitles(
              sideTitles:
              SideTitles(
                showTitles: false,
              ),
            ),

            topTitles:
            const AxisTitles(
              sideTitles:
              SideTitles(
                showTitles: false,
              ),
            ),

            leftTitles:
            AxisTitles(
              axisNameWidget:
              Text(
                _isLeafWetness ? 'HH:MM' : widget.unit,
              ),

              sideTitles:
              SideTitles(
                showTitles: true,
                reservedSize: 50,

                getTitlesWidget:
                    (
                    value,
                    meta,
                    ) {
                  return Text(
                    value.toStringAsFixed(
                      1,
                    ),
                    style:
                    const TextStyle(
                      fontSize: 10,
                    ),
                  );
                },
              ),
            ),

            bottomTitles:
            AxisTitles(
              axisNameWidget:
              const Text(
                'Date',
              ),

              sideTitles:
              SideTitles(
                showTitles: true,
                reservedSize: 45,
                interval: 1,

                getTitlesWidget:
                    (
                    value,
                    meta,
                    ) {
                  if (value !=
                      value.toInt()) {
                    return const SizedBox
                        .shrink();
                  }

                  final int index =
                  value.toInt();

                  if (index < 0 ||
                      index >=
                          sorted.length) {
                    return const SizedBox
                        .shrink();
                  }

                  if (!weekly &&
                      index % 5 != 0 &&
                      index !=
                          sorted.length -
                              1) {
                    return const SizedBox
                        .shrink();
                  }

                  String label =
                      sorted[index].date;

                  try {
                    final DateTime date =
                    DateFormat(
                      'yyyy-MM-dd',
                    ).parse(
                      sorted[index].date,
                    );

                    label =
                        DateFormat(
                          'dd MMM',
                        ).format(
                          date,
                        );
                  } catch (_) {}

                  return Padding(
                    padding:
                    const EdgeInsets.only(
                      top: 8,
                    ),
                    child: Text(
                      label,
                      style:
                      const TextStyle(
                        fontSize: 9,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          lineTouchData:
          LineTouchData(
            enabled: true,

            touchTooltipData:
            LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems:
                  (
                  touchedSpots,
                  ) {
                return touchedSpots
                    .map(
                      (spot) {
                    final int index =
                    spot.x.round();

                    if (index < 0 ||
                        index >=
                            sorted.length) {
                      return null;
                    }

                    final SensorDailyReport
                    item =
                    sorted[index];

                    return LineTooltipItem(
                      _isLeafWetness
                          ? '${_formatDate(item.date)}\nWet Duration: ${_wetDuration(item.wetHours)}'
                          : '${_formatDate(item.date)}\nAvg: ${item.averageValue.toStringAsFixed(2)} ${widget.unit}',
                      const TextStyle(
                        color:
                        Colors.white,
                        fontWeight:
                        FontWeight.w600,
                      ),
                    );
                  },
                ).toList();
              },
            ),
          ),

          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: Colors.teal,
              barWidth: 3,
              isStrokeCapRound: true,

              dotData: FlDotData(
                show: true,

                getDotPainter:
                    (
                    spot,
                    percent,
                    barData,
                    index,
                    ) {
                  return FlDotCirclePainter(
                    radius: 4,
                    color: Colors.teal,
                    strokeWidth: 2,
                    strokeColor:
                    Colors.white,
                  );
                },
              ),

              belowBarData:
              BarAreaData(
                show: true,

                gradient:
                LinearGradient(
                  colors: [
                    Colors.teal
                        .withOpacity(
                      0.25,
                    ),
                    Colors.teal
                        .withOpacity(
                      0.02,
                    ),
                  ],
                  begin:
                  Alignment.topCenter,
                  end:
                  Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // LEAF WETNESS - TODAY GRAPH (Design B)
  // Step chart over coloured bands: Dry -> Slightly Dry ->
  // Slightly Wet -> Wet. Higher line = wetter leaf.
  // =========================================================

  Widget _buildLeafWetnessTodayGraph() {
    final Map<String, int> wetByHour = _hourlyWetMinutes(hourlyReport);

    // hour -> display level (1..4)
    final Map<int, int> levelByHour = {};
    final Map<int, SensorHourReportGsm> itemByHour = {};
    for (final item in hourlyReport) {
      final int? h = int.tryParse(item.hour.split(':').first);
      if (h == null) continue;
      final int? level = _leafLevel(item.value);
      if (level == null) continue;
      levelByHour[h] = level;
      itemByHour[h] = item;
    }

    if (levelByHour.isEmpty) {
      return const Center(child: Text('No graph data available'));
    }

    final int lastHour = DateUtils.isSameDay(selectedDate, DateTime.now())
        ? DateTime.now().hour
        : 23;

    // Each hour is drawn as a flat step from h to h+1.
    // Missing hours break the line (no fake values).
    final List<FlSpot> spots = [];
    for (int h = 0; h <= lastHour; h++) {
      final int? level = levelByHour[h];
      if (level == null) continue;
      spots.add(FlSpot(h.toDouble(), level.toDouble()));
      final bool nextMissing = h == lastHour || levelByHour[h + 1] == null;
      if (nextMissing) {
        spots.add(FlSpot((h + 1).toDouble(), level.toDouble()));
        spots.add(FlSpot.nullSpot);
      }
    }
    if (spots.isNotEmpty && spots.last.isNull()) {
      spots.removeLast();
    }

    bool isRealPoint(FlSpot spot) {
      if (spot.isNull()) return false;
      final int h = spot.x.toInt();
      return spot.x == h.toDouble() && levelByHour[h] == spot.y.toInt();
    }

    return _graphCard(
      title: widget.sensorName,
      subTitle: DateFormat('dd MMM yyyy').format(selectedDate),
      badge: 'Dry → Wet',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _leafLegend(),
          const SizedBox(height: 6),
          const Text(
            'The line sits in the band the leaf was in. Higher = wetter. '
                'Tap a point for details.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: (lastHour + 1).toDouble(),
                minY: 0.5,
                maxY: 4.5,
                gridData: const FlGridData(show: false),
                borderData: _graphBorder(),
                rangeAnnotations: RangeAnnotations(
                  horizontalRangeAnnotations: List.generate(4, (i) {
                    final int level = i + 1;
                    return HorizontalRangeAnnotation(
                      y1: level - 0.5,
                      y2: level + 0.5,
                      color: _leafLevelColors[level].withOpacity(0.18),
                    );
                  }),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 92,
                      interval: 0.5,
                      getTitlesWidget: (value, meta) {
                        final int level = value.round();
                        if ((value - level).abs() > 0.01 ||
                            level < 1 ||
                            level > 4) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _leafLevelColors[level],
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  _leafLevelNames[level],
                                  style: const TextStyle(fontSize: 11),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: _leafHourAxis(lastHour + 1),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        if (!isRealPoint(spot)) return null;
                        final int h = spot.x.toInt();
                        final item = itemByHour[h]!;
                        final String time =
                        (item.timeStamp != null && item.timeStamp!.isNotEmpty)
                            ? item.timeStamp!
                            : '${h.toString().padLeft(2, '0')}:00';
                        return LineTooltipItem(
                          '$time\n'
                              '${_leafWetnessLabel(item.value)}\n'
                              'Wet: ${_formatWetMinutes(wetByHour[item.hour])}',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: false,
                    isStepLineChart: true,
                    lineChartStepData: LineChartStepData(
                      stepDirection: LineChartStepData.stepDirectionForward,
                    ),
                    color: const Color(0xFF0F6E56),
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      checkToShowDot: (spot, barData) => isRealPoint(spot),
                      getDotPainter: (spot, percent, barData, index) {
                        return FlDotCirclePainter(
                          radius: 4.5,
                          color: _leafLevelColors[spot.y.toInt()],
                          strokeWidth: 2,
                          strokeColor: Colors.white,
                        );
                      },
                    ),
                    belowBarData: BarAreaData(show: false),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  AxisTitles _leafHourAxis(int lastHour) {
    return AxisTitles(
      axisNameWidget: const Text('Hour', style: TextStyle(fontSize: 11)),
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 28,
        interval: 1,
        getTitlesWidget: (value, meta) {
          if (value != value.roundToDouble()) {
            return const SizedBox.shrink();
          }
          final int hour = value.toInt();
          if (hour % 3 != 0 && hour != lastHour) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${(hour % 24).toString().padLeft(2, '0')}:00',
              style: const TextStyle(fontSize: 9),
            ),
          );
        },
      ),
    );
  }

  Widget _leafLegend() {
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: List.generate(4, (i) {
        final int level = i + 1;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: _leafLevelColors[level],
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              _leafLevelNames[level],
              style: const TextStyle(fontSize: 12),
            ),
          ],
        );
      }),
    );
  }

  Widget _graphCard({
    required String title,
    required String subTitle,
    required Widget child,
    String? badge,
  }) {
    return Padding(
      padding:
      const EdgeInsets.all(12),
      child: Card(
        elevation: 2,

        shape:
        RoundedRectangleBorder(
          borderRadius:
          BorderRadius.circular(12),
        ),

        child: Padding(
          padding:
          const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,

            children: [
              Row(
                mainAxisAlignment:
                MainAxisAlignment
                    .spaceBetween,

                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment
                          .start,
                      children: [
                        Text(
                          title,
                          style:
                          const TextStyle(
                            fontSize: 18,
                            fontWeight:
                            FontWeight.bold,
                          ),
                        ),

                        const SizedBox(
                          height: 2,
                        ),

                        Text(
                          subTitle,
                          style:
                          const TextStyle(
                            color:
                            Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Container(
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration:
                    BoxDecoration(
                      color: Colors
                          .teal.shade50,
                      borderRadius:
                      BorderRadius.circular(
                        16,
                      ),
                    ),
                    child: Text(
                      badge ?? (_isLeafWetness ? 'HH:MM' : widget.unit),
                      style:
                      const TextStyle(
                        color:
                        Colors.teal,
                        fontWeight:
                        FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(
                height: 20,
              ),

              Expanded(
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }

  FlBorderData _graphBorder() {
    return FlBorderData(
      show: true,

      border: painting.Border(
        left: BorderSide(
          color:
          Colors.grey.shade300,
        ),

        bottom: BorderSide(
          color:
          Colors.grey.shade300,
        ),

        top: BorderSide.none,
        right: BorderSide.none,
      ),
    );
  }

  Map<String, double> _calculateYLimits(
      double minValue,
      double maxValue,
      ) {
    double range =
        maxValue - minValue;

    if (range == 0) {
      if (maxValue == 0) {
        range = 10;
      } else {
        range =
            maxValue.abs() * 0.2;

        if (range == 0) {
          range = 10;
        }
      }
    }

    double minY =
        minValue - (range * 0.2);

    double maxY =
        maxValue + (range * 0.2);

    if (minValue >= 0 &&
        minY < 0) {
      minY = 0;
    }

    return {
      'min': minY,
      'max': maxY,
    };
  }

  Widget _buildHourlyTable() {
    if (hourlyReport.isEmpty) {
      return const Center(
        child: Text(
          'No hourly data available',
        ),
      );
    }

    final wetByHour = _isLeafWetness
        ? _hourlyWetMinutes(hourlyReport)
        : <String, int>{};
    final latestWetReport = hourlyReport.where((item) => _wetMinutes(item.wetHours) != null).toList()
      ..sort((a, b) => a.hour.compareTo(b.hour));
    final String todayWetDuration = wetByHour.isEmpty
        ? 'NA'
        : _formatWetMinutes(wetByHour.values.fold<int>(0, (a, b) => a + b));

    return Column(
      children: [
        if (_isLeafWetness)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Card(
              color: Colors.teal.shade50,
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Leaf Wetness Duration Total',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF004D40),
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      todayWetDuration,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.teal.shade700,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: DataTable2(
                columnSpacing: 12,
                horizontalMargin: 12,
                minWidth: 700,
                headingRowHeight: 50,
                headingRowColor: WidgetStateProperty.all(
                  Colors.teal,
                ),
                columns: _isLeafWetness
                    ? const [
                  DataColumn2(
                    label: _TableHeader('Date/Time'),
                    size: ColumnSize.L,
                  ),
                  DataColumn2(
                    label: _TableHeader('Leaf Wetness'),
                  ),
                  DataColumn2(
                    label: _TableHeader('Wet Duration (HH:mm)'),
                  ),
                ]
                    : const [
                  DataColumn2(
                    label: _TableHeader('Hour'),
                    fixedWidth: 80,
                  ),
                  DataColumn2(
                    label: _TableHeader('Value'),
                  ),
                  DataColumn2(
                    label: _TableHeader('Min'),
                  ),
                  DataColumn2(
                    label: _TableHeader('Max'),
                  ),
                  DataColumn2(
                    label: _TableHeader('Avg'),
                  ),
                  DataColumn2(
                    label: _TableHeader('Status'),
                  ),
                ],
                rows: hourlyReport.map(
                      (item) {
                    if (_isLeafWetness) {
                      return DataRow(
                        cells: [
                          DataCell(
                            Text(
                              _formatHourlyDateTime(selectedDate, item.hour),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(_leafWetnessLabel(item.value)),
                          ),
                          DataCell(
                            Text(_formatWetMinutes(wetByHour[item.hour])),
                          ),
                        ],
                      );
                    }
                    return DataRow(
                      cells: [
                        DataCell(
                          Text(
                            item.hour,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            item.value == 'NA'
                                ? 'NA'
                                : '${item.value} ${widget.unit}',
                          ),
                        ),
                        DataCell(
                          Text(
                            item.minValue == 'NA'
                                ? 'NA'
                                : '${item.minValue} ${widget.unit}',
                          ),
                        ),
                        DataCell(
                          Text(
                            item.maxValue == 'NA'
                                ? 'NA'
                                : '${item.maxValue} ${widget.unit}',
                          ),
                        ),
                        DataCell(
                          Text(
                            item.averageValue ==
                                'NA'
                                ? 'NA'
                                : '${item.averageValue} ${widget.unit}',
                          ),
                        ),
                        DataCell(
                          _statusWidget(
                            item.errorCode,
                          ),
                        ),
                      ],
                    );
                  },
                ).toList(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDailyTable() {
    if (dailyReport.isEmpty) {
      return const Center(
        child: Text(
          'No report data available',
        ),
      );
    }

    final latestWetDays = dailyReport.where((item) => _wetMinutes(item.wetHours) != null).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final String periodWetDuration =
    _formatWetMinutes(_periodWetTotalMinutes(dailyReport));

    return Column(
      children: [
        if (_isLeafWetness)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Card(
              color: Colors.teal.shade50,
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Leaf Wetness Duration Total',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF004D40),
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      periodWetDuration,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.teal.shade700,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: DataTable2(
                columnSpacing: 12,
                horizontalMargin: 12,
                minWidth: 700,
                headingRowHeight: 50,
                headingRowColor: WidgetStateProperty.all(
                  Colors.teal,
                ),
                columns: _isLeafWetness
                    ? const [
                  DataColumn2(
                    label: _TableHeader('Date'),
                    size: ColumnSize.L,
                  ),
                  DataColumn2(
                    label: _TableHeader('Wet Duration (HH:mm)'),
                  ),
                ]
                    : const [
                  DataColumn2(
                    label: _TableHeader('Date'),
                    size: ColumnSize.L,
                  ),
                  DataColumn2(
                    label: _TableHeader('Average'),
                  ),
                  DataColumn2(
                    label: _TableHeader('Min'),
                  ),
                  DataColumn2(
                    label: _TableHeader('Max'),
                  ),
                ],
                rows: dailyReport.map(
                      (item) {
                    if (_isLeafWetness) {
                      return DataRow(
                        cells: [
                          DataCell(
                            Text(
                              _formatDate(
                                item.date,
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              item.validHours == 0
                                  ? 'NA'
                                  : _wetDuration(item.wetHours),
                            ),
                          ),
                        ],
                      );
                    }
                    return DataRow(
                      cells: [
                        DataCell(
                          Text(
                            _formatDate(
                              item.date,
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            item.validHours == 0
                                ? 'NA'
                                : '${item.averageValue.toStringAsFixed(2)} ${widget.unit}',
                          ),
                        ),
                        DataCell(
                          Text(
                            item.validHours == 0
                                ? 'NA'
                                : '${item.minValue.toStringAsFixed(2)} ${widget.unit}',
                          ),
                        ),
                        DataCell(
                          Text(
                            item.validHours == 0
                                ? 'NA'
                                : '${item.maxValue.toStringAsFixed(2)} ${widget.unit}',
                          ),
                        ),
                      ],
                    );
                  },
                ).toList(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _formatHourlyDateTime(DateTime date, String hourStr) {
    try {
      final parts = hourStr.split(':');
      final h = int.tryParse(parts[0]) ?? 0;
      final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
      final dt = DateTime(date.year, date.month, date.day, h, m);
      return DateFormat('d MMM yy, h:mm a').format(dt);
    } catch (_) {
      return '${DateFormat('d MMM yy').format(date)}, $hourStr';
    }
  }

  Widget _buildLeafStatusBadge(String valStr) {
    final double val = double.tryParse(valStr) ?? 0;
    final String text;
    final Color color;
    if (val < 10) {
      text = 'Dry';
      color = Colors.red.shade700;
    } else if (val < 30) {
      text = 'Slightly Wet';
      color = Colors.orange.shade700;
    } else {
      text = 'Wet';
      color = Colors.green.shade700;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
        border: painting.Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      ),
    );
  }

  String _formatDate(
      String value,
      ) {
    try {
      final DateTime date =
      DateFormat(
        'yyyy-MM-dd',
      ).parse(
        value,
      );

      return DateFormat(
        'dd MMM yyyy',
      ).format(
        date,
      );
    } catch (_) {
      return value;
    }
  }

  Widget _statusWidget(
      String code,
      ) {
    Color color;
    String text;

    if (code == '255') {
      color = Colors.green;
      text = 'Normal';
    } else if (code == 'NA' ||
        code.trim().isEmpty) {
      color = Colors.grey;
      text = 'NA';
    } else {
      color = Colors.red;
      text = 'ERR-$code';
    }

    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 4,
      ),

      decoration: BoxDecoration(
        color:
        color.withOpacity(0.08),

        borderRadius:
        BorderRadius.circular(16),

        border: painting.Border.all(
          color:
          color.withOpacity(0.20),
        ),
      ),

      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight:
          FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  void _showError(
      String message,
      ) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }
}

class _TableHeader
    extends StatelessWidget {
  final String text;

  const _TableHeader(
      this.text,
      );

  @override
  Widget build(
      BuildContext context,
      ) {
    return Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontWeight:
        FontWeight.bold,
      ),
    );
  }
}