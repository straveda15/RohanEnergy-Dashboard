import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/network/api_client.dart';
import '../../core/widgets/common.dart';
import 'files_section.dart';

/// Share and save any downloaded file (an Excel report...). Replaced in tests (they need the phone's share sheet and "save as" dialog).
class FileActions {
  const FileActions({required this.share, required this.save});
  final Future<void> Function(Uint8List bytes, String name, String mime, Rect? origin) share;

  /// The phone's "save as"; false when the user cancelled.
  final Future<bool> Function(Uint8List bytes, String name, String mime) save;
}

final fileActionsProvider = Provider<FileActions>((ref) => FileActions(
      share: (b, name, mime, origin) async {
        await SharePlus.instance.share(ShareParams(files: [XFile.fromData(b, mimeType: mime, name: name)], fileNameOverrides: [name], sharePositionOrigin: origin));
      },
      save: (b, name, mime) async => await FilePicker.saveFile(fileName: name, bytes: b, mimeType: mime, dialogTitle: 'Save $name') != null,
    ));

/// A downloaded file: its name, and Open (the phone's own app), Share and Save.
Future<void> showFileReady(BuildContext context, WidgetRef ref, Download d) => showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (ctx) {
        final m = ScaffoldMessenger.of(context);
        Future<void> run(Future<String?> Function() f) async {
          try {
            final done = await f();
            if (done != null) m.showSnackBar(SnackBar(content: Text(done)));
          } catch (e) {
            m.showSnackBar(SnackBar(content: Text('Could not finish: ${ErrorView.messageOf(e)}')));
          }
        }

        final bytes = Uint8List.fromList(d.bytes);
        final mime = d.mime.isEmpty ? 'application/octet-stream' : d.mime;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.description_outlined, color: Color(0xFF047857)),
              const SizedBox(width: 10),
              Expanded(child: Text(d.name, key: const Key('file-ready-name'), style: const TextStyle(fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(key: const Key('file-ready-open'), onPressed: () => run(() async { await ref.read(openFileProvider)(d.name, d.bytes); return null; }), icon: const Icon(Icons.open_in_new, size: 18), label: const Text('Open')),
              Builder(
                builder: (b) => OutlinedButton.icon(
                  key: const Key('file-ready-share'),
                  onPressed: () => run(() async {
                    final box = b.findRenderObject() as RenderBox?;
                    await ref.read(fileActionsProvider).share(bytes, d.name, mime, box == null ? null : box.localToGlobal(Offset.zero) & box.size);
                    return null;
                  }),
                  icon: const Icon(Icons.ios_share, size: 18),
                  label: const Text('Share'),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('file-ready-save'),
                onPressed: () => run(() async => await ref.read(fileActionsProvider).save(bytes, d.name, mime) ? '${d.name} saved' : null),
                icon: const Icon(Icons.download_outlined, size: 18),
                label: const Text('Save'),
              ),
            ]),
          ]),
        );
      },
    );
