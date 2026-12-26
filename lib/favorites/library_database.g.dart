// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_database.dart';

// ignore_for_file: type=lint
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
          ..write('logo: $logo')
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
          other.logo == this.logo);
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
          ..write('logo: $logo')
          ..write(')'))
        .toString();
  }
}

abstract class _$LibraryDatabase extends GeneratedDatabase {
  _$LibraryDatabase(QueryExecutor e) : super(e);
  $LibraryDatabaseManager get managers => $LibraryDatabaseManager(this);
  late final FavoriteEntries favoriteEntries = FavoriteEntries(this);
  Selectable<FavoriteRow> favoritesOf(int user) {
    return customSelect(
      'SELECT * FROM favorite_entries WHERE user_profile_id = ?1 AND kind = \'live\' ORDER BY rank, id',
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
  List<DatabaseSchemaEntity> get allSchemaEntities => [favoriteEntries];
}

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
  $FavoriteEntriesTableManager get favoriteEntries =>
      $FavoriteEntriesTableManager(_db, _db.favoriteEntries);
}
