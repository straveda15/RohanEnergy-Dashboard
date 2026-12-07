import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../network/api_exception.dart';

/// Shared building blocks for every screen: loading, error with retry, empty state, logos, busy button.

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.label});
  final String? label;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(),
          if (label != null) ...[const SizedBox(height: 12), Text(label!, style: Theme.of(context).textTheme.bodyMedium)],
        ]),
      );
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry, this.icon});
  final String message;
  final VoidCallback? onRetry;
  final IconData? icon;

  /// The text to show for any error (an [ApiException] carries the server's own message).
  static String messageOf(Object error) => error is ApiException ? error.message : 'Something went wrong. Please try again.';

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon ?? Icons.error_outline, size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 12),
            Text(message, key: const Key('error-message'), textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(key: const Key('error-retry'), onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Try again')),
            ],
          ]),
        ),
      );
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.message, this.icon = Icons.inbox_outlined});
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          ]),
        ),
      );
}

/// The HPCL and Rohan Energy logos, as on the web's sign-in card.
class AppLogos extends StatelessWidget {
  const AppLogos({super.key, this.height = 46});
  final double height;

  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        SvgPicture.asset('assets/images/logo-hpcl.svg', height: height * 1.25, semanticsLabel: 'HPCL'),
        Container(width: 1, height: height * 0.8, margin: const EdgeInsets.symmetric(horizontal: 16), color: const Color(0xFFE5E7EB)),
        Image.asset('assets/images/logo-rohan.png', height: height * 1.25, semanticLabel: 'Rohan Energy'),
      ]);
}

/// A full-width button that shows a spinner and ignores taps while [busy].
class BusyButton extends StatelessWidget {
  const BusyButton({super.key, required this.label, required this.busy, required this.onPressed});
  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 48,
        child: FilledButton(
          onPressed: busy ? null : onPressed,
          child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : Text(label),
        ),
      );
}

/// Red error text under a form (sign-in, password change).
class FormError extends StatelessWidget {
  const FormError(this.message, {super.key});
  final String? message;

  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Container(
          key: const Key('form-error'),
          width: double.infinity,
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFFFDE8E8), borderRadius: BorderRadius.circular(8)),
          child: Text(message!, style: const TextStyle(color: Color(0xFFC81E1E), fontSize: 13)),
        );
}
