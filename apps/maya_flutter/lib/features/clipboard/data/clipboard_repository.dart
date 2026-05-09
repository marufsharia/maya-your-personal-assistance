import 'package:flutter/services.dart';

import '../domain/clipboard_entry.dart';
import 'clipboard_local_store.dart';

class ClipboardRepository {
  ClipboardRepository({ClipboardLocalStore? localStore})
      : _localStore = localStore ?? ClipboardLocalStore();

  final ClipboardLocalStore _localStore;

  Future<List<ClipboardEntry>> list({
    String query = '',
    bool pinnedOnly = false,
    bool favoritesOnly = false,
    bool recentOnly = false,
    String category = 'All',
    ClipboardSortMode sortMode = ClipboardSortMode.newest,
  }) {
    return _localStore.list(
      query: query,
      pinnedOnly: pinnedOnly,
      favoritesOnly: favoritesOnly,
      recentOnly: recentOnly,
      category: category,
      sortMode: sortMode,
    );
  }

  Future<ClipboardStats> stats() => _localStore.stats();

  Future<ClipboardEntry?> saveCurrentClipboardText() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();

    if (text == null || text.isEmpty) {
      return null;
    }

    return _localStore.insertText(text, source: 'system');
  }

  Future<ClipboardEntry> saveManualText(String text,
      {String source = 'manual'}) {
    return _localStore.insertText(text.trim(), source: source);
  }

  Future<ClipboardEntry> saveImageFile(String filePath,
      {String source = 'image'}) {
    return _localStore.insertImage(filePath.trim(), source: source);
  }

  Future<void> setPinned(
      {required ClipboardEntry entry, required bool pinned}) {
    return _localStore.updatePin(id: entry.id, isPinned: pinned);
  }

  Future<void> setFavorite(
      {required ClipboardEntry entry, required bool favorite}) {
    return _localStore.updateFavorite(id: entry.id, isFavorite: favorite);
  }

  Future<void> copyToSystemClipboard(ClipboardEntry entry) async {
    await _localStore.incrementCopyCount(entry.id);
    if (entry.type == 'image' && entry.imagePath != null) {
      await Clipboard.setData(ClipboardData(text: entry.imagePath!));
      return;
    }
    await Clipboard.setData(ClipboardData(text: entry.content));
  }

  Future<void> copyRawTextToSystemClipboard(String text) {
    return Clipboard.setData(ClipboardData(text: text));
  }

  Future<void> editEntry({
    required ClipboardEntry entry,
    required String content,
    String? category,
    List<String>? tags,
  }) {
    return _localStore.updateContent(
      id: entry.id,
      content: content,
      source: 'edited',
      category: category,
      tags: tags,
    );
  }

  Future<void> updateMetadata({
    required ClipboardEntry entry,
    required String category,
    required List<String> tags,
  }) {
    return _localStore.updateMetadata(
      id: entry.id,
      category: category,
      tags: tags,
    );
  }

  Future<void> deleteById(int id) {
    return _localStore.deleteById(id);
  }

  Future<void> deleteMany(List<int> ids) => _localStore.deleteMany(ids);

  Future<void> setPinnedMany(List<int> ids, {required bool pinned}) {
    return _localStore.updatePinMany(ids, isPinned: pinned);
  }

  Future<void> setFavoriteMany(List<int> ids, {required bool favorite}) {
    return _localStore.updateFavoriteMany(ids, isFavorite: favorite);
  }

  Future<void> clearUnpinned() {
    return _localStore.clearUnpinned();
  }

  Future<void> autoCleanOld({int days = 30}) {
    return _localStore.clearOlderThanDays(days);
  }
}
