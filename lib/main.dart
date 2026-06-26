import 'package:flutter/material.dart';

import 'pregnancy_data.dart';
import 'pregnancy_wheel.dart';

void main() {
  runApp(const KalendarKehamilanApp());
}

class KalendarKehamilanApp extends StatelessWidget {
  const KalendarKehamilanApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF1565C0),
      brightness: Brightness.light,
    );
    return MaterialApp(
      title: 'Kalendar Kehamilan',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFFF4F7FC),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: const PregnancyHomePage(),
    );
  }
}

class PregnancyHomePage extends StatefulWidget {
  const PregnancyHomePage({super.key});

  @override
  State<PregnancyHomePage> createState() => _PregnancyHomePageState();
}

class _PregnancyHomePageState extends State<PregnancyHomePage> {
  late final DateTime _now;
  late DateTime _lastPeriod;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    // Default to a meaningful, in-progress pregnancy (~38 weeks along).
    _lastPeriod = _now.subtract(const Duration(days: 268));
  }

  void _onDateChanged(DateTime date) {
    if (date == _lastPeriod) return;
    setState(() => _lastPeriod = date);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _lastPeriod,
      firstDate: _now.subtract(const Duration(days: 320)),
      lastDate: _now,
      helpText: 'Pilih hari pertama haid terakhir',
    );
    if (picked != null) {
      setState(() => _lastPeriod = DateTime(picked.year, picked.month, picked.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = computeResult(_lastPeriod, now: _now);

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        centerTitle: true,
        title: const Text(
          'Kalendar Kehamilan',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.3),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 28),
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: _HintBanner(),
                  ),
                  const SizedBox(height: 12),
                  // Wheel dibuat full-width (tanpa margin) agar lebih besar.
                  PregnancyWheel(
                    lastPeriod: _lastPeriod,
                    now: _now,
                    onDateChanged: _onDateChanged,
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _ResultCard(result: result, onPickDate: _pickDate),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HintBanner extends StatelessWidget {
  const _HintBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFE3F2FD),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFBBDEFB)),
      ),
      child: Row(
        children: [
          const Icon(Icons.touch_app_rounded, color: Color(0xFF1565C0), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Putar roda untuk menyetel hari pertama haid terakhir. '
              'Hasil diperbarui secara langsung.',
              style: TextStyle(
                color: const Color(0xFF0D3A66),
                fontSize: 12.5,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.onPickDate});

  final PregnancyResult result;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final m = result.milestone;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _SectionHeader(
            title: 'Kalendar Kehamilan',
            trailing: TextButton.icon(
              onPressed: onPickDate,
              icon: const Icon(Icons.edit_calendar_rounded, size: 18),
              label: const Text('Atur tanggal'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF1565C0),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
          _InfoRow(
            label: 'Hari terakhir haid',
            value: formatShortDate(result.lastPeriod),
          ),
          _InfoRow(
            label: 'Hari Perkiraan Lahir',
            value: formatShortDate(result.dueDate),
            highlight: true,
          ),
          _InfoRow(
            label: 'Umur Janin',
            value: result.ageLabel,
          ),
          const _SectionHeader(title: 'Target Pencapaian'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                formatLongDate(result.today),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: Color(0xFF102A43),
                ),
              ),
            ),
          ),
          _InfoRow(
            label: 'Berat janin ideal',
            value: '${m.weightGram} gram',
          ),
          _InfoRow(
            label: 'Panjang janin ideal',
            value: '${m.lengthCm.toStringAsFixed(1)} cm',
          ),
          _InfoRow(
            label: 'Naik berat badan ibu',
            value: '${m.motherGainKg.toStringAsFixed(m.motherGainKg % 1 == 0 ? 0 : 1)} kg',
            isLast: true,
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: const Color(0xFFE8EEF9),
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              textAlign: trailing == null ? TextAlign.center : TextAlign.start,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: Color(0xFF1565C0),
                decoration: TextDecoration.underline,
                decorationColor: Color(0xFF1565C0),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.highlight = false,
    this.isLast = false,
  });

  final String label;
  final String value;
  final bool highlight;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: isLast
              ? BorderSide.none
              : const BorderSide(color: Color(0xFFF0F0F0)),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, color: Color(0xFF334E68)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: highlight
                    ? const Color(0xFFD7E8FB)
                    : const Color(0xFFF1F5FB),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: highlight ? FontWeight.w800 : FontWeight.w700,
                  color: const Color(0xFF102A43),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
