// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class Categories extends Table with TableInfo<Categories, CategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  Categories(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY',
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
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
  @override
  List<GeneratedColumn> get $columns => [position, id, name];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {position};
  @override
  CategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryRow(
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
    );
  }

  @override
  Categories createAlias(String alias) {
    return Categories(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class CategoryRow extends DataClass implements Insertable<CategoryRow> {
  final int position;
  final String id;
  final String name;
  const CategoryRow({
    required this.position,
    required this.id,
    required this.name,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['position'] = Variable<int>(position);
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    return map;
  }

  CategoriesCompanion toCompanion(bool nullToAbsent) {
    return CategoriesCompanion(
      position: Value(position),
      id: Value(id),
      name: Value(name),
    );
  }

  factory CategoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryRow(
      position: serializer.fromJson<int>(json['position']),
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'position': serializer.toJson<int>(position),
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
    };
  }

  CategoryRow copyWith({int? position, String? id, String? name}) =>
      CategoryRow(
        position: position ?? this.position,
        id: id ?? this.id,
        name: name ?? this.name,
      );
  CategoryRow copyWithCompanion(CategoriesCompanion data) {
    return CategoryRow(
      position: data.position.present ? data.position.value : this.position,
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoryRow(')
          ..write('position: $position, ')
          ..write('id: $id, ')
          ..write('name: $name')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(position, id, name);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryRow &&
          other.position == this.position &&
          other.id == this.id &&
          other.name == this.name);
}

class CategoriesCompanion extends UpdateCompanion<CategoryRow> {
  final Value<int> position;
  final Value<String> id;
  final Value<String> name;
  const CategoriesCompanion({
    this.position = const Value.absent(),
    this.id = const Value.absent(),
    this.name = const Value.absent(),
  });
  CategoriesCompanion.insert({
    this.position = const Value.absent(),
    required String id,
    required String name,
  }) : id = Value(id),
       name = Value(name);
  static Insertable<CategoryRow> custom({
    Expression<int>? position,
    Expression<String>? id,
    Expression<String>? name,
  }) {
    return RawValuesInsertable({
      if (position != null) 'position': position,
      if (id != null) 'id': id,
      if (name != null) 'name': name,
    });
  }

  CategoriesCompanion copyWith({
    Value<int>? position,
    Value<String>? id,
    Value<String>? name,
  }) {
    return CategoriesCompanion(
      position: position ?? this.position,
      id: id ?? this.id,
      name: name ?? this.name,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesCompanion(')
          ..write('position: $position, ')
          ..write('id: $id, ')
          ..write('name: $name')
          ..write(')'))
        .toString();
  }
}

class Channels extends Table with TableInfo<Channels, ChannelRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  Channels(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY',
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
  static const VerificationMeta _baseNameMeta = const VerificationMeta(
    'baseName',
  );
  late final GeneratedColumn<String> baseName = GeneratedColumn<String>(
    'base_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _qualityMeta = const VerificationMeta(
    'quality',
  );
  late final GeneratedColumn<int> quality = GeneratedColumn<int>(
    'quality',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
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
  @override
  List<GeneratedColumn> get $columns => [
    position,
    streamId,
    name,
    baseName,
    quality,
    categoryId,
    logo,
    epgChannelId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'channels';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChannelRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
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
    if (data.containsKey('base_name')) {
      context.handle(
        _baseNameMeta,
        baseName.isAcceptableOrUnknown(data['base_name']!, _baseNameMeta),
      );
    } else if (isInserting) {
      context.missing(_baseNameMeta);
    }
    if (data.containsKey('quality')) {
      context.handle(
        _qualityMeta,
        quality.isAcceptableOrUnknown(data['quality']!, _qualityMeta),
      );
    } else if (isInserting) {
      context.missing(_qualityMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    }
    if (data.containsKey('logo')) {
      context.handle(
        _logoMeta,
        logo.isAcceptableOrUnknown(data['logo']!, _logoMeta),
      );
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
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {position};
  @override
  ChannelRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChannelRow(
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      streamId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}stream_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      baseName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}base_name'],
      )!,
      quality: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}quality'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      ),
      logo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}logo'],
      ),
      epgChannelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}epg_channel_id'],
      ),
    );
  }

  @override
  Channels createAlias(String alias) {
    return Channels(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class ChannelRow extends DataClass implements Insertable<ChannelRow> {
  final int position;
  final int streamId;
  final String name;

  /// Nom sans pays ni qualité : commun à toutes les versions d'une chaîne.
  final String baseName;
  final int quality;
  final String? categoryId;
  final String? logo;
  final String? epgChannelId;
  const ChannelRow({
    required this.position,
    required this.streamId,
    required this.name,
    required this.baseName,
    required this.quality,
    this.categoryId,
    this.logo,
    this.epgChannelId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['position'] = Variable<int>(position);
    map['stream_id'] = Variable<int>(streamId);
    map['name'] = Variable<String>(name);
    map['base_name'] = Variable<String>(baseName);
    map['quality'] = Variable<int>(quality);
    if (!nullToAbsent || categoryId != null) {
      map['category_id'] = Variable<String>(categoryId);
    }
    if (!nullToAbsent || logo != null) {
      map['logo'] = Variable<String>(logo);
    }
    if (!nullToAbsent || epgChannelId != null) {
      map['epg_channel_id'] = Variable<String>(epgChannelId);
    }
    return map;
  }

  ChannelsCompanion toCompanion(bool nullToAbsent) {
    return ChannelsCompanion(
      position: Value(position),
      streamId: Value(streamId),
      name: Value(name),
      baseName: Value(baseName),
      quality: Value(quality),
      categoryId: categoryId == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryId),
      logo: logo == null && nullToAbsent ? const Value.absent() : Value(logo),
      epgChannelId: epgChannelId == null && nullToAbsent
          ? const Value.absent()
          : Value(epgChannelId),
    );
  }

  factory ChannelRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChannelRow(
      position: serializer.fromJson<int>(json['position']),
      streamId: serializer.fromJson<int>(json['stream_id']),
      name: serializer.fromJson<String>(json['name']),
      baseName: serializer.fromJson<String>(json['base_name']),
      quality: serializer.fromJson<int>(json['quality']),
      categoryId: serializer.fromJson<String?>(json['category_id']),
      logo: serializer.fromJson<String?>(json['logo']),
      epgChannelId: serializer.fromJson<String?>(json['epg_channel_id']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'position': serializer.toJson<int>(position),
      'stream_id': serializer.toJson<int>(streamId),
      'name': serializer.toJson<String>(name),
      'base_name': serializer.toJson<String>(baseName),
      'quality': serializer.toJson<int>(quality),
      'category_id': serializer.toJson<String?>(categoryId),
      'logo': serializer.toJson<String?>(logo),
      'epg_channel_id': serializer.toJson<String?>(epgChannelId),
    };
  }

  ChannelRow copyWith({
    int? position,
    int? streamId,
    String? name,
    String? baseName,
    int? quality,
    Value<String?> categoryId = const Value.absent(),
    Value<String?> logo = const Value.absent(),
    Value<String?> epgChannelId = const Value.absent(),
  }) => ChannelRow(
    position: position ?? this.position,
    streamId: streamId ?? this.streamId,
    name: name ?? this.name,
    baseName: baseName ?? this.baseName,
    quality: quality ?? this.quality,
    categoryId: categoryId.present ? categoryId.value : this.categoryId,
    logo: logo.present ? logo.value : this.logo,
    epgChannelId: epgChannelId.present ? epgChannelId.value : this.epgChannelId,
  );
  ChannelRow copyWithCompanion(ChannelsCompanion data) {
    return ChannelRow(
      position: data.position.present ? data.position.value : this.position,
      streamId: data.streamId.present ? data.streamId.value : this.streamId,
      name: data.name.present ? data.name.value : this.name,
      baseName: data.baseName.present ? data.baseName.value : this.baseName,
      quality: data.quality.present ? data.quality.value : this.quality,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      logo: data.logo.present ? data.logo.value : this.logo,
      epgChannelId: data.epgChannelId.present
          ? data.epgChannelId.value
          : this.epgChannelId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChannelRow(')
          ..write('position: $position, ')
          ..write('streamId: $streamId, ')
          ..write('name: $name, ')
          ..write('baseName: $baseName, ')
          ..write('quality: $quality, ')
          ..write('categoryId: $categoryId, ')
          ..write('logo: $logo, ')
          ..write('epgChannelId: $epgChannelId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    position,
    streamId,
    name,
    baseName,
    quality,
    categoryId,
    logo,
    epgChannelId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChannelRow &&
          other.position == this.position &&
          other.streamId == this.streamId &&
          other.name == this.name &&
          other.baseName == this.baseName &&
          other.quality == this.quality &&
          other.categoryId == this.categoryId &&
          other.logo == this.logo &&
          other.epgChannelId == this.epgChannelId);
}

class ChannelsCompanion extends UpdateCompanion<ChannelRow> {
  final Value<int> position;
  final Value<int> streamId;
  final Value<String> name;
  final Value<String> baseName;
  final Value<int> quality;
  final Value<String?> categoryId;
  final Value<String?> logo;
  final Value<String?> epgChannelId;
  const ChannelsCompanion({
    this.position = const Value.absent(),
    this.streamId = const Value.absent(),
    this.name = const Value.absent(),
    this.baseName = const Value.absent(),
    this.quality = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.logo = const Value.absent(),
    this.epgChannelId = const Value.absent(),
  });
  ChannelsCompanion.insert({
    this.position = const Value.absent(),
    required int streamId,
    required String name,
    required String baseName,
    required int quality,
    this.categoryId = const Value.absent(),
    this.logo = const Value.absent(),
    this.epgChannelId = const Value.absent(),
  }) : streamId = Value(streamId),
       name = Value(name),
       baseName = Value(baseName),
       quality = Value(quality);
  static Insertable<ChannelRow> custom({
    Expression<int>? position,
    Expression<int>? streamId,
    Expression<String>? name,
    Expression<String>? baseName,
    Expression<int>? quality,
    Expression<String>? categoryId,
    Expression<String>? logo,
    Expression<String>? epgChannelId,
  }) {
    return RawValuesInsertable({
      if (position != null) 'position': position,
      if (streamId != null) 'stream_id': streamId,
      if (name != null) 'name': name,
      if (baseName != null) 'base_name': baseName,
      if (quality != null) 'quality': quality,
      if (categoryId != null) 'category_id': categoryId,
      if (logo != null) 'logo': logo,
      if (epgChannelId != null) 'epg_channel_id': epgChannelId,
    });
  }

  ChannelsCompanion copyWith({
    Value<int>? position,
    Value<int>? streamId,
    Value<String>? name,
    Value<String>? baseName,
    Value<int>? quality,
    Value<String?>? categoryId,
    Value<String?>? logo,
    Value<String?>? epgChannelId,
  }) {
    return ChannelsCompanion(
      position: position ?? this.position,
      streamId: streamId ?? this.streamId,
      name: name ?? this.name,
      baseName: baseName ?? this.baseName,
      quality: quality ?? this.quality,
      categoryId: categoryId ?? this.categoryId,
      logo: logo ?? this.logo,
      epgChannelId: epgChannelId ?? this.epgChannelId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (streamId.present) {
      map['stream_id'] = Variable<int>(streamId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (baseName.present) {
      map['base_name'] = Variable<String>(baseName.value);
    }
    if (quality.present) {
      map['quality'] = Variable<int>(quality.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (logo.present) {
      map['logo'] = Variable<String>(logo.value);
    }
    if (epgChannelId.present) {
      map['epg_channel_id'] = Variable<String>(epgChannelId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChannelsCompanion(')
          ..write('position: $position, ')
          ..write('streamId: $streamId, ')
          ..write('name: $name, ')
          ..write('baseName: $baseName, ')
          ..write('quality: $quality, ')
          ..write('categoryId: $categoryId, ')
          ..write('logo: $logo, ')
          ..write('epgChannelId: $epgChannelId')
          ..write(')'))
        .toString();
  }
}

class ChannelSearch extends Table
    with
        TableInfo<ChannelSearch, ChannelSearchRow>,
        VirtualTableInfo<ChannelSearch, ChannelSearchRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  ChannelSearch(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _wordsMeta = const VerificationMeta('words');
  late final GeneratedColumn<String> words = GeneratedColumn<String>(
    'words',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: '',
  );
  @override
  List<GeneratedColumn> get $columns => [words];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'channel_search';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChannelSearchRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('words')) {
      context.handle(
        _wordsMeta,
        words.isAcceptableOrUnknown(data['words']!, _wordsMeta),
      );
    } else if (isInserting) {
      context.missing(_wordsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => const {};
  @override
  ChannelSearchRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChannelSearchRow(
      words: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}words'],
      )!,
    );
  }

  @override
  ChannelSearch createAlias(String alias) {
    return ChannelSearch(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
  @override
  String get moduleAndArgs =>
      'fts5(words, tokenize = "unicode61 remove_diacritics 2", prefix = \'2 3\')';
}

class ChannelSearchRow extends DataClass
    implements Insertable<ChannelSearchRow> {
  final String words;
  const ChannelSearchRow({required this.words});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['words'] = Variable<String>(words);
    return map;
  }

  ChannelSearchCompanion toCompanion(bool nullToAbsent) {
    return ChannelSearchCompanion(words: Value(words));
  }

  factory ChannelSearchRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChannelSearchRow(words: serializer.fromJson<String>(json['words']));
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{'words': serializer.toJson<String>(words)};
  }

  ChannelSearchRow copyWith({String? words}) =>
      ChannelSearchRow(words: words ?? this.words);
  ChannelSearchRow copyWithCompanion(ChannelSearchCompanion data) {
    return ChannelSearchRow(
      words: data.words.present ? data.words.value : this.words,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChannelSearchRow(')
          ..write('words: $words')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => words.hashCode;
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChannelSearchRow && other.words == this.words);
}

class ChannelSearchCompanion extends UpdateCompanion<ChannelSearchRow> {
  final Value<String> words;
  final Value<int> rowid;
  const ChannelSearchCompanion({
    this.words = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChannelSearchCompanion.insert({
    required String words,
    this.rowid = const Value.absent(),
  }) : words = Value(words);
  static Insertable<ChannelSearchRow> custom({
    Expression<String>? words,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (words != null) 'words': words,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChannelSearchCompanion copyWith({Value<String>? words, Value<int>? rowid}) {
    return ChannelSearchCompanion(
      words: words ?? this.words,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (words.present) {
      map['words'] = Variable<String>(words.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChannelSearchCompanion(')
          ..write('words: $words, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class Refreshes extends Table with TableInfo<Refreshes, RefreshRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  Refreshes(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL PRIMARY KEY',
  );
  static const VerificationMeta _finishedAtMeta = const VerificationMeta(
    'finishedAt',
  );
  late final GeneratedColumn<int> finishedAt = GeneratedColumn<int>(
    'finished_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL',
  );
  @override
  List<GeneratedColumn> get $columns => [id, finishedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'refreshes';
  @override
  VerificationContext validateIntegrity(
    Insertable<RefreshRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('finished_at')) {
      context.handle(
        _finishedAtMeta,
        finishedAt.isAcceptableOrUnknown(data['finished_at']!, _finishedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_finishedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RefreshRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RefreshRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      finishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}finished_at'],
      )!,
    );
  }

  @override
  Refreshes createAlias(String alias) {
    return Refreshes(attachedDatabase, alias);
  }

  @override
  bool get dontWriteConstraints => true;
}

class RefreshRow extends DataClass implements Insertable<RefreshRow> {
  final int id;
  final int finishedAt;
  const RefreshRow({required this.id, required this.finishedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['finished_at'] = Variable<int>(finishedAt);
    return map;
  }

  RefreshesCompanion toCompanion(bool nullToAbsent) {
    return RefreshesCompanion(id: Value(id), finishedAt: Value(finishedAt));
  }

  factory RefreshRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RefreshRow(
      id: serializer.fromJson<int>(json['id']),
      finishedAt: serializer.fromJson<int>(json['finished_at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'finished_at': serializer.toJson<int>(finishedAt),
    };
  }

  RefreshRow copyWith({int? id, int? finishedAt}) =>
      RefreshRow(id: id ?? this.id, finishedAt: finishedAt ?? this.finishedAt);
  RefreshRow copyWithCompanion(RefreshesCompanion data) {
    return RefreshRow(
      id: data.id.present ? data.id.value : this.id,
      finishedAt: data.finishedAt.present
          ? data.finishedAt.value
          : this.finishedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RefreshRow(')
          ..write('id: $id, ')
          ..write('finishedAt: $finishedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, finishedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RefreshRow &&
          other.id == this.id &&
          other.finishedAt == this.finishedAt);
}

class RefreshesCompanion extends UpdateCompanion<RefreshRow> {
  final Value<int> id;
  final Value<int> finishedAt;
  const RefreshesCompanion({
    this.id = const Value.absent(),
    this.finishedAt = const Value.absent(),
  });
  RefreshesCompanion.insert({
    this.id = const Value.absent(),
    required int finishedAt,
  }) : finishedAt = Value(finishedAt);
  static Insertable<RefreshRow> custom({
    Expression<int>? id,
    Expression<int>? finishedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (finishedAt != null) 'finished_at': finishedAt,
    });
  }

  RefreshesCompanion copyWith({Value<int>? id, Value<int>? finishedAt}) {
    return RefreshesCompanion(
      id: id ?? this.id,
      finishedAt: finishedAt ?? this.finishedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<int>(finishedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RefreshesCompanion(')
          ..write('id: $id, ')
          ..write('finishedAt: $finishedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$CatalogDatabase extends GeneratedDatabase {
  _$CatalogDatabase(QueryExecutor e) : super(e);
  $CatalogDatabaseManager get managers => $CatalogDatabaseManager(this);
  late final Categories categories = Categories(this);
  late final Channels channels = Channels(this);
  late final Index channelsByCategory = Index(
    'channels_by_category',
    'CREATE INDEX channels_by_category ON channels (category_id, position)',
  );
  late final ChannelSearch channelSearch = ChannelSearch(this);
  late final Refreshes refreshes = Refreshes(this);
  Selectable<CategoryRow> usedCategories() {
    return customSelect(
      'SELECT * FROM categories WHERE EXISTS (SELECT 1 AS _c0 FROM channels WHERE category_id = categories.id) ORDER BY position',
      variables: [],
      readsFrom: {this.categories, this.channels},
    ).asyncMap(this.categories.mapFromRow);
  }

  Selectable<ChannelRow> channelsIn(String? category) {
    return customSelect(
      'SELECT * FROM channels WHERE category_id = ?1 ORDER BY position',
      variables: [Variable<String>(category)],
      readsFrom: {this.channels},
    ).asyncMap(this.channels.mapFromRow);
  }

  Selectable<SearchChannelsResult> searchChannels(
    String query,
    String base,
    int max,
  ) {
    return customSelect(
      'SELECT"channels"."position" AS "nested_0.position", "channels"."stream_id" AS "nested_0.stream_id", "channels"."name" AS "nested_0.name", "channels"."base_name" AS "nested_0.base_name", "channels"."quality" AS "nested_0.quality", "channels"."category_id" AS "nested_0.category_id", "channels"."logo" AS "nested_0.logo", "channels"."epg_channel_id" AS "nested_0.epg_channel_id", categories.name AS category_name FROM channel_search INNER JOIN channels ON channels.position = channel_search."rowid" LEFT JOIN categories ON categories.id = channels.category_id WHERE channel_search MATCH ?1 GROUP BY channels.position ORDER BY channels.base_name = ?2 DESC, substr(channels.base_name, 1, length(?2)) = ?2 DESC, channels.base_name, channels.quality DESC, channels.position LIMIT ?3',
      variables: [
        Variable<String>(query),
        Variable<String>(base),
        Variable<int>(max),
      ],
      readsFrom: {this.categories, this.channelSearch, this.channels},
    ).asyncMap(
      (QueryRow row) async => SearchChannelsResult(
        channels: await this.channels.mapFromRow(row, tablePrefix: 'nested_0'),
        categoryName: row.readNullable<String>('category_name'),
      ),
    );
  }

  Selectable<MatchingChannelsResult> matchingChannels(
    MatchingChannels$where where,
  ) {
    var $arrayStartIndex = 1;
    final generatedwhere = $write(
      where(this.channels, this.categories),
      hasMultipleTables: true,
      startIndex: $arrayStartIndex,
    );
    $arrayStartIndex += generatedwhere.amountOfVariables;
    return customSelect(
      'SELECT"channels"."position" AS "nested_0.position", "channels"."stream_id" AS "nested_0.stream_id", "channels"."name" AS "nested_0.name", "channels"."base_name" AS "nested_0.base_name", "channels"."quality" AS "nested_0.quality", "channels"."category_id" AS "nested_0.category_id", "channels"."logo" AS "nested_0.logo", "channels"."epg_channel_id" AS "nested_0.epg_channel_id", categories.name AS category_name FROM channels LEFT JOIN categories ON categories.id = channels.category_id WHERE ${generatedwhere.sql} GROUP BY channels.position ORDER BY channels.position',
      variables: [...generatedwhere.introducedVariables],
      readsFrom: {
        this.categories,
        this.channels,
        ...generatedwhere.watchedTables,
      },
    ).asyncMap(
      (QueryRow row) async => MatchingChannelsResult(
        channels: await this.channels.mapFromRow(row, tablePrefix: 'nested_0'),
        categoryName: row.readNullable<String>('category_name'),
      ),
    );
  }

  Selectable<String> categoryName(String id) {
    return customSelect(
      'SELECT name FROM categories WHERE id = ?1 LIMIT 1',
      variables: [Variable<String>(id)],
      readsFrom: {this.categories},
    ).map((QueryRow row) => row.read<String>('name'));
  }

  Selectable<int> lastRefresh() {
    return customSelect(
      'SELECT finished_at FROM refreshes WHERE id = 1',
      variables: [],
      readsFrom: {this.refreshes},
    ).map((QueryRow row) => row.read<int>('finished_at'));
  }

  Selectable<int> channelCount() {
    return customSelect(
      'SELECT COUNT(*) AS _c0 FROM channels',
      variables: [],
      readsFrom: {this.channels},
    ).map((QueryRow row) => row.read<int>('_c0'));
  }

  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    categories,
    channels,
    channelsByCategory,
    channelSearch,
    refreshes,
  ];
}

typedef $CategoriesCreateCompanionBuilder = CategoriesCompanion Function({
  Value<int> position,
  required String id,
  required String name,
});
typedef $CategoriesUpdateCompanionBuilder = CategoriesCompanion Function({
  Value<int> position,
  Value<String> id,
  Value<String> name,
});

class $CategoriesFilterComposer
    extends Composer<_$CatalogDatabase, Categories> {
  $CategoriesFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );
}

class $CategoriesOrderingComposer
    extends Composer<_$CatalogDatabase, Categories> {
  $CategoriesOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );
}

class $CategoriesAnnotationComposer
    extends Composer<_$CatalogDatabase, Categories> {
  $CategoriesAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);
}

class $CategoriesTableManager
    extends
        RootTableManager<
          _$CatalogDatabase,
          Categories,
          CategoryRow,
          $CategoriesFilterComposer,
          $CategoriesOrderingComposer,
          $CategoriesAnnotationComposer,
          $CategoriesCreateCompanionBuilder,
          $CategoriesUpdateCompanionBuilder,
          (
            CategoryRow,
            BaseReferences<_$CatalogDatabase, Categories, CategoryRow>,
          ),
          CategoryRow,
          PrefetchHooks Function()
        > {
  $CategoriesTableManager(_$CatalogDatabase db, Categories table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $CategoriesFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $CategoriesOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $CategoriesAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> position = const Value.absent(),
            Value<String> id = const Value.absent(),
            Value<String> name = const Value.absent(),
          }) => CategoriesCompanion(position: position, id: id, name: name),
          createCompanionCallback:
              ({
                Value<int> position = const Value.absent(),
                required String id,
                required String name,
              }) => CategoriesCompanion.insert(
                position: position,
                id: id,
                name: name,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<Categories, CategoryRow>(table),
                  BaseReferences<_$CatalogDatabase, Categories, CategoryRow>(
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

typedef $CategoriesProcessedTableManager =
    ProcessedTableManager<
      _$CatalogDatabase,
      Categories,
      CategoryRow,
      $CategoriesFilterComposer,
      $CategoriesOrderingComposer,
      $CategoriesAnnotationComposer,
      $CategoriesCreateCompanionBuilder,
      $CategoriesUpdateCompanionBuilder,
      (CategoryRow, BaseReferences<_$CatalogDatabase, Categories, CategoryRow>),
      CategoryRow,
      PrefetchHooks Function()
    >;
typedef $ChannelsCreateCompanionBuilder = ChannelsCompanion Function({
  Value<int> position,
  required int streamId,
  required String name,
  required String baseName,
  required int quality,
  Value<String?> categoryId,
  Value<String?> logo,
  Value<String?> epgChannelId,
});
typedef $ChannelsUpdateCompanionBuilder = ChannelsCompanion Function({
  Value<int> position,
  Value<int> streamId,
  Value<String> name,
  Value<String> baseName,
  Value<int> quality,
  Value<String?> categoryId,
  Value<String?> logo,
  Value<String?> epgChannelId,
});

class $ChannelsFilterComposer extends Composer<_$CatalogDatabase, Channels> {
  $ChannelsFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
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

  ColumnFilters<String> get baseName => $composableBuilder(
    column: $table.baseName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get quality => $composableBuilder(
    column: $table.quality,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get logo => $composableBuilder(
    column: $table.logo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get epgChannelId => $composableBuilder(
    column: $table.epgChannelId,
    builder: (column) => ColumnFilters(column),
  );
}

class $ChannelsOrderingComposer extends Composer<_$CatalogDatabase, Channels> {
  $ChannelsOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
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

  ColumnOrderings<String> get baseName => $composableBuilder(
    column: $table.baseName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get quality => $composableBuilder(
    column: $table.quality,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get logo => $composableBuilder(
    column: $table.logo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get epgChannelId => $composableBuilder(
    column: $table.epgChannelId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $ChannelsAnnotationComposer
    extends Composer<_$CatalogDatabase, Channels> {
  $ChannelsAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get streamId =>
      $composableBuilder(column: $table.streamId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get baseName =>
      $composableBuilder(column: $table.baseName, builder: (column) => column);

  GeneratedColumn<int> get quality =>
      $composableBuilder(column: $table.quality, builder: (column) => column);

  GeneratedColumn<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get logo =>
      $composableBuilder(column: $table.logo, builder: (column) => column);

  GeneratedColumn<String> get epgChannelId => $composableBuilder(
    column: $table.epgChannelId,
    builder: (column) => column,
  );
}

class $ChannelsTableManager
    extends
        RootTableManager<
          _$CatalogDatabase,
          Channels,
          ChannelRow,
          $ChannelsFilterComposer,
          $ChannelsOrderingComposer,
          $ChannelsAnnotationComposer,
          $ChannelsCreateCompanionBuilder,
          $ChannelsUpdateCompanionBuilder,
          (ChannelRow, BaseReferences<_$CatalogDatabase, Channels, ChannelRow>),
          ChannelRow,
          PrefetchHooks Function()
        > {
  $ChannelsTableManager(_$CatalogDatabase db, Channels table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $ChannelsFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $ChannelsOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $ChannelsAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> position = const Value.absent(),
                Value<int> streamId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> baseName = const Value.absent(),
                Value<int> quality = const Value.absent(),
                Value<String?> categoryId = const Value.absent(),
                Value<String?> logo = const Value.absent(),
                Value<String?> epgChannelId = const Value.absent(),
              }) => ChannelsCompanion(
                position: position,
                streamId: streamId,
                name: name,
                baseName: baseName,
                quality: quality,
                categoryId: categoryId,
                logo: logo,
                epgChannelId: epgChannelId,
              ),
          createCompanionCallback:
              ({
                Value<int> position = const Value.absent(),
                required int streamId,
                required String name,
                required String baseName,
                required int quality,
                Value<String?> categoryId = const Value.absent(),
                Value<String?> logo = const Value.absent(),
                Value<String?> epgChannelId = const Value.absent(),
              }) => ChannelsCompanion.insert(
                position: position,
                streamId: streamId,
                name: name,
                baseName: baseName,
                quality: quality,
                categoryId: categoryId,
                logo: logo,
                epgChannelId: epgChannelId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<Channels, ChannelRow>(table),
                  BaseReferences<_$CatalogDatabase, Channels, ChannelRow>(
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

typedef $ChannelsProcessedTableManager =
    ProcessedTableManager<
      _$CatalogDatabase,
      Channels,
      ChannelRow,
      $ChannelsFilterComposer,
      $ChannelsOrderingComposer,
      $ChannelsAnnotationComposer,
      $ChannelsCreateCompanionBuilder,
      $ChannelsUpdateCompanionBuilder,
      (ChannelRow, BaseReferences<_$CatalogDatabase, Channels, ChannelRow>),
      ChannelRow,
      PrefetchHooks Function()
    >;
typedef $ChannelSearchCreateCompanionBuilder = ChannelSearchCompanion Function({
  required String words,
  Value<int> rowid,
});
typedef $ChannelSearchUpdateCompanionBuilder = ChannelSearchCompanion Function({
  Value<String> words,
  Value<int> rowid,
});

class $ChannelSearchFilterComposer
    extends Composer<_$CatalogDatabase, ChannelSearch> {
  $ChannelSearchFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get words => $composableBuilder(
    column: $table.words,
    builder: (column) => ColumnFilters(column),
  );
}

class $ChannelSearchOrderingComposer
    extends Composer<_$CatalogDatabase, ChannelSearch> {
  $ChannelSearchOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get words => $composableBuilder(
    column: $table.words,
    builder: (column) => ColumnOrderings(column),
  );
}

class $ChannelSearchAnnotationComposer
    extends Composer<_$CatalogDatabase, ChannelSearch> {
  $ChannelSearchAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get words =>
      $composableBuilder(column: $table.words, builder: (column) => column);
}

class $ChannelSearchTableManager
    extends
        RootTableManager<
          _$CatalogDatabase,
          ChannelSearch,
          ChannelSearchRow,
          $ChannelSearchFilterComposer,
          $ChannelSearchOrderingComposer,
          $ChannelSearchAnnotationComposer,
          $ChannelSearchCreateCompanionBuilder,
          $ChannelSearchUpdateCompanionBuilder,
          (
            ChannelSearchRow,
            BaseReferences<_$CatalogDatabase, ChannelSearch, ChannelSearchRow>,
          ),
          ChannelSearchRow,
          PrefetchHooks Function()
        > {
  $ChannelSearchTableManager(_$CatalogDatabase db, ChannelSearch table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $ChannelSearchFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $ChannelSearchOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $ChannelSearchAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> words = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => ChannelSearchCompanion(words: words, rowid: rowid),
          createCompanionCallback: ({
            required String words,
            Value<int> rowid = const Value.absent(),
          }) => ChannelSearchCompanion.insert(words: words, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<ChannelSearch, ChannelSearchRow>(table),
                  BaseReferences<
                    _$CatalogDatabase,
                    ChannelSearch,
                    ChannelSearchRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $ChannelSearchProcessedTableManager =
    ProcessedTableManager<
      _$CatalogDatabase,
      ChannelSearch,
      ChannelSearchRow,
      $ChannelSearchFilterComposer,
      $ChannelSearchOrderingComposer,
      $ChannelSearchAnnotationComposer,
      $ChannelSearchCreateCompanionBuilder,
      $ChannelSearchUpdateCompanionBuilder,
      (
        ChannelSearchRow,
        BaseReferences<_$CatalogDatabase, ChannelSearch, ChannelSearchRow>,
      ),
      ChannelSearchRow,
      PrefetchHooks Function()
    >;
typedef $RefreshesCreateCompanionBuilder = RefreshesCompanion Function({
  Value<int> id,
  required int finishedAt,
});
typedef $RefreshesUpdateCompanionBuilder = RefreshesCompanion Function({
  Value<int> id,
  Value<int> finishedAt,
});

class $RefreshesFilterComposer extends Composer<_$CatalogDatabase, Refreshes> {
  $RefreshesFilterComposer({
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

  ColumnFilters<int> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $RefreshesOrderingComposer
    extends Composer<_$CatalogDatabase, Refreshes> {
  $RefreshesOrderingComposer({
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

  ColumnOrderings<int> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $RefreshesAnnotationComposer
    extends Composer<_$CatalogDatabase, Refreshes> {
  $RefreshesAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => column,
  );
}

class $RefreshesTableManager
    extends
        RootTableManager<
          _$CatalogDatabase,
          Refreshes,
          RefreshRow,
          $RefreshesFilterComposer,
          $RefreshesOrderingComposer,
          $RefreshesAnnotationComposer,
          $RefreshesCreateCompanionBuilder,
          $RefreshesUpdateCompanionBuilder,
          (
            RefreshRow,
            BaseReferences<_$CatalogDatabase, Refreshes, RefreshRow>,
          ),
          RefreshRow,
          PrefetchHooks Function()
        > {
  $RefreshesTableManager(_$CatalogDatabase db, Refreshes table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $RefreshesFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $RefreshesOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $RefreshesAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> finishedAt = const Value.absent(),
          }) => RefreshesCompanion(id: id, finishedAt: finishedAt),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int finishedAt,
          }) => RefreshesCompanion.insert(id: id, finishedAt: finishedAt),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<Refreshes, RefreshRow>(table),
                  BaseReferences<_$CatalogDatabase, Refreshes, RefreshRow>(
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

typedef $RefreshesProcessedTableManager =
    ProcessedTableManager<
      _$CatalogDatabase,
      Refreshes,
      RefreshRow,
      $RefreshesFilterComposer,
      $RefreshesOrderingComposer,
      $RefreshesAnnotationComposer,
      $RefreshesCreateCompanionBuilder,
      $RefreshesUpdateCompanionBuilder,
      (RefreshRow, BaseReferences<_$CatalogDatabase, Refreshes, RefreshRow>),
      RefreshRow,
      PrefetchHooks Function()
    >;

class $CatalogDatabaseManager {
  final _$CatalogDatabase _db;
  $CatalogDatabaseManager(this._db);
  $CategoriesTableManager get categories =>
      $CategoriesTableManager(_db, _db.categories);
  $ChannelsTableManager get channels =>
      $ChannelsTableManager(_db, _db.channels);
  $ChannelSearchTableManager get channelSearch =>
      $ChannelSearchTableManager(_db, _db.channelSearch);
  $RefreshesTableManager get refreshes =>
      $RefreshesTableManager(_db, _db.refreshes);
}

class SearchChannelsResult {
  final ChannelRow channels;
  final String? categoryName;
  SearchChannelsResult({required this.channels, this.categoryName});
}

class MatchingChannelsResult {
  final ChannelRow channels;
  final String? categoryName;
  MatchingChannelsResult({required this.channels, this.categoryName});
}

typedef MatchingChannels$where = Expression<bool> Function(
  Channels channels,
  Categories categories,
);
