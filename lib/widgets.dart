import 'package:flutter/material.dart';

import 'api.dart';
import 'login_screen.dart';
import 'models.dart';
import 'theme.dart';

Color statusColor(String? status) => switch (status) {
  'present' => success,
  'late' => warning,
  'absent' => danger,
  _ => const Color(0x2618181B),
};

class StatusSquare extends StatelessWidget {
  const StatusSquare(this.status, {super.key, this.size = 10});

  final String? status;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: statusColor(status),
          borderRadius: BorderRadius.circular(size > 12 ? 3 : 2),
        ),
      ),
    );
  }
}

class StatusLabel extends StatelessWidget {
  const StatusLabel(
    this.status, {
    super.key,
    this.count,
    this.detail,
    this.style,
  });

  final String? status;
  final int? count;
  final String? detail;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.bodyMedium!;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StatusSquare(status, size: (base.fontSize ?? 14) * 0.72),
        const SizedBox(width: 8),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: statusLabel(status)),
                if (count != null)
                  TextSpan(
                    text: ' $count',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                if (detail != null && detail!.isNotEmpty)
                  TextSpan(
                    text: '  $detail',
                    style: const TextStyle(color: muted),
                  ),
              ],
            ),
            style: base.copyWith(fontFeatures: tabular),
          ),
        ),
      ],
    );
  }
}

/// One square per pupil or day, in the order given.
class RegisterStrip extends StatelessWidget {
  const RegisterStrip(this.statuses, {super.key, this.size = 16});

  final List<String?> statuses;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final status in statuses) StatusSquare(status, size: size),
      ],
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, this.title, this.trailing, required this.child});

  final String? title;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title!,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    ?trailing,
                  ],
                ),
              ),
            ),
            const Divider(),
          ],
          child,
        ],
      ),
    );
  }
}

class LoadMessage extends StatelessWidget {
  const LoadMessage(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge!.copyWith(color: muted),
        ),
      ),
    );
  }
}

class LoadError extends StatelessWidget {
  const LoadError(this.message, {super.key, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<void> confirmLogOut(BuildContext context) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Log out?'),
      content: Text('You are logged in as ${Api.instance.user?.name}.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Log out'),
        ),
      ],
    ),
  );
  if (yes != true || !context.mounted) return;

  await Api.instance.logOut();
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (_) => false,
  );
}
