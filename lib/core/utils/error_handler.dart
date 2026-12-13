import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Configuration for developer support.
const String _developerWhatsAppNumber =
    '201000000000'; // Replace with actual number

/// A utility class for handling and presenting errors to the user in a friendly way.
class ErrorHandler {
  /// Shows a BottomSheet with detailed error information and actions to copy
  /// or send the error directly to developer support via WhatsApp.
  static Future<void> showErrorDialog(
    BuildContext context, {
    required dynamic error,
    StackTrace? stackTrace,
    String? customTitle,
  }) async {
    if (!context.mounted) return;

    final title = customTitle ?? 'عذراً، حدث خطأ غير متوقع!';
    final errorText = '$error${stackTrace != null ? '\n\n$stackTrace' : ''}';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  const Icon(
                    Icons.warning_rounded,
                    color: Colors.amber,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Subtitle
              Text(
                'يمكنك نسخ تفاصيل الخطأ أو إرسالها مباشرة لفريق الدعم الفني لمساعدتك.',
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(
                    ctx,
                  ).textTheme.bodyMedium?.color?.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 20),

              // Code Container
              Container(
                height: 200, // Fixed height for scrollable content
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade900,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Scrollbar(
                  child: SingleChildScrollView(
                    child: SelectableText(
                      errorText,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: Colors.amberAccent,
                      ),
                      textDirection: TextDirection.ltr,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Actions
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: errorText));
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(
                              content: Text('تم نسخ تفاصيل الخطأ بنجاح'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                          Navigator.of(ctx).pop();
                        }
                      },
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('نسخ الخطأ'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final encodedMessage = Uri.encodeComponent(
                          '*تطبيق المؤرخ - تقرير خطأ*\n\nتفاصيل الخطأ:\n```\n$errorText\n```',
                        );
                        final whatsappUrl = Uri.parse(
                          'https://wa.me/$_developerWhatsAppNumber?text=$encodedMessage',
                        );

                        try {
                          final launched = await launchUrl(
                            whatsappUrl,
                            mode: LaunchMode.externalApplication,
                          );
                          if (!launched && ctx.mounted) {
                            _fallbackToCopy(ctx, errorText);
                          }
                        } catch (_) {
                          if (ctx.mounted) {
                            _fallbackToCopy(ctx, errorText);
                          }
                        }
                      },
                      icon: const Icon(
                        Icons.support_agent_rounded,
                        color: Colors.white,
                      ),
                      label: const Text(
                        'إرسال للدعم',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(
                          0xFF25D366,
                        ), // WhatsApp Green
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _fallbackToCopy(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر فتح واتساب، تم نسخ الخطأ للحافظة'),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }
}
