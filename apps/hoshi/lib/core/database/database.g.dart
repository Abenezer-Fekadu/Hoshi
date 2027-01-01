// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $RepositoriesTable extends Repositories
    with TableInfo<$RepositoriesTable, Repository> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RepositoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [url, name];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'repositories';
  @override
  VerificationContext validateIntegrity(
    Insertable<Repository> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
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
  Set<GeneratedColumn> get $primaryKey => {url};
  @override
  Repository map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Repository(
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
    );
  }

  @override
  $RepositoriesTable createAlias(String alias) {
    return $RepositoriesTable(attachedDatabase, alias);
  }
}

class Repository extends DataClass implements Insertable<Repository> {
  final String url;
  final String name;
  const Repository({required this.url, required this.name});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['url'] = Variable<String>(url);
    map['name'] = Variable<String>(name);
    return map;
  }

  RepositoriesCompanion toCompanion(bool nullToAbsent) {
    return RepositoriesCompanion(url: Value(url), name: Value(name));
  }

  factory Repository.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Repository(
      url: serializer.fromJson<String>(json['url']),
      name: serializer.fromJson<String>(json['name']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'url': serializer.toJson<String>(url),
      'name': serializer.toJson<String>(name),
    };
  }

  Repository copyWith({String? url, String? name}) =>
      Repository(url: url ?? this.url, name: name ?? this.name);
  Repository copyWithCompanion(RepositoriesCompanion data) {
    return Repository(
      url: data.url.present ? data.url.value : this.url,
      name: data.name.present ? data.name.value : this.name,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Repository(')
          ..write('url: $url, ')
          ..write('name: $name')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(url, name);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Repository && other.url == this.url && other.name == this.name);
}

class RepositoriesCompanion extends UpdateCompanion<Repository> {
  final Value<String> url;
  final Value<String> name;
  final Value<int> rowid;
  const RepositoriesCompanion({
    this.url = const Value.absent(),
    this.name = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RepositoriesCompanion.insert({
    required String url,
    required String name,
    this.rowid = const Value.absent(),
  }) : url = Value(url),
       name = Value(name);
  static Insertable<Repository> custom({
    Expression<String>? url,
    Expression<String>? name,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (url != null) 'url': url,
      if (name != null) 'name': name,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RepositoriesCompanion copyWith({
    Value<String>? url,
    Value<String>? name,
    Value<int>? rowid,
  }) {
    return RepositoriesCompanion(
      url: url ?? this.url,
      name: name ?? this.name,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RepositoriesCompanion(')
          ..write('url: $url, ')
          ..write('name: $name, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExtensionsTable extends Extensions
    with TableInfo<$ExtensionsTable, Extension> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExtensionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _manifestMeta = const VerificationMeta(
    'manifest',
  );
  @override
  late final GeneratedColumn<String> manifest = GeneratedColumn<String>(
    'manifest',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scriptMeta = const VerificationMeta('script');
  @override
  late final GeneratedColumn<String> script = GeneratedColumn<String>(
    'script',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repositoryUrlMeta = const VerificationMeta(
    'repositoryUrl',
  );
  @override
  late final GeneratedColumn<String> repositoryUrl = GeneratedColumn<String>(
    'repository_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _settingsMeta = const VerificationMeta(
    'settings',
  );
  @override
  late final GeneratedColumn<String> settings = GeneratedColumn<String>(
    'settings',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    manifest,
    script,
    repositoryUrl,
    settings,
    enabled,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'extensions';
  @override
  VerificationContext validateIntegrity(
    Insertable<Extension> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('manifest')) {
      context.handle(
        _manifestMeta,
        manifest.isAcceptableOrUnknown(data['manifest']!, _manifestMeta),
      );
    } else if (isInserting) {
      context.missing(_manifestMeta);
    }
    if (data.containsKey('script')) {
      context.handle(
        _scriptMeta,
        script.isAcceptableOrUnknown(data['script']!, _scriptMeta),
      );
    } else if (isInserting) {
      context.missing(_scriptMeta);
    }
    if (data.containsKey('repository_url')) {
      context.handle(
        _repositoryUrlMeta,
        repositoryUrl.isAcceptableOrUnknown(
          data['repository_url']!,
          _repositoryUrlMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_repositoryUrlMeta);
    }
    if (data.containsKey('settings')) {
      context.handle(
        _settingsMeta,
        settings.isAcceptableOrUnknown(data['settings']!, _settingsMeta),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Extension map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Extension(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      manifest: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}manifest'],
      )!,
      script: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}script'],
      )!,
      repositoryUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}repository_url'],
      )!,
      settings: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}settings'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
    );
  }

  @override
  $ExtensionsTable createAlias(String alias) {
    return $ExtensionsTable(attachedDatabase, alias);
  }
}

class Extension extends DataClass implements Insertable<Extension> {
  final String id;
  final String manifest;
  final String script;
  final String repositoryUrl;

  /// JSON object of setting key to value. Only values the person changed.
  final String settings;
  final bool enabled;
  const Extension({
    required this.id,
    required this.manifest,
    required this.script,
    required this.repositoryUrl,
    required this.settings,
    required this.enabled,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['manifest'] = Variable<String>(manifest);
    map['script'] = Variable<String>(script);
    map['repository_url'] = Variable<String>(repositoryUrl);
    map['settings'] = Variable<String>(settings);
    map['enabled'] = Variable<bool>(enabled);
    return map;
  }

  ExtensionsCompanion toCompanion(bool nullToAbsent) {
    return ExtensionsCompanion(
      id: Value(id),
      manifest: Value(manifest),
      script: Value(script),
      repositoryUrl: Value(repositoryUrl),
      settings: Value(settings),
      enabled: Value(enabled),
    );
  }

  factory Extension.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Extension(
      id: serializer.fromJson<String>(json['id']),
      manifest: serializer.fromJson<String>(json['manifest']),
      script: serializer.fromJson<String>(json['script']),
      repositoryUrl: serializer.fromJson<String>(json['repositoryUrl']),
      settings: serializer.fromJson<String>(json['settings']),
      enabled: serializer.fromJson<bool>(json['enabled']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'manifest': serializer.toJson<String>(manifest),
      'script': serializer.toJson<String>(script),
      'repositoryUrl': serializer.toJson<String>(repositoryUrl),
      'settings': serializer.toJson<String>(settings),
      'enabled': serializer.toJson<bool>(enabled),
    };
  }

  Extension copyWith({
    String? id,
    String? manifest,
    String? script,
    String? repositoryUrl,
    String? settings,
    bool? enabled,
  }) => Extension(
    id: id ?? this.id,
    manifest: manifest ?? this.manifest,
    script: script ?? this.script,
    repositoryUrl: repositoryUrl ?? this.repositoryUrl,
    settings: settings ?? this.settings,
    enabled: enabled ?? this.enabled,
  );
  Extension copyWithCompanion(ExtensionsCompanion data) {
    return Extension(
      id: data.id.present ? data.id.value : this.id,
      manifest: data.manifest.present ? data.manifest.value : this.manifest,
      script: data.script.present ? data.script.value : this.script,
      repositoryUrl: data.repositoryUrl.present
          ? data.repositoryUrl.value
          : this.repositoryUrl,
      settings: data.settings.present ? data.settings.value : this.settings,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Extension(')
          ..write('id: $id, ')
          ..write('manifest: $manifest, ')
          ..write('script: $script, ')
          ..write('repositoryUrl: $repositoryUrl, ')
          ..write('settings: $settings, ')
          ..write('enabled: $enabled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, manifest, script, repositoryUrl, settings, enabled);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Extension &&
          other.id == this.id &&
          other.manifest == this.manifest &&
          other.script == this.script &&
          other.repositoryUrl == this.repositoryUrl &&
          other.settings == this.settings &&
          other.enabled == this.enabled);
}

class ExtensionsCompanion extends UpdateCompanion<Extension> {
  final Value<String> id;
  final Value<String> manifest;
  final Value<String> script;
  final Value<String> repositoryUrl;
  final Value<String> settings;
  final Value<bool> enabled;
  final Value<int> rowid;
  const ExtensionsCompanion({
    this.id = const Value.absent(),
    this.manifest = const Value.absent(),
    this.script = const Value.absent(),
    this.repositoryUrl = const Value.absent(),
    this.settings = const Value.absent(),
    this.enabled = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExtensionsCompanion.insert({
    required String id,
    required String manifest,
    required String script,
    required String repositoryUrl,
    this.settings = const Value.absent(),
    this.enabled = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       manifest = Value(manifest),
       script = Value(script),
       repositoryUrl = Value(repositoryUrl);
  static Insertable<Extension> custom({
    Expression<String>? id,
    Expression<String>? manifest,
    Expression<String>? script,
    Expression<String>? repositoryUrl,
    Expression<String>? settings,
    Expression<bool>? enabled,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (manifest != null) 'manifest': manifest,
      if (script != null) 'script': script,
      if (repositoryUrl != null) 'repository_url': repositoryUrl,
      if (settings != null) 'settings': settings,
      if (enabled != null) 'enabled': enabled,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExtensionsCompanion copyWith({
    Value<String>? id,
    Value<String>? manifest,
    Value<String>? script,
    Value<String>? repositoryUrl,
    Value<String>? settings,
    Value<bool>? enabled,
    Value<int>? rowid,
  }) {
    return ExtensionsCompanion(
      id: id ?? this.id,
      manifest: manifest ?? this.manifest,
      script: script ?? this.script,
      repositoryUrl: repositoryUrl ?? this.repositoryUrl,
      settings: settings ?? this.settings,
      enabled: enabled ?? this.enabled,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (manifest.present) {
      map['manifest'] = Variable<String>(manifest.value);
    }
    if (script.present) {
      map['script'] = Variable<String>(script.value);
    }
    if (repositoryUrl.present) {
      map['repository_url'] = Variable<String>(repositoryUrl.value);
    }
    if (settings.present) {
      map['settings'] = Variable<String>(settings.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExtensionsCompanion(')
          ..write('id: $id, ')
          ..write('manifest: $manifest, ')
          ..write('script: $script, ')
          ..write('repositoryUrl: $repositoryUrl, ')
          ..write('settings: $settings, ')
          ..write('enabled: $enabled, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TitlesTable extends Titles with TableInfo<$TitlesTable, SavedTitle> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TitlesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta(
    'entryId',
  );
  @override
  late final GeneratedColumn<String> entryId = GeneratedColumn<String>(
    'entry_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<MediaType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<MediaType>($TitlesTable.$convertertype);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverHeadersMeta = const VerificationMeta(
    'coverHeaders',
  );
  @override
  late final GeneratedColumn<String> coverHeaders = GeneratedColumn<String>(
    'cover_headers',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _savedAtMeta = const VerificationMeta(
    'savedAt',
  );
  @override
  late final GeneratedColumn<DateTime> savedAt = GeneratedColumn<DateTime>(
    'saved_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceId,
    entryId,
    type,
    name,
    coverUrl,
    coverHeaders,
    savedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'titles';
  @override
  VerificationContext validateIntegrity(
    Insertable<SavedTitle> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('entry_id')) {
      context.handle(
        _entryIdMeta,
        entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entryIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('cover_url')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('cover_headers')) {
      context.handle(
        _coverHeadersMeta,
        coverHeaders.isAcceptableOrUnknown(
          data['cover_headers']!,
          _coverHeadersMeta,
        ),
      );
    }
    if (data.containsKey('saved_at')) {
      context.handle(
        _savedAtMeta,
        savedAt.isAcceptableOrUnknown(data['saved_at']!, _savedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId, entryId};
  @override
  SavedTitle map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SavedTitle(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_id'],
      )!,
      type: $TitlesTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_url'],
      ),
      coverHeaders: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_headers'],
      )!,
      savedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}saved_at'],
      ),
    );
  }

  @override
  $TitlesTable createAlias(String alias) {
    return $TitlesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<MediaType, String, String> $convertertype =
      const EnumNameConverter<MediaType>(MediaType.values);
}

class SavedTitle extends DataClass implements Insertable<SavedTitle> {
  final String sourceId;
  final String entryId;
  final MediaType type;
  final String name;
  final String? coverUrl;

  /// JSON object of the headers the cover needs.
  final String coverHeaders;

  /// Null when the title is not in the library.
  final DateTime? savedAt;
  const SavedTitle({
    required this.sourceId,
    required this.entryId,
    required this.type,
    required this.name,
    this.coverUrl,
    required this.coverHeaders,
    this.savedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['entry_id'] = Variable<String>(entryId);
    {
      map['type'] = Variable<String>($TitlesTable.$convertertype.toSql(type));
    }
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    map['cover_headers'] = Variable<String>(coverHeaders);
    if (!nullToAbsent || savedAt != null) {
      map['saved_at'] = Variable<DateTime>(savedAt);
    }
    return map;
  }

  TitlesCompanion toCompanion(bool nullToAbsent) {
    return TitlesCompanion(
      sourceId: Value(sourceId),
      entryId: Value(entryId),
      type: Value(type),
      name: Value(name),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      coverHeaders: Value(coverHeaders),
      savedAt: savedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(savedAt),
    );
  }

  factory SavedTitle.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SavedTitle(
      sourceId: serializer.fromJson<String>(json['sourceId']),
      entryId: serializer.fromJson<String>(json['entryId']),
      type: $TitlesTable.$convertertype.fromJson(
        serializer.fromJson<String>(json['type']),
      ),
      name: serializer.fromJson<String>(json['name']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      coverHeaders: serializer.fromJson<String>(json['coverHeaders']),
      savedAt: serializer.fromJson<DateTime?>(json['savedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceId': serializer.toJson<String>(sourceId),
      'entryId': serializer.toJson<String>(entryId),
      'type': serializer.toJson<String>(
        $TitlesTable.$convertertype.toJson(type),
      ),
      'name': serializer.toJson<String>(name),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'coverHeaders': serializer.toJson<String>(coverHeaders),
      'savedAt': serializer.toJson<DateTime?>(savedAt),
    };
  }

  SavedTitle copyWith({
    String? sourceId,
    String? entryId,
    MediaType? type,
    String? name,
    Value<String?> coverUrl = const Value.absent(),
    String? coverHeaders,
    Value<DateTime?> savedAt = const Value.absent(),
  }) => SavedTitle(
    sourceId: sourceId ?? this.sourceId,
    entryId: entryId ?? this.entryId,
    type: type ?? this.type,
    name: name ?? this.name,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    coverHeaders: coverHeaders ?? this.coverHeaders,
    savedAt: savedAt.present ? savedAt.value : this.savedAt,
  );
  SavedTitle copyWithCompanion(TitlesCompanion data) {
    return SavedTitle(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
      type: data.type.present ? data.type.value : this.type,
      name: data.name.present ? data.name.value : this.name,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      coverHeaders: data.coverHeaders.present
          ? data.coverHeaders.value
          : this.coverHeaders,
      savedAt: data.savedAt.present ? data.savedAt.value : this.savedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SavedTitle(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('type: $type, ')
          ..write('name: $name, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('coverHeaders: $coverHeaders, ')
          ..write('savedAt: $savedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sourceId,
    entryId,
    type,
    name,
    coverUrl,
    coverHeaders,
    savedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SavedTitle &&
          other.sourceId == this.sourceId &&
          other.entryId == this.entryId &&
          other.type == this.type &&
          other.name == this.name &&
          other.coverUrl == this.coverUrl &&
          other.coverHeaders == this.coverHeaders &&
          other.savedAt == this.savedAt);
}

class TitlesCompanion extends UpdateCompanion<SavedTitle> {
  final Value<String> sourceId;
  final Value<String> entryId;
  final Value<MediaType> type;
  final Value<String> name;
  final Value<String?> coverUrl;
  final Value<String> coverHeaders;
  final Value<DateTime?> savedAt;
  final Value<int> rowid;
  const TitlesCompanion({
    this.sourceId = const Value.absent(),
    this.entryId = const Value.absent(),
    this.type = const Value.absent(),
    this.name = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.coverHeaders = const Value.absent(),
    this.savedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TitlesCompanion.insert({
    required String sourceId,
    required String entryId,
    required MediaType type,
    required String name,
    this.coverUrl = const Value.absent(),
    this.coverHeaders = const Value.absent(),
    this.savedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       entryId = Value(entryId),
       type = Value(type),
       name = Value(name);
  static Insertable<SavedTitle> custom({
    Expression<String>? sourceId,
    Expression<String>? entryId,
    Expression<String>? type,
    Expression<String>? name,
    Expression<String>? coverUrl,
    Expression<String>? coverHeaders,
    Expression<DateTime>? savedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (entryId != null) 'entry_id': entryId,
      if (type != null) 'type': type,
      if (name != null) 'name': name,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (coverHeaders != null) 'cover_headers': coverHeaders,
      if (savedAt != null) 'saved_at': savedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TitlesCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? entryId,
    Value<MediaType>? type,
    Value<String>? name,
    Value<String?>? coverUrl,
    Value<String>? coverHeaders,
    Value<DateTime?>? savedAt,
    Value<int>? rowid,
  }) {
    return TitlesCompanion(
      sourceId: sourceId ?? this.sourceId,
      entryId: entryId ?? this.entryId,
      type: type ?? this.type,
      name: name ?? this.name,
      coverUrl: coverUrl ?? this.coverUrl,
      coverHeaders: coverHeaders ?? this.coverHeaders,
      savedAt: savedAt ?? this.savedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<String>(entryId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $TitlesTable.$convertertype.toSql(type.value),
      );
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (coverHeaders.present) {
      map['cover_headers'] = Variable<String>(coverHeaders.value);
    }
    if (savedAt.present) {
      map['saved_at'] = Variable<DateTime>(savedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TitlesCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('type: $type, ')
          ..write('name: $name, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('coverHeaders: $coverHeaders, ')
          ..write('savedAt: $savedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProgressTable extends Progress
    with TableInfo<$ProgressTable, UnitProgress> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProgressTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta(
    'entryId',
  );
  @override
  late final GeneratedColumn<String> entryId = GeneratedColumn<String>(
    'entry_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitIdMeta = const VerificationMeta('unitId');
  @override
  late final GeneratedColumn<String> unitId = GeneratedColumn<String>(
    'unit_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitTitleMeta = const VerificationMeta(
    'unitTitle',
  );
  @override
  late final GeneratedColumn<String> unitTitle = GeneratedColumn<String>(
    'unit_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalMeta = const VerificationMeta('total');
  @override
  late final GeneratedColumn<int> total = GeneratedColumn<int>(
    'total',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _completedMeta = const VerificationMeta(
    'completed',
  );
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
    'completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("completed" IN (0, 1))',
    ),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceId,
    entryId,
    unitId,
    unitTitle,
    position,
    total,
    completed,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'progress';
  @override
  VerificationContext validateIntegrity(
    Insertable<UnitProgress> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('entry_id')) {
      context.handle(
        _entryIdMeta,
        entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entryIdMeta);
    }
    if (data.containsKey('unit_id')) {
      context.handle(
        _unitIdMeta,
        unitId.isAcceptableOrUnknown(data['unit_id']!, _unitIdMeta),
      );
    } else if (isInserting) {
      context.missing(_unitIdMeta);
    }
    if (data.containsKey('unit_title')) {
      context.handle(
        _unitTitleMeta,
        unitTitle.isAcceptableOrUnknown(data['unit_title']!, _unitTitleMeta),
      );
    } else if (isInserting) {
      context.missing(_unitTitleMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('total')) {
      context.handle(
        _totalMeta,
        total.isAcceptableOrUnknown(data['total']!, _totalMeta),
      );
    } else if (isInserting) {
      context.missing(_totalMeta);
    }
    if (data.containsKey('completed')) {
      context.handle(
        _completedMeta,
        completed.isAcceptableOrUnknown(data['completed']!, _completedMeta),
      );
    } else if (isInserting) {
      context.missing(_completedMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId, entryId, unitId};
  @override
  UnitProgress map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UnitProgress(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_id'],
      )!,
      unitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit_id'],
      )!,
      unitTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit_title'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      total: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total'],
      )!,
      completed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}completed'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ProgressTable createAlias(String alias) {
    return $ProgressTable(attachedDatabase, alias);
  }
}

class UnitProgress extends DataClass implements Insertable<UnitProgress> {
  final String sourceId;
  final String entryId;
  final String unitId;
  final String unitTitle;

  /// Seconds for an episode, pages for a chapter.
  final int position;
  final int total;
  final bool completed;
  final DateTime updatedAt;
  const UnitProgress({
    required this.sourceId,
    required this.entryId,
    required this.unitId,
    required this.unitTitle,
    required this.position,
    required this.total,
    required this.completed,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['entry_id'] = Variable<String>(entryId);
    map['unit_id'] = Variable<String>(unitId);
    map['unit_title'] = Variable<String>(unitTitle);
    map['position'] = Variable<int>(position);
    map['total'] = Variable<int>(total);
    map['completed'] = Variable<bool>(completed);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ProgressCompanion toCompanion(bool nullToAbsent) {
    return ProgressCompanion(
      sourceId: Value(sourceId),
      entryId: Value(entryId),
      unitId: Value(unitId),
      unitTitle: Value(unitTitle),
      position: Value(position),
      total: Value(total),
      completed: Value(completed),
      updatedAt: Value(updatedAt),
    );
  }

  factory UnitProgress.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UnitProgress(
      sourceId: serializer.fromJson<String>(json['sourceId']),
      entryId: serializer.fromJson<String>(json['entryId']),
      unitId: serializer.fromJson<String>(json['unitId']),
      unitTitle: serializer.fromJson<String>(json['unitTitle']),
      position: serializer.fromJson<int>(json['position']),
      total: serializer.fromJson<int>(json['total']),
      completed: serializer.fromJson<bool>(json['completed']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceId': serializer.toJson<String>(sourceId),
      'entryId': serializer.toJson<String>(entryId),
      'unitId': serializer.toJson<String>(unitId),
      'unitTitle': serializer.toJson<String>(unitTitle),
      'position': serializer.toJson<int>(position),
      'total': serializer.toJson<int>(total),
      'completed': serializer.toJson<bool>(completed),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  UnitProgress copyWith({
    String? sourceId,
    String? entryId,
    String? unitId,
    String? unitTitle,
    int? position,
    int? total,
    bool? completed,
    DateTime? updatedAt,
  }) => UnitProgress(
    sourceId: sourceId ?? this.sourceId,
    entryId: entryId ?? this.entryId,
    unitId: unitId ?? this.unitId,
    unitTitle: unitTitle ?? this.unitTitle,
    position: position ?? this.position,
    total: total ?? this.total,
    completed: completed ?? this.completed,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  UnitProgress copyWithCompanion(ProgressCompanion data) {
    return UnitProgress(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
      unitId: data.unitId.present ? data.unitId.value : this.unitId,
      unitTitle: data.unitTitle.present ? data.unitTitle.value : this.unitTitle,
      position: data.position.present ? data.position.value : this.position,
      total: data.total.present ? data.total.value : this.total,
      completed: data.completed.present ? data.completed.value : this.completed,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UnitProgress(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('unitId: $unitId, ')
          ..write('unitTitle: $unitTitle, ')
          ..write('position: $position, ')
          ..write('total: $total, ')
          ..write('completed: $completed, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sourceId,
    entryId,
    unitId,
    unitTitle,
    position,
    total,
    completed,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UnitProgress &&
          other.sourceId == this.sourceId &&
          other.entryId == this.entryId &&
          other.unitId == this.unitId &&
          other.unitTitle == this.unitTitle &&
          other.position == this.position &&
          other.total == this.total &&
          other.completed == this.completed &&
          other.updatedAt == this.updatedAt);
}

class ProgressCompanion extends UpdateCompanion<UnitProgress> {
  final Value<String> sourceId;
  final Value<String> entryId;
  final Value<String> unitId;
  final Value<String> unitTitle;
  final Value<int> position;
  final Value<int> total;
  final Value<bool> completed;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ProgressCompanion({
    this.sourceId = const Value.absent(),
    this.entryId = const Value.absent(),
    this.unitId = const Value.absent(),
    this.unitTitle = const Value.absent(),
    this.position = const Value.absent(),
    this.total = const Value.absent(),
    this.completed = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProgressCompanion.insert({
    required String sourceId,
    required String entryId,
    required String unitId,
    required String unitTitle,
    required int position,
    required int total,
    required bool completed,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       entryId = Value(entryId),
       unitId = Value(unitId),
       unitTitle = Value(unitTitle),
       position = Value(position),
       total = Value(total),
       completed = Value(completed),
       updatedAt = Value(updatedAt);
  static Insertable<UnitProgress> custom({
    Expression<String>? sourceId,
    Expression<String>? entryId,
    Expression<String>? unitId,
    Expression<String>? unitTitle,
    Expression<int>? position,
    Expression<int>? total,
    Expression<bool>? completed,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (entryId != null) 'entry_id': entryId,
      if (unitId != null) 'unit_id': unitId,
      if (unitTitle != null) 'unit_title': unitTitle,
      if (position != null) 'position': position,
      if (total != null) 'total': total,
      if (completed != null) 'completed': completed,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProgressCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? entryId,
    Value<String>? unitId,
    Value<String>? unitTitle,
    Value<int>? position,
    Value<int>? total,
    Value<bool>? completed,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return ProgressCompanion(
      sourceId: sourceId ?? this.sourceId,
      entryId: entryId ?? this.entryId,
      unitId: unitId ?? this.unitId,
      unitTitle: unitTitle ?? this.unitTitle,
      position: position ?? this.position,
      total: total ?? this.total,
      completed: completed ?? this.completed,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<String>(entryId.value);
    }
    if (unitId.present) {
      map['unit_id'] = Variable<String>(unitId.value);
    }
    if (unitTitle.present) {
      map['unit_title'] = Variable<String>(unitTitle.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (total.present) {
      map['total'] = Variable<int>(total.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProgressCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('unitId: $unitId, ')
          ..write('unitTitle: $unitTitle, ')
          ..write('position: $position, ')
          ..write('total: $total, ')
          ..write('completed: $completed, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LinksTable extends Links with TableInfo<$LinksTable, TitleLink> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LinksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta(
    'entryId',
  );
  @override
  late final GeneratedColumn<String> entryId = GeneratedColumn<String>(
    'entry_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<MediaType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<MediaType>($LinksTable.$convertertype);
  static const VerificationMeta _anilistIdMeta = const VerificationMeta(
    'anilistId',
  );
  @override
  late final GeneratedColumn<int> anilistId = GeneratedColumn<int>(
    'anilist_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _malIdMeta = const VerificationMeta('malId');
  @override
  late final GeneratedColumn<int> malId = GeneratedColumn<int>(
    'mal_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _chosenAtMeta = const VerificationMeta(
    'chosenAt',
  );
  @override
  late final GeneratedColumn<DateTime> chosenAt = GeneratedColumn<DateTime>(
    'chosen_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceId,
    entryId,
    type,
    anilistId,
    malId,
    chosenAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'links';
  @override
  VerificationContext validateIntegrity(
    Insertable<TitleLink> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('entry_id')) {
      context.handle(
        _entryIdMeta,
        entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entryIdMeta);
    }
    if (data.containsKey('anilist_id')) {
      context.handle(
        _anilistIdMeta,
        anilistId.isAcceptableOrUnknown(data['anilist_id']!, _anilistIdMeta),
      );
    } else if (isInserting) {
      context.missing(_anilistIdMeta);
    }
    if (data.containsKey('mal_id')) {
      context.handle(
        _malIdMeta,
        malId.isAcceptableOrUnknown(data['mal_id']!, _malIdMeta),
      );
    }
    if (data.containsKey('chosen_at')) {
      context.handle(
        _chosenAtMeta,
        chosenAt.isAcceptableOrUnknown(data['chosen_at']!, _chosenAtMeta),
      );
    } else if (isInserting) {
      context.missing(_chosenAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId, entryId};
  @override
  TitleLink map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TitleLink(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_id'],
      )!,
      type: $LinksTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      anilistId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}anilist_id'],
      )!,
      malId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}mal_id'],
      ),
      chosenAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}chosen_at'],
      )!,
    );
  }

  @override
  $LinksTable createAlias(String alias) {
    return $LinksTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<MediaType, String, String> $convertertype =
      const EnumNameConverter<MediaType>(MediaType.values);
}

class TitleLink extends DataClass implements Insertable<TitleLink> {
  final String sourceId;
  final String entryId;
  final MediaType type;
  final int anilistId;
  final int? malId;

  /// A title can be found at several sources. The one chosen last is used.
  final DateTime chosenAt;
  const TitleLink({
    required this.sourceId,
    required this.entryId,
    required this.type,
    required this.anilistId,
    this.malId,
    required this.chosenAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['entry_id'] = Variable<String>(entryId);
    {
      map['type'] = Variable<String>($LinksTable.$convertertype.toSql(type));
    }
    map['anilist_id'] = Variable<int>(anilistId);
    if (!nullToAbsent || malId != null) {
      map['mal_id'] = Variable<int>(malId);
    }
    map['chosen_at'] = Variable<DateTime>(chosenAt);
    return map;
  }

  LinksCompanion toCompanion(bool nullToAbsent) {
    return LinksCompanion(
      sourceId: Value(sourceId),
      entryId: Value(entryId),
      type: Value(type),
      anilistId: Value(anilistId),
      malId: malId == null && nullToAbsent
          ? const Value.absent()
          : Value(malId),
      chosenAt: Value(chosenAt),
    );
  }

  factory TitleLink.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TitleLink(
      sourceId: serializer.fromJson<String>(json['sourceId']),
      entryId: serializer.fromJson<String>(json['entryId']),
      type: $LinksTable.$convertertype.fromJson(
        serializer.fromJson<String>(json['type']),
      ),
      anilistId: serializer.fromJson<int>(json['anilistId']),
      malId: serializer.fromJson<int?>(json['malId']),
      chosenAt: serializer.fromJson<DateTime>(json['chosenAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceId': serializer.toJson<String>(sourceId),
      'entryId': serializer.toJson<String>(entryId),
      'type': serializer.toJson<String>(
        $LinksTable.$convertertype.toJson(type),
      ),
      'anilistId': serializer.toJson<int>(anilistId),
      'malId': serializer.toJson<int?>(malId),
      'chosenAt': serializer.toJson<DateTime>(chosenAt),
    };
  }

  TitleLink copyWith({
    String? sourceId,
    String? entryId,
    MediaType? type,
    int? anilistId,
    Value<int?> malId = const Value.absent(),
    DateTime? chosenAt,
  }) => TitleLink(
    sourceId: sourceId ?? this.sourceId,
    entryId: entryId ?? this.entryId,
    type: type ?? this.type,
    anilistId: anilistId ?? this.anilistId,
    malId: malId.present ? malId.value : this.malId,
    chosenAt: chosenAt ?? this.chosenAt,
  );
  TitleLink copyWithCompanion(LinksCompanion data) {
    return TitleLink(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
      type: data.type.present ? data.type.value : this.type,
      anilistId: data.anilistId.present ? data.anilistId.value : this.anilistId,
      malId: data.malId.present ? data.malId.value : this.malId,
      chosenAt: data.chosenAt.present ? data.chosenAt.value : this.chosenAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TitleLink(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('type: $type, ')
          ..write('anilistId: $anilistId, ')
          ..write('malId: $malId, ')
          ..write('chosenAt: $chosenAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(sourceId, entryId, type, anilistId, malId, chosenAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TitleLink &&
          other.sourceId == this.sourceId &&
          other.entryId == this.entryId &&
          other.type == this.type &&
          other.anilistId == this.anilistId &&
          other.malId == this.malId &&
          other.chosenAt == this.chosenAt);
}

class LinksCompanion extends UpdateCompanion<TitleLink> {
  final Value<String> sourceId;
  final Value<String> entryId;
  final Value<MediaType> type;
  final Value<int> anilistId;
  final Value<int?> malId;
  final Value<DateTime> chosenAt;
  final Value<int> rowid;
  const LinksCompanion({
    this.sourceId = const Value.absent(),
    this.entryId = const Value.absent(),
    this.type = const Value.absent(),
    this.anilistId = const Value.absent(),
    this.malId = const Value.absent(),
    this.chosenAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LinksCompanion.insert({
    required String sourceId,
    required String entryId,
    required MediaType type,
    required int anilistId,
    this.malId = const Value.absent(),
    required DateTime chosenAt,
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       entryId = Value(entryId),
       type = Value(type),
       anilistId = Value(anilistId),
       chosenAt = Value(chosenAt);
  static Insertable<TitleLink> custom({
    Expression<String>? sourceId,
    Expression<String>? entryId,
    Expression<String>? type,
    Expression<int>? anilistId,
    Expression<int>? malId,
    Expression<DateTime>? chosenAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (entryId != null) 'entry_id': entryId,
      if (type != null) 'type': type,
      if (anilistId != null) 'anilist_id': anilistId,
      if (malId != null) 'mal_id': malId,
      if (chosenAt != null) 'chosen_at': chosenAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LinksCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? entryId,
    Value<MediaType>? type,
    Value<int>? anilistId,
    Value<int?>? malId,
    Value<DateTime>? chosenAt,
    Value<int>? rowid,
  }) {
    return LinksCompanion(
      sourceId: sourceId ?? this.sourceId,
      entryId: entryId ?? this.entryId,
      type: type ?? this.type,
      anilistId: anilistId ?? this.anilistId,
      malId: malId ?? this.malId,
      chosenAt: chosenAt ?? this.chosenAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<String>(entryId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $LinksTable.$convertertype.toSql(type.value),
      );
    }
    if (anilistId.present) {
      map['anilist_id'] = Variable<int>(anilistId.value);
    }
    if (malId.present) {
      map['mal_id'] = Variable<int>(malId.value);
    }
    if (chosenAt.present) {
      map['chosen_at'] = Variable<DateTime>(chosenAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LinksCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('type: $type, ')
          ..write('anilistId: $anilistId, ')
          ..write('malId: $malId, ')
          ..write('chosenAt: $chosenAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PendingUpdatesTable extends PendingUpdates
    with TableInfo<$PendingUpdatesTable, PendingUpdate> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendingUpdatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackerIdMeta = const VerificationMeta(
    'trackerId',
  );
  @override
  late final GeneratedColumn<String> trackerId = GeneratedColumn<String>(
    'tracker_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<MediaType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<MediaType>($PendingUpdatesTable.$convertertype);
  static const VerificationMeta _mediaIdMeta = const VerificationMeta(
    'mediaId',
  );
  @override
  late final GeneratedColumn<int> mediaId = GeneratedColumn<int>(
    'media_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _progressMeta = const VerificationMeta(
    'progress',
  );
  @override
  late final GeneratedColumn<int> progress = GeneratedColumn<int>(
    'progress',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _backToMeta = const VerificationMeta('backTo');
  @override
  late final GeneratedColumn<int> backTo = GeneratedColumn<int>(
    'back_to',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _backFromMeta = const VerificationMeta(
    'backFrom',
  );
  @override
  late final GeneratedColumn<int> backFrom = GeneratedColumn<int>(
    'back_from',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    trackerId,
    type,
    mediaId,
    progress,
    backTo,
    backFrom,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_updates';
  @override
  VerificationContext validateIntegrity(
    Insertable<PendingUpdate> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('tracker_id')) {
      context.handle(
        _trackerIdMeta,
        trackerId.isAcceptableOrUnknown(data['tracker_id']!, _trackerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackerIdMeta);
    }
    if (data.containsKey('media_id')) {
      context.handle(
        _mediaIdMeta,
        mediaId.isAcceptableOrUnknown(data['media_id']!, _mediaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_mediaIdMeta);
    }
    if (data.containsKey('progress')) {
      context.handle(
        _progressMeta,
        progress.isAcceptableOrUnknown(data['progress']!, _progressMeta),
      );
    } else if (isInserting) {
      context.missing(_progressMeta);
    }
    if (data.containsKey('back_to')) {
      context.handle(
        _backToMeta,
        backTo.isAcceptableOrUnknown(data['back_to']!, _backToMeta),
      );
    }
    if (data.containsKey('back_from')) {
      context.handle(
        _backFromMeta,
        backFrom.isAcceptableOrUnknown(data['back_from']!, _backFromMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackerId, type, mediaId};
  @override
  PendingUpdate map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingUpdate(
      trackerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tracker_id'],
      )!,
      type: $PendingUpdatesTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      mediaId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}media_id'],
      )!,
      progress: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}progress'],
      )!,
      backTo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}back_to'],
      ),
      backFrom: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}back_from'],
      ),
    );
  }

  @override
  $PendingUpdatesTable createAlias(String alias) {
    return $PendingUpdatesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<MediaType, String, String> $convertertype =
      const EnumNameConverter<MediaType>(MediaType.values);
}

class PendingUpdate extends DataClass implements Insertable<PendingUpdate> {
  final String trackerId;

  /// Some trackers count anime and manga separately.
  final MediaType type;
  final int mediaId;

  /// How far to move the list forward. Below 0 for not at all.
  final int progress;

  /// How far to set it back before that, and how far it was then. Null when
  /// nothing was taken back.
  final int? backTo;
  final int? backFrom;
  const PendingUpdate({
    required this.trackerId,
    required this.type,
    required this.mediaId,
    required this.progress,
    this.backTo,
    this.backFrom,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['tracker_id'] = Variable<String>(trackerId);
    {
      map['type'] = Variable<String>(
        $PendingUpdatesTable.$convertertype.toSql(type),
      );
    }
    map['media_id'] = Variable<int>(mediaId);
    map['progress'] = Variable<int>(progress);
    if (!nullToAbsent || backTo != null) {
      map['back_to'] = Variable<int>(backTo);
    }
    if (!nullToAbsent || backFrom != null) {
      map['back_from'] = Variable<int>(backFrom);
    }
    return map;
  }

  PendingUpdatesCompanion toCompanion(bool nullToAbsent) {
    return PendingUpdatesCompanion(
      trackerId: Value(trackerId),
      type: Value(type),
      mediaId: Value(mediaId),
      progress: Value(progress),
      backTo: backTo == null && nullToAbsent
          ? const Value.absent()
          : Value(backTo),
      backFrom: backFrom == null && nullToAbsent
          ? const Value.absent()
          : Value(backFrom),
    );
  }

  factory PendingUpdate.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingUpdate(
      trackerId: serializer.fromJson<String>(json['trackerId']),
      type: $PendingUpdatesTable.$convertertype.fromJson(
        serializer.fromJson<String>(json['type']),
      ),
      mediaId: serializer.fromJson<int>(json['mediaId']),
      progress: serializer.fromJson<int>(json['progress']),
      backTo: serializer.fromJson<int?>(json['backTo']),
      backFrom: serializer.fromJson<int?>(json['backFrom']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackerId': serializer.toJson<String>(trackerId),
      'type': serializer.toJson<String>(
        $PendingUpdatesTable.$convertertype.toJson(type),
      ),
      'mediaId': serializer.toJson<int>(mediaId),
      'progress': serializer.toJson<int>(progress),
      'backTo': serializer.toJson<int?>(backTo),
      'backFrom': serializer.toJson<int?>(backFrom),
    };
  }

  PendingUpdate copyWith({
    String? trackerId,
    MediaType? type,
    int? mediaId,
    int? progress,
    Value<int?> backTo = const Value.absent(),
    Value<int?> backFrom = const Value.absent(),
  }) => PendingUpdate(
    trackerId: trackerId ?? this.trackerId,
    type: type ?? this.type,
    mediaId: mediaId ?? this.mediaId,
    progress: progress ?? this.progress,
    backTo: backTo.present ? backTo.value : this.backTo,
    backFrom: backFrom.present ? backFrom.value : this.backFrom,
  );
  PendingUpdate copyWithCompanion(PendingUpdatesCompanion data) {
    return PendingUpdate(
      trackerId: data.trackerId.present ? data.trackerId.value : this.trackerId,
      type: data.type.present ? data.type.value : this.type,
      mediaId: data.mediaId.present ? data.mediaId.value : this.mediaId,
      progress: data.progress.present ? data.progress.value : this.progress,
      backTo: data.backTo.present ? data.backTo.value : this.backTo,
      backFrom: data.backFrom.present ? data.backFrom.value : this.backFrom,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PendingUpdate(')
          ..write('trackerId: $trackerId, ')
          ..write('type: $type, ')
          ..write('mediaId: $mediaId, ')
          ..write('progress: $progress, ')
          ..write('backTo: $backTo, ')
          ..write('backFrom: $backFrom')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(trackerId, type, mediaId, progress, backTo, backFrom);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingUpdate &&
          other.trackerId == this.trackerId &&
          other.type == this.type &&
          other.mediaId == this.mediaId &&
          other.progress == this.progress &&
          other.backTo == this.backTo &&
          other.backFrom == this.backFrom);
}

class PendingUpdatesCompanion extends UpdateCompanion<PendingUpdate> {
  final Value<String> trackerId;
  final Value<MediaType> type;
  final Value<int> mediaId;
  final Value<int> progress;
  final Value<int?> backTo;
  final Value<int?> backFrom;
  final Value<int> rowid;
  const PendingUpdatesCompanion({
    this.trackerId = const Value.absent(),
    this.type = const Value.absent(),
    this.mediaId = const Value.absent(),
    this.progress = const Value.absent(),
    this.backTo = const Value.absent(),
    this.backFrom = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PendingUpdatesCompanion.insert({
    required String trackerId,
    required MediaType type,
    required int mediaId,
    required int progress,
    this.backTo = const Value.absent(),
    this.backFrom = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : trackerId = Value(trackerId),
       type = Value(type),
       mediaId = Value(mediaId),
       progress = Value(progress);
  static Insertable<PendingUpdate> custom({
    Expression<String>? trackerId,
    Expression<String>? type,
    Expression<int>? mediaId,
    Expression<int>? progress,
    Expression<int>? backTo,
    Expression<int>? backFrom,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackerId != null) 'tracker_id': trackerId,
      if (type != null) 'type': type,
      if (mediaId != null) 'media_id': mediaId,
      if (progress != null) 'progress': progress,
      if (backTo != null) 'back_to': backTo,
      if (backFrom != null) 'back_from': backFrom,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PendingUpdatesCompanion copyWith({
    Value<String>? trackerId,
    Value<MediaType>? type,
    Value<int>? mediaId,
    Value<int>? progress,
    Value<int?>? backTo,
    Value<int?>? backFrom,
    Value<int>? rowid,
  }) {
    return PendingUpdatesCompanion(
      trackerId: trackerId ?? this.trackerId,
      type: type ?? this.type,
      mediaId: mediaId ?? this.mediaId,
      progress: progress ?? this.progress,
      backTo: backTo ?? this.backTo,
      backFrom: backFrom ?? this.backFrom,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackerId.present) {
      map['tracker_id'] = Variable<String>(trackerId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $PendingUpdatesTable.$convertertype.toSql(type.value),
      );
    }
    if (mediaId.present) {
      map['media_id'] = Variable<int>(mediaId.value);
    }
    if (progress.present) {
      map['progress'] = Variable<int>(progress.value);
    }
    if (backTo.present) {
      map['back_to'] = Variable<int>(backTo.value);
    }
    if (backFrom.present) {
      map['back_from'] = Variable<int>(backFrom.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingUpdatesCompanion(')
          ..write('trackerId: $trackerId, ')
          ..write('type: $type, ')
          ..write('mediaId: $mediaId, ')
          ..write('progress: $progress, ')
          ..write('backTo: $backTo, ')
          ..write('backFrom: $backFrom, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoriesTable extends Categories
    with TableInfo<$CategoriesTable, Category> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, position];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<Category> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Category map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Category(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
    );
  }

  @override
  $CategoriesTable createAlias(String alias) {
    return $CategoriesTable(attachedDatabase, alias);
  }
}

class Category extends DataClass implements Insertable<Category> {
  final int id;
  final String name;
  final int position;
  const Category({
    required this.id,
    required this.name,
    required this.position,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['position'] = Variable<int>(position);
    return map;
  }

  CategoriesCompanion toCompanion(bool nullToAbsent) {
    return CategoriesCompanion(
      id: Value(id),
      name: Value(name),
      position: Value(position),
    );
  }

  factory Category.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Category(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'position': serializer.toJson<int>(position),
    };
  }

  Category copyWith({int? id, String? name, int? position}) => Category(
    id: id ?? this.id,
    name: name ?? this.name,
    position: position ?? this.position,
  );
  Category copyWithCompanion(CategoriesCompanion data) {
    return Category(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Category(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Category &&
          other.id == this.id &&
          other.name == this.name &&
          other.position == this.position);
}

class CategoriesCompanion extends UpdateCompanion<Category> {
  final Value<int> id;
  final Value<String> name;
  final Value<int> position;
  const CategoriesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.position = const Value.absent(),
  });
  CategoriesCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required int position,
  }) : name = Value(name),
       position = Value(position);
  static Insertable<Category> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? position,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (position != null) 'position': position,
    });
  }

  CategoriesCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int>? position,
  }) {
    return CategoriesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      position: position ?? this.position,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }
}

class $CategoryEntriesTable extends CategoryEntries
    with TableInfo<$CategoryEntriesTable, CategoryEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoryEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<int> categoryId = GeneratedColumn<int>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categories (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta(
    'entryId',
  );
  @override
  late final GeneratedColumn<String> entryId = GeneratedColumn<String>(
    'entry_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [categoryId, sourceId, entryId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'category_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoryEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('entry_id')) {
      context.handle(
        _entryIdMeta,
        entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entryIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {categoryId, sourceId, entryId};
  @override
  CategoryEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryEntry(
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}category_id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_id'],
      )!,
    );
  }

  @override
  $CategoryEntriesTable createAlias(String alias) {
    return $CategoryEntriesTable(attachedDatabase, alias);
  }
}

class CategoryEntry extends DataClass implements Insertable<CategoryEntry> {
  final int categoryId;
  final String sourceId;
  final String entryId;
  const CategoryEntry({
    required this.categoryId,
    required this.sourceId,
    required this.entryId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['category_id'] = Variable<int>(categoryId);
    map['source_id'] = Variable<String>(sourceId);
    map['entry_id'] = Variable<String>(entryId);
    return map;
  }

  CategoryEntriesCompanion toCompanion(bool nullToAbsent) {
    return CategoryEntriesCompanion(
      categoryId: Value(categoryId),
      sourceId: Value(sourceId),
      entryId: Value(entryId),
    );
  }

  factory CategoryEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryEntry(
      categoryId: serializer.fromJson<int>(json['categoryId']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      entryId: serializer.fromJson<String>(json['entryId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'categoryId': serializer.toJson<int>(categoryId),
      'sourceId': serializer.toJson<String>(sourceId),
      'entryId': serializer.toJson<String>(entryId),
    };
  }

  CategoryEntry copyWith({
    int? categoryId,
    String? sourceId,
    String? entryId,
  }) => CategoryEntry(
    categoryId: categoryId ?? this.categoryId,
    sourceId: sourceId ?? this.sourceId,
    entryId: entryId ?? this.entryId,
  );
  CategoryEntry copyWithCompanion(CategoryEntriesCompanion data) {
    return CategoryEntry(
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoryEntry(')
          ..write('categoryId: $categoryId, ')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(categoryId, sourceId, entryId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryEntry &&
          other.categoryId == this.categoryId &&
          other.sourceId == this.sourceId &&
          other.entryId == this.entryId);
}

class CategoryEntriesCompanion extends UpdateCompanion<CategoryEntry> {
  final Value<int> categoryId;
  final Value<String> sourceId;
  final Value<String> entryId;
  final Value<int> rowid;
  const CategoryEntriesCompanion({
    this.categoryId = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.entryId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoryEntriesCompanion.insert({
    required int categoryId,
    required String sourceId,
    required String entryId,
    this.rowid = const Value.absent(),
  }) : categoryId = Value(categoryId),
       sourceId = Value(sourceId),
       entryId = Value(entryId);
  static Insertable<CategoryEntry> custom({
    Expression<int>? categoryId,
    Expression<String>? sourceId,
    Expression<String>? entryId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (categoryId != null) 'category_id': categoryId,
      if (sourceId != null) 'source_id': sourceId,
      if (entryId != null) 'entry_id': entryId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoryEntriesCompanion copyWith({
    Value<int>? categoryId,
    Value<String>? sourceId,
    Value<String>? entryId,
    Value<int>? rowid,
  }) {
    return CategoryEntriesCompanion(
      categoryId: categoryId ?? this.categoryId,
      sourceId: sourceId ?? this.sourceId,
      entryId: entryId ?? this.entryId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (categoryId.present) {
      map['category_id'] = Variable<int>(categoryId.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<String>(entryId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoryEntriesCompanion(')
          ..write('categoryId: $categoryId, ')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DownloadsTable extends Downloads
    with TableInfo<$DownloadsTable, Download> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta(
    'entryId',
  );
  @override
  late final GeneratedColumn<String> entryId = GeneratedColumn<String>(
    'entry_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitIdMeta = const VerificationMeta('unitId');
  @override
  late final GeneratedColumn<String> unitId = GeneratedColumn<String>(
    'unit_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<MediaType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<MediaType>($DownloadsTable.$convertertype);
  static const VerificationMeta _unitTitleMeta = const VerificationMeta(
    'unitTitle',
  );
  @override
  late final GeneratedColumn<String> unitTitle = GeneratedColumn<String>(
    'unit_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _numberMeta = const VerificationMeta('number');
  @override
  late final GeneratedColumn<double> number = GeneratedColumn<double>(
    'number',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DownloadState, String> state =
      GeneratedColumn<String>(
        'state',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<DownloadState>($DownloadsTable.$converterstate);
  static const VerificationMeta _doneMeta = const VerificationMeta('done');
  @override
  late final GeneratedColumn<int> done = GeneratedColumn<int>(
    'done',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalMeta = const VerificationMeta('total');
  @override
  late final GeneratedColumn<int> total = GeneratedColumn<int>(
    'total',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<int> bytes = GeneratedColumn<int>(
    'bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _filesMeta = const VerificationMeta('files');
  @override
  late final GeneratedColumn<String> files = GeneratedColumn<String>(
    'files',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _problemMeta = const VerificationMeta(
    'problem',
  );
  @override
  late final GeneratedColumn<String> problem = GeneratedColumn<String>(
    'problem',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _folderMeta = const VerificationMeta('folder');
  @override
  late final GeneratedColumn<String> folder = GeneratedColumn<String>(
    'folder',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _qualityMeta = const VerificationMeta(
    'quality',
  );
  @override
  late final GeneratedColumn<String> quality = GeneratedColumn<String>(
    'quality',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceId,
    entryId,
    unitId,
    type,
    unitTitle,
    number,
    state,
    done,
    total,
    bytes,
    files,
    problem,
    addedAt,
    folder,
    quality,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'downloads';
  @override
  VerificationContext validateIntegrity(
    Insertable<Download> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('entry_id')) {
      context.handle(
        _entryIdMeta,
        entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entryIdMeta);
    }
    if (data.containsKey('unit_id')) {
      context.handle(
        _unitIdMeta,
        unitId.isAcceptableOrUnknown(data['unit_id']!, _unitIdMeta),
      );
    } else if (isInserting) {
      context.missing(_unitIdMeta);
    }
    if (data.containsKey('unit_title')) {
      context.handle(
        _unitTitleMeta,
        unitTitle.isAcceptableOrUnknown(data['unit_title']!, _unitTitleMeta),
      );
    } else if (isInserting) {
      context.missing(_unitTitleMeta);
    }
    if (data.containsKey('number')) {
      context.handle(
        _numberMeta,
        number.isAcceptableOrUnknown(data['number']!, _numberMeta),
      );
    }
    if (data.containsKey('done')) {
      context.handle(
        _doneMeta,
        done.isAcceptableOrUnknown(data['done']!, _doneMeta),
      );
    }
    if (data.containsKey('total')) {
      context.handle(
        _totalMeta,
        total.isAcceptableOrUnknown(data['total']!, _totalMeta),
      );
    }
    if (data.containsKey('bytes')) {
      context.handle(
        _bytesMeta,
        bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta),
      );
    }
    if (data.containsKey('files')) {
      context.handle(
        _filesMeta,
        files.isAcceptableOrUnknown(data['files']!, _filesMeta),
      );
    }
    if (data.containsKey('problem')) {
      context.handle(
        _problemMeta,
        problem.isAcceptableOrUnknown(data['problem']!, _problemMeta),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    if (data.containsKey('folder')) {
      context.handle(
        _folderMeta,
        folder.isAcceptableOrUnknown(data['folder']!, _folderMeta),
      );
    }
    if (data.containsKey('quality')) {
      context.handle(
        _qualityMeta,
        quality.isAcceptableOrUnknown(data['quality']!, _qualityMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId, entryId, unitId};
  @override
  Download map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Download(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_id'],
      )!,
      unitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit_id'],
      )!,
      type: $DownloadsTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      unitTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit_title'],
      )!,
      number: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}number'],
      ),
      state: $DownloadsTable.$converterstate.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}state'],
        )!,
      ),
      done: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}done'],
      )!,
      total: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total'],
      )!,
      bytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bytes'],
      )!,
      files: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}files'],
      )!,
      problem: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}problem'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
      folder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder'],
      ),
      quality: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quality'],
      ),
    );
  }

  @override
  $DownloadsTable createAlias(String alias) {
    return $DownloadsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<MediaType, String, String> $convertertype =
      const EnumNameConverter<MediaType>(MediaType.values);
  static JsonTypeConverter2<DownloadState, String, String> $converterstate =
      const EnumNameConverter<DownloadState>(DownloadState.values);
}

class Download extends DataClass implements Insertable<Download> {
  final String sourceId;
  final String entryId;
  final String unitId;
  final MediaType type;
  final String unitTitle;
  final double? number;
  final DownloadState state;

  /// Pages of a chapter, or bytes of an episode. 0 while that is not known.
  final int done;
  final int total;

  /// On disk, once finished.
  final int bytes;

  /// JSON of what is in its folder; see `DownloadedFiles`.
  final String files;
  final String? problem;
  final DateTime addedAt;

  /// Where it is inside the folder for downloads. Null for those from before
  /// folders had names that people can read.
  final String? folder;

  /// The version of an episode the person asked for, such as "720p". Null for
  /// the one in the settings.
  final String? quality;
  const Download({
    required this.sourceId,
    required this.entryId,
    required this.unitId,
    required this.type,
    required this.unitTitle,
    this.number,
    required this.state,
    required this.done,
    required this.total,
    required this.bytes,
    required this.files,
    this.problem,
    required this.addedAt,
    this.folder,
    this.quality,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['entry_id'] = Variable<String>(entryId);
    map['unit_id'] = Variable<String>(unitId);
    {
      map['type'] = Variable<String>(
        $DownloadsTable.$convertertype.toSql(type),
      );
    }
    map['unit_title'] = Variable<String>(unitTitle);
    if (!nullToAbsent || number != null) {
      map['number'] = Variable<double>(number);
    }
    {
      map['state'] = Variable<String>(
        $DownloadsTable.$converterstate.toSql(state),
      );
    }
    map['done'] = Variable<int>(done);
    map['total'] = Variable<int>(total);
    map['bytes'] = Variable<int>(bytes);
    map['files'] = Variable<String>(files);
    if (!nullToAbsent || problem != null) {
      map['problem'] = Variable<String>(problem);
    }
    map['added_at'] = Variable<DateTime>(addedAt);
    if (!nullToAbsent || folder != null) {
      map['folder'] = Variable<String>(folder);
    }
    if (!nullToAbsent || quality != null) {
      map['quality'] = Variable<String>(quality);
    }
    return map;
  }

  DownloadsCompanion toCompanion(bool nullToAbsent) {
    return DownloadsCompanion(
      sourceId: Value(sourceId),
      entryId: Value(entryId),
      unitId: Value(unitId),
      type: Value(type),
      unitTitle: Value(unitTitle),
      number: number == null && nullToAbsent
          ? const Value.absent()
          : Value(number),
      state: Value(state),
      done: Value(done),
      total: Value(total),
      bytes: Value(bytes),
      files: Value(files),
      problem: problem == null && nullToAbsent
          ? const Value.absent()
          : Value(problem),
      addedAt: Value(addedAt),
      folder: folder == null && nullToAbsent
          ? const Value.absent()
          : Value(folder),
      quality: quality == null && nullToAbsent
          ? const Value.absent()
          : Value(quality),
    );
  }

  factory Download.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Download(
      sourceId: serializer.fromJson<String>(json['sourceId']),
      entryId: serializer.fromJson<String>(json['entryId']),
      unitId: serializer.fromJson<String>(json['unitId']),
      type: $DownloadsTable.$convertertype.fromJson(
        serializer.fromJson<String>(json['type']),
      ),
      unitTitle: serializer.fromJson<String>(json['unitTitle']),
      number: serializer.fromJson<double?>(json['number']),
      state: $DownloadsTable.$converterstate.fromJson(
        serializer.fromJson<String>(json['state']),
      ),
      done: serializer.fromJson<int>(json['done']),
      total: serializer.fromJson<int>(json['total']),
      bytes: serializer.fromJson<int>(json['bytes']),
      files: serializer.fromJson<String>(json['files']),
      problem: serializer.fromJson<String?>(json['problem']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
      folder: serializer.fromJson<String?>(json['folder']),
      quality: serializer.fromJson<String?>(json['quality']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceId': serializer.toJson<String>(sourceId),
      'entryId': serializer.toJson<String>(entryId),
      'unitId': serializer.toJson<String>(unitId),
      'type': serializer.toJson<String>(
        $DownloadsTable.$convertertype.toJson(type),
      ),
      'unitTitle': serializer.toJson<String>(unitTitle),
      'number': serializer.toJson<double?>(number),
      'state': serializer.toJson<String>(
        $DownloadsTable.$converterstate.toJson(state),
      ),
      'done': serializer.toJson<int>(done),
      'total': serializer.toJson<int>(total),
      'bytes': serializer.toJson<int>(bytes),
      'files': serializer.toJson<String>(files),
      'problem': serializer.toJson<String?>(problem),
      'addedAt': serializer.toJson<DateTime>(addedAt),
      'folder': serializer.toJson<String?>(folder),
      'quality': serializer.toJson<String?>(quality),
    };
  }

  Download copyWith({
    String? sourceId,
    String? entryId,
    String? unitId,
    MediaType? type,
    String? unitTitle,
    Value<double?> number = const Value.absent(),
    DownloadState? state,
    int? done,
    int? total,
    int? bytes,
    String? files,
    Value<String?> problem = const Value.absent(),
    DateTime? addedAt,
    Value<String?> folder = const Value.absent(),
    Value<String?> quality = const Value.absent(),
  }) => Download(
    sourceId: sourceId ?? this.sourceId,
    entryId: entryId ?? this.entryId,
    unitId: unitId ?? this.unitId,
    type: type ?? this.type,
    unitTitle: unitTitle ?? this.unitTitle,
    number: number.present ? number.value : this.number,
    state: state ?? this.state,
    done: done ?? this.done,
    total: total ?? this.total,
    bytes: bytes ?? this.bytes,
    files: files ?? this.files,
    problem: problem.present ? problem.value : this.problem,
    addedAt: addedAt ?? this.addedAt,
    folder: folder.present ? folder.value : this.folder,
    quality: quality.present ? quality.value : this.quality,
  );
  Download copyWithCompanion(DownloadsCompanion data) {
    return Download(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
      unitId: data.unitId.present ? data.unitId.value : this.unitId,
      type: data.type.present ? data.type.value : this.type,
      unitTitle: data.unitTitle.present ? data.unitTitle.value : this.unitTitle,
      number: data.number.present ? data.number.value : this.number,
      state: data.state.present ? data.state.value : this.state,
      done: data.done.present ? data.done.value : this.done,
      total: data.total.present ? data.total.value : this.total,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
      files: data.files.present ? data.files.value : this.files,
      problem: data.problem.present ? data.problem.value : this.problem,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      folder: data.folder.present ? data.folder.value : this.folder,
      quality: data.quality.present ? data.quality.value : this.quality,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Download(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('unitId: $unitId, ')
          ..write('type: $type, ')
          ..write('unitTitle: $unitTitle, ')
          ..write('number: $number, ')
          ..write('state: $state, ')
          ..write('done: $done, ')
          ..write('total: $total, ')
          ..write('bytes: $bytes, ')
          ..write('files: $files, ')
          ..write('problem: $problem, ')
          ..write('addedAt: $addedAt, ')
          ..write('folder: $folder, ')
          ..write('quality: $quality')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sourceId,
    entryId,
    unitId,
    type,
    unitTitle,
    number,
    state,
    done,
    total,
    bytes,
    files,
    problem,
    addedAt,
    folder,
    quality,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Download &&
          other.sourceId == this.sourceId &&
          other.entryId == this.entryId &&
          other.unitId == this.unitId &&
          other.type == this.type &&
          other.unitTitle == this.unitTitle &&
          other.number == this.number &&
          other.state == this.state &&
          other.done == this.done &&
          other.total == this.total &&
          other.bytes == this.bytes &&
          other.files == this.files &&
          other.problem == this.problem &&
          other.addedAt == this.addedAt &&
          other.folder == this.folder &&
          other.quality == this.quality);
}

class DownloadsCompanion extends UpdateCompanion<Download> {
  final Value<String> sourceId;
  final Value<String> entryId;
  final Value<String> unitId;
  final Value<MediaType> type;
  final Value<String> unitTitle;
  final Value<double?> number;
  final Value<DownloadState> state;
  final Value<int> done;
  final Value<int> total;
  final Value<int> bytes;
  final Value<String> files;
  final Value<String?> problem;
  final Value<DateTime> addedAt;
  final Value<String?> folder;
  final Value<String?> quality;
  final Value<int> rowid;
  const DownloadsCompanion({
    this.sourceId = const Value.absent(),
    this.entryId = const Value.absent(),
    this.unitId = const Value.absent(),
    this.type = const Value.absent(),
    this.unitTitle = const Value.absent(),
    this.number = const Value.absent(),
    this.state = const Value.absent(),
    this.done = const Value.absent(),
    this.total = const Value.absent(),
    this.bytes = const Value.absent(),
    this.files = const Value.absent(),
    this.problem = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.folder = const Value.absent(),
    this.quality = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DownloadsCompanion.insert({
    required String sourceId,
    required String entryId,
    required String unitId,
    required MediaType type,
    required String unitTitle,
    this.number = const Value.absent(),
    required DownloadState state,
    this.done = const Value.absent(),
    this.total = const Value.absent(),
    this.bytes = const Value.absent(),
    this.files = const Value.absent(),
    this.problem = const Value.absent(),
    required DateTime addedAt,
    this.folder = const Value.absent(),
    this.quality = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       entryId = Value(entryId),
       unitId = Value(unitId),
       type = Value(type),
       unitTitle = Value(unitTitle),
       state = Value(state),
       addedAt = Value(addedAt);
  static Insertable<Download> custom({
    Expression<String>? sourceId,
    Expression<String>? entryId,
    Expression<String>? unitId,
    Expression<String>? type,
    Expression<String>? unitTitle,
    Expression<double>? number,
    Expression<String>? state,
    Expression<int>? done,
    Expression<int>? total,
    Expression<int>? bytes,
    Expression<String>? files,
    Expression<String>? problem,
    Expression<DateTime>? addedAt,
    Expression<String>? folder,
    Expression<String>? quality,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (entryId != null) 'entry_id': entryId,
      if (unitId != null) 'unit_id': unitId,
      if (type != null) 'type': type,
      if (unitTitle != null) 'unit_title': unitTitle,
      if (number != null) 'number': number,
      if (state != null) 'state': state,
      if (done != null) 'done': done,
      if (total != null) 'total': total,
      if (bytes != null) 'bytes': bytes,
      if (files != null) 'files': files,
      if (problem != null) 'problem': problem,
      if (addedAt != null) 'added_at': addedAt,
      if (folder != null) 'folder': folder,
      if (quality != null) 'quality': quality,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DownloadsCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? entryId,
    Value<String>? unitId,
    Value<MediaType>? type,
    Value<String>? unitTitle,
    Value<double?>? number,
    Value<DownloadState>? state,
    Value<int>? done,
    Value<int>? total,
    Value<int>? bytes,
    Value<String>? files,
    Value<String?>? problem,
    Value<DateTime>? addedAt,
    Value<String?>? folder,
    Value<String?>? quality,
    Value<int>? rowid,
  }) {
    return DownloadsCompanion(
      sourceId: sourceId ?? this.sourceId,
      entryId: entryId ?? this.entryId,
      unitId: unitId ?? this.unitId,
      type: type ?? this.type,
      unitTitle: unitTitle ?? this.unitTitle,
      number: number ?? this.number,
      state: state ?? this.state,
      done: done ?? this.done,
      total: total ?? this.total,
      bytes: bytes ?? this.bytes,
      files: files ?? this.files,
      problem: problem ?? this.problem,
      addedAt: addedAt ?? this.addedAt,
      folder: folder ?? this.folder,
      quality: quality ?? this.quality,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<String>(entryId.value);
    }
    if (unitId.present) {
      map['unit_id'] = Variable<String>(unitId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $DownloadsTable.$convertertype.toSql(type.value),
      );
    }
    if (unitTitle.present) {
      map['unit_title'] = Variable<String>(unitTitle.value);
    }
    if (number.present) {
      map['number'] = Variable<double>(number.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(
        $DownloadsTable.$converterstate.toSql(state.value),
      );
    }
    if (done.present) {
      map['done'] = Variable<int>(done.value);
    }
    if (total.present) {
      map['total'] = Variable<int>(total.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<int>(bytes.value);
    }
    if (files.present) {
      map['files'] = Variable<String>(files.value);
    }
    if (problem.present) {
      map['problem'] = Variable<String>(problem.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (folder.present) {
      map['folder'] = Variable<String>(folder.value);
    }
    if (quality.present) {
      map['quality'] = Variable<String>(quality.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadsCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('unitId: $unitId, ')
          ..write('type: $type, ')
          ..write('unitTitle: $unitTitle, ')
          ..write('number: $number, ')
          ..write('state: $state, ')
          ..write('done: $done, ')
          ..write('total: $total, ')
          ..write('bytes: $bytes, ')
          ..write('files: $files, ')
          ..write('problem: $problem, ')
          ..write('addedAt: $addedAt, ')
          ..write('folder: $folder, ')
          ..write('quality: $quality, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BookmarksTable extends Bookmarks
    with TableInfo<$BookmarksTable, Bookmark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookmarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta(
    'entryId',
  );
  @override
  late final GeneratedColumn<String> entryId = GeneratedColumn<String>(
    'entry_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitIdMeta = const VerificationMeta('unitId');
  @override
  late final GeneratedColumn<String> unitId = GeneratedColumn<String>(
    'unit_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [sourceId, entryId, unitId, addedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bookmarks';
  @override
  VerificationContext validateIntegrity(
    Insertable<Bookmark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('entry_id')) {
      context.handle(
        _entryIdMeta,
        entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entryIdMeta);
    }
    if (data.containsKey('unit_id')) {
      context.handle(
        _unitIdMeta,
        unitId.isAcceptableOrUnknown(data['unit_id']!, _unitIdMeta),
      );
    } else if (isInserting) {
      context.missing(_unitIdMeta);
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId, entryId, unitId};
  @override
  Bookmark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Bookmark(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_id'],
      )!,
      unitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit_id'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $BookmarksTable createAlias(String alias) {
    return $BookmarksTable(attachedDatabase, alias);
  }
}

class Bookmark extends DataClass implements Insertable<Bookmark> {
  final String sourceId;
  final String entryId;
  final String unitId;
  final DateTime addedAt;
  const Bookmark({
    required this.sourceId,
    required this.entryId,
    required this.unitId,
    required this.addedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['entry_id'] = Variable<String>(entryId);
    map['unit_id'] = Variable<String>(unitId);
    map['added_at'] = Variable<DateTime>(addedAt);
    return map;
  }

  BookmarksCompanion toCompanion(bool nullToAbsent) {
    return BookmarksCompanion(
      sourceId: Value(sourceId),
      entryId: Value(entryId),
      unitId: Value(unitId),
      addedAt: Value(addedAt),
    );
  }

  factory Bookmark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Bookmark(
      sourceId: serializer.fromJson<String>(json['sourceId']),
      entryId: serializer.fromJson<String>(json['entryId']),
      unitId: serializer.fromJson<String>(json['unitId']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceId': serializer.toJson<String>(sourceId),
      'entryId': serializer.toJson<String>(entryId),
      'unitId': serializer.toJson<String>(unitId),
      'addedAt': serializer.toJson<DateTime>(addedAt),
    };
  }

  Bookmark copyWith({
    String? sourceId,
    String? entryId,
    String? unitId,
    DateTime? addedAt,
  }) => Bookmark(
    sourceId: sourceId ?? this.sourceId,
    entryId: entryId ?? this.entryId,
    unitId: unitId ?? this.unitId,
    addedAt: addedAt ?? this.addedAt,
  );
  Bookmark copyWithCompanion(BookmarksCompanion data) {
    return Bookmark(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
      unitId: data.unitId.present ? data.unitId.value : this.unitId,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Bookmark(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('unitId: $unitId, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(sourceId, entryId, unitId, addedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Bookmark &&
          other.sourceId == this.sourceId &&
          other.entryId == this.entryId &&
          other.unitId == this.unitId &&
          other.addedAt == this.addedAt);
}

class BookmarksCompanion extends UpdateCompanion<Bookmark> {
  final Value<String> sourceId;
  final Value<String> entryId;
  final Value<String> unitId;
  final Value<DateTime> addedAt;
  final Value<int> rowid;
  const BookmarksCompanion({
    this.sourceId = const Value.absent(),
    this.entryId = const Value.absent(),
    this.unitId = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BookmarksCompanion.insert({
    required String sourceId,
    required String entryId,
    required String unitId,
    required DateTime addedAt,
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       entryId = Value(entryId),
       unitId = Value(unitId),
       addedAt = Value(addedAt);
  static Insertable<Bookmark> custom({
    Expression<String>? sourceId,
    Expression<String>? entryId,
    Expression<String>? unitId,
    Expression<DateTime>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (entryId != null) 'entry_id': entryId,
      if (unitId != null) 'unit_id': unitId,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BookmarksCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? entryId,
    Value<String>? unitId,
    Value<DateTime>? addedAt,
    Value<int>? rowid,
  }) {
    return BookmarksCompanion(
      sourceId: sourceId ?? this.sourceId,
      entryId: entryId ?? this.entryId,
      unitId: unitId ?? this.unitId,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<String>(entryId.value);
    }
    if (unitId.present) {
      map['unit_id'] = Variable<String>(unitId.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookmarksCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('unitId: $unitId, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FollowsTable extends Follows with TableInfo<$FollowsTable, Follow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FollowsTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumnWithTypeConverter<MediaType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<MediaType>($FollowsTable.$convertertype);
  static const VerificationMeta _anilistIdMeta = const VerificationMeta(
    'anilistId',
  );
  @override
  late final GeneratedColumn<int> anilistId = GeneratedColumn<int>(
    'anilist_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _plannedMeta = const VerificationMeta(
    'planned',
  );
  @override
  late final GeneratedColumn<bool> planned = GeneratedColumn<bool>(
    'planned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("planned" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [type, anilistId, name, planned];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'follows';
  @override
  VerificationContext validateIntegrity(
    Insertable<Follow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('anilist_id')) {
      context.handle(
        _anilistIdMeta,
        anilistId.isAcceptableOrUnknown(data['anilist_id']!, _anilistIdMeta),
      );
    } else if (isInserting) {
      context.missing(_anilistIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('planned')) {
      context.handle(
        _plannedMeta,
        planned.isAcceptableOrUnknown(data['planned']!, _plannedMeta),
      );
    } else if (isInserting) {
      context.missing(_plannedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {type, anilistId};
  @override
  Follow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Follow(
      type: $FollowsTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      anilistId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}anilist_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      planned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}planned'],
      )!,
    );
  }

  @override
  $FollowsTable createAlias(String alias) {
    return $FollowsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<MediaType, String, String> $convertertype =
      const EnumNameConverter<MediaType>(MediaType.values);
}

class Follow extends DataClass implements Insertable<Follow> {
  final MediaType type;
  final int anilistId;
  final String name;

  /// Only planned, not begun.
  final bool planned;
  const Follow({
    required this.type,
    required this.anilistId,
    required this.name,
    required this.planned,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    {
      map['type'] = Variable<String>($FollowsTable.$convertertype.toSql(type));
    }
    map['anilist_id'] = Variable<int>(anilistId);
    map['name'] = Variable<String>(name);
    map['planned'] = Variable<bool>(planned);
    return map;
  }

  FollowsCompanion toCompanion(bool nullToAbsent) {
    return FollowsCompanion(
      type: Value(type),
      anilistId: Value(anilistId),
      name: Value(name),
      planned: Value(planned),
    );
  }

  factory Follow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Follow(
      type: $FollowsTable.$convertertype.fromJson(
        serializer.fromJson<String>(json['type']),
      ),
      anilistId: serializer.fromJson<int>(json['anilistId']),
      name: serializer.fromJson<String>(json['name']),
      planned: serializer.fromJson<bool>(json['planned']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'type': serializer.toJson<String>(
        $FollowsTable.$convertertype.toJson(type),
      ),
      'anilistId': serializer.toJson<int>(anilistId),
      'name': serializer.toJson<String>(name),
      'planned': serializer.toJson<bool>(planned),
    };
  }

  Follow copyWith({
    MediaType? type,
    int? anilistId,
    String? name,
    bool? planned,
  }) => Follow(
    type: type ?? this.type,
    anilistId: anilistId ?? this.anilistId,
    name: name ?? this.name,
    planned: planned ?? this.planned,
  );
  Follow copyWithCompanion(FollowsCompanion data) {
    return Follow(
      type: data.type.present ? data.type.value : this.type,
      anilistId: data.anilistId.present ? data.anilistId.value : this.anilistId,
      name: data.name.present ? data.name.value : this.name,
      planned: data.planned.present ? data.planned.value : this.planned,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Follow(')
          ..write('type: $type, ')
          ..write('anilistId: $anilistId, ')
          ..write('name: $name, ')
          ..write('planned: $planned')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(type, anilistId, name, planned);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Follow &&
          other.type == this.type &&
          other.anilistId == this.anilistId &&
          other.name == this.name &&
          other.planned == this.planned);
}

class FollowsCompanion extends UpdateCompanion<Follow> {
  final Value<MediaType> type;
  final Value<int> anilistId;
  final Value<String> name;
  final Value<bool> planned;
  final Value<int> rowid;
  const FollowsCompanion({
    this.type = const Value.absent(),
    this.anilistId = const Value.absent(),
    this.name = const Value.absent(),
    this.planned = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FollowsCompanion.insert({
    required MediaType type,
    required int anilistId,
    required String name,
    required bool planned,
    this.rowid = const Value.absent(),
  }) : type = Value(type),
       anilistId = Value(anilistId),
       name = Value(name),
       planned = Value(planned);
  static Insertable<Follow> custom({
    Expression<String>? type,
    Expression<int>? anilistId,
    Expression<String>? name,
    Expression<bool>? planned,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (type != null) 'type': type,
      if (anilistId != null) 'anilist_id': anilistId,
      if (name != null) 'name': name,
      if (planned != null) 'planned': planned,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FollowsCompanion copyWith({
    Value<MediaType>? type,
    Value<int>? anilistId,
    Value<String>? name,
    Value<bool>? planned,
    Value<int>? rowid,
  }) {
    return FollowsCompanion(
      type: type ?? this.type,
      anilistId: anilistId ?? this.anilistId,
      name: name ?? this.name,
      planned: planned ?? this.planned,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (type.present) {
      map['type'] = Variable<String>(
        $FollowsTable.$convertertype.toSql(type.value),
      );
    }
    if (anilistId.present) {
      map['anilist_id'] = Variable<int>(anilistId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (planned.present) {
      map['planned'] = Variable<bool>(planned.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FollowsCompanion(')
          ..write('type: $type, ')
          ..write('anilistId: $anilistId, ')
          ..write('name: $name, ')
          ..write('planned: $planned, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReleaseMarksTable extends ReleaseMarks
    with TableInfo<$ReleaseMarksTable, ReleaseMark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReleaseMarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta(
    'entryId',
  );
  @override
  late final GeneratedColumn<String> entryId = GeneratedColumn<String>(
    'entry_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _highestMeta = const VerificationMeta(
    'highest',
  );
  @override
  late final GeneratedColumn<double> highest = GeneratedColumn<double>(
    'highest',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _countMeta = const VerificationMeta('count');
  @override
  late final GeneratedColumn<int> count = GeneratedColumn<int>(
    'count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _checkedAtMeta = const VerificationMeta(
    'checkedAt',
  );
  @override
  late final GeneratedColumn<DateTime> checkedAt = GeneratedColumn<DateTime>(
    'checked_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceId,
    entryId,
    highest,
    count,
    checkedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'release_marks';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReleaseMark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('entry_id')) {
      context.handle(
        _entryIdMeta,
        entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entryIdMeta);
    }
    if (data.containsKey('highest')) {
      context.handle(
        _highestMeta,
        highest.isAcceptableOrUnknown(data['highest']!, _highestMeta),
      );
    } else if (isInserting) {
      context.missing(_highestMeta);
    }
    if (data.containsKey('count')) {
      context.handle(
        _countMeta,
        count.isAcceptableOrUnknown(data['count']!, _countMeta),
      );
    } else if (isInserting) {
      context.missing(_countMeta);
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
  Set<GeneratedColumn> get $primaryKey => {sourceId, entryId};
  @override
  ReleaseMark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReleaseMark(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_id'],
      )!,
      highest: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}highest'],
      )!,
      count: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}count'],
      )!,
      checkedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}checked_at'],
      )!,
    );
  }

  @override
  $ReleaseMarksTable createAlias(String alias) {
    return $ReleaseMarksTable(attachedDatabase, alias);
  }
}

class ReleaseMark extends DataClass implements Insertable<ReleaseMark> {
  final String sourceId;
  final String entryId;

  /// The highest number, and how many there are.
  final double highest;
  final int count;
  final DateTime checkedAt;
  const ReleaseMark({
    required this.sourceId,
    required this.entryId,
    required this.highest,
    required this.count,
    required this.checkedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['entry_id'] = Variable<String>(entryId);
    map['highest'] = Variable<double>(highest);
    map['count'] = Variable<int>(count);
    map['checked_at'] = Variable<DateTime>(checkedAt);
    return map;
  }

  ReleaseMarksCompanion toCompanion(bool nullToAbsent) {
    return ReleaseMarksCompanion(
      sourceId: Value(sourceId),
      entryId: Value(entryId),
      highest: Value(highest),
      count: Value(count),
      checkedAt: Value(checkedAt),
    );
  }

  factory ReleaseMark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReleaseMark(
      sourceId: serializer.fromJson<String>(json['sourceId']),
      entryId: serializer.fromJson<String>(json['entryId']),
      highest: serializer.fromJson<double>(json['highest']),
      count: serializer.fromJson<int>(json['count']),
      checkedAt: serializer.fromJson<DateTime>(json['checkedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceId': serializer.toJson<String>(sourceId),
      'entryId': serializer.toJson<String>(entryId),
      'highest': serializer.toJson<double>(highest),
      'count': serializer.toJson<int>(count),
      'checkedAt': serializer.toJson<DateTime>(checkedAt),
    };
  }

  ReleaseMark copyWith({
    String? sourceId,
    String? entryId,
    double? highest,
    int? count,
    DateTime? checkedAt,
  }) => ReleaseMark(
    sourceId: sourceId ?? this.sourceId,
    entryId: entryId ?? this.entryId,
    highest: highest ?? this.highest,
    count: count ?? this.count,
    checkedAt: checkedAt ?? this.checkedAt,
  );
  ReleaseMark copyWithCompanion(ReleaseMarksCompanion data) {
    return ReleaseMark(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
      highest: data.highest.present ? data.highest.value : this.highest,
      count: data.count.present ? data.count.value : this.count,
      checkedAt: data.checkedAt.present ? data.checkedAt.value : this.checkedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReleaseMark(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('highest: $highest, ')
          ..write('count: $count, ')
          ..write('checkedAt: $checkedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(sourceId, entryId, highest, count, checkedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReleaseMark &&
          other.sourceId == this.sourceId &&
          other.entryId == this.entryId &&
          other.highest == this.highest &&
          other.count == this.count &&
          other.checkedAt == this.checkedAt);
}

class ReleaseMarksCompanion extends UpdateCompanion<ReleaseMark> {
  final Value<String> sourceId;
  final Value<String> entryId;
  final Value<double> highest;
  final Value<int> count;
  final Value<DateTime> checkedAt;
  final Value<int> rowid;
  const ReleaseMarksCompanion({
    this.sourceId = const Value.absent(),
    this.entryId = const Value.absent(),
    this.highest = const Value.absent(),
    this.count = const Value.absent(),
    this.checkedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReleaseMarksCompanion.insert({
    required String sourceId,
    required String entryId,
    required double highest,
    required int count,
    required DateTime checkedAt,
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       entryId = Value(entryId),
       highest = Value(highest),
       count = Value(count),
       checkedAt = Value(checkedAt);
  static Insertable<ReleaseMark> custom({
    Expression<String>? sourceId,
    Expression<String>? entryId,
    Expression<double>? highest,
    Expression<int>? count,
    Expression<DateTime>? checkedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (entryId != null) 'entry_id': entryId,
      if (highest != null) 'highest': highest,
      if (count != null) 'count': count,
      if (checkedAt != null) 'checked_at': checkedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReleaseMarksCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? entryId,
    Value<double>? highest,
    Value<int>? count,
    Value<DateTime>? checkedAt,
    Value<int>? rowid,
  }) {
    return ReleaseMarksCompanion(
      sourceId: sourceId ?? this.sourceId,
      entryId: entryId ?? this.entryId,
      highest: highest ?? this.highest,
      count: count ?? this.count,
      checkedAt: checkedAt ?? this.checkedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<String>(entryId.value);
    }
    if (highest.present) {
      map['highest'] = Variable<double>(highest.value);
    }
    if (count.present) {
      map['count'] = Variable<int>(count.value);
    }
    if (checkedAt.present) {
      map['checked_at'] = Variable<DateTime>(checkedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReleaseMarksCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('highest: $highest, ')
          ..write('count: $count, ')
          ..write('checkedAt: $checkedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReleasesTable extends Releases with TableInfo<$ReleasesTable, NewUnit> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReleasesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<MediaType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<MediaType>($ReleasesTable.$convertertype);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta(
    'entryId',
  );
  @override
  late final GeneratedColumn<String> entryId = GeneratedColumn<String>(
    'entry_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverHeadersMeta = const VerificationMeta(
    'coverHeaders',
  );
  @override
  late final GeneratedColumn<String> coverHeaders = GeneratedColumn<String>(
    'cover_headers',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _foundAtMeta = const VerificationMeta(
    'foundAt',
  );
  @override
  late final GeneratedColumn<DateTime> foundAt = GeneratedColumn<DateTime>(
    'found_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seenMeta = const VerificationMeta('seen');
  @override
  late final GeneratedColumn<bool> seen = GeneratedColumn<bool>(
    'seen',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("seen" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    type,
    sourceId,
    entryId,
    name,
    coverUrl,
    coverHeaders,
    label,
    foundAt,
    seen,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'releases';
  @override
  VerificationContext validateIntegrity(
    Insertable<NewUnit> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('entry_id')) {
      context.handle(
        _entryIdMeta,
        entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entryIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('cover_url')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('cover_headers')) {
      context.handle(
        _coverHeadersMeta,
        coverHeaders.isAcceptableOrUnknown(
          data['cover_headers']!,
          _coverHeadersMeta,
        ),
      );
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    if (data.containsKey('found_at')) {
      context.handle(
        _foundAtMeta,
        foundAt.isAcceptableOrUnknown(data['found_at']!, _foundAtMeta),
      );
    } else if (isInserting) {
      context.missing(_foundAtMeta);
    }
    if (data.containsKey('seen')) {
      context.handle(
        _seenMeta,
        seen.isAcceptableOrUnknown(data['seen']!, _seenMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NewUnit map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NewUnit(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      type: $ReleasesTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_url'],
      ),
      coverHeaders: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_headers'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
      foundAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}found_at'],
      )!,
      seen: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}seen'],
      )!,
    );
  }

  @override
  $ReleasesTable createAlias(String alias) {
    return $ReleasesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<MediaType, String, String> $convertertype =
      const EnumNameConverter<MediaType>(MediaType.values);
}

class NewUnit extends DataClass implements Insertable<NewUnit> {
  final int id;
  final MediaType type;
  final String sourceId;
  final String entryId;
  final String name;
  final String? coverUrl;
  final String coverHeaders;

  /// Such as "Episode 5" or "Chapters 11 to 13".
  final String label;
  final DateTime foundAt;
  final bool seen;
  const NewUnit({
    required this.id,
    required this.type,
    required this.sourceId,
    required this.entryId,
    required this.name,
    this.coverUrl,
    required this.coverHeaders,
    required this.label,
    required this.foundAt,
    required this.seen,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    {
      map['type'] = Variable<String>($ReleasesTable.$convertertype.toSql(type));
    }
    map['source_id'] = Variable<String>(sourceId);
    map['entry_id'] = Variable<String>(entryId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    map['cover_headers'] = Variable<String>(coverHeaders);
    map['label'] = Variable<String>(label);
    map['found_at'] = Variable<DateTime>(foundAt);
    map['seen'] = Variable<bool>(seen);
    return map;
  }

  ReleasesCompanion toCompanion(bool nullToAbsent) {
    return ReleasesCompanion(
      id: Value(id),
      type: Value(type),
      sourceId: Value(sourceId),
      entryId: Value(entryId),
      name: Value(name),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      coverHeaders: Value(coverHeaders),
      label: Value(label),
      foundAt: Value(foundAt),
      seen: Value(seen),
    );
  }

  factory NewUnit.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NewUnit(
      id: serializer.fromJson<int>(json['id']),
      type: $ReleasesTable.$convertertype.fromJson(
        serializer.fromJson<String>(json['type']),
      ),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      entryId: serializer.fromJson<String>(json['entryId']),
      name: serializer.fromJson<String>(json['name']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      coverHeaders: serializer.fromJson<String>(json['coverHeaders']),
      label: serializer.fromJson<String>(json['label']),
      foundAt: serializer.fromJson<DateTime>(json['foundAt']),
      seen: serializer.fromJson<bool>(json['seen']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'type': serializer.toJson<String>(
        $ReleasesTable.$convertertype.toJson(type),
      ),
      'sourceId': serializer.toJson<String>(sourceId),
      'entryId': serializer.toJson<String>(entryId),
      'name': serializer.toJson<String>(name),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'coverHeaders': serializer.toJson<String>(coverHeaders),
      'label': serializer.toJson<String>(label),
      'foundAt': serializer.toJson<DateTime>(foundAt),
      'seen': serializer.toJson<bool>(seen),
    };
  }

  NewUnit copyWith({
    int? id,
    MediaType? type,
    String? sourceId,
    String? entryId,
    String? name,
    Value<String?> coverUrl = const Value.absent(),
    String? coverHeaders,
    String? label,
    DateTime? foundAt,
    bool? seen,
  }) => NewUnit(
    id: id ?? this.id,
    type: type ?? this.type,
    sourceId: sourceId ?? this.sourceId,
    entryId: entryId ?? this.entryId,
    name: name ?? this.name,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    coverHeaders: coverHeaders ?? this.coverHeaders,
    label: label ?? this.label,
    foundAt: foundAt ?? this.foundAt,
    seen: seen ?? this.seen,
  );
  NewUnit copyWithCompanion(ReleasesCompanion data) {
    return NewUnit(
      id: data.id.present ? data.id.value : this.id,
      type: data.type.present ? data.type.value : this.type,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
      name: data.name.present ? data.name.value : this.name,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      coverHeaders: data.coverHeaders.present
          ? data.coverHeaders.value
          : this.coverHeaders,
      label: data.label.present ? data.label.value : this.label,
      foundAt: data.foundAt.present ? data.foundAt.value : this.foundAt,
      seen: data.seen.present ? data.seen.value : this.seen,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NewUnit(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('name: $name, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('coverHeaders: $coverHeaders, ')
          ..write('label: $label, ')
          ..write('foundAt: $foundAt, ')
          ..write('seen: $seen')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    type,
    sourceId,
    entryId,
    name,
    coverUrl,
    coverHeaders,
    label,
    foundAt,
    seen,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NewUnit &&
          other.id == this.id &&
          other.type == this.type &&
          other.sourceId == this.sourceId &&
          other.entryId == this.entryId &&
          other.name == this.name &&
          other.coverUrl == this.coverUrl &&
          other.coverHeaders == this.coverHeaders &&
          other.label == this.label &&
          other.foundAt == this.foundAt &&
          other.seen == this.seen);
}

class ReleasesCompanion extends UpdateCompanion<NewUnit> {
  final Value<int> id;
  final Value<MediaType> type;
  final Value<String> sourceId;
  final Value<String> entryId;
  final Value<String> name;
  final Value<String?> coverUrl;
  final Value<String> coverHeaders;
  final Value<String> label;
  final Value<DateTime> foundAt;
  final Value<bool> seen;
  const ReleasesCompanion({
    this.id = const Value.absent(),
    this.type = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.entryId = const Value.absent(),
    this.name = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.coverHeaders = const Value.absent(),
    this.label = const Value.absent(),
    this.foundAt = const Value.absent(),
    this.seen = const Value.absent(),
  });
  ReleasesCompanion.insert({
    this.id = const Value.absent(),
    required MediaType type,
    required String sourceId,
    required String entryId,
    required String name,
    this.coverUrl = const Value.absent(),
    this.coverHeaders = const Value.absent(),
    required String label,
    required DateTime foundAt,
    this.seen = const Value.absent(),
  }) : type = Value(type),
       sourceId = Value(sourceId),
       entryId = Value(entryId),
       name = Value(name),
       label = Value(label),
       foundAt = Value(foundAt);
  static Insertable<NewUnit> custom({
    Expression<int>? id,
    Expression<String>? type,
    Expression<String>? sourceId,
    Expression<String>? entryId,
    Expression<String>? name,
    Expression<String>? coverUrl,
    Expression<String>? coverHeaders,
    Expression<String>? label,
    Expression<DateTime>? foundAt,
    Expression<bool>? seen,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (type != null) 'type': type,
      if (sourceId != null) 'source_id': sourceId,
      if (entryId != null) 'entry_id': entryId,
      if (name != null) 'name': name,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (coverHeaders != null) 'cover_headers': coverHeaders,
      if (label != null) 'label': label,
      if (foundAt != null) 'found_at': foundAt,
      if (seen != null) 'seen': seen,
    });
  }

  ReleasesCompanion copyWith({
    Value<int>? id,
    Value<MediaType>? type,
    Value<String>? sourceId,
    Value<String>? entryId,
    Value<String>? name,
    Value<String?>? coverUrl,
    Value<String>? coverHeaders,
    Value<String>? label,
    Value<DateTime>? foundAt,
    Value<bool>? seen,
  }) {
    return ReleasesCompanion(
      id: id ?? this.id,
      type: type ?? this.type,
      sourceId: sourceId ?? this.sourceId,
      entryId: entryId ?? this.entryId,
      name: name ?? this.name,
      coverUrl: coverUrl ?? this.coverUrl,
      coverHeaders: coverHeaders ?? this.coverHeaders,
      label: label ?? this.label,
      foundAt: foundAt ?? this.foundAt,
      seen: seen ?? this.seen,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $ReleasesTable.$convertertype.toSql(type.value),
      );
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<String>(entryId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (coverHeaders.present) {
      map['cover_headers'] = Variable<String>(coverHeaders.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (foundAt.present) {
      map['found_at'] = Variable<DateTime>(foundAt.value);
    }
    if (seen.present) {
      map['seen'] = Variable<bool>(seen.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReleasesCompanion(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('name: $name, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('coverHeaders: $coverHeaders, ')
          ..write('label: $label, ')
          ..write('foundAt: $foundAt, ')
          ..write('seen: $seen')
          ..write(')'))
        .toString();
  }
}

class $NoticesTable extends Notices
    with TableInfo<$NoticesTable, StoredNotice> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NoticesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pictureMeta = const VerificationMeta(
    'picture',
  );
  @override
  late final GeneratedColumn<String> picture = GeneratedColumn<String>(
    'picture',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _linkMeta = const VerificationMeta('link');
  @override
  late final GeneratedColumn<String> link = GeneratedColumn<String>(
    'link',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<MediaType?, String> mediaType =
      GeneratedColumn<String>(
        'media_type',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<MediaType?>($NoticesTable.$convertermediaTypen);
  static const VerificationMeta _mediaIdMeta = const VerificationMeta(
    'mediaId',
  );
  @override
  late final GeneratedColumn<int> mediaId = GeneratedColumn<int>(
    'media_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<DateTime> at = GeneratedColumn<DateTime>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seenMeta = const VerificationMeta('seen');
  @override
  late final GeneratedColumn<bool> seen = GeneratedColumn<bool>(
    'seen',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("seen" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    title,
    body,
    picture,
    link,
    mediaType,
    mediaId,
    at,
    seen,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notices';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredNotice> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('picture')) {
      context.handle(
        _pictureMeta,
        picture.isAcceptableOrUnknown(data['picture']!, _pictureMeta),
      );
    }
    if (data.containsKey('link')) {
      context.handle(
        _linkMeta,
        link.isAcceptableOrUnknown(data['link']!, _linkMeta),
      );
    }
    if (data.containsKey('media_id')) {
      context.handle(
        _mediaIdMeta,
        mediaId.isAcceptableOrUnknown(data['media_id']!, _mediaIdMeta),
      );
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('seen')) {
      context.handle(
        _seenMeta,
        seen.isAcceptableOrUnknown(data['seen']!, _seenMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredNotice map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredNotice(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      picture: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}picture'],
      ),
      link: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}link'],
      ),
      mediaType: $NoticesTable.$convertermediaTypen.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}media_type'],
        ),
      ),
      mediaId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}media_id'],
      ),
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}at'],
      )!,
      seen: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}seen'],
      )!,
    );
  }

  @override
  $NoticesTable createAlias(String alias) {
    return $NoticesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<MediaType, String, String> $convertermediaType =
      const EnumNameConverter<MediaType>(MediaType.values);
  static JsonTypeConverter2<MediaType?, String?, String?> $convertermediaTypen =
      JsonTypeConverter2.asNullable($convertermediaType);
}

class StoredNotice extends DataClass implements Insertable<StoredNotice> {
  /// Begins with the service, as in "anilist:12".
  final String id;

  /// The name of a `NoticeKind`.
  final String kind;
  final String title;
  final String body;
  final String? picture;
  final String? link;

  /// The title in the catalogue it is about.
  final MediaType? mediaType;
  final int? mediaId;
  final DateTime at;
  final bool seen;
  const StoredNotice({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    this.picture,
    this.link,
    this.mediaType,
    this.mediaId,
    required this.at,
    required this.seen,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['kind'] = Variable<String>(kind);
    map['title'] = Variable<String>(title);
    map['body'] = Variable<String>(body);
    if (!nullToAbsent || picture != null) {
      map['picture'] = Variable<String>(picture);
    }
    if (!nullToAbsent || link != null) {
      map['link'] = Variable<String>(link);
    }
    if (!nullToAbsent || mediaType != null) {
      map['media_type'] = Variable<String>(
        $NoticesTable.$convertermediaTypen.toSql(mediaType),
      );
    }
    if (!nullToAbsent || mediaId != null) {
      map['media_id'] = Variable<int>(mediaId);
    }
    map['at'] = Variable<DateTime>(at);
    map['seen'] = Variable<bool>(seen);
    return map;
  }

  NoticesCompanion toCompanion(bool nullToAbsent) {
    return NoticesCompanion(
      id: Value(id),
      kind: Value(kind),
      title: Value(title),
      body: Value(body),
      picture: picture == null && nullToAbsent
          ? const Value.absent()
          : Value(picture),
      link: link == null && nullToAbsent ? const Value.absent() : Value(link),
      mediaType: mediaType == null && nullToAbsent
          ? const Value.absent()
          : Value(mediaType),
      mediaId: mediaId == null && nullToAbsent
          ? const Value.absent()
          : Value(mediaId),
      at: Value(at),
      seen: Value(seen),
    );
  }

  factory StoredNotice.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredNotice(
      id: serializer.fromJson<String>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      title: serializer.fromJson<String>(json['title']),
      body: serializer.fromJson<String>(json['body']),
      picture: serializer.fromJson<String?>(json['picture']),
      link: serializer.fromJson<String?>(json['link']),
      mediaType: $NoticesTable.$convertermediaTypen.fromJson(
        serializer.fromJson<String?>(json['mediaType']),
      ),
      mediaId: serializer.fromJson<int?>(json['mediaId']),
      at: serializer.fromJson<DateTime>(json['at']),
      seen: serializer.fromJson<bool>(json['seen']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'kind': serializer.toJson<String>(kind),
      'title': serializer.toJson<String>(title),
      'body': serializer.toJson<String>(body),
      'picture': serializer.toJson<String?>(picture),
      'link': serializer.toJson<String?>(link),
      'mediaType': serializer.toJson<String?>(
        $NoticesTable.$convertermediaTypen.toJson(mediaType),
      ),
      'mediaId': serializer.toJson<int?>(mediaId),
      'at': serializer.toJson<DateTime>(at),
      'seen': serializer.toJson<bool>(seen),
    };
  }

  StoredNotice copyWith({
    String? id,
    String? kind,
    String? title,
    String? body,
    Value<String?> picture = const Value.absent(),
    Value<String?> link = const Value.absent(),
    Value<MediaType?> mediaType = const Value.absent(),
    Value<int?> mediaId = const Value.absent(),
    DateTime? at,
    bool? seen,
  }) => StoredNotice(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    title: title ?? this.title,
    body: body ?? this.body,
    picture: picture.present ? picture.value : this.picture,
    link: link.present ? link.value : this.link,
    mediaType: mediaType.present ? mediaType.value : this.mediaType,
    mediaId: mediaId.present ? mediaId.value : this.mediaId,
    at: at ?? this.at,
    seen: seen ?? this.seen,
  );
  StoredNotice copyWithCompanion(NoticesCompanion data) {
    return StoredNotice(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      title: data.title.present ? data.title.value : this.title,
      body: data.body.present ? data.body.value : this.body,
      picture: data.picture.present ? data.picture.value : this.picture,
      link: data.link.present ? data.link.value : this.link,
      mediaType: data.mediaType.present ? data.mediaType.value : this.mediaType,
      mediaId: data.mediaId.present ? data.mediaId.value : this.mediaId,
      at: data.at.present ? data.at.value : this.at,
      seen: data.seen.present ? data.seen.value : this.seen,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredNotice(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('picture: $picture, ')
          ..write('link: $link, ')
          ..write('mediaType: $mediaType, ')
          ..write('mediaId: $mediaId, ')
          ..write('at: $at, ')
          ..write('seen: $seen')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    title,
    body,
    picture,
    link,
    mediaType,
    mediaId,
    at,
    seen,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredNotice &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.title == this.title &&
          other.body == this.body &&
          other.picture == this.picture &&
          other.link == this.link &&
          other.mediaType == this.mediaType &&
          other.mediaId == this.mediaId &&
          other.at == this.at &&
          other.seen == this.seen);
}

class NoticesCompanion extends UpdateCompanion<StoredNotice> {
  final Value<String> id;
  final Value<String> kind;
  final Value<String> title;
  final Value<String> body;
  final Value<String?> picture;
  final Value<String?> link;
  final Value<MediaType?> mediaType;
  final Value<int?> mediaId;
  final Value<DateTime> at;
  final Value<bool> seen;
  final Value<int> rowid;
  const NoticesCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.picture = const Value.absent(),
    this.link = const Value.absent(),
    this.mediaType = const Value.absent(),
    this.mediaId = const Value.absent(),
    this.at = const Value.absent(),
    this.seen = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NoticesCompanion.insert({
    required String id,
    required String kind,
    required String title,
    required String body,
    this.picture = const Value.absent(),
    this.link = const Value.absent(),
    this.mediaType = const Value.absent(),
    this.mediaId = const Value.absent(),
    required DateTime at,
    this.seen = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       kind = Value(kind),
       title = Value(title),
       body = Value(body),
       at = Value(at);
  static Insertable<StoredNotice> custom({
    Expression<String>? id,
    Expression<String>? kind,
    Expression<String>? title,
    Expression<String>? body,
    Expression<String>? picture,
    Expression<String>? link,
    Expression<String>? mediaType,
    Expression<int>? mediaId,
    Expression<DateTime>? at,
    Expression<bool>? seen,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (title != null) 'title': title,
      if (body != null) 'body': body,
      if (picture != null) 'picture': picture,
      if (link != null) 'link': link,
      if (mediaType != null) 'media_type': mediaType,
      if (mediaId != null) 'media_id': mediaId,
      if (at != null) 'at': at,
      if (seen != null) 'seen': seen,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NoticesCompanion copyWith({
    Value<String>? id,
    Value<String>? kind,
    Value<String>? title,
    Value<String>? body,
    Value<String?>? picture,
    Value<String?>? link,
    Value<MediaType?>? mediaType,
    Value<int?>? mediaId,
    Value<DateTime>? at,
    Value<bool>? seen,
    Value<int>? rowid,
  }) {
    return NoticesCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      body: body ?? this.body,
      picture: picture ?? this.picture,
      link: link ?? this.link,
      mediaType: mediaType ?? this.mediaType,
      mediaId: mediaId ?? this.mediaId,
      at: at ?? this.at,
      seen: seen ?? this.seen,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (picture.present) {
      map['picture'] = Variable<String>(picture.value);
    }
    if (link.present) {
      map['link'] = Variable<String>(link.value);
    }
    if (mediaType.present) {
      map['media_type'] = Variable<String>(
        $NoticesTable.$convertermediaTypen.toSql(mediaType.value),
      );
    }
    if (mediaId.present) {
      map['media_id'] = Variable<int>(mediaId.value);
    }
    if (at.present) {
      map['at'] = Variable<DateTime>(at.value);
    }
    if (seen.present) {
      map['seen'] = Variable<bool>(seen.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NoticesCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('picture: $picture, ')
          ..write('link: $link, ')
          ..write('mediaType: $mediaType, ')
          ..write('mediaId: $mediaId, ')
          ..write('at: $at, ')
          ..write('seen: $seen, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FavouritesTable extends Favourites
    with TableInfo<$FavouritesTable, SavedFavourite> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FavouritesTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumnWithTypeConverter<FavouriteKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<FavouriteKind>($FavouritesTable.$converterkind);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<FavouriteState, String> state =
      GeneratedColumn<String>(
        'state',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<FavouriteState>($FavouritesTable.$converterstate);
  @override
  List<GeneratedColumn> get $columns => [
    kind,
    id,
    name,
    coverUrl,
    addedAt,
    state,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'favourites';
  @override
  VerificationContext validateIntegrity(
    Insertable<SavedFavourite> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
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
    if (data.containsKey('cover_url')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {kind, id};
  @override
  SavedFavourite map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SavedFavourite(
      kind: $FavouritesTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_url'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
      state: $FavouritesTable.$converterstate.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}state'],
        )!,
      ),
    );
  }

  @override
  $FavouritesTable createAlias(String alias) {
    return $FavouritesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<FavouriteKind, String, String> $converterkind =
      const EnumNameConverter<FavouriteKind>(FavouriteKind.values);
  static JsonTypeConverter2<FavouriteState, String, String> $converterstate =
      const EnumNameConverter<FavouriteState>(FavouriteState.values);
}

class SavedFavourite extends DataClass implements Insertable<SavedFavourite> {
  final FavouriteKind kind;

  /// The number in the catalogue. Every kind counts for itself.
  final int id;
  final String name;
  final String? coverUrl;
  final DateTime addedAt;
  final FavouriteState state;
  const SavedFavourite({
    required this.kind,
    required this.id,
    required this.name,
    this.coverUrl,
    required this.addedAt,
    required this.state,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    {
      map['kind'] = Variable<String>(
        $FavouritesTable.$converterkind.toSql(kind),
      );
    }
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    map['added_at'] = Variable<DateTime>(addedAt);
    {
      map['state'] = Variable<String>(
        $FavouritesTable.$converterstate.toSql(state),
      );
    }
    return map;
  }

  FavouritesCompanion toCompanion(bool nullToAbsent) {
    return FavouritesCompanion(
      kind: Value(kind),
      id: Value(id),
      name: Value(name),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      addedAt: Value(addedAt),
      state: Value(state),
    );
  }

  factory SavedFavourite.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SavedFavourite(
      kind: $FavouritesTable.$converterkind.fromJson(
        serializer.fromJson<String>(json['kind']),
      ),
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
      state: $FavouritesTable.$converterstate.fromJson(
        serializer.fromJson<String>(json['state']),
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'kind': serializer.toJson<String>(
        $FavouritesTable.$converterkind.toJson(kind),
      ),
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'addedAt': serializer.toJson<DateTime>(addedAt),
      'state': serializer.toJson<String>(
        $FavouritesTable.$converterstate.toJson(state),
      ),
    };
  }

  SavedFavourite copyWith({
    FavouriteKind? kind,
    int? id,
    String? name,
    Value<String?> coverUrl = const Value.absent(),
    DateTime? addedAt,
    FavouriteState? state,
  }) => SavedFavourite(
    kind: kind ?? this.kind,
    id: id ?? this.id,
    name: name ?? this.name,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    addedAt: addedAt ?? this.addedAt,
    state: state ?? this.state,
  );
  SavedFavourite copyWithCompanion(FavouritesCompanion data) {
    return SavedFavourite(
      kind: data.kind.present ? data.kind.value : this.kind,
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      state: data.state.present ? data.state.value : this.state,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SavedFavourite(')
          ..write('kind: $kind, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('addedAt: $addedAt, ')
          ..write('state: $state')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(kind, id, name, coverUrl, addedAt, state);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SavedFavourite &&
          other.kind == this.kind &&
          other.id == this.id &&
          other.name == this.name &&
          other.coverUrl == this.coverUrl &&
          other.addedAt == this.addedAt &&
          other.state == this.state);
}

class FavouritesCompanion extends UpdateCompanion<SavedFavourite> {
  final Value<FavouriteKind> kind;
  final Value<int> id;
  final Value<String> name;
  final Value<String?> coverUrl;
  final Value<DateTime> addedAt;
  final Value<FavouriteState> state;
  final Value<int> rowid;
  const FavouritesCompanion({
    this.kind = const Value.absent(),
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.state = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FavouritesCompanion.insert({
    required FavouriteKind kind,
    required int id,
    required String name,
    this.coverUrl = const Value.absent(),
    required DateTime addedAt,
    required FavouriteState state,
    this.rowid = const Value.absent(),
  }) : kind = Value(kind),
       id = Value(id),
       name = Value(name),
       addedAt = Value(addedAt),
       state = Value(state);
  static Insertable<SavedFavourite> custom({
    Expression<String>? kind,
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? coverUrl,
    Expression<DateTime>? addedAt,
    Expression<String>? state,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (kind != null) 'kind': kind,
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (addedAt != null) 'added_at': addedAt,
      if (state != null) 'state': state,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FavouritesCompanion copyWith({
    Value<FavouriteKind>? kind,
    Value<int>? id,
    Value<String>? name,
    Value<String?>? coverUrl,
    Value<DateTime>? addedAt,
    Value<FavouriteState>? state,
    Value<int>? rowid,
  }) {
    return FavouritesCompanion(
      kind: kind ?? this.kind,
      id: id ?? this.id,
      name: name ?? this.name,
      coverUrl: coverUrl ?? this.coverUrl,
      addedAt: addedAt ?? this.addedAt,
      state: state ?? this.state,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (kind.present) {
      map['kind'] = Variable<String>(
        $FavouritesTable.$converterkind.toSql(kind.value),
      );
    }
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(
        $FavouritesTable.$converterstate.toSql(state.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FavouritesCompanion(')
          ..write('kind: $kind, ')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('addedAt: $addedAt, ')
          ..write('state: $state, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NotesTable extends Notes with TableInfo<$NotesTable, TitleNote> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta(
    'entryId',
  );
  @override
  late final GeneratedColumn<String> entryId = GeneratedColumn<String>(
    'entry_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [sourceId, entryId, body, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<TitleNote> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('entry_id')) {
      context.handle(
        _entryIdMeta,
        entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entryIdMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId, entryId};
  @override
  TitleNote map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TitleNote(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entry_id'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $NotesTable createAlias(String alias) {
    return $NotesTable(attachedDatabase, alias);
  }
}

class TitleNote extends DataClass implements Insertable<TitleNote> {
  final String sourceId;
  final String entryId;
  final String body;
  final DateTime updatedAt;
  const TitleNote({
    required this.sourceId,
    required this.entryId,
    required this.body,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['entry_id'] = Variable<String>(entryId);
    map['body'] = Variable<String>(body);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  NotesCompanion toCompanion(bool nullToAbsent) {
    return NotesCompanion(
      sourceId: Value(sourceId),
      entryId: Value(entryId),
      body: Value(body),
      updatedAt: Value(updatedAt),
    );
  }

  factory TitleNote.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TitleNote(
      sourceId: serializer.fromJson<String>(json['sourceId']),
      entryId: serializer.fromJson<String>(json['entryId']),
      body: serializer.fromJson<String>(json['body']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceId': serializer.toJson<String>(sourceId),
      'entryId': serializer.toJson<String>(entryId),
      'body': serializer.toJson<String>(body),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  TitleNote copyWith({
    String? sourceId,
    String? entryId,
    String? body,
    DateTime? updatedAt,
  }) => TitleNote(
    sourceId: sourceId ?? this.sourceId,
    entryId: entryId ?? this.entryId,
    body: body ?? this.body,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  TitleNote copyWithCompanion(NotesCompanion data) {
    return TitleNote(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
      body: data.body.present ? data.body.value : this.body,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TitleNote(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('body: $body, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(sourceId, entryId, body, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TitleNote &&
          other.sourceId == this.sourceId &&
          other.entryId == this.entryId &&
          other.body == this.body &&
          other.updatedAt == this.updatedAt);
}

class NotesCompanion extends UpdateCompanion<TitleNote> {
  final Value<String> sourceId;
  final Value<String> entryId;
  final Value<String> body;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const NotesCompanion({
    this.sourceId = const Value.absent(),
    this.entryId = const Value.absent(),
    this.body = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NotesCompanion.insert({
    required String sourceId,
    required String entryId,
    required String body,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       entryId = Value(entryId),
       body = Value(body),
       updatedAt = Value(updatedAt);
  static Insertable<TitleNote> custom({
    Expression<String>? sourceId,
    Expression<String>? entryId,
    Expression<String>? body,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (entryId != null) 'entry_id': entryId,
      if (body != null) 'body': body,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NotesCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? entryId,
    Value<String>? body,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return NotesCompanion(
      sourceId: sourceId ?? this.sourceId,
      entryId: entryId ?? this.entryId,
      body: body ?? this.body,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<String>(entryId.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotesCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('entryId: $entryId, ')
          ..write('body: $body, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ListedTitlesTable extends ListedTitles
    with TableInfo<$ListedTitlesTable, ListedTitle> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ListedTitlesTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumnWithTypeConverter<MediaType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<MediaType>($ListedTitlesTable.$convertertype);
  static const VerificationMeta _anilistIdMeta = const VerificationMeta(
    'anilistId',
  );
  @override
  late final GeneratedColumn<int> anilistId = GeneratedColumn<int>(
    'anilist_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ListStatus, String> status =
      GeneratedColumn<String>(
        'status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ListStatus>($ListedTitlesTable.$converterstatus);
  static const VerificationMeta _progressMeta = const VerificationMeta(
    'progress',
  );
  @override
  late final GeneratedColumn<int> progress = GeneratedColumn<int>(
    'progress',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _volumesMeta = const VerificationMeta(
    'volumes',
  );
  @override
  late final GeneratedColumn<int> volumes = GeneratedColumn<int>(
    'volumes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scoreMeta = const VerificationMeta('score');
  @override
  late final GeneratedColumn<int> score = GeneratedColumn<int>(
    'score',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repeatsMeta = const VerificationMeta(
    'repeats',
  );
  @override
  late final GeneratedColumn<int> repeats = GeneratedColumn<int>(
    'repeats',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedOnMeta = const VerificationMeta(
    'startedOn',
  );
  @override
  late final GeneratedColumn<DateTime> startedOn = GeneratedColumn<DateTime>(
    'started_on',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _finishedOnMeta = const VerificationMeta(
    'finishedOn',
  );
  @override
  late final GeneratedColumn<DateTime> finishedOn = GeneratedColumn<DateTime>(
    'finished_on',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mediaMeta = const VerificationMeta('media');
  @override
  late final GeneratedColumn<String> media = GeneratedColumn<String>(
    'media',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mediaAtMeta = const VerificationMeta(
    'mediaAt',
  );
  @override
  late final GeneratedColumn<DateTime> mediaAt = GeneratedColumn<DateTime>(
    'media_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    type,
    anilistId,
    status,
    progress,
    volumes,
    score,
    repeats,
    startedOn,
    finishedOn,
    notes,
    media,
    mediaAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'listed_titles';
  @override
  VerificationContext validateIntegrity(
    Insertable<ListedTitle> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('anilist_id')) {
      context.handle(
        _anilistIdMeta,
        anilistId.isAcceptableOrUnknown(data['anilist_id']!, _anilistIdMeta),
      );
    } else if (isInserting) {
      context.missing(_anilistIdMeta);
    }
    if (data.containsKey('progress')) {
      context.handle(
        _progressMeta,
        progress.isAcceptableOrUnknown(data['progress']!, _progressMeta),
      );
    } else if (isInserting) {
      context.missing(_progressMeta);
    }
    if (data.containsKey('volumes')) {
      context.handle(
        _volumesMeta,
        volumes.isAcceptableOrUnknown(data['volumes']!, _volumesMeta),
      );
    } else if (isInserting) {
      context.missing(_volumesMeta);
    }
    if (data.containsKey('score')) {
      context.handle(
        _scoreMeta,
        score.isAcceptableOrUnknown(data['score']!, _scoreMeta),
      );
    } else if (isInserting) {
      context.missing(_scoreMeta);
    }
    if (data.containsKey('repeats')) {
      context.handle(
        _repeatsMeta,
        repeats.isAcceptableOrUnknown(data['repeats']!, _repeatsMeta),
      );
    } else if (isInserting) {
      context.missing(_repeatsMeta);
    }
    if (data.containsKey('started_on')) {
      context.handle(
        _startedOnMeta,
        startedOn.isAcceptableOrUnknown(data['started_on']!, _startedOnMeta),
      );
    }
    if (data.containsKey('finished_on')) {
      context.handle(
        _finishedOnMeta,
        finishedOn.isAcceptableOrUnknown(data['finished_on']!, _finishedOnMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    } else if (isInserting) {
      context.missing(_notesMeta);
    }
    if (data.containsKey('media')) {
      context.handle(
        _mediaMeta,
        media.isAcceptableOrUnknown(data['media']!, _mediaMeta),
      );
    }
    if (data.containsKey('media_at')) {
      context.handle(
        _mediaAtMeta,
        mediaAt.isAcceptableOrUnknown(data['media_at']!, _mediaAtMeta),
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
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {type, anilistId};
  @override
  ListedTitle map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ListedTitle(
      type: $ListedTitlesTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      anilistId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}anilist_id'],
      )!,
      status: $ListedTitlesTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}status'],
        )!,
      ),
      progress: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}progress'],
      )!,
      volumes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}volumes'],
      )!,
      score: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}score'],
      )!,
      repeats: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}repeats'],
      )!,
      startedOn: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_on'],
      ),
      finishedOn: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}finished_on'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      media: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media'],
      ),
      mediaAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}media_at'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ListedTitlesTable createAlias(String alias) {
    return $ListedTitlesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<MediaType, String, String> $convertertype =
      const EnumNameConverter<MediaType>(MediaType.values);
  static JsonTypeConverter2<ListStatus, String, String> $converterstatus =
      const EnumNameConverter<ListStatus>(ListStatus.values);
}

class ListedTitle extends DataClass implements Insertable<ListedTitle> {
  final MediaType type;
  final int anilistId;
  final ListStatus status;
  final int progress;
  final int volumes;
  final int score;
  final int repeats;
  final DateTime? startedOn;
  final DateTime? finishedOn;
  final String notes;

  /// JSON of what the catalogue said about the title, and when.
  final String? media;
  final DateTime? mediaAt;
  final DateTime updatedAt;
  const ListedTitle({
    required this.type,
    required this.anilistId,
    required this.status,
    required this.progress,
    required this.volumes,
    required this.score,
    required this.repeats,
    this.startedOn,
    this.finishedOn,
    required this.notes,
    this.media,
    this.mediaAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    {
      map['type'] = Variable<String>(
        $ListedTitlesTable.$convertertype.toSql(type),
      );
    }
    map['anilist_id'] = Variable<int>(anilistId);
    {
      map['status'] = Variable<String>(
        $ListedTitlesTable.$converterstatus.toSql(status),
      );
    }
    map['progress'] = Variable<int>(progress);
    map['volumes'] = Variable<int>(volumes);
    map['score'] = Variable<int>(score);
    map['repeats'] = Variable<int>(repeats);
    if (!nullToAbsent || startedOn != null) {
      map['started_on'] = Variable<DateTime>(startedOn);
    }
    if (!nullToAbsent || finishedOn != null) {
      map['finished_on'] = Variable<DateTime>(finishedOn);
    }
    map['notes'] = Variable<String>(notes);
    if (!nullToAbsent || media != null) {
      map['media'] = Variable<String>(media);
    }
    if (!nullToAbsent || mediaAt != null) {
      map['media_at'] = Variable<DateTime>(mediaAt);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ListedTitlesCompanion toCompanion(bool nullToAbsent) {
    return ListedTitlesCompanion(
      type: Value(type),
      anilistId: Value(anilistId),
      status: Value(status),
      progress: Value(progress),
      volumes: Value(volumes),
      score: Value(score),
      repeats: Value(repeats),
      startedOn: startedOn == null && nullToAbsent
          ? const Value.absent()
          : Value(startedOn),
      finishedOn: finishedOn == null && nullToAbsent
          ? const Value.absent()
          : Value(finishedOn),
      notes: Value(notes),
      media: media == null && nullToAbsent
          ? const Value.absent()
          : Value(media),
      mediaAt: mediaAt == null && nullToAbsent
          ? const Value.absent()
          : Value(mediaAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ListedTitle.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ListedTitle(
      type: $ListedTitlesTable.$convertertype.fromJson(
        serializer.fromJson<String>(json['type']),
      ),
      anilistId: serializer.fromJson<int>(json['anilistId']),
      status: $ListedTitlesTable.$converterstatus.fromJson(
        serializer.fromJson<String>(json['status']),
      ),
      progress: serializer.fromJson<int>(json['progress']),
      volumes: serializer.fromJson<int>(json['volumes']),
      score: serializer.fromJson<int>(json['score']),
      repeats: serializer.fromJson<int>(json['repeats']),
      startedOn: serializer.fromJson<DateTime?>(json['startedOn']),
      finishedOn: serializer.fromJson<DateTime?>(json['finishedOn']),
      notes: serializer.fromJson<String>(json['notes']),
      media: serializer.fromJson<String?>(json['media']),
      mediaAt: serializer.fromJson<DateTime?>(json['mediaAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'type': serializer.toJson<String>(
        $ListedTitlesTable.$convertertype.toJson(type),
      ),
      'anilistId': serializer.toJson<int>(anilistId),
      'status': serializer.toJson<String>(
        $ListedTitlesTable.$converterstatus.toJson(status),
      ),
      'progress': serializer.toJson<int>(progress),
      'volumes': serializer.toJson<int>(volumes),
      'score': serializer.toJson<int>(score),
      'repeats': serializer.toJson<int>(repeats),
      'startedOn': serializer.toJson<DateTime?>(startedOn),
      'finishedOn': serializer.toJson<DateTime?>(finishedOn),
      'notes': serializer.toJson<String>(notes),
      'media': serializer.toJson<String?>(media),
      'mediaAt': serializer.toJson<DateTime?>(mediaAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  ListedTitle copyWith({
    MediaType? type,
    int? anilistId,
    ListStatus? status,
    int? progress,
    int? volumes,
    int? score,
    int? repeats,
    Value<DateTime?> startedOn = const Value.absent(),
    Value<DateTime?> finishedOn = const Value.absent(),
    String? notes,
    Value<String?> media = const Value.absent(),
    Value<DateTime?> mediaAt = const Value.absent(),
    DateTime? updatedAt,
  }) => ListedTitle(
    type: type ?? this.type,
    anilistId: anilistId ?? this.anilistId,
    status: status ?? this.status,
    progress: progress ?? this.progress,
    volumes: volumes ?? this.volumes,
    score: score ?? this.score,
    repeats: repeats ?? this.repeats,
    startedOn: startedOn.present ? startedOn.value : this.startedOn,
    finishedOn: finishedOn.present ? finishedOn.value : this.finishedOn,
    notes: notes ?? this.notes,
    media: media.present ? media.value : this.media,
    mediaAt: mediaAt.present ? mediaAt.value : this.mediaAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ListedTitle copyWithCompanion(ListedTitlesCompanion data) {
    return ListedTitle(
      type: data.type.present ? data.type.value : this.type,
      anilistId: data.anilistId.present ? data.anilistId.value : this.anilistId,
      status: data.status.present ? data.status.value : this.status,
      progress: data.progress.present ? data.progress.value : this.progress,
      volumes: data.volumes.present ? data.volumes.value : this.volumes,
      score: data.score.present ? data.score.value : this.score,
      repeats: data.repeats.present ? data.repeats.value : this.repeats,
      startedOn: data.startedOn.present ? data.startedOn.value : this.startedOn,
      finishedOn: data.finishedOn.present
          ? data.finishedOn.value
          : this.finishedOn,
      notes: data.notes.present ? data.notes.value : this.notes,
      media: data.media.present ? data.media.value : this.media,
      mediaAt: data.mediaAt.present ? data.mediaAt.value : this.mediaAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ListedTitle(')
          ..write('type: $type, ')
          ..write('anilistId: $anilistId, ')
          ..write('status: $status, ')
          ..write('progress: $progress, ')
          ..write('volumes: $volumes, ')
          ..write('score: $score, ')
          ..write('repeats: $repeats, ')
          ..write('startedOn: $startedOn, ')
          ..write('finishedOn: $finishedOn, ')
          ..write('notes: $notes, ')
          ..write('media: $media, ')
          ..write('mediaAt: $mediaAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    type,
    anilistId,
    status,
    progress,
    volumes,
    score,
    repeats,
    startedOn,
    finishedOn,
    notes,
    media,
    mediaAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ListedTitle &&
          other.type == this.type &&
          other.anilistId == this.anilistId &&
          other.status == this.status &&
          other.progress == this.progress &&
          other.volumes == this.volumes &&
          other.score == this.score &&
          other.repeats == this.repeats &&
          other.startedOn == this.startedOn &&
          other.finishedOn == this.finishedOn &&
          other.notes == this.notes &&
          other.media == this.media &&
          other.mediaAt == this.mediaAt &&
          other.updatedAt == this.updatedAt);
}

class ListedTitlesCompanion extends UpdateCompanion<ListedTitle> {
  final Value<MediaType> type;
  final Value<int> anilistId;
  final Value<ListStatus> status;
  final Value<int> progress;
  final Value<int> volumes;
  final Value<int> score;
  final Value<int> repeats;
  final Value<DateTime?> startedOn;
  final Value<DateTime?> finishedOn;
  final Value<String> notes;
  final Value<String?> media;
  final Value<DateTime?> mediaAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ListedTitlesCompanion({
    this.type = const Value.absent(),
    this.anilistId = const Value.absent(),
    this.status = const Value.absent(),
    this.progress = const Value.absent(),
    this.volumes = const Value.absent(),
    this.score = const Value.absent(),
    this.repeats = const Value.absent(),
    this.startedOn = const Value.absent(),
    this.finishedOn = const Value.absent(),
    this.notes = const Value.absent(),
    this.media = const Value.absent(),
    this.mediaAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ListedTitlesCompanion.insert({
    required MediaType type,
    required int anilistId,
    required ListStatus status,
    required int progress,
    required int volumes,
    required int score,
    required int repeats,
    this.startedOn = const Value.absent(),
    this.finishedOn = const Value.absent(),
    required String notes,
    this.media = const Value.absent(),
    this.mediaAt = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : type = Value(type),
       anilistId = Value(anilistId),
       status = Value(status),
       progress = Value(progress),
       volumes = Value(volumes),
       score = Value(score),
       repeats = Value(repeats),
       notes = Value(notes),
       updatedAt = Value(updatedAt);
  static Insertable<ListedTitle> custom({
    Expression<String>? type,
    Expression<int>? anilistId,
    Expression<String>? status,
    Expression<int>? progress,
    Expression<int>? volumes,
    Expression<int>? score,
    Expression<int>? repeats,
    Expression<DateTime>? startedOn,
    Expression<DateTime>? finishedOn,
    Expression<String>? notes,
    Expression<String>? media,
    Expression<DateTime>? mediaAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (type != null) 'type': type,
      if (anilistId != null) 'anilist_id': anilistId,
      if (status != null) 'status': status,
      if (progress != null) 'progress': progress,
      if (volumes != null) 'volumes': volumes,
      if (score != null) 'score': score,
      if (repeats != null) 'repeats': repeats,
      if (startedOn != null) 'started_on': startedOn,
      if (finishedOn != null) 'finished_on': finishedOn,
      if (notes != null) 'notes': notes,
      if (media != null) 'media': media,
      if (mediaAt != null) 'media_at': mediaAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ListedTitlesCompanion copyWith({
    Value<MediaType>? type,
    Value<int>? anilistId,
    Value<ListStatus>? status,
    Value<int>? progress,
    Value<int>? volumes,
    Value<int>? score,
    Value<int>? repeats,
    Value<DateTime?>? startedOn,
    Value<DateTime?>? finishedOn,
    Value<String>? notes,
    Value<String?>? media,
    Value<DateTime?>? mediaAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return ListedTitlesCompanion(
      type: type ?? this.type,
      anilistId: anilistId ?? this.anilistId,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      volumes: volumes ?? this.volumes,
      score: score ?? this.score,
      repeats: repeats ?? this.repeats,
      startedOn: startedOn ?? this.startedOn,
      finishedOn: finishedOn ?? this.finishedOn,
      notes: notes ?? this.notes,
      media: media ?? this.media,
      mediaAt: mediaAt ?? this.mediaAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (type.present) {
      map['type'] = Variable<String>(
        $ListedTitlesTable.$convertertype.toSql(type.value),
      );
    }
    if (anilistId.present) {
      map['anilist_id'] = Variable<int>(anilistId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(
        $ListedTitlesTable.$converterstatus.toSql(status.value),
      );
    }
    if (progress.present) {
      map['progress'] = Variable<int>(progress.value);
    }
    if (volumes.present) {
      map['volumes'] = Variable<int>(volumes.value);
    }
    if (score.present) {
      map['score'] = Variable<int>(score.value);
    }
    if (repeats.present) {
      map['repeats'] = Variable<int>(repeats.value);
    }
    if (startedOn.present) {
      map['started_on'] = Variable<DateTime>(startedOn.value);
    }
    if (finishedOn.present) {
      map['finished_on'] = Variable<DateTime>(finishedOn.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (media.present) {
      map['media'] = Variable<String>(media.value);
    }
    if (mediaAt.present) {
      map['media_at'] = Variable<DateTime>(mediaAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ListedTitlesCompanion(')
          ..write('type: $type, ')
          ..write('anilistId: $anilistId, ')
          ..write('status: $status, ')
          ..write('progress: $progress, ')
          ..write('volumes: $volumes, ')
          ..write('score: $score, ')
          ..write('repeats: $repeats, ')
          ..write('startedOn: $startedOn, ')
          ..write('finishedOn: $finishedOn, ')
          ..write('notes: $notes, ')
          ..write('media: $media, ')
          ..write('mediaAt: $mediaAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PreferencesTable extends Preferences
    with TableInfo<$PreferencesTable, Preference> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PreferencesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'preferences';
  @override
  VerificationContext validateIntegrity(
    Insertable<Preference> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  Preference map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Preference(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $PreferencesTable createAlias(String alias) {
    return $PreferencesTable(attachedDatabase, alias);
  }
}

class Preference extends DataClass implements Insertable<Preference> {
  final String key;
  final String value;
  const Preference({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  PreferencesCompanion toCompanion(bool nullToAbsent) {
    return PreferencesCompanion(key: Value(key), value: Value(value));
  }

  factory Preference.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Preference(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  Preference copyWith({String? key, String? value}) =>
      Preference(key: key ?? this.key, value: value ?? this.value);
  Preference copyWithCompanion(PreferencesCompanion data) {
    return Preference(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Preference(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Preference &&
          other.key == this.key &&
          other.value == this.value);
}

class PreferencesCompanion extends UpdateCompanion<Preference> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const PreferencesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PreferencesCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<Preference> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PreferencesCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return PreferencesCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PreferencesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $RepositoriesTable repositories = $RepositoriesTable(this);
  late final $ExtensionsTable extensions = $ExtensionsTable(this);
  late final $TitlesTable titles = $TitlesTable(this);
  late final $ProgressTable progress = $ProgressTable(this);
  late final $LinksTable links = $LinksTable(this);
  late final $PendingUpdatesTable pendingUpdates = $PendingUpdatesTable(this);
  late final $CategoriesTable categories = $CategoriesTable(this);
  late final $CategoryEntriesTable categoryEntries = $CategoryEntriesTable(
    this,
  );
  late final $DownloadsTable downloads = $DownloadsTable(this);
  late final $BookmarksTable bookmarks = $BookmarksTable(this);
  late final $FollowsTable follows = $FollowsTable(this);
  late final $ReleaseMarksTable releaseMarks = $ReleaseMarksTable(this);
  late final $ReleasesTable releases = $ReleasesTable(this);
  late final $NoticesTable notices = $NoticesTable(this);
  late final $FavouritesTable favourites = $FavouritesTable(this);
  late final $NotesTable notes = $NotesTable(this);
  late final $ListedTitlesTable listedTitles = $ListedTitlesTable(this);
  late final $PreferencesTable preferences = $PreferencesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    repositories,
    extensions,
    titles,
    progress,
    links,
    pendingUpdates,
    categories,
    categoryEntries,
    downloads,
    bookmarks,
    follows,
    releaseMarks,
    releases,
    notices,
    favourites,
    notes,
    listedTitles,
    preferences,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'categories',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('category_entries', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$RepositoriesTableCreateCompanionBuilder =
    RepositoriesCompanion Function({
      required String url,
      required String name,
      Value<int> rowid,
    });
typedef $$RepositoriesTableUpdateCompanionBuilder =
    RepositoriesCompanion Function({
      Value<String> url,
      Value<String> name,
      Value<int> rowid,
    });

class $$RepositoriesTableFilterComposer
    extends Composer<_$AppDatabase, $RepositoriesTable> {
  $$RepositoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RepositoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $RepositoriesTable> {
  $$RepositoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RepositoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RepositoriesTable> {
  $$RepositoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);
}

class $$RepositoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RepositoriesTable,
          Repository,
          $$RepositoriesTableFilterComposer,
          $$RepositoriesTableOrderingComposer,
          $$RepositoriesTableAnnotationComposer,
          $$RepositoriesTableCreateCompanionBuilder,
          $$RepositoriesTableUpdateCompanionBuilder,
          (
            Repository,
            BaseReferences<_$AppDatabase, $RepositoriesTable, Repository>,
          ),
          Repository,
          PrefetchHooks Function()
        > {
  $$RepositoriesTableTableManager(_$AppDatabase db, $RepositoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RepositoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RepositoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RepositoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> url = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => RepositoriesCompanion(url: url, name: name, rowid: rowid),
          createCompanionCallback:
              ({
                required String url,
                required String name,
                Value<int> rowid = const Value.absent(),
              }) => RepositoriesCompanion.insert(
                url: url,
                name: name,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RepositoriesTable, Repository>(table),
                  BaseReferences<_$AppDatabase, $RepositoriesTable, Repository>(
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

typedef $$RepositoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RepositoriesTable,
      Repository,
      $$RepositoriesTableFilterComposer,
      $$RepositoriesTableOrderingComposer,
      $$RepositoriesTableAnnotationComposer,
      $$RepositoriesTableCreateCompanionBuilder,
      $$RepositoriesTableUpdateCompanionBuilder,
      (
        Repository,
        BaseReferences<_$AppDatabase, $RepositoriesTable, Repository>,
      ),
      Repository,
      PrefetchHooks Function()
    >;
typedef $$ExtensionsTableCreateCompanionBuilder = ExtensionsCompanion Function({
  required String id,
  required String manifest,
  required String script,
  required String repositoryUrl,
  Value<String> settings,
  Value<bool> enabled,
  Value<int> rowid,
});
typedef $$ExtensionsTableUpdateCompanionBuilder = ExtensionsCompanion Function({
  Value<String> id,
  Value<String> manifest,
  Value<String> script,
  Value<String> repositoryUrl,
  Value<String> settings,
  Value<bool> enabled,
  Value<int> rowid,
});

class $$ExtensionsTableFilterComposer
    extends Composer<_$AppDatabase, $ExtensionsTable> {
  $$ExtensionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get manifest => $composableBuilder(
    column: $table.manifest,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get script => $composableBuilder(
    column: $table.script,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get repositoryUrl => $composableBuilder(
    column: $table.repositoryUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get settings => $composableBuilder(
    column: $table.settings,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ExtensionsTableOrderingComposer
    extends Composer<_$AppDatabase, $ExtensionsTable> {
  $$ExtensionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get manifest => $composableBuilder(
    column: $table.manifest,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get script => $composableBuilder(
    column: $table.script,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get repositoryUrl => $composableBuilder(
    column: $table.repositoryUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get settings => $composableBuilder(
    column: $table.settings,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ExtensionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExtensionsTable> {
  $$ExtensionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get manifest =>
      $composableBuilder(column: $table.manifest, builder: (column) => column);

  GeneratedColumn<String> get script =>
      $composableBuilder(column: $table.script, builder: (column) => column);

  GeneratedColumn<String> get repositoryUrl => $composableBuilder(
    column: $table.repositoryUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get settings =>
      $composableBuilder(column: $table.settings, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);
}

class $$ExtensionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExtensionsTable,
          Extension,
          $$ExtensionsTableFilterComposer,
          $$ExtensionsTableOrderingComposer,
          $$ExtensionsTableAnnotationComposer,
          $$ExtensionsTableCreateCompanionBuilder,
          $$ExtensionsTableUpdateCompanionBuilder,
          (
            Extension,
            BaseReferences<_$AppDatabase, $ExtensionsTable, Extension>,
          ),
          Extension,
          PrefetchHooks Function()
        > {
  $$ExtensionsTableTableManager(_$AppDatabase db, $ExtensionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExtensionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExtensionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExtensionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> manifest = const Value.absent(),
                Value<String> script = const Value.absent(),
                Value<String> repositoryUrl = const Value.absent(),
                Value<String> settings = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExtensionsCompanion(
                id: id,
                manifest: manifest,
                script: script,
                repositoryUrl: repositoryUrl,
                settings: settings,
                enabled: enabled,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String manifest,
                required String script,
                required String repositoryUrl,
                Value<String> settings = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExtensionsCompanion.insert(
                id: id,
                manifest: manifest,
                script: script,
                repositoryUrl: repositoryUrl,
                settings: settings,
                enabled: enabled,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExtensionsTable, Extension>(table),
                  BaseReferences<_$AppDatabase, $ExtensionsTable, Extension>(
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

typedef $$ExtensionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExtensionsTable,
      Extension,
      $$ExtensionsTableFilterComposer,
      $$ExtensionsTableOrderingComposer,
      $$ExtensionsTableAnnotationComposer,
      $$ExtensionsTableCreateCompanionBuilder,
      $$ExtensionsTableUpdateCompanionBuilder,
      (Extension, BaseReferences<_$AppDatabase, $ExtensionsTable, Extension>),
      Extension,
      PrefetchHooks Function()
    >;
typedef $$TitlesTableCreateCompanionBuilder = TitlesCompanion Function({
  required String sourceId,
  required String entryId,
  required MediaType type,
  required String name,
  Value<String?> coverUrl,
  Value<String> coverHeaders,
  Value<DateTime?> savedAt,
  Value<int> rowid,
});
typedef $$TitlesTableUpdateCompanionBuilder = TitlesCompanion Function({
  Value<String> sourceId,
  Value<String> entryId,
  Value<MediaType> type,
  Value<String> name,
  Value<String?> coverUrl,
  Value<String> coverHeaders,
  Value<DateTime?> savedAt,
  Value<int> rowid,
});

class $$TitlesTableFilterComposer
    extends Composer<_$AppDatabase, $TitlesTable> {
  $$TitlesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MediaType, MediaType, String> get type =>
      $composableBuilder(
        column: $table.type,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverHeaders => $composableBuilder(
    column: $table.coverHeaders,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get savedAt => $composableBuilder(
    column: $table.savedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TitlesTableOrderingComposer
    extends Composer<_$AppDatabase, $TitlesTable> {
  $$TitlesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverHeaders => $composableBuilder(
    column: $table.coverHeaders,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get savedAt => $composableBuilder(
    column: $table.savedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TitlesTableAnnotationComposer
    extends Composer<_$AppDatabase, $TitlesTable> {
  $$TitlesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MediaType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get coverHeaders => $composableBuilder(
    column: $table.coverHeaders,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get savedAt =>
      $composableBuilder(column: $table.savedAt, builder: (column) => column);
}

class $$TitlesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TitlesTable,
          SavedTitle,
          $$TitlesTableFilterComposer,
          $$TitlesTableOrderingComposer,
          $$TitlesTableAnnotationComposer,
          $$TitlesTableCreateCompanionBuilder,
          $$TitlesTableUpdateCompanionBuilder,
          (SavedTitle, BaseReferences<_$AppDatabase, $TitlesTable, SavedTitle>),
          SavedTitle,
          PrefetchHooks Function()
        > {
  $$TitlesTableTableManager(_$AppDatabase db, $TitlesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TitlesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TitlesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TitlesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> entryId = const Value.absent(),
                Value<MediaType> type = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String> coverHeaders = const Value.absent(),
                Value<DateTime?> savedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TitlesCompanion(
                sourceId: sourceId,
                entryId: entryId,
                type: type,
                name: name,
                coverUrl: coverUrl,
                coverHeaders: coverHeaders,
                savedAt: savedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String entryId,
                required MediaType type,
                required String name,
                Value<String?> coverUrl = const Value.absent(),
                Value<String> coverHeaders = const Value.absent(),
                Value<DateTime?> savedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TitlesCompanion.insert(
                sourceId: sourceId,
                entryId: entryId,
                type: type,
                name: name,
                coverUrl: coverUrl,
                coverHeaders: coverHeaders,
                savedAt: savedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TitlesTable, SavedTitle>(table),
                  BaseReferences<_$AppDatabase, $TitlesTable, SavedTitle>(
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

typedef $$TitlesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TitlesTable,
      SavedTitle,
      $$TitlesTableFilterComposer,
      $$TitlesTableOrderingComposer,
      $$TitlesTableAnnotationComposer,
      $$TitlesTableCreateCompanionBuilder,
      $$TitlesTableUpdateCompanionBuilder,
      (SavedTitle, BaseReferences<_$AppDatabase, $TitlesTable, SavedTitle>),
      SavedTitle,
      PrefetchHooks Function()
    >;
typedef $$ProgressTableCreateCompanionBuilder = ProgressCompanion Function({
  required String sourceId,
  required String entryId,
  required String unitId,
  required String unitTitle,
  required int position,
  required int total,
  required bool completed,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$ProgressTableUpdateCompanionBuilder = ProgressCompanion Function({
  Value<String> sourceId,
  Value<String> entryId,
  Value<String> unitId,
  Value<String> unitTitle,
  Value<int> position,
  Value<int> total,
  Value<bool> completed,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$ProgressTableFilterComposer
    extends Composer<_$AppDatabase, $ProgressTable> {
  $$ProgressTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unitId => $composableBuilder(
    column: $table.unitId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unitTitle => $composableBuilder(
    column: $table.unitTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get total => $composableBuilder(
    column: $table.total,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProgressTableOrderingComposer
    extends Composer<_$AppDatabase, $ProgressTable> {
  $$ProgressTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unitId => $composableBuilder(
    column: $table.unitId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unitTitle => $composableBuilder(
    column: $table.unitTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get total => $composableBuilder(
    column: $table.total,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProgressTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProgressTable> {
  $$ProgressTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => column);

  GeneratedColumn<String> get unitId =>
      $composableBuilder(column: $table.unitId, builder: (column) => column);

  GeneratedColumn<String> get unitTitle =>
      $composableBuilder(column: $table.unitTitle, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get total =>
      $composableBuilder(column: $table.total, builder: (column) => column);

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ProgressTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProgressTable,
          UnitProgress,
          $$ProgressTableFilterComposer,
          $$ProgressTableOrderingComposer,
          $$ProgressTableAnnotationComposer,
          $$ProgressTableCreateCompanionBuilder,
          $$ProgressTableUpdateCompanionBuilder,
          (
            UnitProgress,
            BaseReferences<_$AppDatabase, $ProgressTable, UnitProgress>,
          ),
          UnitProgress,
          PrefetchHooks Function()
        > {
  $$ProgressTableTableManager(_$AppDatabase db, $ProgressTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProgressTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProgressTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProgressTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> entryId = const Value.absent(),
                Value<String> unitId = const Value.absent(),
                Value<String> unitTitle = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> total = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgressCompanion(
                sourceId: sourceId,
                entryId: entryId,
                unitId: unitId,
                unitTitle: unitTitle,
                position: position,
                total: total,
                completed: completed,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String entryId,
                required String unitId,
                required String unitTitle,
                required int position,
                required int total,
                required bool completed,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ProgressCompanion.insert(
                sourceId: sourceId,
                entryId: entryId,
                unitId: unitId,
                unitTitle: unitTitle,
                position: position,
                total: total,
                completed: completed,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProgressTable, UnitProgress>(table),
                  BaseReferences<_$AppDatabase, $ProgressTable, UnitProgress>(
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

typedef $$ProgressTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProgressTable,
      UnitProgress,
      $$ProgressTableFilterComposer,
      $$ProgressTableOrderingComposer,
      $$ProgressTableAnnotationComposer,
      $$ProgressTableCreateCompanionBuilder,
      $$ProgressTableUpdateCompanionBuilder,
      (
        UnitProgress,
        BaseReferences<_$AppDatabase, $ProgressTable, UnitProgress>,
      ),
      UnitProgress,
      PrefetchHooks Function()
    >;
typedef $$LinksTableCreateCompanionBuilder = LinksCompanion Function({
  required String sourceId,
  required String entryId,
  required MediaType type,
  required int anilistId,
  Value<int?> malId,
  required DateTime chosenAt,
  Value<int> rowid,
});
typedef $$LinksTableUpdateCompanionBuilder = LinksCompanion Function({
  Value<String> sourceId,
  Value<String> entryId,
  Value<MediaType> type,
  Value<int> anilistId,
  Value<int?> malId,
  Value<DateTime> chosenAt,
  Value<int> rowid,
});

class $$LinksTableFilterComposer extends Composer<_$AppDatabase, $LinksTable> {
  $$LinksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MediaType, MediaType, String> get type =>
      $composableBuilder(
        column: $table.type,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get anilistId => $composableBuilder(
    column: $table.anilistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get malId => $composableBuilder(
    column: $table.malId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get chosenAt => $composableBuilder(
    column: $table.chosenAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LinksTableOrderingComposer
    extends Composer<_$AppDatabase, $LinksTable> {
  $$LinksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get anilistId => $composableBuilder(
    column: $table.anilistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get malId => $composableBuilder(
    column: $table.malId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get chosenAt => $composableBuilder(
    column: $table.chosenAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LinksTableAnnotationComposer
    extends Composer<_$AppDatabase, $LinksTable> {
  $$LinksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MediaType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get anilistId =>
      $composableBuilder(column: $table.anilistId, builder: (column) => column);

  GeneratedColumn<int> get malId =>
      $composableBuilder(column: $table.malId, builder: (column) => column);

  GeneratedColumn<DateTime> get chosenAt =>
      $composableBuilder(column: $table.chosenAt, builder: (column) => column);
}

class $$LinksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LinksTable,
          TitleLink,
          $$LinksTableFilterComposer,
          $$LinksTableOrderingComposer,
          $$LinksTableAnnotationComposer,
          $$LinksTableCreateCompanionBuilder,
          $$LinksTableUpdateCompanionBuilder,
          (TitleLink, BaseReferences<_$AppDatabase, $LinksTable, TitleLink>),
          TitleLink,
          PrefetchHooks Function()
        > {
  $$LinksTableTableManager(_$AppDatabase db, $LinksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LinksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LinksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LinksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> entryId = const Value.absent(),
                Value<MediaType> type = const Value.absent(),
                Value<int> anilistId = const Value.absent(),
                Value<int?> malId = const Value.absent(),
                Value<DateTime> chosenAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LinksCompanion(
                sourceId: sourceId,
                entryId: entryId,
                type: type,
                anilistId: anilistId,
                malId: malId,
                chosenAt: chosenAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String entryId,
                required MediaType type,
                required int anilistId,
                Value<int?> malId = const Value.absent(),
                required DateTime chosenAt,
                Value<int> rowid = const Value.absent(),
              }) => LinksCompanion.insert(
                sourceId: sourceId,
                entryId: entryId,
                type: type,
                anilistId: anilistId,
                malId: malId,
                chosenAt: chosenAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LinksTable, TitleLink>(table),
                  BaseReferences<_$AppDatabase, $LinksTable, TitleLink>(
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

typedef $$LinksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LinksTable,
      TitleLink,
      $$LinksTableFilterComposer,
      $$LinksTableOrderingComposer,
      $$LinksTableAnnotationComposer,
      $$LinksTableCreateCompanionBuilder,
      $$LinksTableUpdateCompanionBuilder,
      (TitleLink, BaseReferences<_$AppDatabase, $LinksTable, TitleLink>),
      TitleLink,
      PrefetchHooks Function()
    >;
typedef $$PendingUpdatesTableCreateCompanionBuilder =
    PendingUpdatesCompanion Function({
      required String trackerId,
      required MediaType type,
      required int mediaId,
      required int progress,
      Value<int?> backTo,
      Value<int?> backFrom,
      Value<int> rowid,
    });
typedef $$PendingUpdatesTableUpdateCompanionBuilder =
    PendingUpdatesCompanion Function({
      Value<String> trackerId,
      Value<MediaType> type,
      Value<int> mediaId,
      Value<int> progress,
      Value<int?> backTo,
      Value<int?> backFrom,
      Value<int> rowid,
    });

class $$PendingUpdatesTableFilterComposer
    extends Composer<_$AppDatabase, $PendingUpdatesTable> {
  $$PendingUpdatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get trackerId => $composableBuilder(
    column: $table.trackerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MediaType, MediaType, String> get type =>
      $composableBuilder(
        column: $table.type,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get mediaId => $composableBuilder(
    column: $table.mediaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get backTo => $composableBuilder(
    column: $table.backTo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get backFrom => $composableBuilder(
    column: $table.backFrom,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PendingUpdatesTableOrderingComposer
    extends Composer<_$AppDatabase, $PendingUpdatesTable> {
  $$PendingUpdatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get trackerId => $composableBuilder(
    column: $table.trackerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mediaId => $composableBuilder(
    column: $table.mediaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get backTo => $composableBuilder(
    column: $table.backTo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get backFrom => $composableBuilder(
    column: $table.backFrom,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PendingUpdatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PendingUpdatesTable> {
  $$PendingUpdatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get trackerId =>
      $composableBuilder(column: $table.trackerId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MediaType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get mediaId =>
      $composableBuilder(column: $table.mediaId, builder: (column) => column);

  GeneratedColumn<int> get progress =>
      $composableBuilder(column: $table.progress, builder: (column) => column);

  GeneratedColumn<int> get backTo =>
      $composableBuilder(column: $table.backTo, builder: (column) => column);

  GeneratedColumn<int> get backFrom =>
      $composableBuilder(column: $table.backFrom, builder: (column) => column);
}

class $$PendingUpdatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PendingUpdatesTable,
          PendingUpdate,
          $$PendingUpdatesTableFilterComposer,
          $$PendingUpdatesTableOrderingComposer,
          $$PendingUpdatesTableAnnotationComposer,
          $$PendingUpdatesTableCreateCompanionBuilder,
          $$PendingUpdatesTableUpdateCompanionBuilder,
          (
            PendingUpdate,
            BaseReferences<_$AppDatabase, $PendingUpdatesTable, PendingUpdate>,
          ),
          PendingUpdate,
          PrefetchHooks Function()
        > {
  $$PendingUpdatesTableTableManager(
    _$AppDatabase db,
    $PendingUpdatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PendingUpdatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PendingUpdatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PendingUpdatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> trackerId = const Value.absent(),
                Value<MediaType> type = const Value.absent(),
                Value<int> mediaId = const Value.absent(),
                Value<int> progress = const Value.absent(),
                Value<int?> backTo = const Value.absent(),
                Value<int?> backFrom = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PendingUpdatesCompanion(
                trackerId: trackerId,
                type: type,
                mediaId: mediaId,
                progress: progress,
                backTo: backTo,
                backFrom: backFrom,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackerId,
                required MediaType type,
                required int mediaId,
                required int progress,
                Value<int?> backTo = const Value.absent(),
                Value<int?> backFrom = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PendingUpdatesCompanion.insert(
                trackerId: trackerId,
                type: type,
                mediaId: mediaId,
                progress: progress,
                backTo: backTo,
                backFrom: backFrom,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PendingUpdatesTable, PendingUpdate>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PendingUpdatesTable,
                    PendingUpdate
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PendingUpdatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PendingUpdatesTable,
      PendingUpdate,
      $$PendingUpdatesTableFilterComposer,
      $$PendingUpdatesTableOrderingComposer,
      $$PendingUpdatesTableAnnotationComposer,
      $$PendingUpdatesTableCreateCompanionBuilder,
      $$PendingUpdatesTableUpdateCompanionBuilder,
      (
        PendingUpdate,
        BaseReferences<_$AppDatabase, $PendingUpdatesTable, PendingUpdate>,
      ),
      PendingUpdate,
      PrefetchHooks Function()
    >;
typedef $$CategoriesTableCreateCompanionBuilder = CategoriesCompanion Function({
  Value<int> id,
  required String name,
  required int position,
});
typedef $$CategoriesTableUpdateCompanionBuilder = CategoriesCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<int> position,
});

final class $$CategoriesTableReferences
    extends BaseReferences<_$AppDatabase, $CategoriesTable, Category> {
  $$CategoriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$CategoryEntriesTable, List<CategoryEntry>>
  _categoryEntriesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.categoryEntries,
    aliasName: 'categories__id__category_entries__category_id',
  );

  $$CategoryEntriesTableProcessedTableManager get categoryEntriesRefs {
    final manager = $$CategoryEntriesTableTableManager(
      $_db,
      $_db.categoryEntries,
    ).filter((f) => f.categoryId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _categoryEntriesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> categoryEntriesRefs(
    Expression<bool> Function($$CategoryEntriesTableFilterComposer f) f,
  ) {
    final $$CategoryEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.categoryEntries,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryEntriesTableFilterComposer(
            $db: $db,
            $table: $db.categoryEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  Expression<T> categoryEntriesRefs<T extends Object>(
    Expression<T> Function($$CategoryEntriesTableAnnotationComposer a) f,
  ) {
    final $$CategoryEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.categoryEntries,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.categoryEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CategoriesTable,
          Category,
          $$CategoriesTableFilterComposer,
          $$CategoriesTableOrderingComposer,
          $$CategoriesTableAnnotationComposer,
          $$CategoriesTableCreateCompanionBuilder,
          $$CategoriesTableUpdateCompanionBuilder,
          (Category, $$CategoriesTableReferences),
          Category,
          PrefetchHooks Function({bool categoryEntriesRefs})
        > {
  $$CategoriesTableTableManager(_$AppDatabase db, $CategoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<int> position = const Value.absent(),
          }) => CategoriesCompanion(id: id, name: name, position: position),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required int position,
              }) => CategoriesCompanion.insert(
                id: id,
                name: name,
                position: position,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoriesTable, Category>(table),
                  $$CategoriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({categoryEntriesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (categoryEntriesRefs) db.categoryEntries,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (categoryEntriesRefs)
                    await $_getPrefetchedDataByColumns<
                      Category,
                      $CategoriesTable,
                      CategoryEntry,
                      $CategoryEntriesTable
                    >(
                      currentTable: table,
                      referencedTable: $$CategoriesTableReferences
                          ._categoryEntriesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$CategoriesTableReferences(
                            db,
                            table,
                            p0,
                          ).categoryEntriesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'category_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$CategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CategoriesTable,
      Category,
      $$CategoriesTableFilterComposer,
      $$CategoriesTableOrderingComposer,
      $$CategoriesTableAnnotationComposer,
      $$CategoriesTableCreateCompanionBuilder,
      $$CategoriesTableUpdateCompanionBuilder,
      (Category, $$CategoriesTableReferences),
      Category,
      PrefetchHooks Function({bool categoryEntriesRefs})
    >;
typedef $$CategoryEntriesTableCreateCompanionBuilder =
    CategoryEntriesCompanion Function({
      required int categoryId,
      required String sourceId,
      required String entryId,
      Value<int> rowid,
    });
typedef $$CategoryEntriesTableUpdateCompanionBuilder =
    CategoryEntriesCompanion Function({
      Value<int> categoryId,
      Value<String> sourceId,
      Value<String> entryId,
      Value<int> rowid,
    });

final class $$CategoryEntriesTableReferences
    extends
        BaseReferences<_$AppDatabase, $CategoryEntriesTable, CategoryEntry> {
  $$CategoryEntriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $CategoriesTable _categoryIdTable(_$AppDatabase db) => db.categories
      .createAlias('category_entries__category_id__categories__id');

  $$CategoriesTableProcessedTableManager get categoryId {
    final $_column = $_itemColumn<int>('category_id')!;

    final manager = $$CategoriesTableTableManager(
      $_db,
      $_db.categories,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$CategoryEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $CategoryEntriesTable> {
  $$CategoryEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnFilters(column),
  );

  $$CategoriesTableFilterComposer get categoryId {
    final $$CategoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableFilterComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CategoryEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CategoryEntriesTable> {
  $$CategoryEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnOrderings(column),
  );

  $$CategoriesTableOrderingComposer get categoryId {
    final $$CategoriesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableOrderingComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CategoryEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CategoryEntriesTable> {
  $$CategoryEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => column);

  $$CategoriesTableAnnotationComposer get categoryId {
    final $$CategoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CategoryEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CategoryEntriesTable,
          CategoryEntry,
          $$CategoryEntriesTableFilterComposer,
          $$CategoryEntriesTableOrderingComposer,
          $$CategoryEntriesTableAnnotationComposer,
          $$CategoryEntriesTableCreateCompanionBuilder,
          $$CategoryEntriesTableUpdateCompanionBuilder,
          (CategoryEntry, $$CategoryEntriesTableReferences),
          CategoryEntry,
          PrefetchHooks Function({bool categoryId})
        > {
  $$CategoryEntriesTableTableManager(
    _$AppDatabase db,
    $CategoryEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoryEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoryEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoryEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> categoryId = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> entryId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoryEntriesCompanion(
                categoryId: categoryId,
                sourceId: sourceId,
                entryId: entryId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int categoryId,
                required String sourceId,
                required String entryId,
                Value<int> rowid = const Value.absent(),
              }) => CategoryEntriesCompanion.insert(
                categoryId: categoryId,
                sourceId: sourceId,
                entryId: entryId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoryEntriesTable, CategoryEntry>(table),
                  $$CategoryEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({categoryId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (categoryId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.categoryId,
                        referencedTable: $$CategoryEntriesTableReferences
                            ._categoryIdTable(db),
                        referencedColumn: $$CategoryEntriesTableReferences
                            ._categoryIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$CategoryEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CategoryEntriesTable,
      CategoryEntry,
      $$CategoryEntriesTableFilterComposer,
      $$CategoryEntriesTableOrderingComposer,
      $$CategoryEntriesTableAnnotationComposer,
      $$CategoryEntriesTableCreateCompanionBuilder,
      $$CategoryEntriesTableUpdateCompanionBuilder,
      (CategoryEntry, $$CategoryEntriesTableReferences),
      CategoryEntry,
      PrefetchHooks Function({bool categoryId})
    >;
typedef $$DownloadsTableCreateCompanionBuilder = DownloadsCompanion Function({
  required String sourceId,
  required String entryId,
  required String unitId,
  required MediaType type,
  required String unitTitle,
  Value<double?> number,
  required DownloadState state,
  Value<int> done,
  Value<int> total,
  Value<int> bytes,
  Value<String> files,
  Value<String?> problem,
  required DateTime addedAt,
  Value<String?> folder,
  Value<String?> quality,
  Value<int> rowid,
});
typedef $$DownloadsTableUpdateCompanionBuilder = DownloadsCompanion Function({
  Value<String> sourceId,
  Value<String> entryId,
  Value<String> unitId,
  Value<MediaType> type,
  Value<String> unitTitle,
  Value<double?> number,
  Value<DownloadState> state,
  Value<int> done,
  Value<int> total,
  Value<int> bytes,
  Value<String> files,
  Value<String?> problem,
  Value<DateTime> addedAt,
  Value<String?> folder,
  Value<String?> quality,
  Value<int> rowid,
});

class $$DownloadsTableFilterComposer
    extends Composer<_$AppDatabase, $DownloadsTable> {
  $$DownloadsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unitId => $composableBuilder(
    column: $table.unitId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MediaType, MediaType, String> get type =>
      $composableBuilder(
        column: $table.type,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get unitTitle => $composableBuilder(
    column: $table.unitTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DownloadState, DownloadState, String>
  get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get done => $composableBuilder(
    column: $table.done,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get total => $composableBuilder(
    column: $table.total,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get files => $composableBuilder(
    column: $table.files,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get problem => $composableBuilder(
    column: $table.problem,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folder => $composableBuilder(
    column: $table.folder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get quality => $composableBuilder(
    column: $table.quality,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DownloadsTableOrderingComposer
    extends Composer<_$AppDatabase, $DownloadsTable> {
  $$DownloadsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unitId => $composableBuilder(
    column: $table.unitId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unitTitle => $composableBuilder(
    column: $table.unitTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get done => $composableBuilder(
    column: $table.done,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get total => $composableBuilder(
    column: $table.total,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get files => $composableBuilder(
    column: $table.files,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get problem => $composableBuilder(
    column: $table.problem,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folder => $composableBuilder(
    column: $table.folder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get quality => $composableBuilder(
    column: $table.quality,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DownloadsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DownloadsTable> {
  $$DownloadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => column);

  GeneratedColumn<String> get unitId =>
      $composableBuilder(column: $table.unitId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MediaType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get unitTitle =>
      $composableBuilder(column: $table.unitTitle, builder: (column) => column);

  GeneratedColumn<double> get number =>
      $composableBuilder(column: $table.number, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DownloadState, String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<int> get done =>
      $composableBuilder(column: $table.done, builder: (column) => column);

  GeneratedColumn<int> get total =>
      $composableBuilder(column: $table.total, builder: (column) => column);

  GeneratedColumn<int> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => column);

  GeneratedColumn<String> get files =>
      $composableBuilder(column: $table.files, builder: (column) => column);

  GeneratedColumn<String> get problem =>
      $composableBuilder(column: $table.problem, builder: (column) => column);

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<String> get folder =>
      $composableBuilder(column: $table.folder, builder: (column) => column);

  GeneratedColumn<String> get quality =>
      $composableBuilder(column: $table.quality, builder: (column) => column);
}

class $$DownloadsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DownloadsTable,
          Download,
          $$DownloadsTableFilterComposer,
          $$DownloadsTableOrderingComposer,
          $$DownloadsTableAnnotationComposer,
          $$DownloadsTableCreateCompanionBuilder,
          $$DownloadsTableUpdateCompanionBuilder,
          (Download, BaseReferences<_$AppDatabase, $DownloadsTable, Download>),
          Download,
          PrefetchHooks Function()
        > {
  $$DownloadsTableTableManager(_$AppDatabase db, $DownloadsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DownloadsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DownloadsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DownloadsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> entryId = const Value.absent(),
                Value<String> unitId = const Value.absent(),
                Value<MediaType> type = const Value.absent(),
                Value<String> unitTitle = const Value.absent(),
                Value<double?> number = const Value.absent(),
                Value<DownloadState> state = const Value.absent(),
                Value<int> done = const Value.absent(),
                Value<int> total = const Value.absent(),
                Value<int> bytes = const Value.absent(),
                Value<String> files = const Value.absent(),
                Value<String?> problem = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<String?> folder = const Value.absent(),
                Value<String?> quality = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadsCompanion(
                sourceId: sourceId,
                entryId: entryId,
                unitId: unitId,
                type: type,
                unitTitle: unitTitle,
                number: number,
                state: state,
                done: done,
                total: total,
                bytes: bytes,
                files: files,
                problem: problem,
                addedAt: addedAt,
                folder: folder,
                quality: quality,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String entryId,
                required String unitId,
                required MediaType type,
                required String unitTitle,
                Value<double?> number = const Value.absent(),
                required DownloadState state,
                Value<int> done = const Value.absent(),
                Value<int> total = const Value.absent(),
                Value<int> bytes = const Value.absent(),
                Value<String> files = const Value.absent(),
                Value<String?> problem = const Value.absent(),
                required DateTime addedAt,
                Value<String?> folder = const Value.absent(),
                Value<String?> quality = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadsCompanion.insert(
                sourceId: sourceId,
                entryId: entryId,
                unitId: unitId,
                type: type,
                unitTitle: unitTitle,
                number: number,
                state: state,
                done: done,
                total: total,
                bytes: bytes,
                files: files,
                problem: problem,
                addedAt: addedAt,
                folder: folder,
                quality: quality,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DownloadsTable, Download>(table),
                  BaseReferences<_$AppDatabase, $DownloadsTable, Download>(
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

typedef $$DownloadsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DownloadsTable,
      Download,
      $$DownloadsTableFilterComposer,
      $$DownloadsTableOrderingComposer,
      $$DownloadsTableAnnotationComposer,
      $$DownloadsTableCreateCompanionBuilder,
      $$DownloadsTableUpdateCompanionBuilder,
      (Download, BaseReferences<_$AppDatabase, $DownloadsTable, Download>),
      Download,
      PrefetchHooks Function()
    >;
typedef $$BookmarksTableCreateCompanionBuilder = BookmarksCompanion Function({
  required String sourceId,
  required String entryId,
  required String unitId,
  required DateTime addedAt,
  Value<int> rowid,
});
typedef $$BookmarksTableUpdateCompanionBuilder = BookmarksCompanion Function({
  Value<String> sourceId,
  Value<String> entryId,
  Value<String> unitId,
  Value<DateTime> addedAt,
  Value<int> rowid,
});

class $$BookmarksTableFilterComposer
    extends Composer<_$AppDatabase, $BookmarksTable> {
  $$BookmarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unitId => $composableBuilder(
    column: $table.unitId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookmarksTableOrderingComposer
    extends Composer<_$AppDatabase, $BookmarksTable> {
  $$BookmarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unitId => $composableBuilder(
    column: $table.unitId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookmarksTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookmarksTable> {
  $$BookmarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => column);

  GeneratedColumn<String> get unitId =>
      $composableBuilder(column: $table.unitId, builder: (column) => column);

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$BookmarksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookmarksTable,
          Bookmark,
          $$BookmarksTableFilterComposer,
          $$BookmarksTableOrderingComposer,
          $$BookmarksTableAnnotationComposer,
          $$BookmarksTableCreateCompanionBuilder,
          $$BookmarksTableUpdateCompanionBuilder,
          (Bookmark, BaseReferences<_$AppDatabase, $BookmarksTable, Bookmark>),
          Bookmark,
          PrefetchHooks Function()
        > {
  $$BookmarksTableTableManager(_$AppDatabase db, $BookmarksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookmarksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookmarksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookmarksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> entryId = const Value.absent(),
                Value<String> unitId = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookmarksCompanion(
                sourceId: sourceId,
                entryId: entryId,
                unitId: unitId,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String entryId,
                required String unitId,
                required DateTime addedAt,
                Value<int> rowid = const Value.absent(),
              }) => BookmarksCompanion.insert(
                sourceId: sourceId,
                entryId: entryId,
                unitId: unitId,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BookmarksTable, Bookmark>(table),
                  BaseReferences<_$AppDatabase, $BookmarksTable, Bookmark>(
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

typedef $$BookmarksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookmarksTable,
      Bookmark,
      $$BookmarksTableFilterComposer,
      $$BookmarksTableOrderingComposer,
      $$BookmarksTableAnnotationComposer,
      $$BookmarksTableCreateCompanionBuilder,
      $$BookmarksTableUpdateCompanionBuilder,
      (Bookmark, BaseReferences<_$AppDatabase, $BookmarksTable, Bookmark>),
      Bookmark,
      PrefetchHooks Function()
    >;
typedef $$FollowsTableCreateCompanionBuilder = FollowsCompanion Function({
  required MediaType type,
  required int anilistId,
  required String name,
  required bool planned,
  Value<int> rowid,
});
typedef $$FollowsTableUpdateCompanionBuilder = FollowsCompanion Function({
  Value<MediaType> type,
  Value<int> anilistId,
  Value<String> name,
  Value<bool> planned,
  Value<int> rowid,
});

class $$FollowsTableFilterComposer
    extends Composer<_$AppDatabase, $FollowsTable> {
  $$FollowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnWithTypeConverterFilters<MediaType, MediaType, String> get type =>
      $composableBuilder(
        column: $table.type,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get anilistId => $composableBuilder(
    column: $table.anilistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get planned => $composableBuilder(
    column: $table.planned,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FollowsTableOrderingComposer
    extends Composer<_$AppDatabase, $FollowsTable> {
  $$FollowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get anilistId => $composableBuilder(
    column: $table.anilistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get planned => $composableBuilder(
    column: $table.planned,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FollowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FollowsTable> {
  $$FollowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumnWithTypeConverter<MediaType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get anilistId =>
      $composableBuilder(column: $table.anilistId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<bool> get planned =>
      $composableBuilder(column: $table.planned, builder: (column) => column);
}

class $$FollowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FollowsTable,
          Follow,
          $$FollowsTableFilterComposer,
          $$FollowsTableOrderingComposer,
          $$FollowsTableAnnotationComposer,
          $$FollowsTableCreateCompanionBuilder,
          $$FollowsTableUpdateCompanionBuilder,
          (Follow, BaseReferences<_$AppDatabase, $FollowsTable, Follow>),
          Follow,
          PrefetchHooks Function()
        > {
  $$FollowsTableTableManager(_$AppDatabase db, $FollowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FollowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FollowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FollowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<MediaType> type = const Value.absent(),
                Value<int> anilistId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<bool> planned = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FollowsCompanion(
                type: type,
                anilistId: anilistId,
                name: name,
                planned: planned,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required MediaType type,
                required int anilistId,
                required String name,
                required bool planned,
                Value<int> rowid = const Value.absent(),
              }) => FollowsCompanion.insert(
                type: type,
                anilistId: anilistId,
                name: name,
                planned: planned,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FollowsTable, Follow>(table),
                  BaseReferences<_$AppDatabase, $FollowsTable, Follow>(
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

typedef $$FollowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FollowsTable,
      Follow,
      $$FollowsTableFilterComposer,
      $$FollowsTableOrderingComposer,
      $$FollowsTableAnnotationComposer,
      $$FollowsTableCreateCompanionBuilder,
      $$FollowsTableUpdateCompanionBuilder,
      (Follow, BaseReferences<_$AppDatabase, $FollowsTable, Follow>),
      Follow,
      PrefetchHooks Function()
    >;
typedef $$ReleaseMarksTableCreateCompanionBuilder =
    ReleaseMarksCompanion Function({
      required String sourceId,
      required String entryId,
      required double highest,
      required int count,
      required DateTime checkedAt,
      Value<int> rowid,
    });
typedef $$ReleaseMarksTableUpdateCompanionBuilder =
    ReleaseMarksCompanion Function({
      Value<String> sourceId,
      Value<String> entryId,
      Value<double> highest,
      Value<int> count,
      Value<DateTime> checkedAt,
      Value<int> rowid,
    });

class $$ReleaseMarksTableFilterComposer
    extends Composer<_$AppDatabase, $ReleaseMarksTable> {
  $$ReleaseMarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get highest => $composableBuilder(
    column: $table.highest,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get checkedAt => $composableBuilder(
    column: $table.checkedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReleaseMarksTableOrderingComposer
    extends Composer<_$AppDatabase, $ReleaseMarksTable> {
  $$ReleaseMarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get highest => $composableBuilder(
    column: $table.highest,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get checkedAt => $composableBuilder(
    column: $table.checkedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReleaseMarksTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReleaseMarksTable> {
  $$ReleaseMarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => column);

  GeneratedColumn<double> get highest =>
      $composableBuilder(column: $table.highest, builder: (column) => column);

  GeneratedColumn<int> get count =>
      $composableBuilder(column: $table.count, builder: (column) => column);

  GeneratedColumn<DateTime> get checkedAt =>
      $composableBuilder(column: $table.checkedAt, builder: (column) => column);
}

class $$ReleaseMarksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReleaseMarksTable,
          ReleaseMark,
          $$ReleaseMarksTableFilterComposer,
          $$ReleaseMarksTableOrderingComposer,
          $$ReleaseMarksTableAnnotationComposer,
          $$ReleaseMarksTableCreateCompanionBuilder,
          $$ReleaseMarksTableUpdateCompanionBuilder,
          (
            ReleaseMark,
            BaseReferences<_$AppDatabase, $ReleaseMarksTable, ReleaseMark>,
          ),
          ReleaseMark,
          PrefetchHooks Function()
        > {
  $$ReleaseMarksTableTableManager(_$AppDatabase db, $ReleaseMarksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReleaseMarksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReleaseMarksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReleaseMarksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> entryId = const Value.absent(),
                Value<double> highest = const Value.absent(),
                Value<int> count = const Value.absent(),
                Value<DateTime> checkedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReleaseMarksCompanion(
                sourceId: sourceId,
                entryId: entryId,
                highest: highest,
                count: count,
                checkedAt: checkedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String entryId,
                required double highest,
                required int count,
                required DateTime checkedAt,
                Value<int> rowid = const Value.absent(),
              }) => ReleaseMarksCompanion.insert(
                sourceId: sourceId,
                entryId: entryId,
                highest: highest,
                count: count,
                checkedAt: checkedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReleaseMarksTable, ReleaseMark>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ReleaseMarksTable,
                    ReleaseMark
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReleaseMarksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReleaseMarksTable,
      ReleaseMark,
      $$ReleaseMarksTableFilterComposer,
      $$ReleaseMarksTableOrderingComposer,
      $$ReleaseMarksTableAnnotationComposer,
      $$ReleaseMarksTableCreateCompanionBuilder,
      $$ReleaseMarksTableUpdateCompanionBuilder,
      (
        ReleaseMark,
        BaseReferences<_$AppDatabase, $ReleaseMarksTable, ReleaseMark>,
      ),
      ReleaseMark,
      PrefetchHooks Function()
    >;
typedef $$ReleasesTableCreateCompanionBuilder = ReleasesCompanion Function({
  Value<int> id,
  required MediaType type,
  required String sourceId,
  required String entryId,
  required String name,
  Value<String?> coverUrl,
  Value<String> coverHeaders,
  required String label,
  required DateTime foundAt,
  Value<bool> seen,
});
typedef $$ReleasesTableUpdateCompanionBuilder = ReleasesCompanion Function({
  Value<int> id,
  Value<MediaType> type,
  Value<String> sourceId,
  Value<String> entryId,
  Value<String> name,
  Value<String?> coverUrl,
  Value<String> coverHeaders,
  Value<String> label,
  Value<DateTime> foundAt,
  Value<bool> seen,
});

class $$ReleasesTableFilterComposer
    extends Composer<_$AppDatabase, $ReleasesTable> {
  $$ReleasesTableFilterComposer({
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

  ColumnWithTypeConverterFilters<MediaType, MediaType, String> get type =>
      $composableBuilder(
        column: $table.type,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverHeaders => $composableBuilder(
    column: $table.coverHeaders,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get foundAt => $composableBuilder(
    column: $table.foundAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get seen => $composableBuilder(
    column: $table.seen,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReleasesTableOrderingComposer
    extends Composer<_$AppDatabase, $ReleasesTable> {
  $$ReleasesTableOrderingComposer({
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

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverHeaders => $composableBuilder(
    column: $table.coverHeaders,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get foundAt => $composableBuilder(
    column: $table.foundAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get seen => $composableBuilder(
    column: $table.seen,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReleasesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReleasesTable> {
  $$ReleasesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MediaType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get coverHeaders => $composableBuilder(
    column: $table.coverHeaders,
    builder: (column) => column,
  );

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<DateTime> get foundAt =>
      $composableBuilder(column: $table.foundAt, builder: (column) => column);

  GeneratedColumn<bool> get seen =>
      $composableBuilder(column: $table.seen, builder: (column) => column);
}

class $$ReleasesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReleasesTable,
          NewUnit,
          $$ReleasesTableFilterComposer,
          $$ReleasesTableOrderingComposer,
          $$ReleasesTableAnnotationComposer,
          $$ReleasesTableCreateCompanionBuilder,
          $$ReleasesTableUpdateCompanionBuilder,
          (NewUnit, BaseReferences<_$AppDatabase, $ReleasesTable, NewUnit>),
          NewUnit,
          PrefetchHooks Function()
        > {
  $$ReleasesTableTableManager(_$AppDatabase db, $ReleasesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReleasesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReleasesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReleasesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<MediaType> type = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> entryId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String> coverHeaders = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<DateTime> foundAt = const Value.absent(),
                Value<bool> seen = const Value.absent(),
              }) => ReleasesCompanion(
                id: id,
                type: type,
                sourceId: sourceId,
                entryId: entryId,
                name: name,
                coverUrl: coverUrl,
                coverHeaders: coverHeaders,
                label: label,
                foundAt: foundAt,
                seen: seen,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required MediaType type,
                required String sourceId,
                required String entryId,
                required String name,
                Value<String?> coverUrl = const Value.absent(),
                Value<String> coverHeaders = const Value.absent(),
                required String label,
                required DateTime foundAt,
                Value<bool> seen = const Value.absent(),
              }) => ReleasesCompanion.insert(
                id: id,
                type: type,
                sourceId: sourceId,
                entryId: entryId,
                name: name,
                coverUrl: coverUrl,
                coverHeaders: coverHeaders,
                label: label,
                foundAt: foundAt,
                seen: seen,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReleasesTable, NewUnit>(table),
                  BaseReferences<_$AppDatabase, $ReleasesTable, NewUnit>(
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

typedef $$ReleasesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReleasesTable,
      NewUnit,
      $$ReleasesTableFilterComposer,
      $$ReleasesTableOrderingComposer,
      $$ReleasesTableAnnotationComposer,
      $$ReleasesTableCreateCompanionBuilder,
      $$ReleasesTableUpdateCompanionBuilder,
      (NewUnit, BaseReferences<_$AppDatabase, $ReleasesTable, NewUnit>),
      NewUnit,
      PrefetchHooks Function()
    >;
typedef $$NoticesTableCreateCompanionBuilder = NoticesCompanion Function({
  required String id,
  required String kind,
  required String title,
  required String body,
  Value<String?> picture,
  Value<String?> link,
  Value<MediaType?> mediaType,
  Value<int?> mediaId,
  required DateTime at,
  Value<bool> seen,
  Value<int> rowid,
});
typedef $$NoticesTableUpdateCompanionBuilder = NoticesCompanion Function({
  Value<String> id,
  Value<String> kind,
  Value<String> title,
  Value<String> body,
  Value<String?> picture,
  Value<String?> link,
  Value<MediaType?> mediaType,
  Value<int?> mediaId,
  Value<DateTime> at,
  Value<bool> seen,
  Value<int> rowid,
});

class $$NoticesTableFilterComposer
    extends Composer<_$AppDatabase, $NoticesTable> {
  $$NoticesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get picture => $composableBuilder(
    column: $table.picture,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MediaType?, MediaType, String> get mediaType =>
      $composableBuilder(
        column: $table.mediaType,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get mediaId => $composableBuilder(
    column: $table.mediaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get seen => $composableBuilder(
    column: $table.seen,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NoticesTableOrderingComposer
    extends Composer<_$AppDatabase, $NoticesTable> {
  $$NoticesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get picture => $composableBuilder(
    column: $table.picture,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mediaType => $composableBuilder(
    column: $table.mediaType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mediaId => $composableBuilder(
    column: $table.mediaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get seen => $composableBuilder(
    column: $table.seen,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NoticesTableAnnotationComposer
    extends Composer<_$AppDatabase, $NoticesTable> {
  $$NoticesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get picture =>
      $composableBuilder(column: $table.picture, builder: (column) => column);

  GeneratedColumn<String> get link =>
      $composableBuilder(column: $table.link, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MediaType?, String> get mediaType =>
      $composableBuilder(column: $table.mediaType, builder: (column) => column);

  GeneratedColumn<int> get mediaId =>
      $composableBuilder(column: $table.mediaId, builder: (column) => column);

  GeneratedColumn<DateTime> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<bool> get seen =>
      $composableBuilder(column: $table.seen, builder: (column) => column);
}

class $$NoticesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NoticesTable,
          StoredNotice,
          $$NoticesTableFilterComposer,
          $$NoticesTableOrderingComposer,
          $$NoticesTableAnnotationComposer,
          $$NoticesTableCreateCompanionBuilder,
          $$NoticesTableUpdateCompanionBuilder,
          (
            StoredNotice,
            BaseReferences<_$AppDatabase, $NoticesTable, StoredNotice>,
          ),
          StoredNotice,
          PrefetchHooks Function()
        > {
  $$NoticesTableTableManager(_$AppDatabase db, $NoticesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NoticesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NoticesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NoticesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String?> picture = const Value.absent(),
                Value<String?> link = const Value.absent(),
                Value<MediaType?> mediaType = const Value.absent(),
                Value<int?> mediaId = const Value.absent(),
                Value<DateTime> at = const Value.absent(),
                Value<bool> seen = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NoticesCompanion(
                id: id,
                kind: kind,
                title: title,
                body: body,
                picture: picture,
                link: link,
                mediaType: mediaType,
                mediaId: mediaId,
                at: at,
                seen: seen,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String kind,
                required String title,
                required String body,
                Value<String?> picture = const Value.absent(),
                Value<String?> link = const Value.absent(),
                Value<MediaType?> mediaType = const Value.absent(),
                Value<int?> mediaId = const Value.absent(),
                required DateTime at,
                Value<bool> seen = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NoticesCompanion.insert(
                id: id,
                kind: kind,
                title: title,
                body: body,
                picture: picture,
                link: link,
                mediaType: mediaType,
                mediaId: mediaId,
                at: at,
                seen: seen,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NoticesTable, StoredNotice>(table),
                  BaseReferences<_$AppDatabase, $NoticesTable, StoredNotice>(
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

typedef $$NoticesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NoticesTable,
      StoredNotice,
      $$NoticesTableFilterComposer,
      $$NoticesTableOrderingComposer,
      $$NoticesTableAnnotationComposer,
      $$NoticesTableCreateCompanionBuilder,
      $$NoticesTableUpdateCompanionBuilder,
      (
        StoredNotice,
        BaseReferences<_$AppDatabase, $NoticesTable, StoredNotice>,
      ),
      StoredNotice,
      PrefetchHooks Function()
    >;
typedef $$FavouritesTableCreateCompanionBuilder = FavouritesCompanion Function({
  required FavouriteKind kind,
  required int id,
  required String name,
  Value<String?> coverUrl,
  required DateTime addedAt,
  required FavouriteState state,
  Value<int> rowid,
});
typedef $$FavouritesTableUpdateCompanionBuilder = FavouritesCompanion Function({
  Value<FavouriteKind> kind,
  Value<int> id,
  Value<String> name,
  Value<String?> coverUrl,
  Value<DateTime> addedAt,
  Value<FavouriteState> state,
  Value<int> rowid,
});

class $$FavouritesTableFilterComposer
    extends Composer<_$AppDatabase, $FavouritesTable> {
  $$FavouritesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnWithTypeConverterFilters<FavouriteKind, FavouriteKind, String>
  get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<FavouriteState, FavouriteState, String>
  get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );
}

class $$FavouritesTableOrderingComposer
    extends Composer<_$AppDatabase, $FavouritesTable> {
  $$FavouritesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FavouritesTableAnnotationComposer
    extends Composer<_$AppDatabase, $FavouritesTable> {
  $$FavouritesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumnWithTypeConverter<FavouriteKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<FavouriteState, String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);
}

class $$FavouritesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FavouritesTable,
          SavedFavourite,
          $$FavouritesTableFilterComposer,
          $$FavouritesTableOrderingComposer,
          $$FavouritesTableAnnotationComposer,
          $$FavouritesTableCreateCompanionBuilder,
          $$FavouritesTableUpdateCompanionBuilder,
          (
            SavedFavourite,
            BaseReferences<_$AppDatabase, $FavouritesTable, SavedFavourite>,
          ),
          SavedFavourite,
          PrefetchHooks Function()
        > {
  $$FavouritesTableTableManager(_$AppDatabase db, $FavouritesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FavouritesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FavouritesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FavouritesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<FavouriteKind> kind = const Value.absent(),
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<FavouriteState> state = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FavouritesCompanion(
                kind: kind,
                id: id,
                name: name,
                coverUrl: coverUrl,
                addedAt: addedAt,
                state: state,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required FavouriteKind kind,
                required int id,
                required String name,
                Value<String?> coverUrl = const Value.absent(),
                required DateTime addedAt,
                required FavouriteState state,
                Value<int> rowid = const Value.absent(),
              }) => FavouritesCompanion.insert(
                kind: kind,
                id: id,
                name: name,
                coverUrl: coverUrl,
                addedAt: addedAt,
                state: state,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FavouritesTable, SavedFavourite>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $FavouritesTable,
                    SavedFavourite
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FavouritesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FavouritesTable,
      SavedFavourite,
      $$FavouritesTableFilterComposer,
      $$FavouritesTableOrderingComposer,
      $$FavouritesTableAnnotationComposer,
      $$FavouritesTableCreateCompanionBuilder,
      $$FavouritesTableUpdateCompanionBuilder,
      (
        SavedFavourite,
        BaseReferences<_$AppDatabase, $FavouritesTable, SavedFavourite>,
      ),
      SavedFavourite,
      PrefetchHooks Function()
    >;
typedef $$NotesTableCreateCompanionBuilder = NotesCompanion Function({
  required String sourceId,
  required String entryId,
  required String body,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$NotesTableUpdateCompanionBuilder = NotesCompanion Function({
  Value<String> sourceId,
  Value<String> entryId,
  Value<String> body,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$NotesTableFilterComposer extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NotesTableOrderingComposer
    extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entryId => $composableBuilder(
    column: $table.entryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$NotesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NotesTable,
          TitleNote,
          $$NotesTableFilterComposer,
          $$NotesTableOrderingComposer,
          $$NotesTableAnnotationComposer,
          $$NotesTableCreateCompanionBuilder,
          $$NotesTableUpdateCompanionBuilder,
          (TitleNote, BaseReferences<_$AppDatabase, $NotesTable, TitleNote>),
          TitleNote,
          PrefetchHooks Function()
        > {
  $$NotesTableTableManager(_$AppDatabase db, $NotesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> entryId = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotesCompanion(
                sourceId: sourceId,
                entryId: entryId,
                body: body,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String entryId,
                required String body,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => NotesCompanion.insert(
                sourceId: sourceId,
                entryId: entryId,
                body: body,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NotesTable, TitleNote>(table),
                  BaseReferences<_$AppDatabase, $NotesTable, TitleNote>(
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

typedef $$NotesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NotesTable,
      TitleNote,
      $$NotesTableFilterComposer,
      $$NotesTableOrderingComposer,
      $$NotesTableAnnotationComposer,
      $$NotesTableCreateCompanionBuilder,
      $$NotesTableUpdateCompanionBuilder,
      (TitleNote, BaseReferences<_$AppDatabase, $NotesTable, TitleNote>),
      TitleNote,
      PrefetchHooks Function()
    >;
typedef $$ListedTitlesTableCreateCompanionBuilder =
    ListedTitlesCompanion Function({
      required MediaType type,
      required int anilistId,
      required ListStatus status,
      required int progress,
      required int volumes,
      required int score,
      required int repeats,
      Value<DateTime?> startedOn,
      Value<DateTime?> finishedOn,
      required String notes,
      Value<String?> media,
      Value<DateTime?> mediaAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$ListedTitlesTableUpdateCompanionBuilder =
    ListedTitlesCompanion Function({
      Value<MediaType> type,
      Value<int> anilistId,
      Value<ListStatus> status,
      Value<int> progress,
      Value<int> volumes,
      Value<int> score,
      Value<int> repeats,
      Value<DateTime?> startedOn,
      Value<DateTime?> finishedOn,
      Value<String> notes,
      Value<String?> media,
      Value<DateTime?> mediaAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$ListedTitlesTableFilterComposer
    extends Composer<_$AppDatabase, $ListedTitlesTable> {
  $$ListedTitlesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnWithTypeConverterFilters<MediaType, MediaType, String> get type =>
      $composableBuilder(
        column: $table.type,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get anilistId => $composableBuilder(
    column: $table.anilistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ListStatus, ListStatus, String> get status =>
      $composableBuilder(
        column: $table.status,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get volumes => $composableBuilder(
    column: $table.volumes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get score => $composableBuilder(
    column: $table.score,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repeats => $composableBuilder(
    column: $table.repeats,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedOn => $composableBuilder(
    column: $table.startedOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get finishedOn => $composableBuilder(
    column: $table.finishedOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get media => $composableBuilder(
    column: $table.media,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get mediaAt => $composableBuilder(
    column: $table.mediaAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ListedTitlesTableOrderingComposer
    extends Composer<_$AppDatabase, $ListedTitlesTable> {
  $$ListedTitlesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get anilistId => $composableBuilder(
    column: $table.anilistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get volumes => $composableBuilder(
    column: $table.volumes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get score => $composableBuilder(
    column: $table.score,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repeats => $composableBuilder(
    column: $table.repeats,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedOn => $composableBuilder(
    column: $table.startedOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get finishedOn => $composableBuilder(
    column: $table.finishedOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get media => $composableBuilder(
    column: $table.media,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get mediaAt => $composableBuilder(
    column: $table.mediaAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ListedTitlesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ListedTitlesTable> {
  $$ListedTitlesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumnWithTypeConverter<MediaType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get anilistId =>
      $composableBuilder(column: $table.anilistId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ListStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get progress =>
      $composableBuilder(column: $table.progress, builder: (column) => column);

  GeneratedColumn<int> get volumes =>
      $composableBuilder(column: $table.volumes, builder: (column) => column);

  GeneratedColumn<int> get score =>
      $composableBuilder(column: $table.score, builder: (column) => column);

  GeneratedColumn<int> get repeats =>
      $composableBuilder(column: $table.repeats, builder: (column) => column);

  GeneratedColumn<DateTime> get startedOn =>
      $composableBuilder(column: $table.startedOn, builder: (column) => column);

  GeneratedColumn<DateTime> get finishedOn => $composableBuilder(
    column: $table.finishedOn,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get media =>
      $composableBuilder(column: $table.media, builder: (column) => column);

  GeneratedColumn<DateTime> get mediaAt =>
      $composableBuilder(column: $table.mediaAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ListedTitlesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ListedTitlesTable,
          ListedTitle,
          $$ListedTitlesTableFilterComposer,
          $$ListedTitlesTableOrderingComposer,
          $$ListedTitlesTableAnnotationComposer,
          $$ListedTitlesTableCreateCompanionBuilder,
          $$ListedTitlesTableUpdateCompanionBuilder,
          (
            ListedTitle,
            BaseReferences<_$AppDatabase, $ListedTitlesTable, ListedTitle>,
          ),
          ListedTitle,
          PrefetchHooks Function()
        > {
  $$ListedTitlesTableTableManager(_$AppDatabase db, $ListedTitlesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ListedTitlesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ListedTitlesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ListedTitlesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<MediaType> type = const Value.absent(),
                Value<int> anilistId = const Value.absent(),
                Value<ListStatus> status = const Value.absent(),
                Value<int> progress = const Value.absent(),
                Value<int> volumes = const Value.absent(),
                Value<int> score = const Value.absent(),
                Value<int> repeats = const Value.absent(),
                Value<DateTime?> startedOn = const Value.absent(),
                Value<DateTime?> finishedOn = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<String?> media = const Value.absent(),
                Value<DateTime?> mediaAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ListedTitlesCompanion(
                type: type,
                anilistId: anilistId,
                status: status,
                progress: progress,
                volumes: volumes,
                score: score,
                repeats: repeats,
                startedOn: startedOn,
                finishedOn: finishedOn,
                notes: notes,
                media: media,
                mediaAt: mediaAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required MediaType type,
                required int anilistId,
                required ListStatus status,
                required int progress,
                required int volumes,
                required int score,
                required int repeats,
                Value<DateTime?> startedOn = const Value.absent(),
                Value<DateTime?> finishedOn = const Value.absent(),
                required String notes,
                Value<String?> media = const Value.absent(),
                Value<DateTime?> mediaAt = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ListedTitlesCompanion.insert(
                type: type,
                anilistId: anilistId,
                status: status,
                progress: progress,
                volumes: volumes,
                score: score,
                repeats: repeats,
                startedOn: startedOn,
                finishedOn: finishedOn,
                notes: notes,
                media: media,
                mediaAt: mediaAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ListedTitlesTable, ListedTitle>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ListedTitlesTable,
                    ListedTitle
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ListedTitlesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ListedTitlesTable,
      ListedTitle,
      $$ListedTitlesTableFilterComposer,
      $$ListedTitlesTableOrderingComposer,
      $$ListedTitlesTableAnnotationComposer,
      $$ListedTitlesTableCreateCompanionBuilder,
      $$ListedTitlesTableUpdateCompanionBuilder,
      (
        ListedTitle,
        BaseReferences<_$AppDatabase, $ListedTitlesTable, ListedTitle>,
      ),
      ListedTitle,
      PrefetchHooks Function()
    >;
typedef $$PreferencesTableCreateCompanionBuilder =
    PreferencesCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$PreferencesTableUpdateCompanionBuilder =
    PreferencesCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$PreferencesTableFilterComposer
    extends Composer<_$AppDatabase, $PreferencesTable> {
  $$PreferencesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PreferencesTableOrderingComposer
    extends Composer<_$AppDatabase, $PreferencesTable> {
  $$PreferencesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PreferencesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PreferencesTable> {
  $$PreferencesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$PreferencesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PreferencesTable,
          Preference,
          $$PreferencesTableFilterComposer,
          $$PreferencesTableOrderingComposer,
          $$PreferencesTableAnnotationComposer,
          $$PreferencesTableCreateCompanionBuilder,
          $$PreferencesTableUpdateCompanionBuilder,
          (
            Preference,
            BaseReferences<_$AppDatabase, $PreferencesTable, Preference>,
          ),
          Preference,
          PrefetchHooks Function()
        > {
  $$PreferencesTableTableManager(_$AppDatabase db, $PreferencesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PreferencesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PreferencesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PreferencesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => PreferencesCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => PreferencesCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PreferencesTable, Preference>(table),
                  BaseReferences<_$AppDatabase, $PreferencesTable, Preference>(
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

typedef $$PreferencesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PreferencesTable,
      Preference,
      $$PreferencesTableFilterComposer,
      $$PreferencesTableOrderingComposer,
      $$PreferencesTableAnnotationComposer,
      $$PreferencesTableCreateCompanionBuilder,
      $$PreferencesTableUpdateCompanionBuilder,
      (
        Preference,
        BaseReferences<_$AppDatabase, $PreferencesTable, Preference>,
      ),
      Preference,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$RepositoriesTableTableManager get repositories =>
      $$RepositoriesTableTableManager(_db, _db.repositories);
  $$ExtensionsTableTableManager get extensions =>
      $$ExtensionsTableTableManager(_db, _db.extensions);
  $$TitlesTableTableManager get titles =>
      $$TitlesTableTableManager(_db, _db.titles);
  $$ProgressTableTableManager get progress =>
      $$ProgressTableTableManager(_db, _db.progress);
  $$LinksTableTableManager get links =>
      $$LinksTableTableManager(_db, _db.links);
  $$PendingUpdatesTableTableManager get pendingUpdates =>
      $$PendingUpdatesTableTableManager(_db, _db.pendingUpdates);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db, _db.categories);
  $$CategoryEntriesTableTableManager get categoryEntries =>
      $$CategoryEntriesTableTableManager(_db, _db.categoryEntries);
  $$DownloadsTableTableManager get downloads =>
      $$DownloadsTableTableManager(_db, _db.downloads);
  $$BookmarksTableTableManager get bookmarks =>
      $$BookmarksTableTableManager(_db, _db.bookmarks);
  $$FollowsTableTableManager get follows =>
      $$FollowsTableTableManager(_db, _db.follows);
  $$ReleaseMarksTableTableManager get releaseMarks =>
      $$ReleaseMarksTableTableManager(_db, _db.releaseMarks);
  $$ReleasesTableTableManager get releases =>
      $$ReleasesTableTableManager(_db, _db.releases);
  $$NoticesTableTableManager get notices =>
      $$NoticesTableTableManager(_db, _db.notices);
  $$FavouritesTableTableManager get favourites =>
      $$FavouritesTableTableManager(_db, _db.favourites);
  $$NotesTableTableManager get notes =>
      $$NotesTableTableManager(_db, _db.notes);
  $$ListedTitlesTableTableManager get listedTitles =>
      $$ListedTitlesTableTableManager(_db, _db.listedTitles);
  $$PreferencesTableTableManager get preferences =>
      $$PreferencesTableTableManager(_db, _db.preferences);
}
