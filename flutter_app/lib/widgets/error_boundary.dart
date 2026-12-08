import 'package:flutter/material.dart';
import '../firebase_service.dart';
import '../theme/app_theme.dart';
import '../utils/security.dart';

class _ParsedErrorDetails {
  final String errorMessage;
  final String? operationContext;

  const _ParsedErrorDetails({
    required this.errorMessage,
    this.operationContext,
  });
}

/// Catches uncaught Flutter rendering/framework errors and renders the
/// SmartFit recovery view matching src/components/ErrorBoundary.tsx.
class SmartFitErrorBoundary extends StatefulWidget {
  final Widget child;
  final VoidCallback? onReloadRequested;

  const SmartFitErrorBoundary({
    super.key,
    required this.child,
    this.onReloadRequested,
  });

  @override
  State<SmartFitErrorBoundary> createState() => _SmartFitErrorBoundaryState();
}

class _SmartFitErrorBoundaryState extends State<SmartFitErrorBoundary> {
  _ParsedErrorDetails? _capturedError;
  int _recoveryEpoch = 0;
  void Function(FlutterErrorDetails)? _previousFlutterErrorHandler;

  @override
  void initState() {
    super.initState();
    _previousFlutterErrorHandler = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      _previousFlutterErrorHandler?.call(details);
      debugPrint(
        'Application ErrorBoundary caught error: ${redactSensitiveText(details.exceptionAsString())}',
      );
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _capturedError = _parseError(details.exception);
        });
      });
    };
  }

  @override
  void dispose() {
    if (_previousFlutterErrorHandler != null) {
      FlutterError.onError = _previousFlutterErrorHandler;
    }
    super.dispose();
  }

  static _ParsedErrorDetails _parseError(Object error) {
    final raw = error.toString();
    var parsedMessage = raw.isNotEmpty
        ? raw.replaceFirst(RegExp(r'^Exception:\s*'), '')
        : 'An unexpected application error occurred.';
    String? operationContext;

    final parsed = safeJsonParse(parsedMessage);
    if (parsed is Map && parsed['error'] is String) {
      parsedMessage = parsed['error'] as String;
      final op = parsed['operationType']?.toString();
      final path = parsed['path']?.toString();
      if (op != null && op.isNotEmpty && path != null && path.isNotEmpty) {
        operationContext = '${op.toUpperCase()} · $path';
      }
    }

    final cleanMsg = redactSensitiveText(parsedMessage);
    final truncatedMsg =
        cleanMsg.length > 320 ? cleanMsg.substring(0, 320) : cleanMsg;

    String? cleanContext;
    if (operationContext != null) {
      final redacted = redactSensitiveText(operationContext);
      cleanContext =
          redacted.length > 140 ? redacted.substring(0, 140) : redacted;
    }

    return _ParsedErrorDetails(
      errorMessage: truncatedMsg,
      operationContext: cleanContext,
    );
  }

  void _handleReload() {
    setState(() {
      _capturedError = null;
      _recoveryEpoch++;
    });
    widget.onReloadRequested?.call();
  }

  Future<void> _handleSignOut() async {
    try {
      await firebaseService.auth.signOut();
    } catch (_) {
      // Ignore sign out errors during crash recovery
    }
    try {
      await firebaseService.googleSignIn.signOut();
    } catch (_) {
      // Ignore Google disconnect errors during recovery
    }
    if (!mounted) return;
    _handleReload();
  }

  @override
  Widget build(BuildContext context) {
    if (_capturedError != null) {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: SmartFitErrorFallbackView(
          errorMessage: _capturedError!.errorMessage,
          operationContext: _capturedError!.operationContext,
          onReload: _handleReload,
          onSignOut: _handleSignOut,
        ),
      );
    }

    return KeyedSubtree(
      key: ValueKey(_recoveryEpoch),
      child: widget.child,
    );
  }
}

class SmartFitErrorFallbackView extends StatelessWidget {
  final String errorMessage;
  final String? operationContext;
  final VoidCallback onReload;
  final VoidCallback onSignOut;

  const SmartFitErrorFallbackView({
    super.key,
    required this.errorMessage,
    this.operationContext,
    required this.onReload,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.bgOuter,
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.bgBase,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.borderHighlight),
            boxShadow: const [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.55),
                blurRadius: 32,
                offset: Offset(0, 16),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color.fromRGBO(217, 107, 82, 0.15),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color.fromRGBO(217, 107, 82, 0.30),
                  ),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.dangerLight,
                  size: 24,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Something went wrong',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textBright,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                errorMessage,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.accentLight,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              if (operationContext != null && operationContext!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.bgDeep,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderDark),
                  ),
                  child: Text(
                    operationContext!,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: onReload,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentPrimary,
                    foregroundColor: AppColors.textBright,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 15),
                  label: const Text(
                    'Reload App',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onSignOut,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: const Color(0xFF2A201F),
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.borderHighlight),
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.logout_rounded, size: 15),
                  label: const Text(
                    'Sign Out & Reset Session',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
