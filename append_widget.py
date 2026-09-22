import os

path = r'c:\dev\Flutter projects\Resala\lib\main.dart'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

widget_code = '''
// -----------------------------------------------------------------------------
// Global Error UI (Replaces Red Screen of Death)
// -----------------------------------------------------------------------------

class _GlobalErrorWidget extends StatelessWidget {
  const _GlobalErrorWidget({required this.details});
  final FlutterErrorDetails details;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF1E1E1E),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.amber, size: 64),
                const SizedBox(height: 16),
                const Text(
                  '?????? ??? ??? ??? ????? ?? ??? ??????.',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () {
                    ErrorHandler.showErrorDialog(
                      context,
                      error: details.exceptionAsString(),
                      stackTrace: details.stack,
                      customTitle: '?????? ??? ??????',
                    );
                  },
                  icon: const Icon(Icons.bug_report_rounded, color: Colors.black87),
                  label: const Text(
                    '??? ?????? ?????',
                    style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
'''

if 'class _GlobalErrorWidget' not in content:
    with open(path, 'a', encoding='utf-8') as f:
        f.write('\n' + widget_code)
    print('Widget added successfully.')
else:
    print('Widget already exists.')
