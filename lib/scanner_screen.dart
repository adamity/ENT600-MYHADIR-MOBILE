import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'api.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets.dart';

typedef _Result = ({
  String? status,
  IconData? icon,
  Color colour,
  String title,
  String detail,
});

/// Continuous scanning: the camera stays on and each card gets a result banner.
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({
    super.key,
    required this.classroom,
    required this.sheet,
  });

  final Classroom classroom;
  final DaySheet sheet;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final _api = Api.instance;
  late DaySheet _sheet = widget.sheet;
  _Result? _result;
  int _shown = 0;
  bool _busy = false;
  String? _lastCode;
  DateTime _lastSeen = DateTime(2000);

  // The camera reports a held card several times a second. A card counts again only
  // after it has been out of view for 3 seconds, so holding it still never warns.
  void _onDetect(BarcodeCapture capture) {
    final code = capture.barcodes
        .map((barcode) => barcode.rawValue)
        .nonNulls
        .firstOrNull;
    if (code == null || _busy) return;

    final now = DateTime.now();
    final held =
        code == _lastCode &&
        now.difference(_lastSeen) < const Duration(seconds: 3);
    _lastCode = code;
    _lastSeen = now;
    if (!held) _submit(code);
  }

  Future<void> _submit(String code) async {
    setState(() => _busy = true);

    _Result result;
    try {
      final attendance = (await _api.post('attendances/scan', {
        'token': code,
      }))['attendance'];
      final status = attendance['status'] as String;
      result = (
        status: status,
        icon: null,
        colour: statusColor(status),
        title: attendance['student']['name'] as String,
        detail: '${statusLabel(status)}, ${clock(attendance['checked_in_at'])}',
      );
      HapticFeedback.mediumImpact();
      unawaited(_refreshCounts());
    } on ApiException catch (e) {
      result = e.status == 409
          ? (
              status: null,
              icon: Icons.warning_amber_rounded,
              colour: warning,
              title: 'Already recorded',
              detail: e.message,
            )
          : (
              status: null,
              icon: Icons.error_outline,
              colour: danger,
              title: 'Not saved',
              detail: e.message,
            );
      HapticFeedback.vibrate();
    }

    if (!mounted) return;
    _lastSeen = DateTime.now();
    setState(() {
      _busy = false;
      _result = result;
      _shown++;
    });
  }

  Future<void> _refreshCounts() async {
    try {
      final sheet = DaySheet(
        await _api.get('classrooms/${widget.classroom.id}/attendance'),
      );
      if (mounted) setState(() => _sheet = sheet);
    } on ApiException {
      // Counts catch up on the class screen.
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final pupils = _sheet.pupils
      ..sort(
        (a, b) => statusOrder
            .indexOf(a.status ?? '')
            .compareTo(statusOrder.indexOf(b.status ?? '')),
      );
    final result = _result;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text('Scan cards')),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(onDetect: _onDetect, errorBuilder: _cameraError),
                const IgnorePointer(child: CustomPaint(painter: _Frame())),
              ],
            ),
          ),
          ColoredBox(
            color: Colors.white,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: result == null
                          ? Container(
                              key: const ValueKey(0),
                              constraints: const BoxConstraints(minHeight: 72),
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _busy
                                    ? 'Saving...'
                                    : 'Hold a pupil\'s card inside the frame.',
                                style: text.bodyLarge!.copyWith(color: muted),
                              ),
                            )
                          : _Banner(key: ValueKey(_shown), result: result),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.classroom.name,
                            style: text.titleMedium,
                          ),
                        ),
                        Text(
                          '${_sheet.count('present') + _sheet.count('late')} of ${pupils.length} in class',
                          style: text.bodyMedium!.copyWith(
                            color: muted,
                            fontFeatures: tabular,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    RegisterStrip([
                      for (final pupil in pupils) pupil.status,
                    ], size: 12),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Done'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cameraError(BuildContext context, MobileScannerException error) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            error.errorCode == MobileScannerErrorCode.permissionDenied
                ? 'Camera access is off. Allow it for MyHadir in Settings, then open this screen again.'
                : 'The camera could not start. Use Mark on the class list instead.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyLarge!.copyWith(color: Colors.white),
          ),
        ),
      ),
    );
  }
}

/// Aiming frame with the rest of the preview dimmed, so it shows on bright scenes too.
class _Frame extends CustomPainter {
  const _Frame();

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide * 0.62;
    final hole = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: size.center(Offset.zero),
        width: side,
        height: side,
      ),
      const Radius.circular(16),
    );
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(hole),
      Paint()..color = Colors.black54,
    );
    canvas.drawRRect(
      hole,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_Frame oldDelegate) => false;
}

class _Banner extends StatelessWidget {
  const _Banner({super.key, required this.result});

  final _Result result;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: result.colour.withValues(alpha: 0.14),
        border: Border.all(color: result.colour),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          if (result.icon != null)
            Icon(result.icon, color: ink, size: 28)
          else
            StatusSquare(result.status, size: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.title,
                  style: text.titleMedium!.copyWith(fontSize: 18),
                ),
                Text(
                  result.detail,
                  style: text.bodyLarge!.copyWith(fontFeatures: tabular),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
