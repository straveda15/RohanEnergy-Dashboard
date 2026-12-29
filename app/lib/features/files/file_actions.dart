import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/network/api_client.dart';
import '../../core/util/downloads.dart';
import '../../core/widgets/common.dart';
import 'files_section.dart';

/// Share and save any downloaded file (an Excel report...). Replaced in tests (they need the phone's share sheet and "save as" dialog).
class FileActions {
  const FileActions({required this.share, required this.save, this.autoSave = false});

  /// Save as soon as the file arrives, so a tap on Download lands in Downloads (Android).
  final bool autoSave;
  final Future<void> Function(Uint8List bytes, String name, String mime, Rect? origin) share;

  /// Into the phone's Downloads folder; false when the user cancelled.
  final Future<bool> Function(Uint8List bytes, String name, String mime) save;
}

final fileActionsProvider = Provider<FileActions>((ref) => FileActions(
      share: (b, name, mime, origin) async {
        await SharePlus.instance.share(ShareParams(files: [XFile.fromData(b, mimeType: mime, name: name)], fileNameOverrides: [name], sharePositionOrigin: origin));
      },
      save: saveToDownloads,
      autoSave: Platform.isAndroid,
    ));

/// A downloaded file: its name, and Open (the phone's own app), Share and Save. On Android it is saved to Downloads straight away.
Future<void> showFileReady(BuildContext context, WidgetRef ref, Download d) => showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (_) => _FileReady(d, ScaffoldMessenger.of(context)),
    );

class _FileReady extends ConsumerStatefulWidget {
  const _FileReady(this.d, this.messenger);
  final Download d;
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_FileReady> createState() => _FileReadyState();
}

class _FileReadyState extends ConsumerState<_FileReady> {
  bool _saving = false, _saved = false;

  late final _bytes = Uint8List.fromList(widget.d.bytes);
  String get _mime => widget.d.mime.isEmpty ? 'application/octet-stream' : widget.d.mime;

  @override
  void initState() {
    super.initState();
    if (ref.read(fileActionsProvider).autoSave) _save(auto: true);
  }

  void _say(String text) => widget.messenger.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save({bool auto = false}) async {
    _saving = true;
    if (!auto) setState(() {});
    try {
      final ok = await ref.read(fileActionsProvider).save(_bytes, widget.d.name, _mime);
      if (ok) _saved = true;
      if (ok && !auto) _say(savedMessage(widget.d.name));
    } catch (e) {
      _say('Could not finish: ${ErrorView.messageOf(e)}');
    }
    _saving = false;
    if (mounted) setState(() {});
  }

  Future<void> _run(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      _say('Could not finish: ${ErrorView.messageOf(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.description_outlined, color: Color(0xFF047857)),
          const SizedBox(width: 10),
          Expanded(child: Text(d.name, key: const Key('file-ready-name'), style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
        if (_saved)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Row(key: Key('file-ready-saved'), children: [
              Icon(Icons.check_circle, size: 18, color: Color(0xFF047857)),
              SizedBox(width: 6),
              Expanded(child: Text('Saved in your Downloads folder', style: TextStyle(fontSize: 13, color: Color(0xFF047857)))),
            ]),
          ),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(key: const Key('file-ready-open'), onPressed: () => _run(() => ref.read(openFileProvider)(d.name, d.bytes)), icon: const Icon(Icons.open_in_new, size: 18), label: const Text('Open')),
          Builder(
            builder: (b) => OutlinedButton.icon(
              key: const Key('file-ready-share'),
              onPressed: () => _run(() async {
                final box = b.findRenderObject() as RenderBox?;
                await ref.read(fileActionsProvider).share(_bytes, d.name, _mime, box == null ? null : box.localToGlobal(Offset.zero) & box.size);
              }),
              icon: const Icon(Icons.ios_share, size: 18),
              label: const Text('Share'),
            ),
          ),
          if (!_saved)
            OutlinedButton.icon(
              key: const Key('file-ready-save'),
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.download_outlined, size: 18),
              label: const Text('Save'),
            ),
        ]),
      ]),
    );
  }
}
