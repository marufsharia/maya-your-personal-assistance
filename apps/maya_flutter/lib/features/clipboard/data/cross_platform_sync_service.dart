import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;

enum SyncStatus {
  idle,
  syncing,
  success,
  error,
  offline,
}

enum SyncDirection {
  pull,
  push,
  bidirectional,
}

enum ConflictResolution {
  keepLocal,
  keepRemote,
  merge,
}

class SyncConfig {
  final String? serverUrl;
  final String? apiKey;
  final String deviceId;
  final SyncDirection direction;
  final Duration syncInterval;
  final bool wifiOnly;

  const SyncConfig({
    this.serverUrl,
    this.apiKey,
    required this.deviceId,
    this.direction = SyncDirection.bidirectional,
    this.syncInterval = const Duration(minutes: 5),
    this.wifiOnly = true,
  });

  SyncConfig copyWith({
    String? serverUrl,
    String? apiKey,
    String? deviceId,
    SyncDirection? direction,
    Duration? syncInterval,
    bool? wifiOnly,
  }) {
    return SyncConfig(
      serverUrl: serverUrl ?? this.serverUrl,
      apiKey: apiKey ?? this.apiKey,
      deviceId: deviceId ?? this.deviceId,
      direction: direction ?? this.direction,
      syncInterval: syncInterval ?? this.syncInterval,
      wifiOnly: wifiOnly ?? this.wifiOnly,
    );
  }
}

class SyncItem {
  final String id;
  final String content;
  final String type;
  final String category;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final Map<String, dynamic> metadata;

  const SyncItem({
    required this.id,
    required this.content,
    required this.type,
    required this.category,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.metadata = const {},
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'content': content,
        'type': type,
        'category': category,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'is_deleted': isDeleted,
        'metadata': metadata,
      };

  factory SyncItem.fromJson(Map<String, dynamic> json) => SyncItem(
        id: json['id'] as String,
        content: json['content'] as String,
        type: json['type'] as String,
        category: json['category'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: DateTime.parse(json['updated_at'] as String),
        isDeleted: json['is_deleted'] as bool? ?? false,
        metadata: json['metadata'] as Map<String, dynamic>? ?? {},
      );

  SyncItem copyWith({
    String? id,
    String? content,
    String? type,
    String? category,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isDeleted,
    Map<String, dynamic>? metadata,
  }) =>
      SyncItem(
        id: id ?? this.id,
        content: content ?? this.content,
        type: type ?? this.type,
        category: category ?? this.category,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        isDeleted: isDeleted ?? this.isDeleted,
        metadata: metadata ?? this.metadata,
      );
}

class CrossPlatformSyncService {
  static final CrossPlatformSyncService _instance =
      CrossPlatformSyncService._internal();
  factory CrossPlatformSyncService() => _instance;
  CrossPlatformSyncService._internal();

  SyncConfig? _config;
  SyncStatus _status = SyncStatus.idle;
  Timer? _syncTimer;
  final List<SyncItem> _localChanges = [];
  final _statusController = StreamController<SyncStatus>.broadcast();
  final _conflictController = StreamController<SyncConflict>.broadcast();

  Stream<SyncStatus> get statusStream => _statusController.stream;
  Stream<SyncConflict> get conflictStream => _conflictController.stream;

  bool get isConfigured =>
      _config?.serverUrl != null && _config?.apiKey != null;
  SyncStatus get status => _status;

  void configure(SyncConfig config) {
    _config = config;
  }

  void startAutoSync() {
    if (!isConfigured) return;

    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(_config!.syncInterval, (_) => sync());
  }

  void stopAutoSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  Future<SyncResult> sync() async {
    if (!isConfigured) {
      return SyncResult.fail('Not configured');
    }

    _updateStatus(SyncStatus.syncing);

    try {
      final now = DateTime.now();

      if (_config!.direction == SyncDirection.push ||
          _config!.direction == SyncDirection.bidirectional) {
        await _pushChanges();
      }

      if (_config!.direction == SyncDirection.pull ||
          _config!.direction == SyncDirection.bidirectional) {
        await _pullChanges(now);
      }

      _updateStatus(SyncStatus.success);
      return SyncResult.success();
    } catch (e) {
      _updateStatus(SyncStatus.error);
      return SyncResult.fail(e.toString());
    }
  }

  Future<void> _pushChanges() async {
    if (_localChanges.isEmpty) return;

    final changes = _localChanges
        .where((item) => !item.isDeleted || _wasRecentlyDeleted(item))
        .toList();

    if (changes.isEmpty) return;

    final response = await http.post(
      Uri.parse('${_config!.serverUrl}/api/sync/push'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${_config!.apiKey}',
        'X-Device-ID': _config!.deviceId,
      },
      body: jsonEncode({
        'changes': changes.map((c) => c.toJson()).toList(),
        'timestamp': DateTime.now().toIso8601String(),
      }),
    );

    if (response.statusCode == 200) {
      _localChanges.clear();
    }
  }

  Future<void> _pullChanges(DateTime since) async {
    final response = await http.get(
      Uri.parse(
        '${_config!.serverUrl}/api/sync/pull?since=${since.toIso8601String()}',
      ),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${_config!.apiKey}',
        'X-Device-ID': _config!.deviceId,
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final changes = (data['changes'] as List<dynamic>?)
              ?.map((c) => SyncItem.fromJson(c as Map<String, dynamic>))
              .toList() ??
          [];

      for (final item in changes) {
        await _handleIncomingChange(item);
      }
    }
  }

  Future<void> _handleIncomingChange(SyncItem item) async {
    final conflict = _detectConflict(item);
    if (conflict != null) {
      _conflictController.add(conflict);
      return;
    }
  }

  SyncConflict? _detectConflict(SyncItem item) {
    return null;
  }

  void queueForSync(SyncItem item) {
    _localChanges.add(item);
  }

  bool _wasRecentlyDeleted(SyncItem item) {
    final now = DateTime.now();
    final difference = now.difference(item.updatedAt);
    return difference.inHours < 24;
  }

  void _updateStatus(SyncStatus status) {
    _status = status;
    _statusController.add(status);
  }

  void dispose() {
    stopAutoSync();
    _statusController.close();
    _conflictController.close();
  }
}

class SyncResult {
  final bool success;
  final String? error;
  final int syncedCount;

  const SyncResult._({
    required this.success,
    this.error,
    this.syncedCount = 0,
  });

  factory SyncResult.success([int count = 0]) =>
      SyncResult._(success: true, syncedCount: count);

  factory SyncResult.fail(String error) =>
      SyncResult._(success: false, error: error);
}

class SyncConflict {
  final SyncItem localItem;
  final SyncItem remoteItem;

  const SyncConflict({
    required this.localItem,
    required this.remoteItem,
  });

  SyncItem resolve(ConflictResolution resolution) {
    switch (resolution) {
      case ConflictResolution.keepLocal:
        return localItem.copyWith(updatedAt: DateTime.now());
      case ConflictResolution.keepRemote:
        return remoteItem;
      case ConflictResolution.merge:
        return localItem.copyWith(
          content: '${localItem.content}\n${remoteItem.content}',
          updatedAt: DateTime.now(),
        );
    }
  }
}

class LocalSyncStorage {
  static final LocalSyncStorage _instance = LocalSyncStorage._internal();
  factory LocalSyncStorage() => _instance;
  LocalSyncStorage._internal();

  final List<SyncItem> _pendingChanges = [];

  void addPendingChange(SyncItem item) {
    _pendingChanges.add(item);
  }

  List<SyncItem> getPendingChanges() => List.unmodifiable(_pendingChanges);

  void clearPendingChanges() {
    _pendingChanges.clear();
  }

  void removePendingChange(String id) {
    _pendingChanges.removeWhere((item) => item.id == id);
  }
}
