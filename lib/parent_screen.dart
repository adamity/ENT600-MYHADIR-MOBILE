import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'api.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets.dart';

/// Everything about one child on a single page: today, this month, PBD and activities.
class ParentScreen extends StatefulWidget {
  const ParentScreen({super.key});

  @override
  State<ParentScreen> createState() => _ParentScreenState();
}

class _ParentScreenState extends State<ParentScreen> {
  final _api = Api.instance;
  List<Child> _children = [];
  int _index = 0;
  DateTime _month = _currentMonth();
  Month? _attendance;
  Map<String, List<PbdRecord>> _pbd = {};
  String _period = 'end_year';
  List<Activity> _activities = [];
  String? _error;
  bool _loading = true;
  bool _polling = false;
  Timer? _timer;
  late final AppLifecycleListener _lifecycle;

  static DateTime _currentMonth() =>
      DateTime(DateTime.now().year, DateTime.now().month);

  Child get _child => _children[_index];

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: _startPolling,
      onHide: () => _timer?.cancel(),
    );
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      _children = [for (final json in await _api.get('children')) Child(json)];
      _index = 0;
      if (_children.isNotEmpty) await _loadChild();
      _startPolling();
    } on ApiException catch (e) {
      _error = e.message;
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadChild() async {
    final child = _child;
    final [attendance, pbd, activities] = await Future.wait([
      _api.get('children/${child.id}/attendance', {'month': apiMonth(_month)}),
      _api.get('children/${child.id}/pbd'),
      _api.get('children/${child.id}/activities'),
    ]);
    if (child != _child) return;

    _attendance = Month(attendance);
    // An empty result comes back as [] rather than {}.
    _pbd = pbd is Map
        ? {
            for (final entry in pbd.entries)
              entry.key as String: [
                for (final json in entry.value) PbdRecord(json),
              ],
          }
        : {};
    if (_pbd[_period]?.isEmpty ?? true) {
      _period = _pbd['end_year']?.isNotEmpty == true ? 'end_year' : 'mid_year';
    }
    _activities = [for (final json in activities) Activity(json)];
  }

  Future<void> _refresh() async {
    try {
      await _reloadChildren();
      if (_children.isNotEmpty) await _loadChild();
      if (mounted) setState(() {});
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  Future<void> _reloadChildren() async {
    final selected = _children.isEmpty ? null : _child.id;
    final fresh = [for (final json in await _api.get('children')) Child(json)];
    _children = fresh;
    _index = max(0, fresh.indexWhere((child) => child.id == selected));
  }

  // No push notifications in the prototype: while the app is open it asks every
  // 5 seconds, which is enough for the parent to see the scan almost at once.
  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _poll());
    _poll();
  }

  Future<void> _poll() async {
    if (_polling || _loading || _children.isEmpty) return;
    _polling = true;

    try {
      final before = {
        for (final child in _children) child.id: child.today.status,
      };
      await _reloadChildren();
      if (!mounted || _children.isEmpty) return;

      const inSchool = {'present', 'late'};
      final arrived = _children.where(
        (child) =>
            inSchool.contains(child.today.status) &&
            !inSchool.contains(before[child.id]),
      );
      final changed = before[_child.id] != _child.today.status;
      if (changed && apiMonth(_month) == apiMonth(DateTime.now())) {
        _attendance = Month(
          await _api.get('children/${_child.id}/attendance', {
            'month': apiMonth(_month),
          }),
        );
      }

      if (!mounted) return;
      setState(() {});
      if (arrived.isEmpty) return;
      final other = arrived.length == 1 && arrived.first.id != _child.id
          ? arrived.first
          : null;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              arrived
                  .map(
                    (child) =>
                        '${child.name} arrived at ${clock(child.today.time)}.',
                  )
                  .join('\n'),
            ),
            action: other == null
                ? null
                : SnackBarAction(
                    label: 'Show',
                    onPressed: () => _select(
                      _children.indexWhere((child) => child.id == other.id),
                    ),
                  ),
          ),
        );
    } on ApiException {
      // A missed poll is retried in 5 seconds.
    } finally {
      _polling = false;
    }
  }

  Future<void> _pickChild() async {
    final index = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Switch child',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (final (index, child) in _children.indexed)
              ListTile(
                leading: _Initials(child.name),
                title: Text(
                  child.name,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.w500),
                ),
                subtitle: Text(child.classroom ?? 'No class this year'),
                trailing: index == _index
                    ? const Icon(Icons.check, color: primary)
                    : null,
                onTap: () => Navigator.pop(context, index),
              ),
          ],
        ),
      ),
    );
    if (index != null) await _select(index);
  }

  Future<void> _select(int index) async {
    if (index < 0 || index == _index) return;

    setState(() {
      _index = index;
      _month = _currentMonth();
      _attendance = null;
    });
    try {
      await _loadChild();
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
    if (mounted) setState(() {});
  }

  Future<void> _showMonth(int step) async {
    final child = _child;
    final month = DateTime(_month.year, _month.month + step);
    setState(() {
      _month = month;
      _attendance = null;
    });

    try {
      final attendance = Month(
        await _api.get('children/${child.id}/attendance', {
          'month': apiMonth(month),
        }),
      );
      if (mounted && child == _child && month == _month) {
        setState(() => _attendance = attendance);
      }
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final side = max(16.0, (MediaQuery.sizeOf(context).width - 640) / 2);

    return Scaffold(
      appBar: AppBar(
        title: const Text('MyHadir'),
        actions: [
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: () => confirmLogOut(context),
          ),
        ],
      ),
      body: switch ((_loading, _error)) {
        (true, _) => const Center(child: CircularProgressIndicator()),
        (_, final String error) => LoadError(error, onRetry: _start),
        _ when _children.isEmpty => const LoadMessage(
          'No children are linked to your account yet. Ask the school office to link them.',
        ),
        _ => RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(side, 16, side, 32),
            children: [
              _childCard(),
              const SizedBox(height: 12),
              _today(),
              const SizedBox(height: 12),
              _monthPanel(),
              const SizedBox(height: 12),
              _pbdPanel(),
              const SizedBox(height: 12),
              _activitiesPanel(),
            ],
          ),
        ),
      },
    );
  }

  Widget _childCard() {
    final text = Theme.of(context).textTheme;
    final many = _children.length > 1;

    return Card(
      child: InkWell(
        onTap: many ? _pickChild : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _Initials(_child.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_child.name, style: text.titleMedium),
                    Text(
                      [
                        _child.classroom ?? 'No class this year',
                        _child.studentNo,
                      ].join(', '),
                      style: text.bodyMedium!.copyWith(
                        color: muted,
                        fontFeatures: tabular,
                      ),
                    ),
                  ],
                ),
              ),
              if (many) ...[
                const SizedBox(width: 8),
                Text(
                  '${_index + 1} of ${_children.length}',
                  style: text.bodyMedium!.copyWith(color: muted),
                ),
                const Icon(Icons.unfold_more, color: muted),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _today() {
    final text = Theme.of(context).textTheme;
    final today = _child.today;
    final detail = switch (today.status) {
      'present' || 'late' =>
        'Arrived ${clock(today.time)}, ${methodLabel(today.method)}${today.reason == null ? '' : ' (${today.reason})'}',
      'absent' => today.reason ?? '',
      'not_yet' => 'Not scanned in yet. This updates by itself.',
      _ => '',
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Today',
                    style: text.bodyMedium!.copyWith(
                      color: muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  longDate(DateTime.now()),
                  style: text.bodyMedium!.copyWith(color: muted),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Column(
                key: ValueKey('${_child.id} ${today.status} ${today.time}'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusLabel(
                    today.status,
                    style: text.headlineSmall!.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (detail.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      detail,
                      style: text.bodyLarge!.copyWith(fontFeatures: tabular),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _monthPanel() {
    final text = Theme.of(context).textTheme;
    final month = _attendance;
    final days = month?.days ?? [];
    final notable = days
        .where((day) => day.status == 'late' || day.status == 'absent')
        .toList()
        .reversed;

    return Panel(
      title: 'Attendance',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Previous month',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => _showMonth(-1),
          ),
          Text(
            monthName(_month),
            style: text.bodyMedium!.copyWith(fontWeight: FontWeight.w500),
          ),
          IconButton(
            tooltip: 'Next month',
            icon: const Icon(Icons.chevron_right),
            onPressed: _month == _currentMonth() ? null : () => _showMonth(1),
          ),
        ],
      ),
      child: month == null
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 20,
                    runSpacing: 8,
                    children: [
                      for (final status in ['present', 'late', 'absent'])
                        StatusLabel(status, count: month.count(status)),
                    ],
                  ),
                  if (days.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    RegisterStrip([
                      for (final day in days) day.status,
                    ], size: 14),
                  ],
                  const SizedBox(height: 16),
                  if (notable.isEmpty)
                    Text(
                      days.isEmpty
                          ? 'No school days recorded this month.'
                          : 'No late or absent days this month.',
                      style: text.bodyMedium!.copyWith(color: muted),
                    )
                  else ...[
                    Text(
                      'Late and absent days',
                      style: text.bodyMedium!.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    for (final day in notable)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 96,
                              child: Text(
                                shortDate(day.date),
                                style: text.bodyMedium!.copyWith(
                                  color: muted,
                                  fontFeatures: tabular,
                                ),
                              ),
                            ),
                            Expanded(
                              child: StatusLabel(
                                day.status,
                                detail: day.status == 'late'
                                    ? clock(day.time)
                                    : day.reason ?? '',
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _pbdPanel() {
    final text = Theme.of(context).textTheme;
    final records = _pbd[_period] ?? [];

    return Panel(
      title: 'PBD',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'mid_year', label: Text('Mid year')),
                ButtonSegment(value: 'end_year', label: Text('End of year')),
              ],
              selected: {_period},
              showSelectedIcon: false,
              onSelectionChanged: (selection) =>
                  setState(() => _period = selection.first),
            ),
          ),
          if (records.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No PBD for this period yet.',
                style: text.bodyMedium!.copyWith(color: muted),
              ),
            ),
          for (final (index, record) in records.indexed) ...[
            if (index > 0) const Divider(indent: 16, endIndent: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          record.subject,
                          style: text.bodyLarge!.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (record.comment?.isNotEmpty ?? false)
                          Text(
                            record.comment!,
                            style: text.bodyMedium!.copyWith(color: muted),
                          ),
                      ],
                    ),
                  ),
                  _LevelMeter(record.level),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 36,
                    child: Text(
                      'TP${record.level}',
                      textAlign: TextAlign.right,
                      style: text.bodyLarge!.copyWith(
                        fontWeight: FontWeight.w600,
                        fontFeatures: tabular,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Text(
              'TP = Tahap Penguasaan, level 1 to 6.',
              style: text.bodySmall!.copyWith(color: muted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _activitiesPanel() {
    final text = Theme.of(context).textTheme;

    return Panel(
      title: 'Activities',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_activities.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No activities yet.',
                style: text.bodyMedium!.copyWith(color: muted),
              ),
            ),
          for (final (index, activity) in _activities.indexed) ...[
            if (index > 0) const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          activity.title,
                          style: text.bodyLarge!.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        fullDate(activity.heldOn),
                        style: text.bodyMedium!.copyWith(
                          color: muted,
                          fontFeatures: tabular,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${activity.level[0].toUpperCase()}${activity.level.substring(1)} level'
                    '${activity.achievement == null ? '' : ', ${activity.achievement}'}',
                    style: text.bodyMedium!.copyWith(color: muted),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    const skip = {'bin', 'binti', 'a/l', 'a/p'};
    final initials = name
        .split(' ')
        .where((word) => word.isNotEmpty && !skip.contains(word.toLowerCase()))
        .take(2)
        .map((word) => word[0])
        .join();

    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        initials.toUpperCase(),
        style: Theme.of(
          context,
        ).textTheme.titleMedium!.copyWith(color: primary),
      ),
    );
  }
}

class _LevelMeter extends StatelessWidget {
  const _LevelMeter(this.level);

  final int level;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var step = 1; step <= 6; step++)
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(left: 3),
            decoration: BoxDecoration(
              color: step <= level ? primary : hairline,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}
