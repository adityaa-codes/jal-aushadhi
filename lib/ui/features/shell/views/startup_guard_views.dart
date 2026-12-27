import 'package:material_ui/material_ui.dart';
import '../../../core/widgets/icon_tile_badge.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';

/// Explicit local-runtime notice shown when launching on Flutter Web.
class WebUnsupportedApp extends StatelessWidget {
  const WebUnsupportedApp({super.key});

  @override
  Widget build(BuildContext context) {
    final disableAnimations = View.maybeOf(context)
            ?.platformDispatcher
            .accessibilityFeatures
            .disableAnimations ??
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .disableAnimations;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'jal aushadhi',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      themeAnimationDuration: disableAnimations
          ? Duration.zero
          : AppMotion.guardFade,
      home: const _WebUnsupportedScreen(),
    );
  }
}

class _WebUnsupportedScreen extends StatelessWidget {
  const _WebUnsupportedScreen();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconTileBadge(
                          icon: Icons.shield_outlined,
                          color: colors.slateBlue,
                          size: 40,
                          iconSize: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              'local runtime required',
                              style: AppTypography.headlineSmall.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'jal aushadhi keeps your prescriptions, dose history, and biometric vault strictly on-device in local sqlite storage.',
                      style: AppTypography.bodyMedium.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'browser sandboxes do not provide native sqlite persistence or encrypted keychain unlock. install on android, ios, macos, linux, or windows.',
                      style: AppTypography.bodySmall.copyWith(
                        color: colors.textTertiary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fail-safe startup recovery screen shown when local SQLite fails to open or read settings.
///
/// Prevents corrupt database errors from silently routing into fresh onboarding and clearing tables.
class DatabaseRecoveryApp extends StatefulWidget {
  final String errorMessage;
  final Future<Widget?> Function()? onRetry;

  const DatabaseRecoveryApp({
    super.key,
    required this.errorMessage,
    this.onRetry,
  });

  @override
  State<DatabaseRecoveryApp> createState() => _DatabaseRecoveryAppState();
}

class _DatabaseRecoveryAppState extends State<DatabaseRecoveryApp> {
  bool _isRetrying = false;
  late String _errorMessage = widget.errorMessage;
  Widget? _recoveredApp;

  Future<void> _handleRetry() async {
    final retryCallback = widget.onRetry;
    if (retryCallback == null || _isRetrying) return;
    setState(() => _isRetrying = true);
    try {
      final app = await retryCallback();
      if (!mounted) return;
      if (app != null) {
        setState(() {
          _recoveredApp = app;
          _isRetrying = false;
        });
      } else {
        setState(() => _isRetrying = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isRetrying = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_recoveredApp != null) return _recoveredApp!;

    final disableAnimations = View.maybeOf(context)
            ?.platformDispatcher
            .accessibilityFeatures
            .disableAnimations ??
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .disableAnimations;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'jal aushadhi',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      themeAnimationDuration: disableAnimations
          ? Duration.zero
          : AppMotion.guardFade,
      home: Builder(
        builder: (ctx) {
          final colors = AppColors.of(ctx);
          return Scaffold(
            backgroundColor: colors.background,
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              IconTileBadge(
                                icon: Icons.storage_rounded,
                                color: colors.alertRed,
                                backgroundColor: colors.alertRedMuted,
                                size: 40,
                                iconSize: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    'vault database recovery needed',
                                    style: AppTypography.headlineSmall.copyWith(
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'jal aushadhi could not open your local database. no tables were cleared or reset to onboarding.',
                            style: AppTypography.bodyMedium.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.alertRedMuted,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _errorMessage,
                              style: AppTypography.mono(
                                fontSize: 11.5,
                                color: colors.alertRed,
                              ),
                            ),
                          ),
                          if (widget.onRetry != null) ...[
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: colors.slateBlue,
                                  foregroundColor: colors.onPrimary,
                                ),
                                onPressed: _isRetrying ? null : _handleRetry,
                                child: _isRetrying
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: colors.onPrimary,
                                          semanticsLabel:
                                              'Retrying database open',
                                        ),
                                      )
                                    : Text(
                                        'retry opening vault',
                                        style: AppTypography.sans(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: colors.onPrimary,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
