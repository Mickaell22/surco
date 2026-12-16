import 'package:flutter/material.dart';

import '../library.dart';
import '../main.dart';
import '../native.dart';
import '../theme.dart';
import 'home.dart';
import 'widgets.dart';

/// [onSelect], si se da, agrega "Seleccionar" para elegir varias canciones.
void showSongActions(BuildContext context, Song s, {VoidCallback? onSelect}) {
  // Si venía del buscador, que el teclado no vuelva a abrirse al cerrar el menú.
  FocusManager.instance.primaryFocus?.unfocus();
  final l = Ledger.of(context);
  void go(VoidCallback f) {
    Navigator.pop(context);
    f();
  }

  showModalBottomSheet<void>(
    context: context,
    // Con siete acciones el menú pasa la altura por defecto (9/16 de pantalla)
    // y la última quedaba tapada por la barra de navegación.
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              children: [
                Cover(s, size: 52, radius: 10),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.title,
                        maxLines: 2,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: l.ink),
                      ),
                      Text(
                        '${s.artist} · ${s.album}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: l.inkSoft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          _Action(Icons.playlist_play_rounded, 'Reproducir a continuación', () => go(() => player.playNext(s))),
          _Action(Icons.playlist_add_rounded, 'Agregar a la cola', () => go(() => player.enqueue(s))),
          _Action(
            Icons.person_outline_rounded,
            'Ir al artista',
            () => go(() {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => GroupPage(s.artist, library.byArtist[s.artist] ?? [s])),
              );
            }),
          ),
          _Action(
            Icons.album_outlined,
            'Ir al álbum',
            () => go(() {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => GroupPage(s.album, library.byAlbum[s.album] ?? [s])),
              );
            }),
          ),
          _Action(Icons.share_outlined, 'Compartir', () => go(() => shareSong(s))),
          _Action(Icons.folder_open_outlined, 'Abrir ubicación', () => go(() => openLocation(context, s))),
          if (onSelect != null) _Action(Icons.checklist_rounded, 'Seleccionar varias', () => go(onSelect)),
          _Action(Icons.delete_outline_rounded, 'Borrar del teléfono', () => go(() => confirmDelete(context, [s]))),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

class _Action extends StatelessWidget {
  const _Action(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = Ledger.of(context);
    return ListTile(
      leading: Icon(icon, color: l.inkSoft),
      title: Text(label, style: TextStyle(fontSize: 15, color: l.ink)),
      onTap: onTap,
    );
  }
}

/// Abre la carpeta de la canción en el gestor de archivos; si el teléfono no
/// tiene uno que la abra, muestra la ruta.
Future<void> openLocation(BuildContext context, Song s) async {
  final dir = s.path.substring(0, s.path.lastIndexOf('/'));
  if (await openFolder(dir) || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(persist: false, content: Text('Está en $dir')));
}

/// Pide confirmación, borra los archivos y los saca de la cola y la biblioteca.
/// Devuelve las rutas que quedaron borradas.
Future<Set<String>> confirmDelete(BuildContext context, List<Song> songs) async {
  final one = songs.length == 1;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(one ? 'Borrar canción' : 'Borrar ${songs.length} canciones'),
      content: Text(
        one
            ? 'Se borra "${songs.first.title}" de ${songs.first.artist} del teléfono. No se puede deshacer.'
            : 'Se borran ${songs.length} canciones del teléfono. No se puede deshacer.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Theme.of(d).colorScheme.error),
          onPressed: () => Navigator.pop(d, true),
          child: const Text('Borrar'),
        ),
      ],
    ),
  );
  if (ok != true) return {};
  final deleted = await deleteSongFiles([for (final s in songs) s.path]);
  for (final path in deleted) {
    await player.forget(path);
  }
  if (deleted.isNotEmpty) await library.scan();
  if (context.mounted) {
    final missed = songs.length - deleted.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        persist: false,
        content: Text(switch ((one, missed)) {
          (true, 0) => 'Se borró "${songs.first.title}".',
          (true, _) => 'No se borró "${songs.first.title}".',
          (false, 0) => 'Se borraron ${songs.length} canciones.',
          _ => 'Se borraron ${deleted.length} de ${songs.length} canciones.',
        }),
      ),
    );
  }
  return deleted;
}
