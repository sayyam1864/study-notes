import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import '../state/notes_store.dart';
import '../theme/app_theme.dart';
import '../ui.dart';
import 'buttons.dart';
import 'feedback.dart';
import 'glass.dart';

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Save an attachment to the user's device (browser download on web).
Future<void> downloadAttachment(BuildContext context, Attachment file) async {
  final store = context.read<NotesStore>();
  try {
    final bytes = await store.attachmentBytes(file);
    final dot = file.name.lastIndexOf('.');
    final base = dot > 0 ? file.name.substring(0, dot) : file.name;
    final ext = dot > 0 ? file.name.substring(dot + 1) : (file.isImage ? 'png' : 'pdf');
    await FileSaver.instance.saveFile(
      name: base,
      bytes: bytes,
      fileExtension: ext,
      mimeType: MimeType.custom,
      customMimeType: file.mimeType,
    );
    if (context.mounted) showToast(context, 'Downloaded ${file.name}');
  } on ApiException catch (e) {
    if (context.mounted) showToast(context, e.message, type: ToastType.error);
  } catch (e) {
    if (context.mounted) showToast(context, "Couldn't save ${file.name}.", type: ToastType.error);
  }
}

/// Image loaded through the authenticated API (with an in-memory cache).
class AuthedImage extends StatelessWidget {
  const AuthedImage({super.key, required this.file, this.fit = BoxFit.cover});

  final Attachment file;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    return FutureBuilder<Uint8List>(
      future: context.read<NotesStore>().attachmentBytes(file),
      builder: (context, snap) {
        if (snap.hasData) {
          return Image.memory(snap.data!, fit: fit, gaplessPlayback: true, semanticLabel: file.name);
        }
        if (snap.hasError) {
          return Center(child: Icon(Icons.broken_image_rounded, color: a.textMuted, size: 32));
        }
        return const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)));
      },
    );
  }
}

/// Grid of image previews followed by file tiles for PDFs.
class AttachmentGallery extends StatelessWidget {
  const AttachmentGallery({super.key, required this.files});

  final List<Attachment> files;

  @override
  Widget build(BuildContext context) {
    final images = files.where((f) => f.isImage).toList();
    final docs = files.where((f) => !f.isImage).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (images.isNotEmpty)
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth > 700 ? 3 : 2;
            const gap = 12.0;
            final size = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final img in images)
                  SizedBox(
                    width: size,
                    height: size * 0.72,
                    child: _ImageThumb(file: img, onOpen: () => openImageViewer(context, images, images.indexOf(img))),
                  ),
              ],
            );
          }),
        if (images.isNotEmpty && docs.isNotEmpty) const SizedBox(height: 12),
        for (final doc in docs) ...[
          AttachmentTile(
            name: doc.name,
            size: doc.size,
            isPdf: true,
            trailing: GlassIconButton(
              icon: Icons.download_rounded,
              tooltip: 'Download ${doc.name}',
              size: 38,
              onPressed: () => downloadAttachment(context, doc),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _ImageThumb extends StatelessWidget {
  const _ImageThumb({required this.file, required this.onOpen});

  final Attachment file;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    return Semantics(
      button: true,
      label: 'Open image ${file.name}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(decoration: BoxDecoration(color: a.glass)),
            AuthedImage(file: file),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: onOpen),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 24, 12, 10),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.transparent, Color(0xB3000000)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: Text(
                    file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A row describing a file, used for PDFs and for pending uploads.
class AttachmentTile extends StatelessWidget {
  const AttachmentTile({
    super.key,
    required this.name,
    required this.size,
    required this.isPdf,
    this.trailing,
    this.badge,
  });

  final String name;
  final int size;
  final bool isPdf;
  final Widget? trailing;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final color = isPdf ? a.danger : a.accent2;
    return GlassPanel(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(isPdf ? Icons.picture_as_pdf_rounded : Icons.image_rounded, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: a.textPrimary, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  [isPdf ? 'PDF document' : 'Image', formatBytes(size), if (badge != null) badge!].join(' · '),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Full-screen, zoomable image viewer with paging and download.
Future<void> openImageViewer(BuildContext context, List<Attachment> images, int initial) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close image viewer',
    barrierColor: Colors.black.withValues(alpha: 0.88),
    pageBuilder: (ctx, _, __) => _ImageViewer(images: images, initial: initial),
  );
}

class _ImageViewer extends StatefulWidget {
  const _ImageViewer({required this.images, required this.initial});

  final List<Attachment> images;
  final int initial;

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  late final PageController _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final file = widget.images[_index];
    return SafeArea(
      child: Stack(
        children: [
          PageView.builder(
            controller: _pages,
            itemCount: widget.images.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (_, i) => InteractiveViewer(
              maxScale: 5,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 72, 16, 24),
                child: AuthedImage(file: widget.images[i], fit: BoxFit.contain),
              ),
            ),
          ),
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${file.name}  ·  ${_index + 1}/${widget.images.length}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15, decoration: TextDecoration.none),
                  ),
                ),
                GlassIconButton(
                  icon: Icons.download_rounded,
                  tooltip: 'Download',
                  color: Colors.white,
                  onPressed: () => downloadAttachment(context, file),
                ),
                const SizedBox(width: 8),
                GlassIconButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Close',
                  color: Colors.white,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
