// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_database.dart';

// ignore_for_file: type=lint
class SyncNotes extends Table with TableInfo<SyncNotes, SyncNoteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  SyncNotes(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _noteKeyMeta = const VerificationMeta(
    'noteKey',
  );
  late final GeneratedColumn<String> noteKey = GeneratedColumn<String>(
    'note_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL PRIMARY KEY',
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  late final GeneratedColumn<int> at = GeneratedColumn<int>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  @override
  List<GeneratedColumn> get $columns => [noteKey, body, at, dirty];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncNoteRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('note_key')) {
      context.handle(
        _noteKeyMeta,
        noteKey.isAcceptableOrUnknown(data['note_key']!, _noteKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_noteKeyMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    } else if (isInserting) {
      context.missing(_dirtyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {noteKey};
  @override
  SyncNoteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncNoteRow(
      noteKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note_key'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      ),
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}at'],
      )!,
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
    );
  }

  @override
  SyncNotes createAlias(String alias) {
    return SyncNotes(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class SyncNoteRow extends DataClass implements Insertable<SyncNoteRow> {
  final String noteKey;

  /// NULL : retiré.
  final String? body;
  final int at;

  /// Vrai : changé ici, pas encore envoyé.
  final bool dirty;
  const SyncNoteRow({
    required this.noteKey,
    this.body,
    required this.at,
    required this.dirty,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['note_key'] = Variable<String>(noteKey);
    if (!nullToAbsent || body != null) {
      map['body'] = Variable<String>(body);
    }
    map['at'] = Variable<int>(at);
    map['dirty'] = Variable<bool>(dirty);
    return map;
  }

  SyncNotesCompanion toCompanion(bool nullToAbsent) {
    return SyncNotesCompanion(
      noteKey: Value(noteKey),
      body: body == null && nullToAbsent ? const Value.absent() : Value(body),
      at: Value(at),
      dirty: Value(dirty),
    );
  }

  factory SyncNoteRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncNoteRow(
      noteKey: serializer.fromJson<String>(json['note_key']),
      body: serializer.fromJson<String?>(json['body']),
      at: serializer.fromJson<int>(json['at']),
      dirty: serializer.fromJson<bool>(json['dirty']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'note_key': serializer.toJson<String>(noteKey),
      'body': serializer.toJson<String?>(body),
      'at': serializer.toJson<int>(at),
      'dirty': serializer.toJson<bool>(dirty),
    };
  }

  SyncNoteRow copyWith({
    String? noteKey,
    Value<String?> body = const Value.absent(),
    int? at,
    bool? dirty,
  }) => SyncNoteRow(
    noteKey: noteKey ?? this.noteKey,
    body: body.present ? body.value : this.body,
    at: at ?? this.at,
    dirty: dirty ?? this.dirty,
  );
  SyncNoteRow copyWithCompanion(SyncNotesCompanion data) {
    return SyncNoteRow(
      noteKey: data.noteKey.present ? data.noteKey.value : this.noteKey,
      body: data.body.present ? data.body.value : this.body,
      at: data.at.present ? data.at.value : this.at,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncNoteRow(')
          ..write('noteKey: $noteKey, ')
          ..write('body: $body, ')
          ..write('at: $at, ')
          ..write('dirty: $dirty')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(noteKey, body, at, dirty);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncNoteRow &&
          other.noteKey == this.noteKey &&
          other.body == this.body &&
          other.at == this.at &&
          other.dirty == this.dirty);
}

class SyncNotesCompanion extends UpdateCompanion<SyncNoteRow> {
  final Value<String> noteKey;
  final Value<String?> body;
  final Value<int> at;
  final Value<bool> dirty;
  final Value<int> rowid;
  const SyncNotesCompanion({
    this.noteKey = const Value.absent(),
    this.body = const Value.absent(),
    this.at = const Value.absent(),
    this.dirty = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncNotesCompanion.insert({
    required String noteKey,
    this.body = const Value.absent(),
    required int at,
    required bool dirty,
    this.rowid = const Value.absent(),
  }) : noteKey = Value(noteKey),
       at = Value(at),
       dirty = Value(dirty);
  static Insertable<SyncNoteRow> custom({
    Expression<String>? noteKey,
    Expression<String>? body,
    Expression<int>? at,
    Expression<bool>? dirty,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (noteKey != null) 'note_key': noteKey,
      if (body != null) 'body': body,
      if (at != null) 'at': at,
      if (dirty != null) 'dirty': dirty,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncNotesCompanion copyWith({
    Value<String>? noteKey,
    Value<String?>? body,
    Value<int>? at,
    Value<bool>? dirty,
    Value<int>? rowid,
  }) {
    return SyncNotesCompanion(
      noteKey: noteKey ?? this.noteKey,
      body: body ?? this.body,
      at: at ?? this.at,
      dirty: dirty ?? this.dirty,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (noteKey.present) {
      map['note_key'] = Variable<String>(noteKey.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (at.present) {
      map['at'] = Variable<int>(at.value);
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncNotesCompanion(')
          ..write('noteKey: $noteKey, ')
          ..write('body: $body, ')
          ..write('at: $at, ')
          ..write('dirty: $dirty, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class SyncStates extends Table with TableInfo<SyncStates, SyncStateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  SyncStates(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY',
  );
  static const VerificationMeta _seenMeta = const VerificationMeta('seen');
  late final GeneratedColumn<int> seen = GeneratedColumn<int>(
    'seen',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  @override
  List<GeneratedColumn> get $columns => [id, seen];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncStateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('seen')) {
      context.handle(
        _seenMeta,
        seen.isAcceptableOrUnknown(data['seen']!, _seenMeta),
      );
    } else if (isInserting) {
      context.missing(_seenMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncStateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncStateRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      seen: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seen'],
      )!,
    );
  }

  @override
  SyncStates createAlias(String alias) {
    return SyncStates(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class SyncStateRow extends DataClass implements Insertable<SyncStateRow> {
  final int id;

  /// Dernier numéro reçu du serveur.
  final int seen;
  const SyncStateRow({required this.id, required this.seen});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['seen'] = Variable<int>(seen);
    return map;
  }

  SyncStatesCompanion toCompanion(bool nullToAbsent) {
    return SyncStatesCompanion(id: Value(id), seen: Value(seen));
  }

  factory SyncStateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncStateRow(
      id: serializer.fromJson<int>(json['id']),
      seen: serializer.fromJson<int>(json['seen']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'seen': serializer.toJson<int>(seen),
    };
  }

  SyncStateRow copyWith({int? id, int? seen}) =>
      SyncStateRow(id: id ?? this.id, seen: seen ?? this.seen);
  SyncStateRow copyWithCompanion(SyncStatesCompanion data) {
    return SyncStateRow(
      id: data.id.present ? data.id.value : this.id,
      seen: data.seen.present ? data.seen.value : this.seen,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncStateRow(')
          ..write('id: $id, ')
          ..write('seen: $seen')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, seen);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncStateRow && other.id == this.id && other.seen == this.seen);
}

class SyncStatesCompanion extends UpdateCompanion<SyncStateRow> {
  final Value<int> id;
  final Value<int> seen;
  const SyncStatesCompanion({
    this.id = const Value.absent(),
    this.seen = const Value.absent(),
  });
  SyncStatesCompanion.insert({
    this.id = const Value.absent(),
    required int seen,
  }) : seen = Value(seen);
  static Insertable<SyncStateRow> custom({
    Expression<int>? id,
    Expression<int>? seen,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (seen != null) 'seen': seen,
    });
  }

  SyncStatesCompanion copyWith({Value<int>? id, Value<int>? seen}) {
    return SyncStatesCompanion(id: id ?? this.id, seen: seen ?? this.seen);
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (seen.present) {
      map['seen'] = Variable<int>(seen.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncStatesCompanion(')
          ..write('id: $id, ')
          ..write('seen: $seen')
          ..write(')'))
        .toString();
  }
}

class SeriesNews extends Table with TableInfo<SeriesNews, SeriesNewsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  SeriesNews(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userProfileIdMeta = const VerificationMeta(
    'userProfileId',
  );
  late final GeneratedColumn<int> userProfileId = GeneratedColumn<int>(
    'user_profile_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 1',
    defaultValue: const CustomExpression('1'),
  );
  static const VerificationMeta _groupKeyMeta = const VerificationMeta(
    'groupKey',
  );
  late final GeneratedColumn<String> groupKey = GeneratedColumn<String>(
    'group_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _seasonMeta = const VerificationMeta('season');
  late final GeneratedColumn<int> season = GeneratedColumn<int>(
    'season',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _episodeMeta = const VerificationMeta(
    'episode',
  );
  late final GeneratedColumn<int> episode = GeneratedColumn<int>(
    'episode',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _foundAtMeta = const VerificationMeta(
    'foundAt',
  );
  late final GeneratedColumn<int> foundAt = GeneratedColumn<int>(
    'found_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _checkedAtMeta = const VerificationMeta(
    'checkedAt',
  );
  late final GeneratedColumn<int> checkedAt = GeneratedColumn<int>(
    'checked_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  @override
  List<GeneratedColumn> get $columns => [
    userProfileId,
    groupKey,
    season,
    episode,
    foundAt,
    checkedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'series_news';
  @override
  VerificationContext validateIntegrity(
    Insertable<SeriesNewsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_profile_id')) {
      context.handle(
        _userProfileIdMeta,
        userProfileId.isAcceptableOrUnknown(
          data['user_profile_id']!,
          _userProfileIdMeta,
        ),
      );
    }
    if (data.containsKey('group_key')) {
      context.handle(
        _groupKeyMeta,
        groupKey.isAcceptableOrUnknown(data['group_key']!, _groupKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_groupKeyMeta);
    }
    if (data.containsKey('season')) {
      context.handle(
        _seasonMeta,
        season.isAcceptableOrUnknown(data['season']!, _seasonMeta),
      );
    } else if (isInserting) {
      context.missing(_seasonMeta);
    }
    if (data.containsKey('episode')) {
      context.handle(
        _episodeMeta,
        episode.isAcceptableOrUnknown(data['episode']!, _episodeMeta),
      );
    } else if (isInserting) {
      context.missing(_episodeMeta);
    }
    if (data.containsKey('found_at')) {
      context.handle(
        _foundAtMeta,
        foundAt.isAcceptableOrUnknown(data['found_at']!, _foundAtMeta),
      );
    }
    if (data.containsKey('checked_at')) {
      context.handle(
        _checkedAtMeta,
        checkedAt.isAcceptableOrUnknown(data['checked_at']!, _checkedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_checkedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userProfileId, groupKey};
  @override
  SeriesNewsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SeriesNewsRow(
      userProfileId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_profile_id'],
      )!,
      groupKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group_key'],
      )!,
      season: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}season'],
      )!,
      episode: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}episode'],
      )!,
      foundAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}found_at'],
      ),
      checkedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}checked_at'],
      )!,
    );
  }

  @override
  SeriesNews createAlias(String alias) {
    return SeriesNews(attachedDatabase, alias);
  }

  @override
  List<String> get customConstraints => const [
    'PRIMARY KEY (user_profile_id, group_key)',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class SeriesNewsRow extends DataClass implements Insertable<SeriesNewsRow> {
  final int userProfileId;

  /// Comme dans progress_entries.
  final String groupKey;
  final int season;
  final int episode;

  /// Quand un épisode plus récent est apparu; vide si aucun.
  final int? foundAt;
  final int checkedAt;
  const SeriesNewsRow({
    required this.userProfileId,
    required this.groupKey,
    required this.season,
    required this.episode,
    this.foundAt,
    required this.checkedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_profile_id'] = Variable<int>(userProfileId);
    map['group_key'] = Variable<String>(groupKey);
    map['season'] = Variable<int>(season);
    map['episode'] = Variable<int>(episode);
    if (!nullToAbsent || foundAt != null) {
      map['found_at'] = Variable<int>(foundAt);
    }
    map['checked_at'] = Variable<int>(checkedAt);
    return map;
  }

  SeriesNewsCompanion toCompanion(bool nullToAbsent) {
    return SeriesNewsCompanion(
      userProfileId: Value(userProfileId),
      groupKey: Value(groupKey),
      season: Value(season),
      episode: Value(episode),
      foundAt: foundAt == null && nullToAbsent
          ? const Value.absent()
          : Value(foundAt),
      checkedAt: Value(checkedAt),
    );
  }

  factory SeriesNewsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SeriesNewsRow(
      userProfileId: serializer.fromJson<int>(json['user_profile_id']),
      groupKey: serializer.fromJson<String>(json['group_key']),
      season: serializer.fromJson<int>(json['season']),
      episode: serializer.fromJson<int>(json['episode']),
      foundAt: serializer.fromJson<int?>(json['found_at']),
      checkedAt: serializer.fromJson<int>(json['checked_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'user_profile_id': serializer.toJson<int>(userProfileId),
      'group_key': serializer.toJson<String>(groupKey),
      'season': serializer.toJson<int>(season),
      'episode': serializer.toJson<int>(episode),
      'found_at': serializer.toJson<int?>(foundAt),
      'checked_at': serializer.toJson<int>(checkedAt),
    };
  }

  SeriesNewsRow copyWith({
    int? userProfileId,
    String? groupKey,
    int? season,
    int? episode,
    Value<int?> foundAt = const Value.absent(),
    int? checkedAt,
  }) => SeriesNewsRow(
    userProfileId: userProfileId ?? this.userProfileId,
    groupKey: groupKey ?? this.groupKey,
    season: season ?? this.season,
    episode: episode ?? this.episode,
    foundAt: foundAt.present ? foundAt.value : this.foundAt,
    checkedAt: checkedAt ?? this.checkedAt,
  );
  SeriesNewsRow copyWithCompanion(SeriesNewsCompanion data) {
    return SeriesNewsRow(
      userProfileId: data.userProfileId.present
          ? data.userProfileId.value
          : this.userProfileId,
      groupKey: data.groupKey.present ? data.groupKey.value : this.groupKey,
      season: data.season.present ? data.season.value : this.season,
      episode: data.episode.present ? data.episode.value : this.episode,
      foundAt: data.foundAt.present ? data.foundAt.value : this.foundAt,
      checkedAt: data.checkedAt.present ? data.checkedAt.value : this.checkedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SeriesNewsRow(')
          ..write('userProfileId: $userProfileId, ')
          ..write('groupKey: $groupKey, ')
          ..write('season: $season, ')
          ..write('episode: $episode, ')
          ..write('foundAt: $foundAt, ')
          ..write('checkedAt: $checkedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(userProfileId, groupKey, season, episode, foundAt, checkedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SeriesNewsRow &&
          other.userProfileId == this.userProfileId &&
          other.groupKey == this.groupKey &&
          other.season == this.season &&
          other.episode == this.episode &&
          other.foundAt == this.foundAt &&
          other.checkedAt == this.checkedAt);
}

class SeriesNewsCompanion extends UpdateCompanion<SeriesNewsRow> {
  final Value<int> userProfileId;
  final Value<String> groupKey;
  final Value<int> season;
  final Value<int> episode;
  final Value<int?> foundAt;
  final Value<int> checkedAt;
  final Value<int> rowid;
  const SeriesNewsCompanion({
    this.userProfileId = const Value.absent(),
    this.groupKey = const Value.absent(),
    this.season = const Value.absent(),
    this.episode = const Value.absent(),
    this.foundAt = const Value.absent(),
    this.checkedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SeriesNewsCompanion.insert({
    this.userProfileId = const Value.absent(),
    required String groupKey,
    required int season,
    required int episode,
    this.foundAt = const Value.absent(),
    required int checkedAt,
    this.rowid = const Value.absent(),
  }) : groupKey = Value(groupKey),
       season = Value(season),
       episode = Value(episode),
       checkedAt = Value(checkedAt);
  static Insertable<SeriesNewsRow> custom({
    Expression<int>? userProfileId,
    Expression<String>? groupKey,
    Expression<int>? season,
    Expression<int>? episode,
    Expression<int>? foundAt,
    Expression<int>? checkedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userProfileId != null) 'user_profile_id': userProfileId,
      if (groupKey != null) 'group_key': groupKey,
      if (season != null) 'season': season,
      if (episode != null) 'episode': episode,
      if (foundAt != null) 'found_at': foundAt,
      if (checkedAt != null) 'checked_at': checkedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SeriesNewsCompanion copyWith({
    Value<int>? userProfileId,
    Value<String>? groupKey,
    Value<int>? season,
    Value<int>? episode,
    Value<int?>? foundAt,
    Value<int>? checkedAt,
    Value<int>? rowid,
  }) {
    return SeriesNewsCompanion(
      userProfileId: userProfileId ?? this.userProfileId,
      groupKey: groupKey ?? this.groupKey,
      season: season ?? this.season,
      episode: episode ?? this.episode,
      foundAt: foundAt ?? this.foundAt,
      checkedAt: checkedAt ?? this.checkedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userProfileId.present) {
      map['user_profile_id'] = Variable<int>(userProfileId.value);
    }
    if (groupKey.present) {
      map['group_key'] = Variable<String>(groupKey.value);
    }
    if (season.present) {
      map['season'] = Variable<int>(season.value);
    }
    if (episode.present) {
      map['episode'] = Variable<int>(episode.value);
    }
    if (foundAt.present) {
      map['found_at'] = Variable<int>(foundAt.value);
    }
    if (checkedAt.present) {
      map['checked_at'] = Variable<int>(checkedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SeriesNewsCompanion(')
          ..write('userProfileId: $userProfileId, ')
          ..write('groupKey: $groupKey, ')
          ..write('season: $season, ')
          ..write('episode: $episode, ')
          ..write('foundAt: $foundAt, ')
          ..write('checkedAt: $checkedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class ProgressEntries extends Table
    with TableInfo<ProgressEntries, ProgressRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  ProgressEntries(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userProfileIdMeta = const VerificationMeta(
    'userProfileId',
  );
  late final GeneratedColumn<int> userProfileId = GeneratedColumn<int>(
    'user_profile_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 1',
    defaultValue: const CustomExpression('1'),
  );
  static const VerificationMeta _contentKeyMeta = const VerificationMeta(
    'contentKey',
  );
  late final GeneratedColumn<String> contentKey = GeneratedColumn<String>(
    'content_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _groupKeyMeta = const VerificationMeta(
    'groupKey',
  );
  late final GeneratedColumn<String> groupKey = GeneratedColumn<String>(
    'group_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _durationMeta = const VerificationMeta(
    'duration',
  );
  late final GeneratedColumn<int> duration = GeneratedColumn<int>(
    'duration',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _finishedMeta = const VerificationMeta(
    'finished',
  );
  late final GeneratedColumn<bool> finished = GeneratedColumn<bool>(
    'finished',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _listedMeta = const VerificationMeta('listed');
  late final GeneratedColumn<bool> listed = GeneratedColumn<bool>(
    'listed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT TRUE',
    defaultValue: const CustomExpression('TRUE'),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _titleIdMeta = const VerificationMeta(
    'titleId',
  );
  late final GeneratedColumn<int> titleId = GeneratedColumn<int>(
    'title_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _titleNameMeta = const VerificationMeta(
    'titleName',
  );
  late final GeneratedColumn<String> titleName = GeneratedColumn<String>(
    'title_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _posterMeta = const VerificationMeta('poster');
  late final GeneratedColumn<String> poster = GeneratedColumn<String>(
    'poster',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  late final GeneratedColumn<String> year = GeneratedColumn<String>(
    'year',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _extensionMeta = const VerificationMeta(
    'extension',
  );
  late final GeneratedColumn<String> extension = GeneratedColumn<String>(
    'extension',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _episodeIdMeta = const VerificationMeta(
    'episodeId',
  );
  late final GeneratedColumn<int> episodeId = GeneratedColumn<int>(
    'episode_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _seasonMeta = const VerificationMeta('season');
  late final GeneratedColumn<int> season = GeneratedColumn<int>(
    'season',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _episodeMeta = const VerificationMeta(
    'episode',
  );
  late final GeneratedColumn<int> episode = GeneratedColumn<int>(
    'episode',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _episodeTitleMeta = const VerificationMeta(
    'episodeTitle',
  );
  late final GeneratedColumn<String> episodeTitle = GeneratedColumn<String>(
    'episode_title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  @override
  List<GeneratedColumn> get $columns => [
    userProfileId,
    contentKey,
    groupKey,
    kind,
    position,
    duration,
    finished,
    listed,
    updatedAt,
    source,
    titleId,
    titleName,
    poster,
    year,
    extension,
    episodeId,
    season,
    episode,
    episodeTitle,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'progress_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProgressRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_profile_id')) {
      context.handle(
        _userProfileIdMeta,
        userProfileId.isAcceptableOrUnknown(
          data['user_profile_id']!,
          _userProfileIdMeta,
        ),
      );
    }
    if (data.containsKey('content_key')) {
      context.handle(
        _contentKeyMeta,
        contentKey.isAcceptableOrUnknown(data['content_key']!, _contentKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_contentKeyMeta);
    }
    if (data.containsKey('group_key')) {
      context.handle(
        _groupKeyMeta,
        groupKey.isAcceptableOrUnknown(data['group_key']!, _groupKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_groupKeyMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('duration')) {
      context.handle(
        _durationMeta,
        duration.isAcceptableOrUnknown(data['duration']!, _durationMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMeta);
    }
    if (data.containsKey('finished')) {
      context.handle(
        _finishedMeta,
        finished.isAcceptableOrUnknown(data['finished']!, _finishedMeta),
      );
    } else if (isInserting) {
      context.missing(_finishedMeta);
    }
    if (data.containsKey('listed')) {
      context.handle(
        _listedMeta,
        listed.isAcceptableOrUnknown(data['listed']!, _listedMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('title_id')) {
      context.handle(
        _titleIdMeta,
        titleId.isAcceptableOrUnknown(data['title_id']!, _titleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_titleIdMeta);
    }
    if (data.containsKey('title_name')) {
      context.handle(
        _titleNameMeta,
        titleName.isAcceptableOrUnknown(data['title_name']!, _titleNameMeta),
      );
    } else if (isInserting) {
      context.missing(_titleNameMeta);
    }
    if (data.containsKey('poster')) {
      context.handle(
        _posterMeta,
        poster.isAcceptableOrUnknown(data['poster']!, _posterMeta),
      );
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('extension')) {
      context.handle(
        _extensionMeta,
        extension.isAcceptableOrUnknown(data['extension']!, _extensionMeta),
      );
    }
    if (data.containsKey('episode_id')) {
      context.handle(
        _episodeIdMeta,
        episodeId.isAcceptableOrUnknown(data['episode_id']!, _episodeIdMeta),
      );
    }
    if (data.containsKey('season')) {
      context.handle(
        _seasonMeta,
        season.isAcceptableOrUnknown(data['season']!, _seasonMeta),
      );
    }
    if (data.containsKey('episode')) {
      context.handle(
        _episodeMeta,
        episode.isAcceptableOrUnknown(data['episode']!, _episodeMeta),
      );
    }
    if (data.containsKey('episode_title')) {
      context.handle(
        _episodeTitleMeta,
        episodeTitle.isAcceptableOrUnknown(
          data['episode_title']!,
          _episodeTitleMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userProfileId, contentKey};
  @override
  ProgressRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProgressRow(
      userProfileId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_profile_id'],
      )!,
      contentKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_key'],
      )!,
      groupKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group_key'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      duration: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration'],
      )!,
      finished: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}finished'],
      )!,
      listed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}listed'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      titleId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}title_id'],
      )!,
      titleName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title_name'],
      )!,
      poster: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}poster'],
      ),
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}year'],
      ),
      extension: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}extension'],
      ),
      episodeId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}episode_id'],
      ),
      season: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}season'],
      ),
      episode: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}episode'],
      ),
      episodeTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}episode_title'],
      ),
    );
  }

  @override
  ProgressEntries createAlias(String alias) {
    return ProgressEntries(attachedDatabase, alias);
  }

  @override
  List<String> get customConstraints => const [
    'PRIMARY KEY (user_profile_id, content_key)',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class ProgressRow extends DataClass implements Insertable<ProgressRow> {
  final int userProfileId;

  /// Tiré du nom, pas du numéro : survit à un changement de fournisseur.
  final String contentKey;

  /// Commun à tous les épisodes d'une série.
  final String groupKey;
  final String kind;
  final int position;
  final int duration;
  final bool finished;

  /// Faux : retiré de « Continuer à regarder ».
  final bool listed;
  final int updatedAt;

  /// Serveur auquel appartiennent les numéros ci-dessous.
  final String source;
  final int titleId;
  final String titleName;
  final String? poster;
  final String? year;
  final String? extension;
  final int? episodeId;
  final int? season;
  final int? episode;
  final String? episodeTitle;
  const ProgressRow({
    required this.userProfileId,
    required this.contentKey,
    required this.groupKey,
    required this.kind,
    required this.position,
    required this.duration,
    required this.finished,
    required this.listed,
    required this.updatedAt,
    required this.source,
    required this.titleId,
    required this.titleName,
    this.poster,
    this.year,
    this.extension,
    this.episodeId,
    this.season,
    this.episode,
    this.episodeTitle,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_profile_id'] = Variable<int>(userProfileId);
    map['content_key'] = Variable<String>(contentKey);
    map['group_key'] = Variable<String>(groupKey);
    map['kind'] = Variable<String>(kind);
    map['position'] = Variable<int>(position);
    map['duration'] = Variable<int>(duration);
    map['finished'] = Variable<bool>(finished);
    map['listed'] = Variable<bool>(listed);
    map['updated_at'] = Variable<int>(updatedAt);
    map['source'] = Variable<String>(source);
    map['title_id'] = Variable<int>(titleId);
    map['title_name'] = Variable<String>(titleName);
    if (!nullToAbsent || poster != null) {
      map['poster'] = Variable<String>(poster);
    }
    if (!nullToAbsent || year != null) {
      map['year'] = Variable<String>(year);
    }
    if (!nullToAbsent || extension != null) {
      map['extension'] = Variable<String>(extension);
    }
    if (!nullToAbsent || episodeId != null) {
      map['episode_id'] = Variable<int>(episodeId);
    }
    if (!nullToAbsent || season != null) {
      map['season'] = Variable<int>(season);
    }
    if (!nullToAbsent || episode != null) {
      map['episode'] = Variable<int>(episode);
    }
    if (!nullToAbsent || episodeTitle != null) {
      map['episode_title'] = Variable<String>(episodeTitle);
    }
    return map;
  }

  ProgressEntriesCompanion toCompanion(bool nullToAbsent) {
    return ProgressEntriesCompanion(
      userProfileId: Value(userProfileId),
      contentKey: Value(contentKey),
      groupKey: Value(groupKey),
      kind: Value(kind),
      position: Value(position),
      duration: Value(duration),
      finished: Value(finished),
      listed: Value(listed),
      updatedAt: Value(updatedAt),
      source: Value(source),
      titleId: Value(titleId),
      titleName: Value(titleName),
      poster: poster == null && nullToAbsent
          ? const Value.absent()
          : Value(poster),
      year: year == null && nullToAbsent ? const Value.absent() : Value(year),
      extension: extension == null && nullToAbsent
          ? const Value.absent()
          : Value(extension),
      episodeId: episodeId == null && nullToAbsent
          ? const Value.absent()
          : Value(episodeId),
      season: season == null && nullToAbsent
          ? const Value.absent()
          : Value(season),
      episode: episode == null && nullToAbsent
          ? const Value.absent()
          : Value(episode),
      episodeTitle: episodeTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(episodeTitle),
    );
  }

  factory ProgressRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProgressRow(
      userProfileId: serializer.fromJson<int>(json['user_profile_id']),
      contentKey: serializer.fromJson<String>(json['content_key']),
      groupKey: serializer.fromJson<String>(json['group_key']),
      kind: serializer.fromJson<String>(json['kind']),
      position: serializer.fromJson<int>(json['position']),
      duration: serializer.fromJson<int>(json['duration']),
      finished: serializer.fromJson<bool>(json['finished']),
      listed: serializer.fromJson<bool>(json['listed']),
      updatedAt: serializer.fromJson<int>(json['updated_at']),
      source: serializer.fromJson<String>(json['source']),
      titleId: serializer.fromJson<int>(json['title_id']),
      titleName: serializer.fromJson<String>(json['title_name']),
      poster: serializer.fromJson<String?>(json['poster']),
      year: serializer.fromJson<String?>(json['year']),
      extension: serializer.fromJson<String?>(json['extension']),
      episodeId: serializer.fromJson<int?>(json['episode_id']),
      season: serializer.fromJson<int?>(json['season']),
      episode: serializer.fromJson<int?>(json['episode']),
      episodeTitle: serializer.fromJson<String?>(json['episode_title']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'user_profile_id': serializer.toJson<int>(userProfileId),
      'content_key': serializer.toJson<String>(contentKey),
      'group_key': serializer.toJson<String>(groupKey),
      'kind': serializer.toJson<String>(kind),
      'position': serializer.toJson<int>(position),
      'duration': serializer.toJson<int>(duration),
      'finished': serializer.toJson<bool>(finished),
      'listed': serializer.toJson<bool>(listed),
      'updated_at': serializer.toJson<int>(updatedAt),
      'source': serializer.toJson<String>(source),
      'title_id': serializer.toJson<int>(titleId),
      'title_name': serializer.toJson<String>(titleName),
      'poster': serializer.toJson<String?>(poster),
      'year': serializer.toJson<String?>(year),
      'extension': serializer.toJson<String?>(extension),
      'episode_id': serializer.toJson<int?>(episodeId),
      'season': serializer.toJson<int?>(season),
      'episode': serializer.toJson<int?>(episode),
      'episode_title': serializer.toJson<String?>(episodeTitle),
    };
  }

  ProgressRow copyWith({
    int? userProfileId,
    String? contentKey,
    String? groupKey,
    String? kind,
    int? position,
    int? duration,
    bool? finished,
    bool? listed,
    int? updatedAt,
    String? source,
    int? titleId,
    String? titleName,
    Value<String?> poster = const Value.absent(),
    Value<String?> year = const Value.absent(),
    Value<String?> extension = const Value.absent(),
    Value<int?> episodeId = const Value.absent(),
    Value<int?> season = const Value.absent(),
    Value<int?> episode = const Value.absent(),
    Value<String?> episodeTitle = const Value.absent(),
  }) => ProgressRow(
    userProfileId: userProfileId ?? this.userProfileId,
    contentKey: contentKey ?? this.contentKey,
    groupKey: groupKey ?? this.groupKey,
    kind: kind ?? this.kind,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    finished: finished ?? this.finished,
    listed: listed ?? this.listed,
    updatedAt: updatedAt ?? this.updatedAt,
    source: source ?? this.source,
    titleId: titleId ?? this.titleId,
    titleName: titleName ?? this.titleName,
    poster: poster.present ? poster.value : this.poster,
    year: year.present ? year.value : this.year,
    extension: extension.present ? extension.value : this.extension,
    episodeId: episodeId.present ? episodeId.value : this.episodeId,
    season: season.present ? season.value : this.season,
    episode: episode.present ? episode.value : this.episode,
    episodeTitle: episodeTitle.present ? episodeTitle.value : this.episodeTitle,
  );
  ProgressRow copyWithCompanion(ProgressEntriesCompanion data) {
    return ProgressRow(
      userProfileId: data.userProfileId.present
          ? data.userProfileId.value
          : this.userProfileId,
      contentKey: data.contentKey.present
          ? data.contentKey.value
          : this.contentKey,
      groupKey: data.groupKey.present ? data.groupKey.value : this.groupKey,
      kind: data.kind.present ? data.kind.value : this.kind,
      position: data.position.present ? data.position.value : this.position,
      duration: data.duration.present ? data.duration.value : this.duration,
      finished: data.finished.present ? data.finished.value : this.finished,
      listed: data.listed.present ? data.listed.value : this.listed,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      source: data.source.present ? data.source.value : this.source,
      titleId: data.titleId.present ? data.titleId.value : this.titleId,
      titleName: data.titleName.present ? data.titleName.value : this.titleName,
      poster: data.poster.present ? data.poster.value : this.poster,
      year: data.year.present ? data.year.value : this.year,
      extension: data.extension.present ? data.extension.value : this.extension,
      episodeId: data.episodeId.present ? data.episodeId.value : this.episodeId,
      season: data.season.present ? data.season.value : this.season,
      episode: data.episode.present ? data.episode.value : this.episode,
      episodeTitle: data.episodeTitle.present
          ? data.episodeTitle.value
          : this.episodeTitle,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProgressRow(')
          ..write('userProfileId: $userProfileId, ')
          ..write('contentKey: $contentKey, ')
          ..write('groupKey: $groupKey, ')
          ..write('kind: $kind, ')
          ..write('position: $position, ')
          ..write('duration: $duration, ')
          ..write('finished: $finished, ')
          ..write('listed: $listed, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('source: $source, ')
          ..write('titleId: $titleId, ')
          ..write('titleName: $titleName, ')
          ..write('poster: $poster, ')
          ..write('year: $year, ')
          ..write('extension: $extension, ')
          ..write('episodeId: $episodeId, ')
          ..write('season: $season, ')
          ..write('episode: $episode, ')
          ..write('episodeTitle: $episodeTitle')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userProfileId,
    contentKey,
    groupKey,
    kind,
    position,
    duration,
    finished,
    listed,
    updatedAt,
    source,
    titleId,
    titleName,
    poster,
    year,
    extension,
    episodeId,
    season,
    episode,
    episodeTitle,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProgressRow &&
          other.userProfileId == this.userProfileId &&
          other.contentKey == this.contentKey &&
          other.groupKey == this.groupKey &&
          other.kind == this.kind &&
          other.position == this.position &&
          other.duration == this.duration &&
          other.finished == this.finished &&
          other.listed == this.listed &&
          other.updatedAt == this.updatedAt &&
          other.source == this.source &&
          other.titleId == this.titleId &&
          other.titleName == this.titleName &&
          other.poster == this.poster &&
          other.year == this.year &&
          other.extension == this.extension &&
          other.episodeId == this.episodeId &&
          other.season == this.season &&
          other.episode == this.episode &&
          other.episodeTitle == this.episodeTitle);
}

class ProgressEntriesCompanion extends UpdateCompanion<ProgressRow> {
  final Value<int> userProfileId;
  final Value<String> contentKey;
  final Value<String> groupKey;
  final Value<String> kind;
  final Value<int> position;
  final Value<int> duration;
  final Value<bool> finished;
  final Value<bool> listed;
  final Value<int> updatedAt;
  final Value<String> source;
  final Value<int> titleId;
  final Value<String> titleName;
  final Value<String?> poster;
  final Value<String?> year;
  final Value<String?> extension;
  final Value<int?> episodeId;
  final Value<int?> season;
  final Value<int?> episode;
  final Value<String?> episodeTitle;
  final Value<int> rowid;
  const ProgressEntriesCompanion({
    this.userProfileId = const Value.absent(),
    this.contentKey = const Value.absent(),
    this.groupKey = const Value.absent(),
    this.kind = const Value.absent(),
    this.position = const Value.absent(),
    this.duration = const Value.absent(),
    this.finished = const Value.absent(),
    this.listed = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.source = const Value.absent(),
    this.titleId = const Value.absent(),
    this.titleName = const Value.absent(),
    this.poster = const Value.absent(),
    this.year = const Value.absent(),
    this.extension = const Value.absent(),
    this.episodeId = const Value.absent(),
    this.season = const Value.absent(),
    this.episode = const Value.absent(),
    this.episodeTitle = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProgressEntriesCompanion.insert({
    this.userProfileId = const Value.absent(),
    required String contentKey,
    required String groupKey,
    required String kind,
    required int position,
    required int duration,
    required bool finished,
    this.listed = const Value.absent(),
    required int updatedAt,
    required String source,
    required int titleId,
    required String titleName,
    this.poster = const Value.absent(),
    this.year = const Value.absent(),
    this.extension = const Value.absent(),
    this.episodeId = const Value.absent(),
    this.season = const Value.absent(),
    this.episode = const Value.absent(),
    this.episodeTitle = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : contentKey = Value(contentKey),
       groupKey = Value(groupKey),
       kind = Value(kind),
       position = Value(position),
       duration = Value(duration),
       finished = Value(finished),
       updatedAt = Value(updatedAt),
       source = Value(source),
       titleId = Value(titleId),
       titleName = Value(titleName);
  static Insertable<ProgressRow> custom({
    Expression<int>? userProfileId,
    Expression<String>? contentKey,
    Expression<String>? groupKey,
    Expression<String>? kind,
    Expression<int>? position,
    Expression<int>? duration,
    Expression<bool>? finished,
    Expression<bool>? listed,
    Expression<int>? updatedAt,
    Expression<String>? source,
    Expression<int>? titleId,
    Expression<String>? titleName,
    Expression<String>? poster,
    Expression<String>? year,
    Expression<String>? extension,
    Expression<int>? episodeId,
    Expression<int>? season,
    Expression<int>? episode,
    Expression<String>? episodeTitle,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userProfileId != null) 'user_profile_id': userProfileId,
      if (contentKey != null) 'content_key': contentKey,
      if (groupKey != null) 'group_key': groupKey,
      if (kind != null) 'kind': kind,
      if (position != null) 'position': position,
      if (duration != null) 'duration': duration,
      if (finished != null) 'finished': finished,
      if (listed != null) 'listed': listed,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (source != null) 'source': source,
      if (titleId != null) 'title_id': titleId,
      if (titleName != null) 'title_name': titleName,
      if (poster != null) 'poster': poster,
      if (year != null) 'year': year,
      if (extension != null) 'extension': extension,
      if (episodeId != null) 'episode_id': episodeId,
      if (season != null) 'season': season,
      if (episode != null) 'episode': episode,
      if (episodeTitle != null) 'episode_title': episodeTitle,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProgressEntriesCompanion copyWith({
    Value<int>? userProfileId,
    Value<String>? contentKey,
    Value<String>? groupKey,
    Value<String>? kind,
    Value<int>? position,
    Value<int>? duration,
    Value<bool>? finished,
    Value<bool>? listed,
    Value<int>? updatedAt,
    Value<String>? source,
    Value<int>? titleId,
    Value<String>? titleName,
    Value<String?>? poster,
    Value<String?>? year,
    Value<String?>? extension,
    Value<int?>? episodeId,
    Value<int?>? season,
    Value<int?>? episode,
    Value<String?>? episodeTitle,
    Value<int>? rowid,
  }) {
    return ProgressEntriesCompanion(
      userProfileId: userProfileId ?? this.userProfileId,
      contentKey: contentKey ?? this.contentKey,
      groupKey: groupKey ?? this.groupKey,
      kind: kind ?? this.kind,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      finished: finished ?? this.finished,
      listed: listed ?? this.listed,
      updatedAt: updatedAt ?? this.updatedAt,
      source: source ?? this.source,
      titleId: titleId ?? this.titleId,
      titleName: titleName ?? this.titleName,
      poster: poster ?? this.poster,
      year: year ?? this.year,
      extension: extension ?? this.extension,
      episodeId: episodeId ?? this.episodeId,
      season: season ?? this.season,
      episode: episode ?? this.episode,
      episodeTitle: episodeTitle ?? this.episodeTitle,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userProfileId.present) {
      map['user_profile_id'] = Variable<int>(userProfileId.value);
    }
    if (contentKey.present) {
      map['content_key'] = Variable<String>(contentKey.value);
    }
    if (groupKey.present) {
      map['group_key'] = Variable<String>(groupKey.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (duration.present) {
      map['duration'] = Variable<int>(duration.value);
    }
    if (finished.present) {
      map['finished'] = Variable<bool>(finished.value);
    }
    if (listed.present) {
      map['listed'] = Variable<bool>(listed.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (titleId.present) {
      map['title_id'] = Variable<int>(titleId.value);
    }
    if (titleName.present) {
      map['title_name'] = Variable<String>(titleName.value);
    }
    if (poster.present) {
      map['poster'] = Variable<String>(poster.value);
    }
    if (year.present) {
      map['year'] = Variable<String>(year.value);
    }
    if (extension.present) {
      map['extension'] = Variable<String>(extension.value);
    }
    if (episodeId.present) {
      map['episode_id'] = Variable<int>(episodeId.value);
    }
    if (season.present) {
      map['season'] = Variable<int>(season.value);
    }
    if (episode.present) {
      map['episode'] = Variable<int>(episode.value);
    }
    if (episodeTitle.present) {
      map['episode_title'] = Variable<String>(episodeTitle.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProgressEntriesCompanion(')
          ..write('userProfileId: $userProfileId, ')
          ..write('contentKey: $contentKey, ')
          ..write('groupKey: $groupKey, ')
          ..write('kind: $kind, ')
          ..write('position: $position, ')
          ..write('duration: $duration, ')
          ..write('finished: $finished, ')
          ..write('listed: $listed, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('source: $source, ')
          ..write('titleId: $titleId, ')
          ..write('titleName: $titleName, ')
          ..write('poster: $poster, ')
          ..write('year: $year, ')
          ..write('extension: $extension, ')
          ..write('episodeId: $episodeId, ')
          ..write('season: $season, ')
          ..write('episode: $episode, ')
          ..write('episodeTitle: $episodeTitle, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class SavedTitles extends Table with TableInfo<SavedTitles, SavedRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  SavedTitles(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userProfileIdMeta = const VerificationMeta(
    'userProfileId',
  );
  late final GeneratedColumn<int> userProfileId = GeneratedColumn<int>(
    'user_profile_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 1',
    defaultValue: const CustomExpression('1'),
  );
  static const VerificationMeta _groupKeyMeta = const VerificationMeta(
    'groupKey',
  );
  late final GeneratedColumn<String> groupKey = GeneratedColumn<String>(
    'group_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  late final GeneratedColumn<int> addedAt = GeneratedColumn<int>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _titleIdMeta = const VerificationMeta(
    'titleId',
  );
  late final GeneratedColumn<int> titleId = GeneratedColumn<int>(
    'title_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _titleNameMeta = const VerificationMeta(
    'titleName',
  );
  late final GeneratedColumn<String> titleName = GeneratedColumn<String>(
    'title_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _posterMeta = const VerificationMeta('poster');
  late final GeneratedColumn<String> poster = GeneratedColumn<String>(
    'poster',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  late final GeneratedColumn<String> year = GeneratedColumn<String>(
    'year',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _extensionMeta = const VerificationMeta(
    'extension',
  );
  late final GeneratedColumn<String> extension = GeneratedColumn<String>(
    'extension',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  @override
  List<GeneratedColumn> get $columns => [
    userProfileId,
    groupKey,
    kind,
    addedAt,
    source,
    titleId,
    titleName,
    poster,
    year,
    extension,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'saved_titles';
  @override
  VerificationContext validateIntegrity(
    Insertable<SavedRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_profile_id')) {
      context.handle(
        _userProfileIdMeta,
        userProfileId.isAcceptableOrUnknown(
          data['user_profile_id']!,
          _userProfileIdMeta,
        ),
      );
    }
    if (data.containsKey('group_key')) {
      context.handle(
        _groupKeyMeta,
        groupKey.isAcceptableOrUnknown(data['group_key']!, _groupKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_groupKeyMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('title_id')) {
      context.handle(
        _titleIdMeta,
        titleId.isAcceptableOrUnknown(data['title_id']!, _titleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_titleIdMeta);
    }
    if (data.containsKey('title_name')) {
      context.handle(
        _titleNameMeta,
        titleName.isAcceptableOrUnknown(data['title_name']!, _titleNameMeta),
      );
    } else if (isInserting) {
      context.missing(_titleNameMeta);
    }
    if (data.containsKey('poster')) {
      context.handle(
        _posterMeta,
        poster.isAcceptableOrUnknown(data['poster']!, _posterMeta),
      );
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('extension')) {
      context.handle(
        _extensionMeta,
        extension.isAcceptableOrUnknown(data['extension']!, _extensionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userProfileId, groupKey};
  @override
  SavedRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SavedRow(
      userProfileId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_profile_id'],
      )!,
      groupKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group_key'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}added_at'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      titleId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}title_id'],
      )!,
      titleName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title_name'],
      )!,
      poster: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}poster'],
      ),
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}year'],
      ),
      extension: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}extension'],
      ),
    );
  }

  @override
  SavedTitles createAlias(String alias) {
    return SavedTitles(attachedDatabase, alias);
  }

  @override
  List<String> get customConstraints => const [
    'PRIMARY KEY (user_profile_id, group_key)',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class SavedRow extends DataClass implements Insertable<SavedRow> {
  final int userProfileId;

  /// Tiré du nom, pas du numéro : survit à un changement de fournisseur.
  final String groupKey;
  final String kind;
  final int addedAt;

  /// Serveur auquel appartient title_id.
  final String source;
  final int titleId;
  final String titleName;
  final String? poster;
  final String? year;
  final String? extension;
  const SavedRow({
    required this.userProfileId,
    required this.groupKey,
    required this.kind,
    required this.addedAt,
    required this.source,
    required this.titleId,
    required this.titleName,
    this.poster,
    this.year,
    this.extension,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_profile_id'] = Variable<int>(userProfileId);
    map['group_key'] = Variable<String>(groupKey);
    map['kind'] = Variable<String>(kind);
    map['added_at'] = Variable<int>(addedAt);
    map['source'] = Variable<String>(source);
    map['title_id'] = Variable<int>(titleId);
    map['title_name'] = Variable<String>(titleName);
    if (!nullToAbsent || poster != null) {
      map['poster'] = Variable<String>(poster);
    }
    if (!nullToAbsent || year != null) {
      map['year'] = Variable<String>(year);
    }
    if (!nullToAbsent || extension != null) {
      map['extension'] = Variable<String>(extension);
    }
    return map;
  }

  SavedTitlesCompanion toCompanion(bool nullToAbsent) {
    return SavedTitlesCompanion(
      userProfileId: Value(userProfileId),
      groupKey: Value(groupKey),
      kind: Value(kind),
      addedAt: Value(addedAt),
      source: Value(source),
      titleId: Value(titleId),
      titleName: Value(titleName),
      poster: poster == null && nullToAbsent
          ? const Value.absent()
          : Value(poster),
      year: year == null && nullToAbsent ? const Value.absent() : Value(year),
      extension: extension == null && nullToAbsent
          ? const Value.absent()
          : Value(extension),
    );
  }

  factory SavedRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SavedRow(
      userProfileId: serializer.fromJson<int>(json['user_profile_id']),
      groupKey: serializer.fromJson<String>(json['group_key']),
      kind: serializer.fromJson<String>(json['kind']),
      addedAt: serializer.fromJson<int>(json['added_at']),
      source: serializer.fromJson<String>(json['source']),
      titleId: serializer.fromJson<int>(json['title_id']),
      titleName: serializer.fromJson<String>(json['title_name']),
      poster: serializer.fromJson<String?>(json['poster']),
      year: serializer.fromJson<String?>(json['year']),
      extension: serializer.fromJson<String?>(json['extension']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'user_profile_id': serializer.toJson<int>(userProfileId),
      'group_key': serializer.toJson<String>(groupKey),
      'kind': serializer.toJson<String>(kind),
      'added_at': serializer.toJson<int>(addedAt),
      'source': serializer.toJson<String>(source),
      'title_id': serializer.toJson<int>(titleId),
      'title_name': serializer.toJson<String>(titleName),
      'poster': serializer.toJson<String?>(poster),
      'year': serializer.toJson<String?>(year),
      'extension': serializer.toJson<String?>(extension),
    };
  }

  SavedRow copyWith({
    int? userProfileId,
    String? groupKey,
    String? kind,
    int? addedAt,
    String? source,
    int? titleId,
    String? titleName,
    Value<String?> poster = const Value.absent(),
    Value<String?> year = const Value.absent(),
    Value<String?> extension = const Value.absent(),
  }) => SavedRow(
    userProfileId: userProfileId ?? this.userProfileId,
    groupKey: groupKey ?? this.groupKey,
    kind: kind ?? this.kind,
    addedAt: addedAt ?? this.addedAt,
    source: source ?? this.source,
    titleId: titleId ?? this.titleId,
    titleName: titleName ?? this.titleName,
    poster: poster.present ? poster.value : this.poster,
    year: year.present ? year.value : this.year,
    extension: extension.present ? extension.value : this.extension,
  );
  SavedRow copyWithCompanion(SavedTitlesCompanion data) {
    return SavedRow(
      userProfileId: data.userProfileId.present
          ? data.userProfileId.value
          : this.userProfileId,
      groupKey: data.groupKey.present ? data.groupKey.value : this.groupKey,
      kind: data.kind.present ? data.kind.value : this.kind,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      source: data.source.present ? data.source.value : this.source,
      titleId: data.titleId.present ? data.titleId.value : this.titleId,
      titleName: data.titleName.present ? data.titleName.value : this.titleName,
      poster: data.poster.present ? data.poster.value : this.poster,
      year: data.year.present ? data.year.value : this.year,
      extension: data.extension.present ? data.extension.value : this.extension,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SavedRow(')
          ..write('userProfileId: $userProfileId, ')
          ..write('groupKey: $groupKey, ')
          ..write('kind: $kind, ')
          ..write('addedAt: $addedAt, ')
          ..write('source: $source, ')
          ..write('titleId: $titleId, ')
          ..write('titleName: $titleName, ')
          ..write('poster: $poster, ')
          ..write('year: $year, ')
          ..write('extension: $extension')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    userProfileId,
    groupKey,
    kind,
    addedAt,
    source,
    titleId,
    titleName,
    poster,
    year,
    extension,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SavedRow &&
          other.userProfileId == this.userProfileId &&
          other.groupKey == this.groupKey &&
          other.kind == this.kind &&
          other.addedAt == this.addedAt &&
          other.source == this.source &&
          other.titleId == this.titleId &&
          other.titleName == this.titleName &&
          other.poster == this.poster &&
          other.year == this.year &&
          other.extension == this.extension);
}

class SavedTitlesCompanion extends UpdateCompanion<SavedRow> {
  final Value<int> userProfileId;
  final Value<String> groupKey;
  final Value<String> kind;
  final Value<int> addedAt;
  final Value<String> source;
  final Value<int> titleId;
  final Value<String> titleName;
  final Value<String?> poster;
  final Value<String?> year;
  final Value<String?> extension;
  final Value<int> rowid;
  const SavedTitlesCompanion({
    this.userProfileId = const Value.absent(),
    this.groupKey = const Value.absent(),
    this.kind = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.source = const Value.absent(),
    this.titleId = const Value.absent(),
    this.titleName = const Value.absent(),
    this.poster = const Value.absent(),
    this.year = const Value.absent(),
    this.extension = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SavedTitlesCompanion.insert({
    this.userProfileId = const Value.absent(),
    required String groupKey,
    required String kind,
    required int addedAt,
    required String source,
    required int titleId,
    required String titleName,
    this.poster = const Value.absent(),
    this.year = const Value.absent(),
    this.extension = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : groupKey = Value(groupKey),
       kind = Value(kind),
       addedAt = Value(addedAt),
       source = Value(source),
       titleId = Value(titleId),
       titleName = Value(titleName);
  static Insertable<SavedRow> custom({
    Expression<int>? userProfileId,
    Expression<String>? groupKey,
    Expression<String>? kind,
    Expression<int>? addedAt,
    Expression<String>? source,
    Expression<int>? titleId,
    Expression<String>? titleName,
    Expression<String>? poster,
    Expression<String>? year,
    Expression<String>? extension,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userProfileId != null) 'user_profile_id': userProfileId,
      if (groupKey != null) 'group_key': groupKey,
      if (kind != null) 'kind': kind,
      if (addedAt != null) 'added_at': addedAt,
      if (source != null) 'source': source,
      if (titleId != null) 'title_id': titleId,
      if (titleName != null) 'title_name': titleName,
      if (poster != null) 'poster': poster,
      if (year != null) 'year': year,
      if (extension != null) 'extension': extension,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SavedTitlesCompanion copyWith({
    Value<int>? userProfileId,
    Value<String>? groupKey,
    Value<String>? kind,
    Value<int>? addedAt,
    Value<String>? source,
    Value<int>? titleId,
    Value<String>? titleName,
    Value<String?>? poster,
    Value<String?>? year,
    Value<String?>? extension,
    Value<int>? rowid,
  }) {
    return SavedTitlesCompanion(
      userProfileId: userProfileId ?? this.userProfileId,
      groupKey: groupKey ?? this.groupKey,
      kind: kind ?? this.kind,
      addedAt: addedAt ?? this.addedAt,
      source: source ?? this.source,
      titleId: titleId ?? this.titleId,
      titleName: titleName ?? this.titleName,
      poster: poster ?? this.poster,
      year: year ?? this.year,
      extension: extension ?? this.extension,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userProfileId.present) {
      map['user_profile_id'] = Variable<int>(userProfileId.value);
    }
    if (groupKey.present) {
      map['group_key'] = Variable<String>(groupKey.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<int>(addedAt.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (titleId.present) {
      map['title_id'] = Variable<int>(titleId.value);
    }
    if (titleName.present) {
      map['title_name'] = Variable<String>(titleName.value);
    }
    if (poster.present) {
      map['poster'] = Variable<String>(poster.value);
    }
    if (year.present) {
      map['year'] = Variable<String>(year.value);
    }
    if (extension.present) {
      map['extension'] = Variable<String>(extension.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SavedTitlesCompanion(')
          ..write('userProfileId: $userProfileId, ')
          ..write('groupKey: $groupKey, ')
          ..write('kind: $kind, ')
          ..write('addedAt: $addedAt, ')
          ..write('source: $source, ')
          ..write('titleId: $titleId, ')
          ..write('titleName: $titleName, ')
          ..write('poster: $poster, ')
          ..write('year: $year, ')
          ..write('extension: $extension, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class HomeCategories extends Table
    with TableInfo<HomeCategories, HomeCategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  HomeCategories(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userProfileIdMeta = const VerificationMeta(
    'userProfileId',
  );
  late final GeneratedColumn<int> userProfileId = GeneratedColumn<int>(
    'user_profile_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 1',
    defaultValue: const CustomExpression('1'),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  @override
  List<GeneratedColumn> get $columns => [userProfileId, kind, category];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'home_categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<HomeCategoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_profile_id')) {
      context.handle(
        _userProfileIdMeta,
        userProfileId.isAcceptableOrUnknown(
          data['user_profile_id']!,
          _userProfileIdMeta,
        ),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userProfileId, kind};
  @override
  HomeCategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HomeCategoryRow(
      userProfileId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_profile_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
    );
  }

  @override
  HomeCategories createAlias(String alias) {
    return HomeCategories(attachedDatabase, alias);
  }

  @override
  List<String> get customConstraints => const [
    'PRIMARY KEY (user_profile_id, kind)',
  ];
  @override
  bool get dontWriteConstraints => true;
}

class HomeCategoryRow extends DataClass implements Insertable<HomeCategoryRow> {
  final int userProfileId;
  final String kind;
  final String category;
  const HomeCategoryRow({
    required this.userProfileId,
    required this.kind,
    required this.category,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_profile_id'] = Variable<int>(userProfileId);
    map['kind'] = Variable<String>(kind);
    map['category'] = Variable<String>(category);
    return map;
  }

  HomeCategoriesCompanion toCompanion(bool nullToAbsent) {
    return HomeCategoriesCompanion(
      userProfileId: Value(userProfileId),
      kind: Value(kind),
      category: Value(category),
    );
  }

  factory HomeCategoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HomeCategoryRow(
      userProfileId: serializer.fromJson<int>(json['user_profile_id']),
      kind: serializer.fromJson<String>(json['kind']),
      category: serializer.fromJson<String>(json['category']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'user_profile_id': serializer.toJson<int>(userProfileId),
      'kind': serializer.toJson<String>(kind),
      'category': serializer.toJson<String>(category),
    };
  }

  HomeCategoryRow copyWith({
    int? userProfileId,
    String? kind,
    String? category,
  }) => HomeCategoryRow(
    userProfileId: userProfileId ?? this.userProfileId,
    kind: kind ?? this.kind,
    category: category ?? this.category,
  );
  HomeCategoryRow copyWithCompanion(HomeCategoriesCompanion data) {
    return HomeCategoryRow(
      userProfileId: data.userProfileId.present
          ? data.userProfileId.value
          : this.userProfileId,
      kind: data.kind.present ? data.kind.value : this.kind,
      category: data.category.present ? data.category.value : this.category,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HomeCategoryRow(')
          ..write('userProfileId: $userProfileId, ')
          ..write('kind: $kind, ')
          ..write('category: $category')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userProfileId, kind, category);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HomeCategoryRow &&
          other.userProfileId == this.userProfileId &&
          other.kind == this.kind &&
          other.category == this.category);
}

class HomeCategoriesCompanion extends UpdateCompanion<HomeCategoryRow> {
  final Value<int> userProfileId;
  final Value<String> kind;
  final Value<String> category;
  final Value<int> rowid;
  const HomeCategoriesCompanion({
    this.userProfileId = const Value.absent(),
    this.kind = const Value.absent(),
    this.category = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HomeCategoriesCompanion.insert({
    this.userProfileId = const Value.absent(),
    required String kind,
    required String category,
    this.rowid = const Value.absent(),
  }) : kind = Value(kind),
       category = Value(category);
  static Insertable<HomeCategoryRow> custom({
    Expression<int>? userProfileId,
    Expression<String>? kind,
    Expression<String>? category,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userProfileId != null) 'user_profile_id': userProfileId,
      if (kind != null) 'kind': kind,
      if (category != null) 'category': category,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HomeCategoriesCompanion copyWith({
    Value<int>? userProfileId,
    Value<String>? kind,
    Value<String>? category,
    Value<int>? rowid,
  }) {
    return HomeCategoriesCompanion(
      userProfileId: userProfileId ?? this.userProfileId,
      kind: kind ?? this.kind,
      category: category ?? this.category,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userProfileId.present) {
      map['user_profile_id'] = Variable<int>(userProfileId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HomeCategoriesCompanion(')
          ..write('userProfileId: $userProfileId, ')
          ..write('kind: $kind, ')
          ..write('category: $category, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class FavoriteEntries extends Table
    with TableInfo<FavoriteEntries, FavoriteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  FavoriteEntries(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY AUTOINCREMENT',
  );
  static const VerificationMeta _userProfileIdMeta = const VerificationMeta(
    'userProfileId',
  );
  late final GeneratedColumn<int> userProfileId = GeneratedColumn<int>(
    'user_profile_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT 1',
    defaultValue: const CustomExpression('1'),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL DEFAULT \'live\'',
    defaultValue: const CustomExpression('\'live\''),
  );
  static const VerificationMeta _rankMeta = const VerificationMeta('rank');
  late final GeneratedColumn<int> rank = GeneratedColumn<int>(
    'rank',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _streamIdMeta = const VerificationMeta(
    'streamId',
  );
  late final GeneratedColumn<int> streamId = GeneratedColumn<int>(
    'stream_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _epgChannelIdMeta = const VerificationMeta(
    'epgChannelId',
  );
  late final GeneratedColumn<String> epgChannelId = GeneratedColumn<String>(
    'epg_channel_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _logoMeta = const VerificationMeta('logo');
  late final GeneratedColumn<String> logo = GeneratedColumn<String>(
    'logo',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  static const VerificationMeta _syncIdMeta = const VerificationMeta('syncId');
  late final GeneratedColumn<String> syncId = GeneratedColumn<String>(
    'sync_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: '',
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userProfileId,
    kind,
    rank,
    source,
    streamId,
    name,
    epgChannelId,
    category,
    logo,
    syncId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'favorite_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<FavoriteRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('user_profile_id')) {
      context.handle(
        _userProfileIdMeta,
        userProfileId.isAcceptableOrUnknown(
          data['user_profile_id']!,
          _userProfileIdMeta,
        ),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('rank')) {
      context.handle(
        _rankMeta,
        rank.isAcceptableOrUnknown(data['rank']!, _rankMeta),
      );
    } else if (isInserting) {
      context.missing(_rankMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('stream_id')) {
      context.handle(
        _streamIdMeta,
        streamId.isAcceptableOrUnknown(data['stream_id']!, _streamIdMeta),
      );
    } else if (isInserting) {
      context.missing(_streamIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('epg_channel_id')) {
      context.handle(
        _epgChannelIdMeta,
        epgChannelId.isAcceptableOrUnknown(
          data['epg_channel_id']!,
          _epgChannelIdMeta,
        ),
      );
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    }
    if (data.containsKey('logo')) {
      context.handle(
        _logoMeta,
        logo.isAcceptableOrUnknown(data['logo']!, _logoMeta),
      );
    }
    if (data.containsKey('sync_id')) {
      context.handle(
        _syncIdMeta,
        syncId.isAcceptableOrUnknown(data['sync_id']!, _syncIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FavoriteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FavoriteRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      userProfileId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_profile_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      rank: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rank'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      ),
      streamId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}stream_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      epgChannelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}epg_channel_id'],
      ),
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      ),
      logo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}logo'],
      ),
      syncId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_id'],
      ),
    );
  }

  @override
  FavoriteEntries createAlias(String alias) {
    return FavoriteEntries(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class FavoriteRow extends DataClass implements Insertable<FavoriteRow> {
  final int id;
  final int userProfileId;
  final String kind;
  final int rank;

  /// Serveur auquel appartient stream_id. NULL : chaîne à rattacher.
  final String? source;
  final int streamId;
  final String name;
  final String? epgChannelId;
  final String? category;
  final String? logo;

  /// Le même sur tous les appareils reliés. NULL : jamais synchronisé.
  final String? syncId;
  const FavoriteRow({
    required this.id,
    required this.userProfileId,
    required this.kind,
    required this.rank,
    this.source,
    required this.streamId,
    required this.name,
    this.epgChannelId,
    this.category,
    this.logo,
    this.syncId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['user_profile_id'] = Variable<int>(userProfileId);
    map['kind'] = Variable<String>(kind);
    map['rank'] = Variable<int>(rank);
    if (!nullToAbsent || source != null) {
      map['source'] = Variable<String>(source);
    }
    map['stream_id'] = Variable<int>(streamId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || epgChannelId != null) {
      map['epg_channel_id'] = Variable<String>(epgChannelId);
    }
    if (!nullToAbsent || category != null) {
      map['category'] = Variable<String>(category);
    }
    if (!nullToAbsent || logo != null) {
      map['logo'] = Variable<String>(logo);
    }
    if (!nullToAbsent || syncId != null) {
      map['sync_id'] = Variable<String>(syncId);
    }
    return map;
  }

  FavoriteEntriesCompanion toCompanion(bool nullToAbsent) {
    return FavoriteEntriesCompanion(
      id: Value(id),
      userProfileId: Value(userProfileId),
      kind: Value(kind),
      rank: Value(rank),
      source: source == null && nullToAbsent
          ? const Value.absent()
          : Value(source),
      streamId: Value(streamId),
      name: Value(name),
      epgChannelId: epgChannelId == null && nullToAbsent
          ? const Value.absent()
          : Value(epgChannelId),
      category: category == null && nullToAbsent
          ? const Value.absent()
          : Value(category),
      logo: logo == null && nullToAbsent ? const Value.absent() : Value(logo),
      syncId: syncId == null && nullToAbsent
          ? const Value.absent()
          : Value(syncId),
    );
  }

  factory FavoriteRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FavoriteRow(
      id: serializer.fromJson<int>(json['id']),
      userProfileId: serializer.fromJson<int>(json['user_profile_id']),
      kind: serializer.fromJson<String>(json['kind']),
      rank: serializer.fromJson<int>(json['rank']),
      source: serializer.fromJson<String?>(json['source']),
      streamId: serializer.fromJson<int>(json['stream_id']),
      name: serializer.fromJson<String>(json['name']),
      epgChannelId: serializer.fromJson<String?>(json['epg_channel_id']),
      category: serializer.fromJson<String?>(json['category']),
      logo: serializer.fromJson<String?>(json['logo']),
      syncId: serializer.fromJson<String?>(json['sync_id']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'user_profile_id': serializer.toJson<int>(userProfileId),
      'kind': serializer.toJson<String>(kind),
      'rank': serializer.toJson<int>(rank),
      'source': serializer.toJson<String?>(source),
      'stream_id': serializer.toJson<int>(streamId),
      'name': serializer.toJson<String>(name),
      'epg_channel_id': serializer.toJson<String?>(epgChannelId),
      'category': serializer.toJson<String?>(category),
      'logo': serializer.toJson<String?>(logo),
      'sync_id': serializer.toJson<String?>(syncId),
    };
  }

  FavoriteRow copyWith({
    int? id,
    int? userProfileId,
    String? kind,
    int? rank,
    Value<String?> source = const Value.absent(),
    int? streamId,
    String? name,
    Value<String?> epgChannelId = const Value.absent(),
    Value<String?> category = const Value.absent(),
    Value<String?> logo = const Value.absent(),
    Value<String?> syncId = const Value.absent(),
  }) => FavoriteRow(
    id: id ?? this.id,
    userProfileId: userProfileId ?? this.userProfileId,
    kind: kind ?? this.kind,
    rank: rank ?? this.rank,
    source: source.present ? source.value : this.source,
    streamId: streamId ?? this.streamId,
    name: name ?? this.name,
    epgChannelId: epgChannelId.present ? epgChannelId.value : this.epgChannelId,
    category: category.present ? category.value : this.category,
    logo: logo.present ? logo.value : this.logo,
    syncId: syncId.present ? syncId.value : this.syncId,
  );
  FavoriteRow copyWithCompanion(FavoriteEntriesCompanion data) {
    return FavoriteRow(
      id: data.id.present ? data.id.value : this.id,
      userProfileId: data.userProfileId.present
          ? data.userProfileId.value
          : this.userProfileId,
      kind: data.kind.present ? data.kind.value : this.kind,
      rank: data.rank.present ? data.rank.value : this.rank,
      source: data.source.present ? data.source.value : this.source,
      streamId: data.streamId.present ? data.streamId.value : this.streamId,
      name: data.name.present ? data.name.value : this.name,
      epgChannelId: data.epgChannelId.present
          ? data.epgChannelId.value
          : this.epgChannelId,
      category: data.category.present ? data.category.value : this.category,
      logo: data.logo.present ? data.logo.value : this.logo,
      syncId: data.syncId.present ? data.syncId.value : this.syncId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FavoriteRow(')
          ..write('id: $id, ')
          ..write('userProfileId: $userProfileId, ')
          ..write('kind: $kind, ')
          ..write('rank: $rank, ')
          ..write('source: $source, ')
          ..write('streamId: $streamId, ')
          ..write('name: $name, ')
          ..write('epgChannelId: $epgChannelId, ')
          ..write('category: $category, ')
          ..write('logo: $logo, ')
          ..write('syncId: $syncId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userProfileId,
    kind,
    rank,
    source,
    streamId,
    name,
    epgChannelId,
    category,
    logo,
    syncId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FavoriteRow &&
          other.id == this.id &&
          other.userProfileId == this.userProfileId &&
          other.kind == this.kind &&
          other.rank == this.rank &&
          other.source == this.source &&
          other.streamId == this.streamId &&
          other.name == this.name &&
          other.epgChannelId == this.epgChannelId &&
          other.category == this.category &&
          other.logo == this.logo &&
          other.syncId == this.syncId);
}

class FavoriteEntriesCompanion extends UpdateCompanion<FavoriteRow> {
  final Value<int> id;
  final Value<int> userProfileId;
  final Value<String> kind;
  final Value<int> rank;
  final Value<String?> source;
  final Value<int> streamId;
  final Value<String> name;
  final Value<String?> epgChannelId;
  final Value<String?> category;
  final Value<String?> logo;
  final Value<String?> syncId;
  const FavoriteEntriesCompanion({
    this.id = const Value.absent(),
    this.userProfileId = const Value.absent(),
    this.kind = const Value.absent(),
    this.rank = const Value.absent(),
    this.source = const Value.absent(),
    this.streamId = const Value.absent(),
    this.name = const Value.absent(),
    this.epgChannelId = const Value.absent(),
    this.category = const Value.absent(),
    this.logo = const Value.absent(),
    this.syncId = const Value.absent(),
  });
  FavoriteEntriesCompanion.insert({
    this.id = const Value.absent(),
    this.userProfileId = const Value.absent(),
    this.kind = const Value.absent(),
    required int rank,
    this.source = const Value.absent(),
    required int streamId,
    required String name,
    this.epgChannelId = const Value.absent(),
    this.category = const Value.absent(),
    this.logo = const Value.absent(),
    this.syncId = const Value.absent(),
  }) : rank = Value(rank),
       streamId = Value(streamId),
       name = Value(name);
  static Insertable<FavoriteRow> custom({
    Expression<int>? id,
    Expression<int>? userProfileId,
    Expression<String>? kind,
    Expression<int>? rank,
    Expression<String>? source,
    Expression<int>? streamId,
    Expression<String>? name,
    Expression<String>? epgChannelId,
    Expression<String>? category,
    Expression<String>? logo,
    Expression<String>? syncId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userProfileId != null) 'user_profile_id': userProfileId,
      if (kind != null) 'kind': kind,
      if (rank != null) 'rank': rank,
      if (source != null) 'source': source,
      if (streamId != null) 'stream_id': streamId,
      if (name != null) 'name': name,
      if (epgChannelId != null) 'epg_channel_id': epgChannelId,
      if (category != null) 'category': category,
      if (logo != null) 'logo': logo,
      if (syncId != null) 'sync_id': syncId,
    });
  }

  FavoriteEntriesCompanion copyWith({
    Value<int>? id,
    Value<int>? userProfileId,
    Value<String>? kind,
    Value<int>? rank,
    Value<String?>? source,
    Value<int>? streamId,
    Value<String>? name,
    Value<String?>? epgChannelId,
    Value<String?>? category,
    Value<String?>? logo,
    Value<String?>? syncId,
  }) {
    return FavoriteEntriesCompanion(
      id: id ?? this.id,
      userProfileId: userProfileId ?? this.userProfileId,
      kind: kind ?? this.kind,
      rank: rank ?? this.rank,
      source: source ?? this.source,
      streamId: streamId ?? this.streamId,
      name: name ?? this.name,
      epgChannelId: epgChannelId ?? this.epgChannelId,
      category: category ?? this.category,
      logo: logo ?? this.logo,
      syncId: syncId ?? this.syncId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (userProfileId.present) {
      map['user_profile_id'] = Variable<int>(userProfileId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (rank.present) {
      map['rank'] = Variable<int>(rank.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (streamId.present) {
      map['stream_id'] = Variable<int>(streamId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (epgChannelId.present) {
      map['epg_channel_id'] = Variable<String>(epgChannelId.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (logo.present) {
      map['logo'] = Variable<String>(logo.value);
    }
    if (syncId.present) {
      map['sync_id'] = Variable<String>(syncId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FavoriteEntriesCompanion(')
          ..write('id: $id, ')
          ..write('userProfileId: $userProfileId, ')
          ..write('kind: $kind, ')
          ..write('rank: $rank, ')
          ..write('source: $source, ')
          ..write('streamId: $streamId, ')
          ..write('name: $name, ')
          ..write('epgChannelId: $epgChannelId, ')
          ..write('category: $category, ')
          ..write('logo: $logo, ')
          ..write('syncId: $syncId')
          ..write(')'))
        .toString();
  }
}

abstract class _$LibraryDatabase extends GeneratedDatabase {
  _$LibraryDatabase(QueryExecutor e) : super(e);
  $LibraryDatabaseManager get managers => $LibraryDatabaseManager(this);
  late final SyncNotes syncNotes = SyncNotes(this);
  late final SyncStates syncStates = SyncStates(this);
  late final SeriesNews seriesNews = SeriesNews(this);
  late final ProgressEntries progressEntries = ProgressEntries(this);
  late final SavedTitles savedTitles = SavedTitles(this);
  late final HomeCategories homeCategories = HomeCategories(this);
  late final FavoriteEntries favoriteEntries = FavoriteEntries(this);
  Selectable<SyncNoteRow> dirtyNotes(int max) {
    return customSelect(
      'SELECT * FROM sync_notes WHERE dirty ORDER BY at LIMIT ?1',
      variables: [Variable<int>(max)],
      readsFrom: {this.syncNotes},
    ).asyncMap(this.syncNotes.mapFromRow);
  }

  Selectable<int> syncSeen() {
    return customSelect(
      'SELECT seen FROM sync_states WHERE id = 1',
      variables: [],
      readsFrom: {this.syncStates},
    ).map((QueryRow row) => row.read<int>('seen'));
  }

  Future<int> clean(String key, int at) {
    return customUpdate(
      'UPDATE sync_notes SET dirty = FALSE WHERE note_key = ?1 AND at = ?2',
      variables: [Variable<String>(key), Variable<int>(at)],
      updates: {this.syncNotes},
      updateKind: UpdateKind.update,
    );
  }

  Selectable<String> freshSeries(int user, int? since) {
    return customSelect(
      'SELECT group_key FROM series_news AS n WHERE n.user_profile_id = ?1 AND n.found_at > ?2 AND NOT EXISTS (SELECT 1 AS _c0 FROM progress_entries AS p WHERE p.user_profile_id = n.user_profile_id AND p.group_key = n.group_key AND p.updated_at > n.found_at)',
      variables: [Variable<int>(user), Variable<int>(since)],
      readsFrom: {this.seriesNews, this.progressEntries},
    ).map((QueryRow row) => row.read<String>('group_key'));
  }

  Selectable<bool> reachedEpisode(
    int user,
    String key,
    int? season,
    int? episode,
  ) {
    return customSelect(
      'SELECT COUNT(*) > 0 AS _c0 FROM progress_entries WHERE user_profile_id = ?1 AND group_key = ?2 AND (finished OR position > 0) AND (season > ?3 OR (season = ?3 AND episode >= ?4))',
      variables: [
        Variable<int>(user),
        Variable<String>(key),
        Variable<int>(season),
        Variable<int>(episode),
      ],
      readsFrom: {this.progressEntries},
    ).map((QueryRow row) => row.read<bool>('_c0'));
  }

  Selectable<SavedRow> savedOf(int user, String kind) {
    return customSelect(
      'SELECT * FROM saved_titles WHERE user_profile_id = ?1 AND kind = ?2 ORDER BY added_at DESC',
      variables: [Variable<int>(user), Variable<String>(kind)],
      readsFrom: {this.savedTitles},
    ).asyncMap(this.savedTitles.mapFromRow);
  }

  Selectable<bool> isSaved(int user, String key) {
    return customSelect(
      'SELECT COUNT(*) > 0 AS _c0 FROM saved_titles WHERE user_profile_id = ?1 AND group_key = ?2',
      variables: [Variable<int>(user), Variable<String>(key)],
      readsFrom: {this.savedTitles},
    ).map((QueryRow row) => row.read<bool>('_c0'));
  }

  Selectable<ProgressRow> latestProgress(int user, String kind, int max) {
    return customSelect(
      'SELECT * FROM progress_entries AS p WHERE p.user_profile_id = ?1 AND p.kind = ?2 AND p.listed AND p.updated_at = (SELECT MAX(q.updated_at) FROM progress_entries AS q WHERE q.user_profile_id = p.user_profile_id AND q.group_key = p.group_key) GROUP BY p.group_key ORDER BY p.updated_at DESC LIMIT ?3',
      variables: [
        Variable<int>(user),
        Variable<String>(kind),
        Variable<int>(max),
      ],
      readsFrom: {this.progressEntries},
    ).asyncMap(this.progressEntries.mapFromRow);
  }

  Selectable<ProgressRow> progressOf(int user, String key) {
    return customSelect(
      'SELECT * FROM progress_entries WHERE user_profile_id = ?1 AND group_key = ?2 ORDER BY updated_at DESC',
      variables: [Variable<int>(user), Variable<String>(key)],
      readsFrom: {this.progressEntries},
    ).asyncMap(this.progressEntries.mapFromRow);
  }

  Future<int> unlist(int user, String key) {
    return customUpdate(
      'UPDATE progress_entries SET listed = FALSE WHERE user_profile_id = ?1 AND group_key = ?2',
      variables: [Variable<int>(user), Variable<String>(key)],
      updates: {this.progressEntries},
      updateKind: UpdateKind.update,
    );
  }

  Selectable<String> homeCategory(int user, String kind) {
    return customSelect(
      'SELECT category FROM home_categories WHERE user_profile_id = ?1 AND kind = ?2',
      variables: [Variable<int>(user), Variable<String>(kind)],
      readsFrom: {this.homeCategories},
    ).map((QueryRow row) => row.read<String>('category'));
  }

  Selectable<FavoriteRow> favoritesOf(int user) {
    return customSelect(
      'SELECT * FROM favorite_entries WHERE user_profile_id = ?1 AND kind = \'live\' ORDER BY rank, sync_id, id',
      variables: [Variable<int>(user)],
      readsFrom: {this.favoriteEntries},
    ).asyncMap(this.favoriteEntries.mapFromRow);
  }

  Selectable<int?> lastRank(int user) {
    return customSelect(
      'SELECT MAX(rank) AS _c0 FROM favorite_entries WHERE user_profile_id = ?1',
      variables: [Variable<int>(user)],
      readsFrom: {this.favoriteEntries},
    ).map((QueryRow row) => row.readNullable<int>('_c0'));
  }

  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    syncNotes,
    syncStates,
    seriesNews,
    progressEntries,
    savedTitles,
    homeCategories,
    favoriteEntries,
  ];
}

typedef $SyncNotesCreateCompanionBuilder = SyncNotesCompanion Function({
  required String noteKey,
  Value<String?> body,
  required int at,
  required bool dirty,
  Value<int> rowid,
});
typedef $SyncNotesUpdateCompanionBuilder = SyncNotesCompanion Function({
  Value<String> noteKey,
  Value<String?> body,
  Value<int> at,
  Value<bool> dirty,
  Value<int> rowid,
});

class $SyncNotesFilterComposer extends Composer<_$LibraryDatabase, SyncNotes> {
  $SyncNotesFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get noteKey => $composableBuilder(
    column: $table.noteKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );
}

class $SyncNotesOrderingComposer
    extends Composer<_$LibraryDatabase, SyncNotes> {
  $SyncNotesOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get noteKey => $composableBuilder(
    column: $table.noteKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );
}

class $SyncNotesAnnotationComposer
    extends Composer<_$LibraryDatabase, SyncNotes> {
  $SyncNotesAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get noteKey =>
      $composableBuilder(column: $table.noteKey, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);
}

class $SyncNotesTableManager
    extends
        RootTableManager<
          _$LibraryDatabase,
          SyncNotes,
          SyncNoteRow,
          $SyncNotesFilterComposer,
          $SyncNotesOrderingComposer,
          $SyncNotesAnnotationComposer,
          $SyncNotesCreateCompanionBuilder,
          $SyncNotesUpdateCompanionBuilder,
          (
            SyncNoteRow,
            BaseReferences<_$LibraryDatabase, SyncNotes, SyncNoteRow>,
          ),
          SyncNoteRow,
          PrefetchHooks Function()
        > {
  $SyncNotesTableManager(_$LibraryDatabase db, SyncNotes table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $SyncNotesFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $SyncNotesOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $SyncNotesAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> noteKey = const Value.absent(),
                Value<String?> body = const Value.absent(),
                Value<int> at = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncNotesCompanion(
                noteKey: noteKey,
                body: body,
                at: at,
                dirty: dirty,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String noteKey,
                Value<String?> body = const Value.absent(),
                required int at,
                required bool dirty,
                Value<int> rowid = const Value.absent(),
              }) => SyncNotesCompanion.insert(
                noteKey: noteKey,
                body: body,
                at: at,
                dirty: dirty,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<SyncNotes, SyncNoteRow>(table),
                  BaseReferences<_$LibraryDatabase, SyncNotes, SyncNoteRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $SyncNotesProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDatabase,
      SyncNotes,
      SyncNoteRow,
      $SyncNotesFilterComposer,
      $SyncNotesOrderingComposer,
      $SyncNotesAnnotationComposer,
      $SyncNotesCreateCompanionBuilder,
      $SyncNotesUpdateCompanionBuilder,
      (SyncNoteRow, BaseReferences<_$LibraryDatabase, SyncNotes, SyncNoteRow>),
      SyncNoteRow,
      PrefetchHooks Function()
    >;
typedef $SyncStatesCreateCompanionBuilder = SyncStatesCompanion Function({
  Value<int> id,
  required int seen,
});
typedef $SyncStatesUpdateCompanionBuilder = SyncStatesCompanion Function({
  Value<int> id,
  Value<int> seen,
});

class $SyncStatesFilterComposer
    extends Composer<_$LibraryDatabase, SyncStates> {
  $SyncStatesFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seen => $composableBuilder(
    column: $table.seen,
    builder: (column) => ColumnFilters(column),
  );
}

class $SyncStatesOrderingComposer
    extends Composer<_$LibraryDatabase, SyncStates> {
  $SyncStatesOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seen => $composableBuilder(
    column: $table.seen,
    builder: (column) => ColumnOrderings(column),
  );
}

class $SyncStatesAnnotationComposer
    extends Composer<_$LibraryDatabase, SyncStates> {
  $SyncStatesAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get seen =>
      $composableBuilder(column: $table.seen, builder: (column) => column);
}

class $SyncStatesTableManager
    extends
        RootTableManager<
          _$LibraryDatabase,
          SyncStates,
          SyncStateRow,
          $SyncStatesFilterComposer,
          $SyncStatesOrderingComposer,
          $SyncStatesAnnotationComposer,
          $SyncStatesCreateCompanionBuilder,
          $SyncStatesUpdateCompanionBuilder,
          (
            SyncStateRow,
            BaseReferences<_$LibraryDatabase, SyncStates, SyncStateRow>,
          ),
          SyncStateRow,
          PrefetchHooks Function()
        > {
  $SyncStatesTableManager(_$LibraryDatabase db, SyncStates table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $SyncStatesFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $SyncStatesOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $SyncStatesAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> seen = const Value.absent(),
          }) => SyncStatesCompanion(id: id, seen: seen),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int seen,
          }) => SyncStatesCompanion.insert(id: id, seen: seen),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<SyncStates, SyncStateRow>(table),
                  BaseReferences<_$LibraryDatabase, SyncStates, SyncStateRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $SyncStatesProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDatabase,
      SyncStates,
      SyncStateRow,
      $SyncStatesFilterComposer,
      $SyncStatesOrderingComposer,
      $SyncStatesAnnotationComposer,
      $SyncStatesCreateCompanionBuilder,
      $SyncStatesUpdateCompanionBuilder,
      (
        SyncStateRow,
        BaseReferences<_$LibraryDatabase, SyncStates, SyncStateRow>,
      ),
      SyncStateRow,
      PrefetchHooks Function()
    >;
typedef $SeriesNewsCreateCompanionBuilder = SeriesNewsCompanion Function({
  Value<int> userProfileId,
  required String groupKey,
  required int season,
  required int episode,
  Value<int?> foundAt,
  required int checkedAt,
  Value<int> rowid,
});
typedef $SeriesNewsUpdateCompanionBuilder = SeriesNewsCompanion Function({
  Value<int> userProfileId,
  Value<String> groupKey,
  Value<int> season,
  Value<int> episode,
  Value<int?> foundAt,
  Value<int> checkedAt,
  Value<int> rowid,
});

class $SeriesNewsFilterComposer
    extends Composer<_$LibraryDatabase, SeriesNews> {
  $SeriesNewsFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get groupKey => $composableBuilder(
    column: $table.groupKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get season => $composableBuilder(
    column: $table.season,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get episode => $composableBuilder(
    column: $table.episode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get foundAt => $composableBuilder(
    column: $table.foundAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get checkedAt => $composableBuilder(
    column: $table.checkedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $SeriesNewsOrderingComposer
    extends Composer<_$LibraryDatabase, SeriesNews> {
  $SeriesNewsOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get groupKey => $composableBuilder(
    column: $table.groupKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get season => $composableBuilder(
    column: $table.season,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get episode => $composableBuilder(
    column: $table.episode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get foundAt => $composableBuilder(
    column: $table.foundAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get checkedAt => $composableBuilder(
    column: $table.checkedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $SeriesNewsAnnotationComposer
    extends Composer<_$LibraryDatabase, SeriesNews> {
  $SeriesNewsAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get groupKey =>
      $composableBuilder(column: $table.groupKey, builder: (column) => column);

  GeneratedColumn<int> get season =>
      $composableBuilder(column: $table.season, builder: (column) => column);

  GeneratedColumn<int> get episode =>
      $composableBuilder(column: $table.episode, builder: (column) => column);

  GeneratedColumn<int> get foundAt =>
      $composableBuilder(column: $table.foundAt, builder: (column) => column);

  GeneratedColumn<int> get checkedAt =>
      $composableBuilder(column: $table.checkedAt, builder: (column) => column);
}

class $SeriesNewsTableManager
    extends
        RootTableManager<
          _$LibraryDatabase,
          SeriesNews,
          SeriesNewsRow,
          $SeriesNewsFilterComposer,
          $SeriesNewsOrderingComposer,
          $SeriesNewsAnnotationComposer,
          $SeriesNewsCreateCompanionBuilder,
          $SeriesNewsUpdateCompanionBuilder,
          (
            SeriesNewsRow,
            BaseReferences<_$LibraryDatabase, SeriesNews, SeriesNewsRow>,
          ),
          SeriesNewsRow,
          PrefetchHooks Function()
        > {
  $SeriesNewsTableManager(_$LibraryDatabase db, SeriesNews table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $SeriesNewsFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $SeriesNewsOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $SeriesNewsAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> userProfileId = const Value.absent(),
                Value<String> groupKey = const Value.absent(),
                Value<int> season = const Value.absent(),
                Value<int> episode = const Value.absent(),
                Value<int?> foundAt = const Value.absent(),
                Value<int> checkedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SeriesNewsCompanion(
                userProfileId: userProfileId,
                groupKey: groupKey,
                season: season,
                episode: episode,
                foundAt: foundAt,
                checkedAt: checkedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> userProfileId = const Value.absent(),
                required String groupKey,
                required int season,
                required int episode,
                Value<int?> foundAt = const Value.absent(),
                required int checkedAt,
                Value<int> rowid = const Value.absent(),
              }) => SeriesNewsCompanion.insert(
                userProfileId: userProfileId,
                groupKey: groupKey,
                season: season,
                episode: episode,
                foundAt: foundAt,
                checkedAt: checkedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<SeriesNews, SeriesNewsRow>(table),
                  BaseReferences<_$LibraryDatabase, SeriesNews, SeriesNewsRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $SeriesNewsProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDatabase,
      SeriesNews,
      SeriesNewsRow,
      $SeriesNewsFilterComposer,
      $SeriesNewsOrderingComposer,
      $SeriesNewsAnnotationComposer,
      $SeriesNewsCreateCompanionBuilder,
      $SeriesNewsUpdateCompanionBuilder,
      (
        SeriesNewsRow,
        BaseReferences<_$LibraryDatabase, SeriesNews, SeriesNewsRow>,
      ),
      SeriesNewsRow,
      PrefetchHooks Function()
    >;
typedef $ProgressEntriesCreateCompanionBuilder =
    ProgressEntriesCompanion Function({
      Value<int> userProfileId,
      required String contentKey,
      required String groupKey,
      required String kind,
      required int position,
      required int duration,
      required bool finished,
      Value<bool> listed,
      required int updatedAt,
      required String source,
      required int titleId,
      required String titleName,
      Value<String?> poster,
      Value<String?> year,
      Value<String?> extension,
      Value<int?> episodeId,
      Value<int?> season,
      Value<int?> episode,
      Value<String?> episodeTitle,
      Value<int> rowid,
    });
typedef $ProgressEntriesUpdateCompanionBuilder =
    ProgressEntriesCompanion Function({
      Value<int> userProfileId,
      Value<String> contentKey,
      Value<String> groupKey,
      Value<String> kind,
      Value<int> position,
      Value<int> duration,
      Value<bool> finished,
      Value<bool> listed,
      Value<int> updatedAt,
      Value<String> source,
      Value<int> titleId,
      Value<String> titleName,
      Value<String?> poster,
      Value<String?> year,
      Value<String?> extension,
      Value<int?> episodeId,
      Value<int?> season,
      Value<int?> episode,
      Value<String?> episodeTitle,
      Value<int> rowid,
    });

class $ProgressEntriesFilterComposer
    extends Composer<_$LibraryDatabase, ProgressEntries> {
  $ProgressEntriesFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentKey => $composableBuilder(
    column: $table.contentKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get groupKey => $composableBuilder(
    column: $table.groupKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get duration => $composableBuilder(
    column: $table.duration,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get finished => $composableBuilder(
    column: $table.finished,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get listed => $composableBuilder(
    column: $table.listed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get titleId => $composableBuilder(
    column: $table.titleId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get titleName => $composableBuilder(
    column: $table.titleName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get poster => $composableBuilder(
    column: $table.poster,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extension => $composableBuilder(
    column: $table.extension,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get season => $composableBuilder(
    column: $table.season,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get episode => $composableBuilder(
    column: $table.episode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get episodeTitle => $composableBuilder(
    column: $table.episodeTitle,
    builder: (column) => ColumnFilters(column),
  );
}

class $ProgressEntriesOrderingComposer
    extends Composer<_$LibraryDatabase, ProgressEntries> {
  $ProgressEntriesOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentKey => $composableBuilder(
    column: $table.contentKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get groupKey => $composableBuilder(
    column: $table.groupKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get duration => $composableBuilder(
    column: $table.duration,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get finished => $composableBuilder(
    column: $table.finished,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get listed => $composableBuilder(
    column: $table.listed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get titleId => $composableBuilder(
    column: $table.titleId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get titleName => $composableBuilder(
    column: $table.titleName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get poster => $composableBuilder(
    column: $table.poster,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extension => $composableBuilder(
    column: $table.extension,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get episodeId => $composableBuilder(
    column: $table.episodeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get season => $composableBuilder(
    column: $table.season,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get episode => $composableBuilder(
    column: $table.episode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get episodeTitle => $composableBuilder(
    column: $table.episodeTitle,
    builder: (column) => ColumnOrderings(column),
  );
}

class $ProgressEntriesAnnotationComposer
    extends Composer<_$LibraryDatabase, ProgressEntries> {
  $ProgressEntriesAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get contentKey => $composableBuilder(
    column: $table.contentKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get groupKey =>
      $composableBuilder(column: $table.groupKey, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get duration =>
      $composableBuilder(column: $table.duration, builder: (column) => column);

  GeneratedColumn<bool> get finished =>
      $composableBuilder(column: $table.finished, builder: (column) => column);

  GeneratedColumn<bool> get listed =>
      $composableBuilder(column: $table.listed, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<int> get titleId =>
      $composableBuilder(column: $table.titleId, builder: (column) => column);

  GeneratedColumn<String> get titleName =>
      $composableBuilder(column: $table.titleName, builder: (column) => column);

  GeneratedColumn<String> get poster =>
      $composableBuilder(column: $table.poster, builder: (column) => column);

  GeneratedColumn<String> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<String> get extension =>
      $composableBuilder(column: $table.extension, builder: (column) => column);

  GeneratedColumn<int> get episodeId =>
      $composableBuilder(column: $table.episodeId, builder: (column) => column);

  GeneratedColumn<int> get season =>
      $composableBuilder(column: $table.season, builder: (column) => column);

  GeneratedColumn<int> get episode =>
      $composableBuilder(column: $table.episode, builder: (column) => column);

  GeneratedColumn<String> get episodeTitle => $composableBuilder(
    column: $table.episodeTitle,
    builder: (column) => column,
  );
}

class $ProgressEntriesTableManager
    extends
        RootTableManager<
          _$LibraryDatabase,
          ProgressEntries,
          ProgressRow,
          $ProgressEntriesFilterComposer,
          $ProgressEntriesOrderingComposer,
          $ProgressEntriesAnnotationComposer,
          $ProgressEntriesCreateCompanionBuilder,
          $ProgressEntriesUpdateCompanionBuilder,
          (
            ProgressRow,
            BaseReferences<_$LibraryDatabase, ProgressEntries, ProgressRow>,
          ),
          ProgressRow,
          PrefetchHooks Function()
        > {
  $ProgressEntriesTableManager(_$LibraryDatabase db, ProgressEntries table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $ProgressEntriesFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $ProgressEntriesOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $ProgressEntriesAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> userProfileId = const Value.absent(),
                Value<String> contentKey = const Value.absent(),
                Value<String> groupKey = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> duration = const Value.absent(),
                Value<bool> finished = const Value.absent(),
                Value<bool> listed = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<int> titleId = const Value.absent(),
                Value<String> titleName = const Value.absent(),
                Value<String?> poster = const Value.absent(),
                Value<String?> year = const Value.absent(),
                Value<String?> extension = const Value.absent(),
                Value<int?> episodeId = const Value.absent(),
                Value<int?> season = const Value.absent(),
                Value<int?> episode = const Value.absent(),
                Value<String?> episodeTitle = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgressEntriesCompanion(
                userProfileId: userProfileId,
                contentKey: contentKey,
                groupKey: groupKey,
                kind: kind,
                position: position,
                duration: duration,
                finished: finished,
                listed: listed,
                updatedAt: updatedAt,
                source: source,
                titleId: titleId,
                titleName: titleName,
                poster: poster,
                year: year,
                extension: extension,
                episodeId: episodeId,
                season: season,
                episode: episode,
                episodeTitle: episodeTitle,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> userProfileId = const Value.absent(),
                required String contentKey,
                required String groupKey,
                required String kind,
                required int position,
                required int duration,
                required bool finished,
                Value<bool> listed = const Value.absent(),
                required int updatedAt,
                required String source,
                required int titleId,
                required String titleName,
                Value<String?> poster = const Value.absent(),
                Value<String?> year = const Value.absent(),
                Value<String?> extension = const Value.absent(),
                Value<int?> episodeId = const Value.absent(),
                Value<int?> season = const Value.absent(),
                Value<int?> episode = const Value.absent(),
                Value<String?> episodeTitle = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgressEntriesCompanion.insert(
                userProfileId: userProfileId,
                contentKey: contentKey,
                groupKey: groupKey,
                kind: kind,
                position: position,
                duration: duration,
                finished: finished,
                listed: listed,
                updatedAt: updatedAt,
                source: source,
                titleId: titleId,
                titleName: titleName,
                poster: poster,
                year: year,
                extension: extension,
                episodeId: episodeId,
                season: season,
                episode: episode,
                episodeTitle: episodeTitle,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<ProgressEntries, ProgressRow>(table),
                  BaseReferences<
                    _$LibraryDatabase,
                    ProgressEntries,
                    ProgressRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $ProgressEntriesProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDatabase,
      ProgressEntries,
      ProgressRow,
      $ProgressEntriesFilterComposer,
      $ProgressEntriesOrderingComposer,
      $ProgressEntriesAnnotationComposer,
      $ProgressEntriesCreateCompanionBuilder,
      $ProgressEntriesUpdateCompanionBuilder,
      (
        ProgressRow,
        BaseReferences<_$LibraryDatabase, ProgressEntries, ProgressRow>,
      ),
      ProgressRow,
      PrefetchHooks Function()
    >;
typedef $SavedTitlesCreateCompanionBuilder = SavedTitlesCompanion Function({
  Value<int> userProfileId,
  required String groupKey,
  required String kind,
  required int addedAt,
  required String source,
  required int titleId,
  required String titleName,
  Value<String?> poster,
  Value<String?> year,
  Value<String?> extension,
  Value<int> rowid,
});
typedef $SavedTitlesUpdateCompanionBuilder = SavedTitlesCompanion Function({
  Value<int> userProfileId,
  Value<String> groupKey,
  Value<String> kind,
  Value<int> addedAt,
  Value<String> source,
  Value<int> titleId,
  Value<String> titleName,
  Value<String?> poster,
  Value<String?> year,
  Value<String?> extension,
  Value<int> rowid,
});

class $SavedTitlesFilterComposer
    extends Composer<_$LibraryDatabase, SavedTitles> {
  $SavedTitlesFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get groupKey => $composableBuilder(
    column: $table.groupKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get titleId => $composableBuilder(
    column: $table.titleId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get titleName => $composableBuilder(
    column: $table.titleName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get poster => $composableBuilder(
    column: $table.poster,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extension => $composableBuilder(
    column: $table.extension,
    builder: (column) => ColumnFilters(column),
  );
}

class $SavedTitlesOrderingComposer
    extends Composer<_$LibraryDatabase, SavedTitles> {
  $SavedTitlesOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get groupKey => $composableBuilder(
    column: $table.groupKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get titleId => $composableBuilder(
    column: $table.titleId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get titleName => $composableBuilder(
    column: $table.titleName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get poster => $composableBuilder(
    column: $table.poster,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extension => $composableBuilder(
    column: $table.extension,
    builder: (column) => ColumnOrderings(column),
  );
}

class $SavedTitlesAnnotationComposer
    extends Composer<_$LibraryDatabase, SavedTitles> {
  $SavedTitlesAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get groupKey =>
      $composableBuilder(column: $table.groupKey, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<int> get titleId =>
      $composableBuilder(column: $table.titleId, builder: (column) => column);

  GeneratedColumn<String> get titleName =>
      $composableBuilder(column: $table.titleName, builder: (column) => column);

  GeneratedColumn<String> get poster =>
      $composableBuilder(column: $table.poster, builder: (column) => column);

  GeneratedColumn<String> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<String> get extension =>
      $composableBuilder(column: $table.extension, builder: (column) => column);
}

class $SavedTitlesTableManager
    extends
        RootTableManager<
          _$LibraryDatabase,
          SavedTitles,
          SavedRow,
          $SavedTitlesFilterComposer,
          $SavedTitlesOrderingComposer,
          $SavedTitlesAnnotationComposer,
          $SavedTitlesCreateCompanionBuilder,
          $SavedTitlesUpdateCompanionBuilder,
          (SavedRow, BaseReferences<_$LibraryDatabase, SavedTitles, SavedRow>),
          SavedRow,
          PrefetchHooks Function()
        > {
  $SavedTitlesTableManager(_$LibraryDatabase db, SavedTitles table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $SavedTitlesFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $SavedTitlesOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $SavedTitlesAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> userProfileId = const Value.absent(),
                Value<String> groupKey = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int> addedAt = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<int> titleId = const Value.absent(),
                Value<String> titleName = const Value.absent(),
                Value<String?> poster = const Value.absent(),
                Value<String?> year = const Value.absent(),
                Value<String?> extension = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavedTitlesCompanion(
                userProfileId: userProfileId,
                groupKey: groupKey,
                kind: kind,
                addedAt: addedAt,
                source: source,
                titleId: titleId,
                titleName: titleName,
                poster: poster,
                year: year,
                extension: extension,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> userProfileId = const Value.absent(),
                required String groupKey,
                required String kind,
                required int addedAt,
                required String source,
                required int titleId,
                required String titleName,
                Value<String?> poster = const Value.absent(),
                Value<String?> year = const Value.absent(),
                Value<String?> extension = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavedTitlesCompanion.insert(
                userProfileId: userProfileId,
                groupKey: groupKey,
                kind: kind,
                addedAt: addedAt,
                source: source,
                titleId: titleId,
                titleName: titleName,
                poster: poster,
                year: year,
                extension: extension,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<SavedTitles, SavedRow>(table),
                  BaseReferences<_$LibraryDatabase, SavedTitles, SavedRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $SavedTitlesProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDatabase,
      SavedTitles,
      SavedRow,
      $SavedTitlesFilterComposer,
      $SavedTitlesOrderingComposer,
      $SavedTitlesAnnotationComposer,
      $SavedTitlesCreateCompanionBuilder,
      $SavedTitlesUpdateCompanionBuilder,
      (SavedRow, BaseReferences<_$LibraryDatabase, SavedTitles, SavedRow>),
      SavedRow,
      PrefetchHooks Function()
    >;
typedef $HomeCategoriesCreateCompanionBuilder =
    HomeCategoriesCompanion Function({
      Value<int> userProfileId,
      required String kind,
      required String category,
      Value<int> rowid,
    });
typedef $HomeCategoriesUpdateCompanionBuilder =
    HomeCategoriesCompanion Function({
      Value<int> userProfileId,
      Value<String> kind,
      Value<String> category,
      Value<int> rowid,
    });

class $HomeCategoriesFilterComposer
    extends Composer<_$LibraryDatabase, HomeCategories> {
  $HomeCategoriesFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );
}

class $HomeCategoriesOrderingComposer
    extends Composer<_$LibraryDatabase, HomeCategories> {
  $HomeCategoriesOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );
}

class $HomeCategoriesAnnotationComposer
    extends Composer<_$LibraryDatabase, HomeCategories> {
  $HomeCategoriesAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);
}

class $HomeCategoriesTableManager
    extends
        RootTableManager<
          _$LibraryDatabase,
          HomeCategories,
          HomeCategoryRow,
          $HomeCategoriesFilterComposer,
          $HomeCategoriesOrderingComposer,
          $HomeCategoriesAnnotationComposer,
          $HomeCategoriesCreateCompanionBuilder,
          $HomeCategoriesUpdateCompanionBuilder,
          (
            HomeCategoryRow,
            BaseReferences<_$LibraryDatabase, HomeCategories, HomeCategoryRow>,
          ),
          HomeCategoryRow,
          PrefetchHooks Function()
        > {
  $HomeCategoriesTableManager(_$LibraryDatabase db, HomeCategories table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $HomeCategoriesFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $HomeCategoriesOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $HomeCategoriesAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> userProfileId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HomeCategoriesCompanion(
                userProfileId: userProfileId,
                kind: kind,
                category: category,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<int> userProfileId = const Value.absent(),
                required String kind,
                required String category,
                Value<int> rowid = const Value.absent(),
              }) => HomeCategoriesCompanion.insert(
                userProfileId: userProfileId,
                kind: kind,
                category: category,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<HomeCategories, HomeCategoryRow>(table),
                  BaseReferences<
                    _$LibraryDatabase,
                    HomeCategories,
                    HomeCategoryRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $HomeCategoriesProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDatabase,
      HomeCategories,
      HomeCategoryRow,
      $HomeCategoriesFilterComposer,
      $HomeCategoriesOrderingComposer,
      $HomeCategoriesAnnotationComposer,
      $HomeCategoriesCreateCompanionBuilder,
      $HomeCategoriesUpdateCompanionBuilder,
      (
        HomeCategoryRow,
        BaseReferences<_$LibraryDatabase, HomeCategories, HomeCategoryRow>,
      ),
      HomeCategoryRow,
      PrefetchHooks Function()
    >;
typedef $FavoriteEntriesCreateCompanionBuilder =
    FavoriteEntriesCompanion Function({
      Value<int> id,
      Value<int> userProfileId,
      Value<String> kind,
      required int rank,
      Value<String?> source,
      required int streamId,
      required String name,
      Value<String?> epgChannelId,
      Value<String?> category,
      Value<String?> logo,
      Value<String?> syncId,
    });
typedef $FavoriteEntriesUpdateCompanionBuilder =
    FavoriteEntriesCompanion Function({
      Value<int> id,
      Value<int> userProfileId,
      Value<String> kind,
      Value<int> rank,
      Value<String?> source,
      Value<int> streamId,
      Value<String> name,
      Value<String?> epgChannelId,
      Value<String?> category,
      Value<String?> logo,
      Value<String?> syncId,
    });

class $FavoriteEntriesFilterComposer
    extends Composer<_$LibraryDatabase, FavoriteEntries> {
  $FavoriteEntriesFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rank => $composableBuilder(
    column: $table.rank,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get streamId => $composableBuilder(
    column: $table.streamId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get epgChannelId => $composableBuilder(
    column: $table.epgChannelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get logo => $composableBuilder(
    column: $table.logo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get syncId => $composableBuilder(
    column: $table.syncId,
    builder: (column) => ColumnFilters(column),
  );
}

class $FavoriteEntriesOrderingComposer
    extends Composer<_$LibraryDatabase, FavoriteEntries> {
  $FavoriteEntriesOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rank => $composableBuilder(
    column: $table.rank,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get streamId => $composableBuilder(
    column: $table.streamId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get epgChannelId => $composableBuilder(
    column: $table.epgChannelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get logo => $composableBuilder(
    column: $table.logo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncId => $composableBuilder(
    column: $table.syncId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $FavoriteEntriesAnnotationComposer
    extends Composer<_$LibraryDatabase, FavoriteEntries> {
  $FavoriteEntriesAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get userProfileId => $composableBuilder(
    column: $table.userProfileId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get rank =>
      $composableBuilder(column: $table.rank, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<int> get streamId =>
      $composableBuilder(column: $table.streamId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get epgChannelId => $composableBuilder(
    column: $table.epgChannelId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get logo =>
      $composableBuilder(column: $table.logo, builder: (column) => column);

  GeneratedColumn<String> get syncId =>
      $composableBuilder(column: $table.syncId, builder: (column) => column);
}

class $FavoriteEntriesTableManager
    extends
        RootTableManager<
          _$LibraryDatabase,
          FavoriteEntries,
          FavoriteRow,
          $FavoriteEntriesFilterComposer,
          $FavoriteEntriesOrderingComposer,
          $FavoriteEntriesAnnotationComposer,
          $FavoriteEntriesCreateCompanionBuilder,
          $FavoriteEntriesUpdateCompanionBuilder,
          (
            FavoriteRow,
            BaseReferences<_$LibraryDatabase, FavoriteEntries, FavoriteRow>,
          ),
          FavoriteRow,
          PrefetchHooks Function()
        > {
  $FavoriteEntriesTableManager(_$LibraryDatabase db, FavoriteEntries table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $FavoriteEntriesFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $FavoriteEntriesOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $FavoriteEntriesAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> userProfileId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int> rank = const Value.absent(),
                Value<String?> source = const Value.absent(),
                Value<int> streamId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> epgChannelId = const Value.absent(),
                Value<String?> category = const Value.absent(),
                Value<String?> logo = const Value.absent(),
                Value<String?> syncId = const Value.absent(),
              }) => FavoriteEntriesCompanion(
                id: id,
                userProfileId: userProfileId,
                kind: kind,
                rank: rank,
                source: source,
                streamId: streamId,
                name: name,
                epgChannelId: epgChannelId,
                category: category,
                logo: logo,
                syncId: syncId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> userProfileId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                required int rank,
                Value<String?> source = const Value.absent(),
                required int streamId,
                required String name,
                Value<String?> epgChannelId = const Value.absent(),
                Value<String?> category = const Value.absent(),
                Value<String?> logo = const Value.absent(),
                Value<String?> syncId = const Value.absent(),
              }) => FavoriteEntriesCompanion.insert(
                id: id,
                userProfileId: userProfileId,
                kind: kind,
                rank: rank,
                source: source,
                streamId: streamId,
                name: name,
                epgChannelId: epgChannelId,
                category: category,
                logo: logo,
                syncId: syncId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<FavoriteEntries, FavoriteRow>(table),
                  BaseReferences<
                    _$LibraryDatabase,
                    FavoriteEntries,
                    FavoriteRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $FavoriteEntriesProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDatabase,
      FavoriteEntries,
      FavoriteRow,
      $FavoriteEntriesFilterComposer,
      $FavoriteEntriesOrderingComposer,
      $FavoriteEntriesAnnotationComposer,
      $FavoriteEntriesCreateCompanionBuilder,
      $FavoriteEntriesUpdateCompanionBuilder,
      (
        FavoriteRow,
        BaseReferences<_$LibraryDatabase, FavoriteEntries, FavoriteRow>,
      ),
      FavoriteRow,
      PrefetchHooks Function()
    >;

class $LibraryDatabaseManager {
  final _$LibraryDatabase _db;
  $LibraryDatabaseManager(this._db);
  $SyncNotesTableManager get syncNotes =>
      $SyncNotesTableManager(_db, _db.syncNotes);
  $SyncStatesTableManager get syncStates =>
      $SyncStatesTableManager(_db, _db.syncStates);
  $SeriesNewsTableManager get seriesNews =>
      $SeriesNewsTableManager(_db, _db.seriesNews);
  $ProgressEntriesTableManager get progressEntries =>
      $ProgressEntriesTableManager(_db, _db.progressEntries);
  $SavedTitlesTableManager get savedTitles =>
      $SavedTitlesTableManager(_db, _db.savedTitles);
  $HomeCategoriesTableManager get homeCategories =>
      $HomeCategoriesTableManager(_db, _db.homeCategories);
  $FavoriteEntriesTableManager get favoriteEntries =>
      $FavoriteEntriesTableManager(_db, _db.favoriteEntries);
}
