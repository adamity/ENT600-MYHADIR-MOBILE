import 'dart:math';

import 'package:flutter/material.dart';

import 'api.dart';
import 'models.dart';
import 'scanner_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Today's register for one class: counts, scanner, search and manual marking.
class TeacherScreen extends StatefulWidget {
  const TeacherScreen({super.key});

  @override
  State<TeacherScreen> createState() => _TeacherScreenState();
}

class _TeacherScreenState extends State<TeacherScreen> {
  final _api = Api.instance;
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  List<Classroom> _classes = [];
  Classroom? _class;
  DaySheet? _sheet;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _searchFocus.addListener(() => setState(() {}));
    _start();
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final classes = [
        for (final json in await _api.get('classrooms')) Classroom(json),
      ];
      final mine =
          classes
              .where((classroom) => classroom.teacherId == _api.user?.id)
              .firstOrNull ??
          classes.firstOrNull;
      _classes = classes;
      _class = mine;
      _sheet = mine == null
          ? null
          : DaySheet(await _api.get('classrooms/${mine.id}/attendance'));
    } on ApiException catch (e) {
      _error = e.message;
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _refresh() async {
    final classroom = _class;
    if (classroom == null) return;

    try {
      final sheet = DaySheet(
        await _api.get('classrooms/${classroom.id}/attendance'),
      );
      if (mounted && classroom == _class) setState(() => _sheet = sheet);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  Future<void> _pickClass() async {
    final picked = await showModalBottomSheet<Classroom>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Pick a class',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (final classroom in _classes)
              ListTile(
                title: Text(
                  classroom.name,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                trailing: classroom == _class
                    ? const Icon(Icons.check, color: primary)
                    : null,
                onTap: () => Navigator.pop(context, classroom),
              ),
          ],
        ),
      ),
    );
    if (picked == null || picked == _class) return;

    setState(() {
      _class = picked;
      _sheet = null;
      _search.clear();
    });
    await _refresh();
  }

  Future<void> _scan() async {
    _searchFocus.unfocus();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ScannerScreen(classroom: _class!, sheet: _sheet!),
      ),
    );
    await _refresh();
  }

  Future<void> _mark(Pupil pupil) async {
    _searchFocus.unfocus();
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MarkSheet(pupil: pupil, lateCutoff: _sheet!.lateCutoff),
    );
    if (message != null && mounted) {
      showMessage(context, message);
      _search.clear();
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _classes.length < 2
            ? Text(_class?.name ?? 'MyHadir')
            : InkWell(
                onTap: _pickClass,
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_class!.name),
                      const SizedBox(width: 4),
                      const Icon(Icons.expand_more),
                    ],
                  ),
                ),
              ),
        actions: [
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: () => confirmLogOut(context),
          ),
        ],
      ),
      body: switch ((_loading, _error, _sheet)) {
        (true, _, _) => const Center(child: CircularProgressIndicator()),
        (_, final String error, _) => LoadError(error, onRetry: _start),
        (_, _, null) when _class == null => const LoadMessage(
          'No classes for this year yet. Add them on the web dashboard.',
        ),
        (_, _, null) => const Center(child: CircularProgressIndicator()),
        (_, _, final DaySheet sheet) => _register(sheet),
      },
    );
  }

  Widget _register(DaySheet sheet) {
    final text = Theme.of(context).textTheme;
    final pupils = sheet.pupils;
    final query = _search.text.trim().toLowerCase();
    final shown = query.isEmpty
        ? pupils
        : pupils
              .where(
                (pupil) =>
                    pupil.name.toLowerCase().contains(query) ||
                    pupil.studentNo.toLowerCase().contains(query),
              )
              .toList();
    final sorted = [...pupils]
      ..sort(
        (a, b) => statusOrder
            .indexOf(a.status ?? '')
            .compareTo(statusOrder.indexOf(b.status ?? '')),
      );
    final side = max(16.0, (MediaQuery.sizeOf(context).width - 640) / 2);
    // While searching, the summary steps aside so the results sit above the keyboard.
    final searching = _searchFocus.hasFocus || _search.text.isNotEmpty;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(side, 16, side, 32),
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: searching
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${longDate(sheet.date)}. Late after ${clock(sheet.lateCutoff)}.',
                        style: text.bodyMedium!.copyWith(color: muted),
                      ),
                      const SizedBox(height: 12),
                      if (!sheet.isSchoolDay) ...[
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              'Not a school day. Scans still save, but nobody counts as absent.',
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'In class',
                                style: text.bodyMedium!.copyWith(
                                  color: muted,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    '${sheet.count('present') + sheet.count('late')}',
                                    style: text.displayMedium!.copyWith(
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -1,
                                      fontFeatures: tabular,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'of ${pupils.length}',
                                    style: text.titleMedium!.copyWith(
                                      color: muted,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              RegisterStrip([
                                for (final pupil in sorted) pupil.status,
                              ], size: 18),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 20,
                                runSpacing: 8,
                                children: [
                                  for (final status in statusOrder)
                                    StatusLabel(
                                      status,
                                      count: sheet.count(status),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _scan,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                        ),
                        icon: const Icon(Icons.qr_code_scanner),
                        label: const Text('Scan cards'),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
          ),
          TextField(
            controller: _search,
            focusNode: _searchFocus,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search name or student no',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _search.clear();
                        _searchFocus.unfocus();
                      },
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      query.isEmpty
                          ? 'No pupils are enrolled in this class today.'
                          : 'No pupil matches "${_search.text.trim()}".',
                      style: text.bodyMedium!.copyWith(color: muted),
                    ),
                  ),
                for (final (index, pupil) in shown.indexed) ...[
                  if (index > 0) const Divider(),
                  _PupilRow(pupil, onMark: () => _mark(pupil)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Use Mark for a pupil without their card, or for an absence with a reason.',
            style: text.bodySmall!.copyWith(color: muted),
          ),
        ],
      ),
    );
  }
}

class _PupilRow extends StatelessWidget {
  const _PupilRow(this.pupil, {required this.onMark});

  final Pupil pupil;
  final VoidCallback onMark;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final detail = [
      clock(pupil.time),
      pupil.reason ?? '',
    ].where((part) => part.isNotEmpty).join(', ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pupil.name,
                  style: text.bodyLarge!.copyWith(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      pupil.studentNo,
                      style: text.bodyMedium!.copyWith(
                        color: muted,
                        fontFeatures: tabular,
                      ),
                    ),
                    StatusLabel(pupil.status, detail: detail),
                  ],
                ),
              ],
            ),
          ),
          if (!pupil.recorded) ...[
            const SizedBox(width: 12),
            OutlinedButton(onPressed: onMark, child: const Text('Mark')),
          ],
        ],
      ),
    );
  }
}

/// Manual entry for a pupil without their card, or an absence with a reason.
class MarkSheet extends StatefulWidget {
  const MarkSheet({super.key, required this.pupil, required this.lateCutoff});

  final Pupil pupil;
  final String lateCutoff;

  @override
  State<MarkSheet> createState() => _MarkSheetState();
}

class _MarkSheetState extends State<MarkSheet> {
  static const _reasons = {
    'present': ['Forgot card', 'Card damaged'],
    'absent': ['MC', 'Family matter'],
  };

  final _reason = TextEditingController();
  String _status = 'present';
  TimeOfDay? _arrived;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _arrived ?? TimeOfDay.now(),
    );
    if (time != null) setState(() => _arrived = time);
  }

  Future<void> _save() async {
    if (_reason.text.trim().isEmpty) {
      setState(() => _error = 'Give a reason.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    final arrived = _arrived;
    try {
      final data = await Api.instance.post('attendances', {
        'student_id': widget.pupil.id,
        'status': _status,
        if (_status == 'present' && arrived != null)
          'checked_in_at':
              '${arrived.hour.toString().padLeft(2, '0')}:${arrived.minute.toString().padLeft(2, '0')}',
        'reason': _reason.text.trim(),
      });
      if (mounted) Navigator.pop(context, data['message'] as String);
    } on ApiException catch (e) {
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.pupil.name, style: text.titleLarge),
            Text(
              widget.pupil.studentNo,
              style: text.bodyMedium!.copyWith(
                color: muted,
                fontFeatures: tabular,
              ),
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'present', label: Text('Present')),
                ButtonSegment(value: 'absent', label: Text('Absent')),
              ],
              selected: {_status},
              showSelectedIcon: false,
              onSelectionChanged: (selection) => setState(() {
                _status = selection.first;
                _reason.clear();
                _error = null;
              }),
            ),
            if (_status == 'present') ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Arrived at',
                          style: text.bodyMedium!.copyWith(color: muted),
                        ),
                        Text(
                          _arrived?.format(context) ??
                              'Now, ${TimeOfDay.now().format(context)}',
                          style: text.titleMedium!.copyWith(
                            fontFeatures: tabular,
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: _pickTime,
                    child: const Text('Change'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Late after ${clock(widget.lateCutoff)}.',
                style: text.bodySmall!.copyWith(color: muted),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final reason in _reasons[_status]!)
                  ChoiceChip(
                    label: Text(reason),
                    selected: _reason.text == reason,
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      _reason.text = reason;
                      _error = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reason,
              maxLength: 255,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Reason',
                counterText: '',
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: text.bodyMedium!.copyWith(color: dangerText),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(
                _status == 'present' ? 'Mark present' : 'Mark absent',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
