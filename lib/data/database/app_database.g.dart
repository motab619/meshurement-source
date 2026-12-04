// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $NodesTable extends Nodes with TableInfo<$NodesTable, Node> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NodesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _nodeIdMeta = const VerificationMeta('nodeId');
  @override
  late final GeneratedColumn<int> nodeId = GeneratedColumn<int>(
      'node_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'));
  static const VerificationMeta _longNameMeta =
      const VerificationMeta('longName');
  @override
  late final GeneratedColumn<String> longName = GeneratedColumn<String>(
      'long_name', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _shortNameMeta =
      const VerificationMeta('shortName');
  @override
  late final GeneratedColumn<String> shortName = GeneratedColumn<String>(
      'short_name', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _userLabelMeta =
      const VerificationMeta('userLabel');
  @override
  late final GeneratedColumn<String> userLabel = GeneratedColumn<String>(
      'user_label', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _hwModelMeta =
      const VerificationMeta('hwModel');
  @override
  late final GeneratedColumn<String> hwModel = GeneratedColumn<String>(
      'hw_model', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _firstSeenAtMeta =
      const VerificationMeta('firstSeenAt');
  @override
  late final GeneratedColumn<DateTime> firstSeenAt = GeneratedColumn<DateTime>(
      'first_seen_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _lastHeardAtMeta =
      const VerificationMeta('lastHeardAt');
  @override
  late final GeneratedColumn<DateTime> lastHeardAt = GeneratedColumn<DateTime>(
      'last_heard_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _lastLatMeta =
      const VerificationMeta('lastLat');
  @override
  late final GeneratedColumn<double> lastLat = GeneratedColumn<double>(
      'last_lat', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _lastLonMeta =
      const VerificationMeta('lastLon');
  @override
  late final GeneratedColumn<double> lastLon = GeneratedColumn<double>(
      'last_lon', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        nodeId,
        longName,
        shortName,
        userLabel,
        hwModel,
        firstSeenAt,
        lastHeardAt,
        lastLat,
        lastLon
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'nodes';
  @override
  VerificationContext validateIntegrity(Insertable<Node> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('node_id')) {
      context.handle(_nodeIdMeta,
          nodeId.isAcceptableOrUnknown(data['node_id']!, _nodeIdMeta));
    } else if (isInserting) {
      context.missing(_nodeIdMeta);
    }
    if (data.containsKey('long_name')) {
      context.handle(_longNameMeta,
          longName.isAcceptableOrUnknown(data['long_name']!, _longNameMeta));
    }
    if (data.containsKey('short_name')) {
      context.handle(_shortNameMeta,
          shortName.isAcceptableOrUnknown(data['short_name']!, _shortNameMeta));
    }
    if (data.containsKey('user_label')) {
      context.handle(_userLabelMeta,
          userLabel.isAcceptableOrUnknown(data['user_label']!, _userLabelMeta));
    }
    if (data.containsKey('hw_model')) {
      context.handle(_hwModelMeta,
          hwModel.isAcceptableOrUnknown(data['hw_model']!, _hwModelMeta));
    }
    if (data.containsKey('first_seen_at')) {
      context.handle(
          _firstSeenAtMeta,
          firstSeenAt.isAcceptableOrUnknown(
              data['first_seen_at']!, _firstSeenAtMeta));
    } else if (isInserting) {
      context.missing(_firstSeenAtMeta);
    }
    if (data.containsKey('last_heard_at')) {
      context.handle(
          _lastHeardAtMeta,
          lastHeardAt.isAcceptableOrUnknown(
              data['last_heard_at']!, _lastHeardAtMeta));
    } else if (isInserting) {
      context.missing(_lastHeardAtMeta);
    }
    if (data.containsKey('last_lat')) {
      context.handle(_lastLatMeta,
          lastLat.isAcceptableOrUnknown(data['last_lat']!, _lastLatMeta));
    }
    if (data.containsKey('last_lon')) {
      context.handle(_lastLonMeta,
          lastLon.isAcceptableOrUnknown(data['last_lon']!, _lastLonMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Node map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Node(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      nodeId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}node_id'])!,
      longName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}long_name'])!,
      shortName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}short_name'])!,
      userLabel: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_label']),
      hwModel: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}hw_model'])!,
      firstSeenAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}first_seen_at'])!,
      lastHeardAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}last_heard_at'])!,
      lastLat: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}last_lat']),
      lastLon: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}last_lon']),
    );
  }

  @override
  $NodesTable createAlias(String alias) {
    return $NodesTable(attachedDatabase, alias);
  }
}

class Node extends DataClass implements Insertable<Node> {
  final int id;
  final int nodeId;
  final String longName;
  final String shortName;
  final String? userLabel;
  final String hwModel;
  final DateTime firstSeenAt;
  final DateTime lastHeardAt;
  final double? lastLat;
  final double? lastLon;
  const Node(
      {required this.id,
      required this.nodeId,
      required this.longName,
      required this.shortName,
      this.userLabel,
      required this.hwModel,
      required this.firstSeenAt,
      required this.lastHeardAt,
      this.lastLat,
      this.lastLon});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['node_id'] = Variable<int>(nodeId);
    map['long_name'] = Variable<String>(longName);
    map['short_name'] = Variable<String>(shortName);
    if (!nullToAbsent || userLabel != null) {
      map['user_label'] = Variable<String>(userLabel);
    }
    map['hw_model'] = Variable<String>(hwModel);
    map['first_seen_at'] = Variable<DateTime>(firstSeenAt);
    map['last_heard_at'] = Variable<DateTime>(lastHeardAt);
    if (!nullToAbsent || lastLat != null) {
      map['last_lat'] = Variable<double>(lastLat);
    }
    if (!nullToAbsent || lastLon != null) {
      map['last_lon'] = Variable<double>(lastLon);
    }
    return map;
  }

  NodesCompanion toCompanion(bool nullToAbsent) {
    return NodesCompanion(
      id: Value(id),
      nodeId: Value(nodeId),
      longName: Value(longName),
      shortName: Value(shortName),
      userLabel: userLabel == null && nullToAbsent
          ? const Value.absent()
          : Value(userLabel),
      hwModel: Value(hwModel),
      firstSeenAt: Value(firstSeenAt),
      lastHeardAt: Value(lastHeardAt),
      lastLat: lastLat == null && nullToAbsent
          ? const Value.absent()
          : Value(lastLat),
      lastLon: lastLon == null && nullToAbsent
          ? const Value.absent()
          : Value(lastLon),
    );
  }

  factory Node.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Node(
      id: serializer.fromJson<int>(json['id']),
      nodeId: serializer.fromJson<int>(json['nodeId']),
      longName: serializer.fromJson<String>(json['longName']),
      shortName: serializer.fromJson<String>(json['shortName']),
      userLabel: serializer.fromJson<String?>(json['userLabel']),
      hwModel: serializer.fromJson<String>(json['hwModel']),
      firstSeenAt: serializer.fromJson<DateTime>(json['firstSeenAt']),
      lastHeardAt: serializer.fromJson<DateTime>(json['lastHeardAt']),
      lastLat: serializer.fromJson<double?>(json['lastLat']),
      lastLon: serializer.fromJson<double?>(json['lastLon']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'nodeId': serializer.toJson<int>(nodeId),
      'longName': serializer.toJson<String>(longName),
      'shortName': serializer.toJson<String>(shortName),
      'userLabel': serializer.toJson<String?>(userLabel),
      'hwModel': serializer.toJson<String>(hwModel),
      'firstSeenAt': serializer.toJson<DateTime>(firstSeenAt),
      'lastHeardAt': serializer.toJson<DateTime>(lastHeardAt),
      'lastLat': serializer.toJson<double?>(lastLat),
      'lastLon': serializer.toJson<double?>(lastLon),
    };
  }

  Node copyWith(
          {int? id,
          int? nodeId,
          String? longName,
          String? shortName,
          Value<String?> userLabel = const Value.absent(),
          String? hwModel,
          DateTime? firstSeenAt,
          DateTime? lastHeardAt,
          Value<double?> lastLat = const Value.absent(),
          Value<double?> lastLon = const Value.absent()}) =>
      Node(
        id: id ?? this.id,
        nodeId: nodeId ?? this.nodeId,
        longName: longName ?? this.longName,
        shortName: shortName ?? this.shortName,
        userLabel: userLabel.present ? userLabel.value : this.userLabel,
        hwModel: hwModel ?? this.hwModel,
        firstSeenAt: firstSeenAt ?? this.firstSeenAt,
        lastHeardAt: lastHeardAt ?? this.lastHeardAt,
        lastLat: lastLat.present ? lastLat.value : this.lastLat,
        lastLon: lastLon.present ? lastLon.value : this.lastLon,
      );
  Node copyWithCompanion(NodesCompanion data) {
    return Node(
      id: data.id.present ? data.id.value : this.id,
      nodeId: data.nodeId.present ? data.nodeId.value : this.nodeId,
      longName: data.longName.present ? data.longName.value : this.longName,
      shortName: data.shortName.present ? data.shortName.value : this.shortName,
      userLabel: data.userLabel.present ? data.userLabel.value : this.userLabel,
      hwModel: data.hwModel.present ? data.hwModel.value : this.hwModel,
      firstSeenAt:
          data.firstSeenAt.present ? data.firstSeenAt.value : this.firstSeenAt,
      lastHeardAt:
          data.lastHeardAt.present ? data.lastHeardAt.value : this.lastHeardAt,
      lastLat: data.lastLat.present ? data.lastLat.value : this.lastLat,
      lastLon: data.lastLon.present ? data.lastLon.value : this.lastLon,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Node(')
          ..write('id: $id, ')
          ..write('nodeId: $nodeId, ')
          ..write('longName: $longName, ')
          ..write('shortName: $shortName, ')
          ..write('userLabel: $userLabel, ')
          ..write('hwModel: $hwModel, ')
          ..write('firstSeenAt: $firstSeenAt, ')
          ..write('lastHeardAt: $lastHeardAt, ')
          ..write('lastLat: $lastLat, ')
          ..write('lastLon: $lastLon')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, nodeId, longName, shortName, userLabel,
      hwModel, firstSeenAt, lastHeardAt, lastLat, lastLon);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Node &&
          other.id == this.id &&
          other.nodeId == this.nodeId &&
          other.longName == this.longName &&
          other.shortName == this.shortName &&
          other.userLabel == this.userLabel &&
          other.hwModel == this.hwModel &&
          other.firstSeenAt == this.firstSeenAt &&
          other.lastHeardAt == this.lastHeardAt &&
          other.lastLat == this.lastLat &&
          other.lastLon == this.lastLon);
}

class NodesCompanion extends UpdateCompanion<Node> {
  final Value<int> id;
  final Value<int> nodeId;
  final Value<String> longName;
  final Value<String> shortName;
  final Value<String?> userLabel;
  final Value<String> hwModel;
  final Value<DateTime> firstSeenAt;
  final Value<DateTime> lastHeardAt;
  final Value<double?> lastLat;
  final Value<double?> lastLon;
  const NodesCompanion({
    this.id = const Value.absent(),
    this.nodeId = const Value.absent(),
    this.longName = const Value.absent(),
    this.shortName = const Value.absent(),
    this.userLabel = const Value.absent(),
    this.hwModel = const Value.absent(),
    this.firstSeenAt = const Value.absent(),
    this.lastHeardAt = const Value.absent(),
    this.lastLat = const Value.absent(),
    this.lastLon = const Value.absent(),
  });
  NodesCompanion.insert({
    this.id = const Value.absent(),
    required int nodeId,
    this.longName = const Value.absent(),
    this.shortName = const Value.absent(),
    this.userLabel = const Value.absent(),
    this.hwModel = const Value.absent(),
    required DateTime firstSeenAt,
    required DateTime lastHeardAt,
    this.lastLat = const Value.absent(),
    this.lastLon = const Value.absent(),
  })  : nodeId = Value(nodeId),
        firstSeenAt = Value(firstSeenAt),
        lastHeardAt = Value(lastHeardAt);
  static Insertable<Node> custom({
    Expression<int>? id,
    Expression<int>? nodeId,
    Expression<String>? longName,
    Expression<String>? shortName,
    Expression<String>? userLabel,
    Expression<String>? hwModel,
    Expression<DateTime>? firstSeenAt,
    Expression<DateTime>? lastHeardAt,
    Expression<double>? lastLat,
    Expression<double>? lastLon,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nodeId != null) 'node_id': nodeId,
      if (longName != null) 'long_name': longName,
      if (shortName != null) 'short_name': shortName,
      if (userLabel != null) 'user_label': userLabel,
      if (hwModel != null) 'hw_model': hwModel,
      if (firstSeenAt != null) 'first_seen_at': firstSeenAt,
      if (lastHeardAt != null) 'last_heard_at': lastHeardAt,
      if (lastLat != null) 'last_lat': lastLat,
      if (lastLon != null) 'last_lon': lastLon,
    });
  }

  NodesCompanion copyWith(
      {Value<int>? id,
      Value<int>? nodeId,
      Value<String>? longName,
      Value<String>? shortName,
      Value<String?>? userLabel,
      Value<String>? hwModel,
      Value<DateTime>? firstSeenAt,
      Value<DateTime>? lastHeardAt,
      Value<double?>? lastLat,
      Value<double?>? lastLon}) {
    return NodesCompanion(
      id: id ?? this.id,
      nodeId: nodeId ?? this.nodeId,
      longName: longName ?? this.longName,
      shortName: shortName ?? this.shortName,
      userLabel: userLabel ?? this.userLabel,
      hwModel: hwModel ?? this.hwModel,
      firstSeenAt: firstSeenAt ?? this.firstSeenAt,
      lastHeardAt: lastHeardAt ?? this.lastHeardAt,
      lastLat: lastLat ?? this.lastLat,
      lastLon: lastLon ?? this.lastLon,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (nodeId.present) {
      map['node_id'] = Variable<int>(nodeId.value);
    }
    if (longName.present) {
      map['long_name'] = Variable<String>(longName.value);
    }
    if (shortName.present) {
      map['short_name'] = Variable<String>(shortName.value);
    }
    if (userLabel.present) {
      map['user_label'] = Variable<String>(userLabel.value);
    }
    if (hwModel.present) {
      map['hw_model'] = Variable<String>(hwModel.value);
    }
    if (firstSeenAt.present) {
      map['first_seen_at'] = Variable<DateTime>(firstSeenAt.value);
    }
    if (lastHeardAt.present) {
      map['last_heard_at'] = Variable<DateTime>(lastHeardAt.value);
    }
    if (lastLat.present) {
      map['last_lat'] = Variable<double>(lastLat.value);
    }
    if (lastLon.present) {
      map['last_lon'] = Variable<double>(lastLon.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NodesCompanion(')
          ..write('id: $id, ')
          ..write('nodeId: $nodeId, ')
          ..write('longName: $longName, ')
          ..write('shortName: $shortName, ')
          ..write('userLabel: $userLabel, ')
          ..write('hwModel: $hwModel, ')
          ..write('firstSeenAt: $firstSeenAt, ')
          ..write('lastHeardAt: $lastHeardAt, ')
          ..write('lastLat: $lastLat, ')
          ..write('lastLon: $lastLon')
          ..write(')'))
        .toString();
  }
}

class $CoverageMapsTable extends CoverageMaps
    with TableInfo<$CoverageMapsTable, CoverageMap> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CoverageMapsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _baseNodeIdMeta =
      const VerificationMeta('baseNodeId');
  @override
  late final GeneratedColumn<int> baseNodeId = GeneratedColumn<int>(
      'base_node_id', aliasedName, true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES nodes (id)'));
  static const VerificationMeta _baseLatMeta =
      const VerificationMeta('baseLat');
  @override
  late final GeneratedColumn<double> baseLat = GeneratedColumn<double>(
      'base_lat', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _baseLonMeta =
      const VerificationMeta('baseLon');
  @override
  late final GeneratedColumn<double> baseLon = GeneratedColumn<double>(
      'base_lon', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _descriptionMeta =
      const VerificationMeta('description');
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
      'description', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _colorMetricMeta =
      const VerificationMeta('colorMetric');
  @override
  late final GeneratedColumn<String> colorMetric = GeneratedColumn<String>(
      'color_metric', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('snr'));
  static const VerificationMeta _signalDirectionMeta =
      const VerificationMeta('signalDirection');
  @override
  late final GeneratedColumn<String> signalDirection = GeneratedColumn<String>(
      'signal_direction', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('rx'));
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
      'kind', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('base'));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        name,
        baseNodeId,
        baseLat,
        baseLon,
        createdAt,
        description,
        colorMetric,
        signalDirection,
        kind
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'coverage_maps';
  @override
  VerificationContext validateIntegrity(Insertable<CoverageMap> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('base_node_id')) {
      context.handle(
          _baseNodeIdMeta,
          baseNodeId.isAcceptableOrUnknown(
              data['base_node_id']!, _baseNodeIdMeta));
    }
    if (data.containsKey('base_lat')) {
      context.handle(_baseLatMeta,
          baseLat.isAcceptableOrUnknown(data['base_lat']!, _baseLatMeta));
    }
    if (data.containsKey('base_lon')) {
      context.handle(_baseLonMeta,
          baseLon.isAcceptableOrUnknown(data['base_lon']!, _baseLonMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
          _descriptionMeta,
          description.isAcceptableOrUnknown(
              data['description']!, _descriptionMeta));
    }
    if (data.containsKey('color_metric')) {
      context.handle(
          _colorMetricMeta,
          colorMetric.isAcceptableOrUnknown(
              data['color_metric']!, _colorMetricMeta));
    }
    if (data.containsKey('signal_direction')) {
      context.handle(
          _signalDirectionMeta,
          signalDirection.isAcceptableOrUnknown(
              data['signal_direction']!, _signalDirectionMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CoverageMap map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CoverageMap(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      baseNodeId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}base_node_id']),
      baseLat: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}base_lat']),
      baseLon: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}base_lon']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      description: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}description'])!,
      colorMetric: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}color_metric'])!,
      signalDirection: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}signal_direction'])!,
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
    );
  }

  @override
  $CoverageMapsTable createAlias(String alias) {
    return $CoverageMapsTable(attachedDatabase, alias);
  }
}

class CoverageMap extends DataClass implements Insertable<CoverageMap> {
  final int id;
  final String name;

  /// Base radio of maps made before schema v8. A map is a place; the base
  /// radio belongs to each session (`Sessions.baseNodeId`), so new maps
  /// leave this null. Old sessions without their own base fall back to it.
  final int? baseNodeId;

  /// Where the base stands for this map (schema v8). Null until known.
  final double? baseLat;
  final double? baseLon;
  final DateTime createdAt;
  final String description;
  final String colorMetric;
  final String signalDirection;

  /// What the map is (schema v15): `base` (a place with a base node, the
  /// default) or `network` (Network Mode drives: no base; its sessions
  /// listen to the mesh the mobile is on). `MapKind`.
  final String kind;
  const CoverageMap(
      {required this.id,
      required this.name,
      this.baseNodeId,
      this.baseLat,
      this.baseLon,
      required this.createdAt,
      required this.description,
      required this.colorMetric,
      required this.signalDirection,
      required this.kind});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || baseNodeId != null) {
      map['base_node_id'] = Variable<int>(baseNodeId);
    }
    if (!nullToAbsent || baseLat != null) {
      map['base_lat'] = Variable<double>(baseLat);
    }
    if (!nullToAbsent || baseLon != null) {
      map['base_lon'] = Variable<double>(baseLon);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['description'] = Variable<String>(description);
    map['color_metric'] = Variable<String>(colorMetric);
    map['signal_direction'] = Variable<String>(signalDirection);
    map['kind'] = Variable<String>(kind);
    return map;
  }

  CoverageMapsCompanion toCompanion(bool nullToAbsent) {
    return CoverageMapsCompanion(
      id: Value(id),
      name: Value(name),
      baseNodeId: baseNodeId == null && nullToAbsent
          ? const Value.absent()
          : Value(baseNodeId),
      baseLat: baseLat == null && nullToAbsent
          ? const Value.absent()
          : Value(baseLat),
      baseLon: baseLon == null && nullToAbsent
          ? const Value.absent()
          : Value(baseLon),
      createdAt: Value(createdAt),
      description: Value(description),
      colorMetric: Value(colorMetric),
      signalDirection: Value(signalDirection),
      kind: Value(kind),
    );
  }

  factory CoverageMap.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CoverageMap(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      baseNodeId: serializer.fromJson<int?>(json['baseNodeId']),
      baseLat: serializer.fromJson<double?>(json['baseLat']),
      baseLon: serializer.fromJson<double?>(json['baseLon']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      description: serializer.fromJson<String>(json['description']),
      colorMetric: serializer.fromJson<String>(json['colorMetric']),
      signalDirection: serializer.fromJson<String>(json['signalDirection']),
      kind: serializer.fromJson<String>(json['kind']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'baseNodeId': serializer.toJson<int?>(baseNodeId),
      'baseLat': serializer.toJson<double?>(baseLat),
      'baseLon': serializer.toJson<double?>(baseLon),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'description': serializer.toJson<String>(description),
      'colorMetric': serializer.toJson<String>(colorMetric),
      'signalDirection': serializer.toJson<String>(signalDirection),
      'kind': serializer.toJson<String>(kind),
    };
  }

  CoverageMap copyWith(
          {int? id,
          String? name,
          Value<int?> baseNodeId = const Value.absent(),
          Value<double?> baseLat = const Value.absent(),
          Value<double?> baseLon = const Value.absent(),
          DateTime? createdAt,
          String? description,
          String? colorMetric,
          String? signalDirection,
          String? kind}) =>
      CoverageMap(
        id: id ?? this.id,
        name: name ?? this.name,
        baseNodeId: baseNodeId.present ? baseNodeId.value : this.baseNodeId,
        baseLat: baseLat.present ? baseLat.value : this.baseLat,
        baseLon: baseLon.present ? baseLon.value : this.baseLon,
        createdAt: createdAt ?? this.createdAt,
        description: description ?? this.description,
        colorMetric: colorMetric ?? this.colorMetric,
        signalDirection: signalDirection ?? this.signalDirection,
        kind: kind ?? this.kind,
      );
  CoverageMap copyWithCompanion(CoverageMapsCompanion data) {
    return CoverageMap(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      baseNodeId:
          data.baseNodeId.present ? data.baseNodeId.value : this.baseNodeId,
      baseLat: data.baseLat.present ? data.baseLat.value : this.baseLat,
      baseLon: data.baseLon.present ? data.baseLon.value : this.baseLon,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      description:
          data.description.present ? data.description.value : this.description,
      colorMetric:
          data.colorMetric.present ? data.colorMetric.value : this.colorMetric,
      signalDirection: data.signalDirection.present
          ? data.signalDirection.value
          : this.signalDirection,
      kind: data.kind.present ? data.kind.value : this.kind,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CoverageMap(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('baseNodeId: $baseNodeId, ')
          ..write('baseLat: $baseLat, ')
          ..write('baseLon: $baseLon, ')
          ..write('createdAt: $createdAt, ')
          ..write('description: $description, ')
          ..write('colorMetric: $colorMetric, ')
          ..write('signalDirection: $signalDirection, ')
          ..write('kind: $kind')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, baseNodeId, baseLat, baseLon,
      createdAt, description, colorMetric, signalDirection, kind);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CoverageMap &&
          other.id == this.id &&
          other.name == this.name &&
          other.baseNodeId == this.baseNodeId &&
          other.baseLat == this.baseLat &&
          other.baseLon == this.baseLon &&
          other.createdAt == this.createdAt &&
          other.description == this.description &&
          other.colorMetric == this.colorMetric &&
          other.signalDirection == this.signalDirection &&
          other.kind == this.kind);
}

class CoverageMapsCompanion extends UpdateCompanion<CoverageMap> {
  final Value<int> id;
  final Value<String> name;
  final Value<int?> baseNodeId;
  final Value<double?> baseLat;
  final Value<double?> baseLon;
  final Value<DateTime> createdAt;
  final Value<String> description;
  final Value<String> colorMetric;
  final Value<String> signalDirection;
  final Value<String> kind;
  const CoverageMapsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.baseNodeId = const Value.absent(),
    this.baseLat = const Value.absent(),
    this.baseLon = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.description = const Value.absent(),
    this.colorMetric = const Value.absent(),
    this.signalDirection = const Value.absent(),
    this.kind = const Value.absent(),
  });
  CoverageMapsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.baseNodeId = const Value.absent(),
    this.baseLat = const Value.absent(),
    this.baseLon = const Value.absent(),
    required DateTime createdAt,
    this.description = const Value.absent(),
    this.colorMetric = const Value.absent(),
    this.signalDirection = const Value.absent(),
    this.kind = const Value.absent(),
  })  : name = Value(name),
        createdAt = Value(createdAt);
  static Insertable<CoverageMap> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? baseNodeId,
    Expression<double>? baseLat,
    Expression<double>? baseLon,
    Expression<DateTime>? createdAt,
    Expression<String>? description,
    Expression<String>? colorMetric,
    Expression<String>? signalDirection,
    Expression<String>? kind,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (baseNodeId != null) 'base_node_id': baseNodeId,
      if (baseLat != null) 'base_lat': baseLat,
      if (baseLon != null) 'base_lon': baseLon,
      if (createdAt != null) 'created_at': createdAt,
      if (description != null) 'description': description,
      if (colorMetric != null) 'color_metric': colorMetric,
      if (signalDirection != null) 'signal_direction': signalDirection,
      if (kind != null) 'kind': kind,
    });
  }

  CoverageMapsCompanion copyWith(
      {Value<int>? id,
      Value<String>? name,
      Value<int?>? baseNodeId,
      Value<double?>? baseLat,
      Value<double?>? baseLon,
      Value<DateTime>? createdAt,
      Value<String>? description,
      Value<String>? colorMetric,
      Value<String>? signalDirection,
      Value<String>? kind}) {
    return CoverageMapsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      baseNodeId: baseNodeId ?? this.baseNodeId,
      baseLat: baseLat ?? this.baseLat,
      baseLon: baseLon ?? this.baseLon,
      createdAt: createdAt ?? this.createdAt,
      description: description ?? this.description,
      colorMetric: colorMetric ?? this.colorMetric,
      signalDirection: signalDirection ?? this.signalDirection,
      kind: kind ?? this.kind,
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
    if (baseNodeId.present) {
      map['base_node_id'] = Variable<int>(baseNodeId.value);
    }
    if (baseLat.present) {
      map['base_lat'] = Variable<double>(baseLat.value);
    }
    if (baseLon.present) {
      map['base_lon'] = Variable<double>(baseLon.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (colorMetric.present) {
      map['color_metric'] = Variable<String>(colorMetric.value);
    }
    if (signalDirection.present) {
      map['signal_direction'] = Variable<String>(signalDirection.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CoverageMapsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('baseNodeId: $baseNodeId, ')
          ..write('baseLat: $baseLat, ')
          ..write('baseLon: $baseLon, ')
          ..write('createdAt: $createdAt, ')
          ..write('description: $description, ')
          ..write('colorMetric: $colorMetric, ')
          ..write('signalDirection: $signalDirection, ')
          ..write('kind: $kind')
          ..write(')'))
        .toString();
  }
}

class $SessionsTable extends Sessions with TableInfo<$SessionsTable, Session> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _coverageMapIdMeta =
      const VerificationMeta('coverageMapId');
  @override
  late final GeneratedColumn<int> coverageMapId = GeneratedColumn<int>(
      'coverage_map_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES coverage_maps (id)'));
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _startedAtMeta =
      const VerificationMeta('startedAt');
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
      'started_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _endedAtMeta =
      const VerificationMeta('endedAt');
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
      'ended_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _isActiveMeta =
      const VerificationMeta('isActive');
  @override
  late final GeneratedColumn<bool> isActive = GeneratedColumn<bool>(
      'is_active', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_active" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _remoteNodeIdMeta =
      const VerificationMeta('remoteNodeId');
  @override
  late final GeneratedColumn<int> remoteNodeId = GeneratedColumn<int>(
      'remote_node_id', aliasedName, true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES nodes (id)'));
  static const VerificationMeta _baseNodeIdMeta =
      const VerificationMeta('baseNodeId');
  @override
  late final GeneratedColumn<int> baseNodeId = GeneratedColumn<int>(
      'base_node_id', aliasedName, true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES nodes (id)'));
  static const VerificationMeta _hwAntennaMeta =
      const VerificationMeta('hwAntenna');
  @override
  late final GeneratedColumn<String> hwAntenna = GeneratedColumn<String>(
      'hw_antenna', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _hwNodeModelMeta =
      const VerificationMeta('hwNodeModel');
  @override
  late final GeneratedColumn<String> hwNodeModel = GeneratedColumn<String>(
      'hw_node_model', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _hwNotesMeta =
      const VerificationMeta('hwNotes');
  @override
  late final GeneratedColumn<String> hwNotes = GeneratedColumn<String>(
      'hw_notes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _loraPresetMeta =
      const VerificationMeta('loraPreset');
  @override
  late final GeneratedColumn<String> loraPreset = GeneratedColumn<String>(
      'lora_preset', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _protocolMeta =
      const VerificationMeta('protocol');
  @override
  late final GeneratedColumn<String> protocol = GeneratedColumn<String>(
      'protocol', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('meshtastic'));
  static const VerificationMeta _pingIntervalSecMeta =
      const VerificationMeta('pingIntervalSec');
  @override
  late final GeneratedColumn<int> pingIntervalSec = GeneratedColumn<int>(
      'ping_interval_sec', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _packetAirtimeMsMeta =
      const VerificationMeta('packetAirtimeMs');
  @override
  late final GeneratedColumn<double> packetAirtimeMs = GeneratedColumn<double>(
      'packet_airtime_ms', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _mobileRigIdMeta =
      const VerificationMeta('mobileRigId');
  @override
  late final GeneratedColumn<int> mobileRigId = GeneratedColumn<int>(
      'mobile_rig_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _baseRigIdMeta =
      const VerificationMeta('baseRigId');
  @override
  late final GeneratedColumn<int> baseRigId = GeneratedColumn<int>(
      'base_rig_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _mobileRigJsonMeta =
      const VerificationMeta('mobileRigJson');
  @override
  late final GeneratedColumn<String> mobileRigJson = GeneratedColumn<String>(
      'mobile_rig_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _baseRigJsonMeta =
      const VerificationMeta('baseRigJson');
  @override
  late final GeneratedColumn<String> baseRigJson = GeneratedColumn<String>(
      'base_rig_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _radioAirUtilTxMeta =
      const VerificationMeta('radioAirUtilTx');
  @override
  late final GeneratedColumn<double> radioAirUtilTx = GeneratedColumn<double>(
      'radio_air_util_tx', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _radioChannelUtilMeta =
      const VerificationMeta('radioChannelUtil');
  @override
  late final GeneratedColumn<double> radioChannelUtil = GeneratedColumn<double>(
      'radio_channel_util', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _beaconKindMeta =
      const VerificationMeta('beaconKind');
  @override
  late final GeneratedColumn<String> beaconKind = GeneratedColumn<String>(
      'beacon_kind', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _beaconIntervalSecMeta =
      const VerificationMeta('beaconIntervalSec');
  @override
  late final GeneratedColumn<int> beaconIntervalSec = GeneratedColumn<int>(
      'beacon_interval_sec', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _regionMeta = const VerificationMeta('region');
  @override
  late final GeneratedColumn<String> region = GeneratedColumn<String>(
      'region', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _frequencySlotMeta =
      const VerificationMeta('frequencySlot');
  @override
  late final GeneratedColumn<int> frequencySlot = GeneratedColumn<int>(
      'frequency_slot', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _txPowerDbmMeta =
      const VerificationMeta('txPowerDbm');
  @override
  late final GeneratedColumn<int> txPowerDbm = GeneratedColumn<int>(
      'tx_power_dbm', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _hopLimitMeta =
      const VerificationMeta('hopLimit');
  @override
  late final GeneratedColumn<int> hopLimit = GeneratedColumn<int>(
      'hop_limit', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _frequencyMhzMeta =
      const VerificationMeta('frequencyMhz');
  @override
  late final GeneratedColumn<double> frequencyMhz = GeneratedColumn<double>(
      'frequency_mhz', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _baseTxPowerDbmMeta =
      const VerificationMeta('baseTxPowerDbm');
  @override
  late final GeneratedColumn<int> baseTxPowerDbm = GeneratedColumn<int>(
      'base_tx_power_dbm', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _testStepIdMeta =
      const VerificationMeta('testStepId');
  @override
  late final GeneratedColumn<int> testStepId = GeneratedColumn<int>(
      'test_step_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _runIdMeta = const VerificationMeta('runId');
  @override
  late final GeneratedColumn<int> runId = GeneratedColumn<int>(
      'run_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _probeKindMeta =
      const VerificationMeta('probeKind');
  @override
  late final GeneratedColumn<String> probeKind = GeneratedColumn<String>(
      'probe_kind', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _lostWindowSecMeta =
      const VerificationMeta('lostWindowSec');
  @override
  late final GeneratedColumn<int> lostWindowSec = GeneratedColumn<int>(
      'lost_window_sec', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _rangeTestActiveMeta =
      const VerificationMeta('rangeTestActive');
  @override
  late final GeneratedColumn<bool> rangeTestActive = GeneratedColumn<bool>(
      'range_test_active', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("range_test_active" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _packetCountMeta =
      const VerificationMeta('packetCount');
  @override
  late final GeneratedColumn<int> packetCount = GeneratedColumn<int>(
      'packet_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
      'mode', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('base'));
  static const VerificationMeta _recordedWithProMeta =
      const VerificationMeta('recordedWithPro');
  @override
  late final GeneratedColumn<bool> recordedWithPro = GeneratedColumn<bool>(
      'recorded_with_pro', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("recorded_with_pro" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _uuidMeta = const VerificationMeta('uuid');
  @override
  late final GeneratedColumn<String> uuid = GeneratedColumn<String>(
      'uuid', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _channelNameMeta =
      const VerificationMeta('channelName');
  @override
  late final GeneratedColumn<String> channelName = GeneratedColumn<String>(
      'channel_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        coverageMapId,
        name,
        startedAt,
        endedAt,
        isActive,
        remoteNodeId,
        baseNodeId,
        hwAntenna,
        hwNodeModel,
        hwNotes,
        loraPreset,
        protocol,
        pingIntervalSec,
        packetAirtimeMs,
        mobileRigId,
        baseRigId,
        mobileRigJson,
        baseRigJson,
        radioAirUtilTx,
        radioChannelUtil,
        beaconKind,
        beaconIntervalSec,
        region,
        frequencySlot,
        txPowerDbm,
        hopLimit,
        frequencyMhz,
        baseTxPowerDbm,
        testStepId,
        runId,
        probeKind,
        lostWindowSec,
        rangeTestActive,
        packetCount,
        mode,
        recordedWithPro,
        uuid,
        channelName
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sessions';
  @override
  VerificationContext validateIntegrity(Insertable<Session> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('coverage_map_id')) {
      context.handle(
          _coverageMapIdMeta,
          coverageMapId.isAcceptableOrUnknown(
              data['coverage_map_id']!, _coverageMapIdMeta));
    } else if (isInserting) {
      context.missing(_coverageMapIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    }
    if (data.containsKey('started_at')) {
      context.handle(_startedAtMeta,
          startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta));
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(_endedAtMeta,
          endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta));
    }
    if (data.containsKey('is_active')) {
      context.handle(_isActiveMeta,
          isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta));
    }
    if (data.containsKey('remote_node_id')) {
      context.handle(
          _remoteNodeIdMeta,
          remoteNodeId.isAcceptableOrUnknown(
              data['remote_node_id']!, _remoteNodeIdMeta));
    }
    if (data.containsKey('base_node_id')) {
      context.handle(
          _baseNodeIdMeta,
          baseNodeId.isAcceptableOrUnknown(
              data['base_node_id']!, _baseNodeIdMeta));
    }
    if (data.containsKey('hw_antenna')) {
      context.handle(_hwAntennaMeta,
          hwAntenna.isAcceptableOrUnknown(data['hw_antenna']!, _hwAntennaMeta));
    }
    if (data.containsKey('hw_node_model')) {
      context.handle(
          _hwNodeModelMeta,
          hwNodeModel.isAcceptableOrUnknown(
              data['hw_node_model']!, _hwNodeModelMeta));
    }
    if (data.containsKey('hw_notes')) {
      context.handle(_hwNotesMeta,
          hwNotes.isAcceptableOrUnknown(data['hw_notes']!, _hwNotesMeta));
    }
    if (data.containsKey('lora_preset')) {
      context.handle(
          _loraPresetMeta,
          loraPreset.isAcceptableOrUnknown(
              data['lora_preset']!, _loraPresetMeta));
    }
    if (data.containsKey('protocol')) {
      context.handle(_protocolMeta,
          protocol.isAcceptableOrUnknown(data['protocol']!, _protocolMeta));
    }
    if (data.containsKey('ping_interval_sec')) {
      context.handle(
          _pingIntervalSecMeta,
          pingIntervalSec.isAcceptableOrUnknown(
              data['ping_interval_sec']!, _pingIntervalSecMeta));
    }
    if (data.containsKey('packet_airtime_ms')) {
      context.handle(
          _packetAirtimeMsMeta,
          packetAirtimeMs.isAcceptableOrUnknown(
              data['packet_airtime_ms']!, _packetAirtimeMsMeta));
    }
    if (data.containsKey('mobile_rig_id')) {
      context.handle(
          _mobileRigIdMeta,
          mobileRigId.isAcceptableOrUnknown(
              data['mobile_rig_id']!, _mobileRigIdMeta));
    }
    if (data.containsKey('base_rig_id')) {
      context.handle(
          _baseRigIdMeta,
          baseRigId.isAcceptableOrUnknown(
              data['base_rig_id']!, _baseRigIdMeta));
    }
    if (data.containsKey('mobile_rig_json')) {
      context.handle(
          _mobileRigJsonMeta,
          mobileRigJson.isAcceptableOrUnknown(
              data['mobile_rig_json']!, _mobileRigJsonMeta));
    }
    if (data.containsKey('base_rig_json')) {
      context.handle(
          _baseRigJsonMeta,
          baseRigJson.isAcceptableOrUnknown(
              data['base_rig_json']!, _baseRigJsonMeta));
    }
    if (data.containsKey('radio_air_util_tx')) {
      context.handle(
          _radioAirUtilTxMeta,
          radioAirUtilTx.isAcceptableOrUnknown(
              data['radio_air_util_tx']!, _radioAirUtilTxMeta));
    }
    if (data.containsKey('radio_channel_util')) {
      context.handle(
          _radioChannelUtilMeta,
          radioChannelUtil.isAcceptableOrUnknown(
              data['radio_channel_util']!, _radioChannelUtilMeta));
    }
    if (data.containsKey('beacon_kind')) {
      context.handle(
          _beaconKindMeta,
          beaconKind.isAcceptableOrUnknown(
              data['beacon_kind']!, _beaconKindMeta));
    }
    if (data.containsKey('beacon_interval_sec')) {
      context.handle(
          _beaconIntervalSecMeta,
          beaconIntervalSec.isAcceptableOrUnknown(
              data['beacon_interval_sec']!, _beaconIntervalSecMeta));
    }
    if (data.containsKey('region')) {
      context.handle(_regionMeta,
          region.isAcceptableOrUnknown(data['region']!, _regionMeta));
    }
    if (data.containsKey('frequency_slot')) {
      context.handle(
          _frequencySlotMeta,
          frequencySlot.isAcceptableOrUnknown(
              data['frequency_slot']!, _frequencySlotMeta));
    }
    if (data.containsKey('tx_power_dbm')) {
      context.handle(
          _txPowerDbmMeta,
          txPowerDbm.isAcceptableOrUnknown(
              data['tx_power_dbm']!, _txPowerDbmMeta));
    }
    if (data.containsKey('hop_limit')) {
      context.handle(_hopLimitMeta,
          hopLimit.isAcceptableOrUnknown(data['hop_limit']!, _hopLimitMeta));
    }
    if (data.containsKey('frequency_mhz')) {
      context.handle(
          _frequencyMhzMeta,
          frequencyMhz.isAcceptableOrUnknown(
              data['frequency_mhz']!, _frequencyMhzMeta));
    }
    if (data.containsKey('base_tx_power_dbm')) {
      context.handle(
          _baseTxPowerDbmMeta,
          baseTxPowerDbm.isAcceptableOrUnknown(
              data['base_tx_power_dbm']!, _baseTxPowerDbmMeta));
    }
    if (data.containsKey('test_step_id')) {
      context.handle(
          _testStepIdMeta,
          testStepId.isAcceptableOrUnknown(
              data['test_step_id']!, _testStepIdMeta));
    }
    if (data.containsKey('run_id')) {
      context.handle(
          _runIdMeta, runId.isAcceptableOrUnknown(data['run_id']!, _runIdMeta));
    }
    if (data.containsKey('probe_kind')) {
      context.handle(_probeKindMeta,
          probeKind.isAcceptableOrUnknown(data['probe_kind']!, _probeKindMeta));
    }
    if (data.containsKey('lost_window_sec')) {
      context.handle(
          _lostWindowSecMeta,
          lostWindowSec.isAcceptableOrUnknown(
              data['lost_window_sec']!, _lostWindowSecMeta));
    }
    if (data.containsKey('range_test_active')) {
      context.handle(
          _rangeTestActiveMeta,
          rangeTestActive.isAcceptableOrUnknown(
              data['range_test_active']!, _rangeTestActiveMeta));
    }
    if (data.containsKey('packet_count')) {
      context.handle(
          _packetCountMeta,
          packetCount.isAcceptableOrUnknown(
              data['packet_count']!, _packetCountMeta));
    }
    if (data.containsKey('mode')) {
      context.handle(
          _modeMeta, mode.isAcceptableOrUnknown(data['mode']!, _modeMeta));
    }
    if (data.containsKey('recorded_with_pro')) {
      context.handle(
          _recordedWithProMeta,
          recordedWithPro.isAcceptableOrUnknown(
              data['recorded_with_pro']!, _recordedWithProMeta));
    }
    if (data.containsKey('uuid')) {
      context.handle(
          _uuidMeta, uuid.isAcceptableOrUnknown(data['uuid']!, _uuidMeta));
    }
    if (data.containsKey('channel_name')) {
      context.handle(
          _channelNameMeta,
          channelName.isAcceptableOrUnknown(
              data['channel_name']!, _channelNameMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Session map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Session(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      coverageMapId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}coverage_map_id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      startedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}started_at'])!,
      endedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}ended_at']),
      isActive: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_active'])!,
      remoteNodeId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}remote_node_id']),
      baseNodeId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}base_node_id']),
      hwAntenna: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}hw_antenna'])!,
      hwNodeModel: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}hw_node_model'])!,
      hwNotes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}hw_notes'])!,
      loraPreset: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}lora_preset'])!,
      protocol: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}protocol'])!,
      pingIntervalSec: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}ping_interval_sec'])!,
      packetAirtimeMs: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}packet_airtime_ms'])!,
      mobileRigId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}mobile_rig_id']),
      baseRigId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}base_rig_id']),
      mobileRigJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}mobile_rig_json']),
      baseRigJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}base_rig_json']),
      radioAirUtilTx: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}radio_air_util_tx']),
      radioChannelUtil: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}radio_channel_util']),
      beaconKind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}beacon_kind'])!,
      beaconIntervalSec: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}beacon_interval_sec'])!,
      region: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}region']),
      frequencySlot: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}frequency_slot']),
      txPowerDbm: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}tx_power_dbm']),
      hopLimit: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hop_limit']),
      frequencyMhz: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}frequency_mhz']),
      baseTxPowerDbm: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}base_tx_power_dbm']),
      testStepId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}test_step_id']),
      runId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}run_id']),
      probeKind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}probe_kind']),
      lostWindowSec: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}lost_window_sec']),
      rangeTestActive: attachedDatabase.typeMapping.read(
          DriftSqlType.bool, data['${effectivePrefix}range_test_active'])!,
      packetCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}packet_count'])!,
      mode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}mode'])!,
      recordedWithPro: attachedDatabase.typeMapping.read(
          DriftSqlType.bool, data['${effectivePrefix}recorded_with_pro'])!,
      uuid: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}uuid']),
      channelName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}channel_name']),
    );
  }

  @override
  $SessionsTable createAlias(String alias) {
    return $SessionsTable(attachedDatabase, alias);
  }
}

class Session extends DataClass implements Insertable<Session> {
  final int id;
  final int coverageMapId;
  final String name;
  final DateTime startedAt;
  final DateTime? endedAt;
  final bool isActive;
  final int? remoteNodeId;

  /// The base radio this session pinged and listened for (schema v8).
  /// Null on sessions from before v8 whose map had no base; readers fall
  /// back to `CoverageMaps.baseNodeId`.
  final int? baseNodeId;
  final String hwAntenna;
  final String hwNodeModel;
  final String hwNotes;

  /// LoRa modem preset in use, e.g. "LONG_FAST" (schema v2).
  final String loraPreset;

  /// Radio protocol the session was recorded with: "meshtastic" or
  /// "meshcore" (schema v5).
  final String protocol;
  final int pingIntervalSec;

  /// Estimated airtime of one ping in ms at session start (schema v3).
  final double packetAirtimeMs;

  /// Rig used on the mobile / base radio (schema v4). Ids may dangle if a
  /// profile is ever removed; the JSON snapshots are the source of truth.
  final int? mobileRigId;
  final int? baseRigId;

  /// Rig as it was when the session started (`RigSpec.toJson`).
  final String? mobileRigJson;
  final String? baseRigJson;

  /// Highest air_util_tx (% of the last hour our radio transmitted) and
  /// channel utilization the radio reported during the session (schema v6).
  /// Null when it never reported.
  final double? radioAirUtilTx;
  final double? radioChannelUtil;

  /// Base beacon the session ran with: 'rangeTest', 'telemetry', 'trace'
  /// (MeshCore pulled beacon: the mobile's trace pings) or 'none' (schema
  /// v7). Empty on older sessions.
  final String beaconKind;

  /// Beacon interval in seconds (schema v7); 0 when unknown or off.
  final int beaconIntervalSec;

  /// Radio settings beyond the preset at session start (schema v9), so a
  /// preset or antenna comparison isn't silently a frequency or power one.
  /// Null on older sessions and when the radio didn't say. Region code
  /// ("US"), effective 1-based frequency slot (null under a frequency
  /// override), transmit power, hop limit and centre frequency.
  final String? region;
  final int? frequencySlot;

  /// The mobile's (the node the phone is connected to); 0 is the
  /// firmware's "maximum allowed", shown as "Max".
  final int? txPowerDbm;
  final int? hopLimit;
  final double? frequencyMhz;

  /// The base node's configured TX power at session start (schema v16),
  /// dBm, 0 = "maximum allowed" as for [txPowerDbm]. Known only when the
  /// app wrote or read it over a direct link (Node Setup, a remote base
  /// change), as remembered by `RadioRoles`; null = unknown.
  final int? baseTxPowerDbm;

  /// The guided-test step (`test_steps.id`) that recorded this session
  /// (schema v11); null for ordinary sessions. No foreign key: the steps
  /// table points back at sessions.
  final int? testStepId;

  /// Test mesh fields (schema v12, `docs/design/test-mesh/`): a random id
  /// shared with the base logger's records of the same run (null until the
  /// two-way probe fills it), the probe the session ran (`classic` = the
  /// want_ack ping, `hop` = the 0x13/0x14 hop probe; null when no probe ran
  /// or on older sessions) and the seconds after which an unanswered probe
  /// counts as lost.
  final int? runId;
  final String? probeKind;
  final int? lostWindowSec;
  final bool rangeTestActive;
  final int packetCount;

  /// How the session was recorded: `base` (our own base node on the private
  /// test channel) or `network` (listening to the mesh the mobile is on, no
  /// base). `SessionMode`.
  final String mode;

  /// Whether Pro was active when the session started (D3: drives recorded
  /// with Pro keep their Pro views after Pro lapses). False on older rows.
  final bool recordedWithPro;

  /// A random UUID (v4) naming the session across devices and files
  /// (merges, exports). Back-filled for older rows.
  final String? uuid;

  /// The mobile's primary channel name at session start ("" = the
  /// firmware's default name, e.g. LongFast's). Null on older sessions.
  final String? channelName;
  const Session(
      {required this.id,
      required this.coverageMapId,
      required this.name,
      required this.startedAt,
      this.endedAt,
      required this.isActive,
      this.remoteNodeId,
      this.baseNodeId,
      required this.hwAntenna,
      required this.hwNodeModel,
      required this.hwNotes,
      required this.loraPreset,
      required this.protocol,
      required this.pingIntervalSec,
      required this.packetAirtimeMs,
      this.mobileRigId,
      this.baseRigId,
      this.mobileRigJson,
      this.baseRigJson,
      this.radioAirUtilTx,
      this.radioChannelUtil,
      required this.beaconKind,
      required this.beaconIntervalSec,
      this.region,
      this.frequencySlot,
      this.txPowerDbm,
      this.hopLimit,
      this.frequencyMhz,
      this.baseTxPowerDbm,
      this.testStepId,
      this.runId,
      this.probeKind,
      this.lostWindowSec,
      required this.rangeTestActive,
      required this.packetCount,
      required this.mode,
      required this.recordedWithPro,
      this.uuid,
      this.channelName});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['coverage_map_id'] = Variable<int>(coverageMapId);
    map['name'] = Variable<String>(name);
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    map['is_active'] = Variable<bool>(isActive);
    if (!nullToAbsent || remoteNodeId != null) {
      map['remote_node_id'] = Variable<int>(remoteNodeId);
    }
    if (!nullToAbsent || baseNodeId != null) {
      map['base_node_id'] = Variable<int>(baseNodeId);
    }
    map['hw_antenna'] = Variable<String>(hwAntenna);
    map['hw_node_model'] = Variable<String>(hwNodeModel);
    map['hw_notes'] = Variable<String>(hwNotes);
    map['lora_preset'] = Variable<String>(loraPreset);
    map['protocol'] = Variable<String>(protocol);
    map['ping_interval_sec'] = Variable<int>(pingIntervalSec);
    map['packet_airtime_ms'] = Variable<double>(packetAirtimeMs);
    if (!nullToAbsent || mobileRigId != null) {
      map['mobile_rig_id'] = Variable<int>(mobileRigId);
    }
    if (!nullToAbsent || baseRigId != null) {
      map['base_rig_id'] = Variable<int>(baseRigId);
    }
    if (!nullToAbsent || mobileRigJson != null) {
      map['mobile_rig_json'] = Variable<String>(mobileRigJson);
    }
    if (!nullToAbsent || baseRigJson != null) {
      map['base_rig_json'] = Variable<String>(baseRigJson);
    }
    if (!nullToAbsent || radioAirUtilTx != null) {
      map['radio_air_util_tx'] = Variable<double>(radioAirUtilTx);
    }
    if (!nullToAbsent || radioChannelUtil != null) {
      map['radio_channel_util'] = Variable<double>(radioChannelUtil);
    }
    map['beacon_kind'] = Variable<String>(beaconKind);
    map['beacon_interval_sec'] = Variable<int>(beaconIntervalSec);
    if (!nullToAbsent || region != null) {
      map['region'] = Variable<String>(region);
    }
    if (!nullToAbsent || frequencySlot != null) {
      map['frequency_slot'] = Variable<int>(frequencySlot);
    }
    if (!nullToAbsent || txPowerDbm != null) {
      map['tx_power_dbm'] = Variable<int>(txPowerDbm);
    }
    if (!nullToAbsent || hopLimit != null) {
      map['hop_limit'] = Variable<int>(hopLimit);
    }
    if (!nullToAbsent || frequencyMhz != null) {
      map['frequency_mhz'] = Variable<double>(frequencyMhz);
    }
    if (!nullToAbsent || baseTxPowerDbm != null) {
      map['base_tx_power_dbm'] = Variable<int>(baseTxPowerDbm);
    }
    if (!nullToAbsent || testStepId != null) {
      map['test_step_id'] = Variable<int>(testStepId);
    }
    if (!nullToAbsent || runId != null) {
      map['run_id'] = Variable<int>(runId);
    }
    if (!nullToAbsent || probeKind != null) {
      map['probe_kind'] = Variable<String>(probeKind);
    }
    if (!nullToAbsent || lostWindowSec != null) {
      map['lost_window_sec'] = Variable<int>(lostWindowSec);
    }
    map['range_test_active'] = Variable<bool>(rangeTestActive);
    map['packet_count'] = Variable<int>(packetCount);
    map['mode'] = Variable<String>(mode);
    map['recorded_with_pro'] = Variable<bool>(recordedWithPro);
    if (!nullToAbsent || uuid != null) {
      map['uuid'] = Variable<String>(uuid);
    }
    if (!nullToAbsent || channelName != null) {
      map['channel_name'] = Variable<String>(channelName);
    }
    return map;
  }

  SessionsCompanion toCompanion(bool nullToAbsent) {
    return SessionsCompanion(
      id: Value(id),
      coverageMapId: Value(coverageMapId),
      name: Value(name),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      isActive: Value(isActive),
      remoteNodeId: remoteNodeId == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteNodeId),
      baseNodeId: baseNodeId == null && nullToAbsent
          ? const Value.absent()
          : Value(baseNodeId),
      hwAntenna: Value(hwAntenna),
      hwNodeModel: Value(hwNodeModel),
      hwNotes: Value(hwNotes),
      loraPreset: Value(loraPreset),
      protocol: Value(protocol),
      pingIntervalSec: Value(pingIntervalSec),
      packetAirtimeMs: Value(packetAirtimeMs),
      mobileRigId: mobileRigId == null && nullToAbsent
          ? const Value.absent()
          : Value(mobileRigId),
      baseRigId: baseRigId == null && nullToAbsent
          ? const Value.absent()
          : Value(baseRigId),
      mobileRigJson: mobileRigJson == null && nullToAbsent
          ? const Value.absent()
          : Value(mobileRigJson),
      baseRigJson: baseRigJson == null && nullToAbsent
          ? const Value.absent()
          : Value(baseRigJson),
      radioAirUtilTx: radioAirUtilTx == null && nullToAbsent
          ? const Value.absent()
          : Value(radioAirUtilTx),
      radioChannelUtil: radioChannelUtil == null && nullToAbsent
          ? const Value.absent()
          : Value(radioChannelUtil),
      beaconKind: Value(beaconKind),
      beaconIntervalSec: Value(beaconIntervalSec),
      region:
          region == null && nullToAbsent ? const Value.absent() : Value(region),
      frequencySlot: frequencySlot == null && nullToAbsent
          ? const Value.absent()
          : Value(frequencySlot),
      txPowerDbm: txPowerDbm == null && nullToAbsent
          ? const Value.absent()
          : Value(txPowerDbm),
      hopLimit: hopLimit == null && nullToAbsent
          ? const Value.absent()
          : Value(hopLimit),
      frequencyMhz: frequencyMhz == null && nullToAbsent
          ? const Value.absent()
          : Value(frequencyMhz),
      baseTxPowerDbm: baseTxPowerDbm == null && nullToAbsent
          ? const Value.absent()
          : Value(baseTxPowerDbm),
      testStepId: testStepId == null && nullToAbsent
          ? const Value.absent()
          : Value(testStepId),
      runId:
          runId == null && nullToAbsent ? const Value.absent() : Value(runId),
      probeKind: probeKind == null && nullToAbsent
          ? const Value.absent()
          : Value(probeKind),
      lostWindowSec: lostWindowSec == null && nullToAbsent
          ? const Value.absent()
          : Value(lostWindowSec),
      rangeTestActive: Value(rangeTestActive),
      packetCount: Value(packetCount),
      mode: Value(mode),
      recordedWithPro: Value(recordedWithPro),
      uuid: uuid == null && nullToAbsent ? const Value.absent() : Value(uuid),
      channelName: channelName == null && nullToAbsent
          ? const Value.absent()
          : Value(channelName),
    );
  }

  factory Session.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Session(
      id: serializer.fromJson<int>(json['id']),
      coverageMapId: serializer.fromJson<int>(json['coverageMapId']),
      name: serializer.fromJson<String>(json['name']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      isActive: serializer.fromJson<bool>(json['isActive']),
      remoteNodeId: serializer.fromJson<int?>(json['remoteNodeId']),
      baseNodeId: serializer.fromJson<int?>(json['baseNodeId']),
      hwAntenna: serializer.fromJson<String>(json['hwAntenna']),
      hwNodeModel: serializer.fromJson<String>(json['hwNodeModel']),
      hwNotes: serializer.fromJson<String>(json['hwNotes']),
      loraPreset: serializer.fromJson<String>(json['loraPreset']),
      protocol: serializer.fromJson<String>(json['protocol']),
      pingIntervalSec: serializer.fromJson<int>(json['pingIntervalSec']),
      packetAirtimeMs: serializer.fromJson<double>(json['packetAirtimeMs']),
      mobileRigId: serializer.fromJson<int?>(json['mobileRigId']),
      baseRigId: serializer.fromJson<int?>(json['baseRigId']),
      mobileRigJson: serializer.fromJson<String?>(json['mobileRigJson']),
      baseRigJson: serializer.fromJson<String?>(json['baseRigJson']),
      radioAirUtilTx: serializer.fromJson<double?>(json['radioAirUtilTx']),
      radioChannelUtil: serializer.fromJson<double?>(json['radioChannelUtil']),
      beaconKind: serializer.fromJson<String>(json['beaconKind']),
      beaconIntervalSec: serializer.fromJson<int>(json['beaconIntervalSec']),
      region: serializer.fromJson<String?>(json['region']),
      frequencySlot: serializer.fromJson<int?>(json['frequencySlot']),
      txPowerDbm: serializer.fromJson<int?>(json['txPowerDbm']),
      hopLimit: serializer.fromJson<int?>(json['hopLimit']),
      frequencyMhz: serializer.fromJson<double?>(json['frequencyMhz']),
      baseTxPowerDbm: serializer.fromJson<int?>(json['baseTxPowerDbm']),
      testStepId: serializer.fromJson<int?>(json['testStepId']),
      runId: serializer.fromJson<int?>(json['runId']),
      probeKind: serializer.fromJson<String?>(json['probeKind']),
      lostWindowSec: serializer.fromJson<int?>(json['lostWindowSec']),
      rangeTestActive: serializer.fromJson<bool>(json['rangeTestActive']),
      packetCount: serializer.fromJson<int>(json['packetCount']),
      mode: serializer.fromJson<String>(json['mode']),
      recordedWithPro: serializer.fromJson<bool>(json['recordedWithPro']),
      uuid: serializer.fromJson<String?>(json['uuid']),
      channelName: serializer.fromJson<String?>(json['channelName']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'coverageMapId': serializer.toJson<int>(coverageMapId),
      'name': serializer.toJson<String>(name),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'isActive': serializer.toJson<bool>(isActive),
      'remoteNodeId': serializer.toJson<int?>(remoteNodeId),
      'baseNodeId': serializer.toJson<int?>(baseNodeId),
      'hwAntenna': serializer.toJson<String>(hwAntenna),
      'hwNodeModel': serializer.toJson<String>(hwNodeModel),
      'hwNotes': serializer.toJson<String>(hwNotes),
      'loraPreset': serializer.toJson<String>(loraPreset),
      'protocol': serializer.toJson<String>(protocol),
      'pingIntervalSec': serializer.toJson<int>(pingIntervalSec),
      'packetAirtimeMs': serializer.toJson<double>(packetAirtimeMs),
      'mobileRigId': serializer.toJson<int?>(mobileRigId),
      'baseRigId': serializer.toJson<int?>(baseRigId),
      'mobileRigJson': serializer.toJson<String?>(mobileRigJson),
      'baseRigJson': serializer.toJson<String?>(baseRigJson),
      'radioAirUtilTx': serializer.toJson<double?>(radioAirUtilTx),
      'radioChannelUtil': serializer.toJson<double?>(radioChannelUtil),
      'beaconKind': serializer.toJson<String>(beaconKind),
      'beaconIntervalSec': serializer.toJson<int>(beaconIntervalSec),
      'region': serializer.toJson<String?>(region),
      'frequencySlot': serializer.toJson<int?>(frequencySlot),
      'txPowerDbm': serializer.toJson<int?>(txPowerDbm),
      'hopLimit': serializer.toJson<int?>(hopLimit),
      'frequencyMhz': serializer.toJson<double?>(frequencyMhz),
      'baseTxPowerDbm': serializer.toJson<int?>(baseTxPowerDbm),
      'testStepId': serializer.toJson<int?>(testStepId),
      'runId': serializer.toJson<int?>(runId),
      'probeKind': serializer.toJson<String?>(probeKind),
      'lostWindowSec': serializer.toJson<int?>(lostWindowSec),
      'rangeTestActive': serializer.toJson<bool>(rangeTestActive),
      'packetCount': serializer.toJson<int>(packetCount),
      'mode': serializer.toJson<String>(mode),
      'recordedWithPro': serializer.toJson<bool>(recordedWithPro),
      'uuid': serializer.toJson<String?>(uuid),
      'channelName': serializer.toJson<String?>(channelName),
    };
  }

  Session copyWith(
          {int? id,
          int? coverageMapId,
          String? name,
          DateTime? startedAt,
          Value<DateTime?> endedAt = const Value.absent(),
          bool? isActive,
          Value<int?> remoteNodeId = const Value.absent(),
          Value<int?> baseNodeId = const Value.absent(),
          String? hwAntenna,
          String? hwNodeModel,
          String? hwNotes,
          String? loraPreset,
          String? protocol,
          int? pingIntervalSec,
          double? packetAirtimeMs,
          Value<int?> mobileRigId = const Value.absent(),
          Value<int?> baseRigId = const Value.absent(),
          Value<String?> mobileRigJson = const Value.absent(),
          Value<String?> baseRigJson = const Value.absent(),
          Value<double?> radioAirUtilTx = const Value.absent(),
          Value<double?> radioChannelUtil = const Value.absent(),
          String? beaconKind,
          int? beaconIntervalSec,
          Value<String?> region = const Value.absent(),
          Value<int?> frequencySlot = const Value.absent(),
          Value<int?> txPowerDbm = const Value.absent(),
          Value<int?> hopLimit = const Value.absent(),
          Value<double?> frequencyMhz = const Value.absent(),
          Value<int?> baseTxPowerDbm = const Value.absent(),
          Value<int?> testStepId = const Value.absent(),
          Value<int?> runId = const Value.absent(),
          Value<String?> probeKind = const Value.absent(),
          Value<int?> lostWindowSec = const Value.absent(),
          bool? rangeTestActive,
          int? packetCount,
          String? mode,
          bool? recordedWithPro,
          Value<String?> uuid = const Value.absent(),
          Value<String?> channelName = const Value.absent()}) =>
      Session(
        id: id ?? this.id,
        coverageMapId: coverageMapId ?? this.coverageMapId,
        name: name ?? this.name,
        startedAt: startedAt ?? this.startedAt,
        endedAt: endedAt.present ? endedAt.value : this.endedAt,
        isActive: isActive ?? this.isActive,
        remoteNodeId:
            remoteNodeId.present ? remoteNodeId.value : this.remoteNodeId,
        baseNodeId: baseNodeId.present ? baseNodeId.value : this.baseNodeId,
        hwAntenna: hwAntenna ?? this.hwAntenna,
        hwNodeModel: hwNodeModel ?? this.hwNodeModel,
        hwNotes: hwNotes ?? this.hwNotes,
        loraPreset: loraPreset ?? this.loraPreset,
        protocol: protocol ?? this.protocol,
        pingIntervalSec: pingIntervalSec ?? this.pingIntervalSec,
        packetAirtimeMs: packetAirtimeMs ?? this.packetAirtimeMs,
        mobileRigId: mobileRigId.present ? mobileRigId.value : this.mobileRigId,
        baseRigId: baseRigId.present ? baseRigId.value : this.baseRigId,
        mobileRigJson:
            mobileRigJson.present ? mobileRigJson.value : this.mobileRigJson,
        baseRigJson: baseRigJson.present ? baseRigJson.value : this.baseRigJson,
        radioAirUtilTx:
            radioAirUtilTx.present ? radioAirUtilTx.value : this.radioAirUtilTx,
        radioChannelUtil: radioChannelUtil.present
            ? radioChannelUtil.value
            : this.radioChannelUtil,
        beaconKind: beaconKind ?? this.beaconKind,
        beaconIntervalSec: beaconIntervalSec ?? this.beaconIntervalSec,
        region: region.present ? region.value : this.region,
        frequencySlot:
            frequencySlot.present ? frequencySlot.value : this.frequencySlot,
        txPowerDbm: txPowerDbm.present ? txPowerDbm.value : this.txPowerDbm,
        hopLimit: hopLimit.present ? hopLimit.value : this.hopLimit,
        frequencyMhz:
            frequencyMhz.present ? frequencyMhz.value : this.frequencyMhz,
        baseTxPowerDbm:
            baseTxPowerDbm.present ? baseTxPowerDbm.value : this.baseTxPowerDbm,
        testStepId: testStepId.present ? testStepId.value : this.testStepId,
        runId: runId.present ? runId.value : this.runId,
        probeKind: probeKind.present ? probeKind.value : this.probeKind,
        lostWindowSec:
            lostWindowSec.present ? lostWindowSec.value : this.lostWindowSec,
        rangeTestActive: rangeTestActive ?? this.rangeTestActive,
        packetCount: packetCount ?? this.packetCount,
        mode: mode ?? this.mode,
        recordedWithPro: recordedWithPro ?? this.recordedWithPro,
        uuid: uuid.present ? uuid.value : this.uuid,
        channelName: channelName.present ? channelName.value : this.channelName,
      );
  Session copyWithCompanion(SessionsCompanion data) {
    return Session(
      id: data.id.present ? data.id.value : this.id,
      coverageMapId: data.coverageMapId.present
          ? data.coverageMapId.value
          : this.coverageMapId,
      name: data.name.present ? data.name.value : this.name,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
      remoteNodeId: data.remoteNodeId.present
          ? data.remoteNodeId.value
          : this.remoteNodeId,
      baseNodeId:
          data.baseNodeId.present ? data.baseNodeId.value : this.baseNodeId,
      hwAntenna: data.hwAntenna.present ? data.hwAntenna.value : this.hwAntenna,
      hwNodeModel:
          data.hwNodeModel.present ? data.hwNodeModel.value : this.hwNodeModel,
      hwNotes: data.hwNotes.present ? data.hwNotes.value : this.hwNotes,
      loraPreset:
          data.loraPreset.present ? data.loraPreset.value : this.loraPreset,
      protocol: data.protocol.present ? data.protocol.value : this.protocol,
      pingIntervalSec: data.pingIntervalSec.present
          ? data.pingIntervalSec.value
          : this.pingIntervalSec,
      packetAirtimeMs: data.packetAirtimeMs.present
          ? data.packetAirtimeMs.value
          : this.packetAirtimeMs,
      mobileRigId:
          data.mobileRigId.present ? data.mobileRigId.value : this.mobileRigId,
      baseRigId: data.baseRigId.present ? data.baseRigId.value : this.baseRigId,
      mobileRigJson: data.mobileRigJson.present
          ? data.mobileRigJson.value
          : this.mobileRigJson,
      baseRigJson:
          data.baseRigJson.present ? data.baseRigJson.value : this.baseRigJson,
      radioAirUtilTx: data.radioAirUtilTx.present
          ? data.radioAirUtilTx.value
          : this.radioAirUtilTx,
      radioChannelUtil: data.radioChannelUtil.present
          ? data.radioChannelUtil.value
          : this.radioChannelUtil,
      beaconKind:
          data.beaconKind.present ? data.beaconKind.value : this.beaconKind,
      beaconIntervalSec: data.beaconIntervalSec.present
          ? data.beaconIntervalSec.value
          : this.beaconIntervalSec,
      region: data.region.present ? data.region.value : this.region,
      frequencySlot: data.frequencySlot.present
          ? data.frequencySlot.value
          : this.frequencySlot,
      txPowerDbm:
          data.txPowerDbm.present ? data.txPowerDbm.value : this.txPowerDbm,
      hopLimit: data.hopLimit.present ? data.hopLimit.value : this.hopLimit,
      frequencyMhz: data.frequencyMhz.present
          ? data.frequencyMhz.value
          : this.frequencyMhz,
      baseTxPowerDbm: data.baseTxPowerDbm.present
          ? data.baseTxPowerDbm.value
          : this.baseTxPowerDbm,
      testStepId:
          data.testStepId.present ? data.testStepId.value : this.testStepId,
      runId: data.runId.present ? data.runId.value : this.runId,
      probeKind: data.probeKind.present ? data.probeKind.value : this.probeKind,
      lostWindowSec: data.lostWindowSec.present
          ? data.lostWindowSec.value
          : this.lostWindowSec,
      rangeTestActive: data.rangeTestActive.present
          ? data.rangeTestActive.value
          : this.rangeTestActive,
      packetCount:
          data.packetCount.present ? data.packetCount.value : this.packetCount,
      mode: data.mode.present ? data.mode.value : this.mode,
      recordedWithPro: data.recordedWithPro.present
          ? data.recordedWithPro.value
          : this.recordedWithPro,
      uuid: data.uuid.present ? data.uuid.value : this.uuid,
      channelName:
          data.channelName.present ? data.channelName.value : this.channelName,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Session(')
          ..write('id: $id, ')
          ..write('coverageMapId: $coverageMapId, ')
          ..write('name: $name, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('isActive: $isActive, ')
          ..write('remoteNodeId: $remoteNodeId, ')
          ..write('baseNodeId: $baseNodeId, ')
          ..write('hwAntenna: $hwAntenna, ')
          ..write('hwNodeModel: $hwNodeModel, ')
          ..write('hwNotes: $hwNotes, ')
          ..write('loraPreset: $loraPreset, ')
          ..write('protocol: $protocol, ')
          ..write('pingIntervalSec: $pingIntervalSec, ')
          ..write('packetAirtimeMs: $packetAirtimeMs, ')
          ..write('mobileRigId: $mobileRigId, ')
          ..write('baseRigId: $baseRigId, ')
          ..write('mobileRigJson: $mobileRigJson, ')
          ..write('baseRigJson: $baseRigJson, ')
          ..write('radioAirUtilTx: $radioAirUtilTx, ')
          ..write('radioChannelUtil: $radioChannelUtil, ')
          ..write('beaconKind: $beaconKind, ')
          ..write('beaconIntervalSec: $beaconIntervalSec, ')
          ..write('region: $region, ')
          ..write('frequencySlot: $frequencySlot, ')
          ..write('txPowerDbm: $txPowerDbm, ')
          ..write('hopLimit: $hopLimit, ')
          ..write('frequencyMhz: $frequencyMhz, ')
          ..write('baseTxPowerDbm: $baseTxPowerDbm, ')
          ..write('testStepId: $testStepId, ')
          ..write('runId: $runId, ')
          ..write('probeKind: $probeKind, ')
          ..write('lostWindowSec: $lostWindowSec, ')
          ..write('rangeTestActive: $rangeTestActive, ')
          ..write('packetCount: $packetCount, ')
          ..write('mode: $mode, ')
          ..write('recordedWithPro: $recordedWithPro, ')
          ..write('uuid: $uuid, ')
          ..write('channelName: $channelName')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        coverageMapId,
        name,
        startedAt,
        endedAt,
        isActive,
        remoteNodeId,
        baseNodeId,
        hwAntenna,
        hwNodeModel,
        hwNotes,
        loraPreset,
        protocol,
        pingIntervalSec,
        packetAirtimeMs,
        mobileRigId,
        baseRigId,
        mobileRigJson,
        baseRigJson,
        radioAirUtilTx,
        radioChannelUtil,
        beaconKind,
        beaconIntervalSec,
        region,
        frequencySlot,
        txPowerDbm,
        hopLimit,
        frequencyMhz,
        baseTxPowerDbm,
        testStepId,
        runId,
        probeKind,
        lostWindowSec,
        rangeTestActive,
        packetCount,
        mode,
        recordedWithPro,
        uuid,
        channelName
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Session &&
          other.id == this.id &&
          other.coverageMapId == this.coverageMapId &&
          other.name == this.name &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.isActive == this.isActive &&
          other.remoteNodeId == this.remoteNodeId &&
          other.baseNodeId == this.baseNodeId &&
          other.hwAntenna == this.hwAntenna &&
          other.hwNodeModel == this.hwNodeModel &&
          other.hwNotes == this.hwNotes &&
          other.loraPreset == this.loraPreset &&
          other.protocol == this.protocol &&
          other.pingIntervalSec == this.pingIntervalSec &&
          other.packetAirtimeMs == this.packetAirtimeMs &&
          other.mobileRigId == this.mobileRigId &&
          other.baseRigId == this.baseRigId &&
          other.mobileRigJson == this.mobileRigJson &&
          other.baseRigJson == this.baseRigJson &&
          other.radioAirUtilTx == this.radioAirUtilTx &&
          other.radioChannelUtil == this.radioChannelUtil &&
          other.beaconKind == this.beaconKind &&
          other.beaconIntervalSec == this.beaconIntervalSec &&
          other.region == this.region &&
          other.frequencySlot == this.frequencySlot &&
          other.txPowerDbm == this.txPowerDbm &&
          other.hopLimit == this.hopLimit &&
          other.frequencyMhz == this.frequencyMhz &&
          other.baseTxPowerDbm == this.baseTxPowerDbm &&
          other.testStepId == this.testStepId &&
          other.runId == this.runId &&
          other.probeKind == this.probeKind &&
          other.lostWindowSec == this.lostWindowSec &&
          other.rangeTestActive == this.rangeTestActive &&
          other.packetCount == this.packetCount &&
          other.mode == this.mode &&
          other.recordedWithPro == this.recordedWithPro &&
          other.uuid == this.uuid &&
          other.channelName == this.channelName);
}

class SessionsCompanion extends UpdateCompanion<Session> {
  final Value<int> id;
  final Value<int> coverageMapId;
  final Value<String> name;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<bool> isActive;
  final Value<int?> remoteNodeId;
  final Value<int?> baseNodeId;
  final Value<String> hwAntenna;
  final Value<String> hwNodeModel;
  final Value<String> hwNotes;
  final Value<String> loraPreset;
  final Value<String> protocol;
  final Value<int> pingIntervalSec;
  final Value<double> packetAirtimeMs;
  final Value<int?> mobileRigId;
  final Value<int?> baseRigId;
  final Value<String?> mobileRigJson;
  final Value<String?> baseRigJson;
  final Value<double?> radioAirUtilTx;
  final Value<double?> radioChannelUtil;
  final Value<String> beaconKind;
  final Value<int> beaconIntervalSec;
  final Value<String?> region;
  final Value<int?> frequencySlot;
  final Value<int?> txPowerDbm;
  final Value<int?> hopLimit;
  final Value<double?> frequencyMhz;
  final Value<int?> baseTxPowerDbm;
  final Value<int?> testStepId;
  final Value<int?> runId;
  final Value<String?> probeKind;
  final Value<int?> lostWindowSec;
  final Value<bool> rangeTestActive;
  final Value<int> packetCount;
  final Value<String> mode;
  final Value<bool> recordedWithPro;
  final Value<String?> uuid;
  final Value<String?> channelName;
  const SessionsCompanion({
    this.id = const Value.absent(),
    this.coverageMapId = const Value.absent(),
    this.name = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.isActive = const Value.absent(),
    this.remoteNodeId = const Value.absent(),
    this.baseNodeId = const Value.absent(),
    this.hwAntenna = const Value.absent(),
    this.hwNodeModel = const Value.absent(),
    this.hwNotes = const Value.absent(),
    this.loraPreset = const Value.absent(),
    this.protocol = const Value.absent(),
    this.pingIntervalSec = const Value.absent(),
    this.packetAirtimeMs = const Value.absent(),
    this.mobileRigId = const Value.absent(),
    this.baseRigId = const Value.absent(),
    this.mobileRigJson = const Value.absent(),
    this.baseRigJson = const Value.absent(),
    this.radioAirUtilTx = const Value.absent(),
    this.radioChannelUtil = const Value.absent(),
    this.beaconKind = const Value.absent(),
    this.beaconIntervalSec = const Value.absent(),
    this.region = const Value.absent(),
    this.frequencySlot = const Value.absent(),
    this.txPowerDbm = const Value.absent(),
    this.hopLimit = const Value.absent(),
    this.frequencyMhz = const Value.absent(),
    this.baseTxPowerDbm = const Value.absent(),
    this.testStepId = const Value.absent(),
    this.runId = const Value.absent(),
    this.probeKind = const Value.absent(),
    this.lostWindowSec = const Value.absent(),
    this.rangeTestActive = const Value.absent(),
    this.packetCount = const Value.absent(),
    this.mode = const Value.absent(),
    this.recordedWithPro = const Value.absent(),
    this.uuid = const Value.absent(),
    this.channelName = const Value.absent(),
  });
  SessionsCompanion.insert({
    this.id = const Value.absent(),
    required int coverageMapId,
    this.name = const Value.absent(),
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    this.isActive = const Value.absent(),
    this.remoteNodeId = const Value.absent(),
    this.baseNodeId = const Value.absent(),
    this.hwAntenna = const Value.absent(),
    this.hwNodeModel = const Value.absent(),
    this.hwNotes = const Value.absent(),
    this.loraPreset = const Value.absent(),
    this.protocol = const Value.absent(),
    this.pingIntervalSec = const Value.absent(),
    this.packetAirtimeMs = const Value.absent(),
    this.mobileRigId = const Value.absent(),
    this.baseRigId = const Value.absent(),
    this.mobileRigJson = const Value.absent(),
    this.baseRigJson = const Value.absent(),
    this.radioAirUtilTx = const Value.absent(),
    this.radioChannelUtil = const Value.absent(),
    this.beaconKind = const Value.absent(),
    this.beaconIntervalSec = const Value.absent(),
    this.region = const Value.absent(),
    this.frequencySlot = const Value.absent(),
    this.txPowerDbm = const Value.absent(),
    this.hopLimit = const Value.absent(),
    this.frequencyMhz = const Value.absent(),
    this.baseTxPowerDbm = const Value.absent(),
    this.testStepId = const Value.absent(),
    this.runId = const Value.absent(),
    this.probeKind = const Value.absent(),
    this.lostWindowSec = const Value.absent(),
    this.rangeTestActive = const Value.absent(),
    this.packetCount = const Value.absent(),
    this.mode = const Value.absent(),
    this.recordedWithPro = const Value.absent(),
    this.uuid = const Value.absent(),
    this.channelName = const Value.absent(),
  })  : coverageMapId = Value(coverageMapId),
        startedAt = Value(startedAt);
  static Insertable<Session> custom({
    Expression<int>? id,
    Expression<int>? coverageMapId,
    Expression<String>? name,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<bool>? isActive,
    Expression<int>? remoteNodeId,
    Expression<int>? baseNodeId,
    Expression<String>? hwAntenna,
    Expression<String>? hwNodeModel,
    Expression<String>? hwNotes,
    Expression<String>? loraPreset,
    Expression<String>? protocol,
    Expression<int>? pingIntervalSec,
    Expression<double>? packetAirtimeMs,
    Expression<int>? mobileRigId,
    Expression<int>? baseRigId,
    Expression<String>? mobileRigJson,
    Expression<String>? baseRigJson,
    Expression<double>? radioAirUtilTx,
    Expression<double>? radioChannelUtil,
    Expression<String>? beaconKind,
    Expression<int>? beaconIntervalSec,
    Expression<String>? region,
    Expression<int>? frequencySlot,
    Expression<int>? txPowerDbm,
    Expression<int>? hopLimit,
    Expression<double>? frequencyMhz,
    Expression<int>? baseTxPowerDbm,
    Expression<int>? testStepId,
    Expression<int>? runId,
    Expression<String>? probeKind,
    Expression<int>? lostWindowSec,
    Expression<bool>? rangeTestActive,
    Expression<int>? packetCount,
    Expression<String>? mode,
    Expression<bool>? recordedWithPro,
    Expression<String>? uuid,
    Expression<String>? channelName,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (coverageMapId != null) 'coverage_map_id': coverageMapId,
      if (name != null) 'name': name,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (isActive != null) 'is_active': isActive,
      if (remoteNodeId != null) 'remote_node_id': remoteNodeId,
      if (baseNodeId != null) 'base_node_id': baseNodeId,
      if (hwAntenna != null) 'hw_antenna': hwAntenna,
      if (hwNodeModel != null) 'hw_node_model': hwNodeModel,
      if (hwNotes != null) 'hw_notes': hwNotes,
      if (loraPreset != null) 'lora_preset': loraPreset,
      if (protocol != null) 'protocol': protocol,
      if (pingIntervalSec != null) 'ping_interval_sec': pingIntervalSec,
      if (packetAirtimeMs != null) 'packet_airtime_ms': packetAirtimeMs,
      if (mobileRigId != null) 'mobile_rig_id': mobileRigId,
      if (baseRigId != null) 'base_rig_id': baseRigId,
      if (mobileRigJson != null) 'mobile_rig_json': mobileRigJson,
      if (baseRigJson != null) 'base_rig_json': baseRigJson,
      if (radioAirUtilTx != null) 'radio_air_util_tx': radioAirUtilTx,
      if (radioChannelUtil != null) 'radio_channel_util': radioChannelUtil,
      if (beaconKind != null) 'beacon_kind': beaconKind,
      if (beaconIntervalSec != null) 'beacon_interval_sec': beaconIntervalSec,
      if (region != null) 'region': region,
      if (frequencySlot != null) 'frequency_slot': frequencySlot,
      if (txPowerDbm != null) 'tx_power_dbm': txPowerDbm,
      if (hopLimit != null) 'hop_limit': hopLimit,
      if (frequencyMhz != null) 'frequency_mhz': frequencyMhz,
      if (baseTxPowerDbm != null) 'base_tx_power_dbm': baseTxPowerDbm,
      if (testStepId != null) 'test_step_id': testStepId,
      if (runId != null) 'run_id': runId,
      if (probeKind != null) 'probe_kind': probeKind,
      if (lostWindowSec != null) 'lost_window_sec': lostWindowSec,
      if (rangeTestActive != null) 'range_test_active': rangeTestActive,
      if (packetCount != null) 'packet_count': packetCount,
      if (mode != null) 'mode': mode,
      if (recordedWithPro != null) 'recorded_with_pro': recordedWithPro,
      if (uuid != null) 'uuid': uuid,
      if (channelName != null) 'channel_name': channelName,
    });
  }

  SessionsCompanion copyWith(
      {Value<int>? id,
      Value<int>? coverageMapId,
      Value<String>? name,
      Value<DateTime>? startedAt,
      Value<DateTime?>? endedAt,
      Value<bool>? isActive,
      Value<int?>? remoteNodeId,
      Value<int?>? baseNodeId,
      Value<String>? hwAntenna,
      Value<String>? hwNodeModel,
      Value<String>? hwNotes,
      Value<String>? loraPreset,
      Value<String>? protocol,
      Value<int>? pingIntervalSec,
      Value<double>? packetAirtimeMs,
      Value<int?>? mobileRigId,
      Value<int?>? baseRigId,
      Value<String?>? mobileRigJson,
      Value<String?>? baseRigJson,
      Value<double?>? radioAirUtilTx,
      Value<double?>? radioChannelUtil,
      Value<String>? beaconKind,
      Value<int>? beaconIntervalSec,
      Value<String?>? region,
      Value<int?>? frequencySlot,
      Value<int?>? txPowerDbm,
      Value<int?>? hopLimit,
      Value<double?>? frequencyMhz,
      Value<int?>? baseTxPowerDbm,
      Value<int?>? testStepId,
      Value<int?>? runId,
      Value<String?>? probeKind,
      Value<int?>? lostWindowSec,
      Value<bool>? rangeTestActive,
      Value<int>? packetCount,
      Value<String>? mode,
      Value<bool>? recordedWithPro,
      Value<String?>? uuid,
      Value<String?>? channelName}) {
    return SessionsCompanion(
      id: id ?? this.id,
      coverageMapId: coverageMapId ?? this.coverageMapId,
      name: name ?? this.name,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      isActive: isActive ?? this.isActive,
      remoteNodeId: remoteNodeId ?? this.remoteNodeId,
      baseNodeId: baseNodeId ?? this.baseNodeId,
      hwAntenna: hwAntenna ?? this.hwAntenna,
      hwNodeModel: hwNodeModel ?? this.hwNodeModel,
      hwNotes: hwNotes ?? this.hwNotes,
      loraPreset: loraPreset ?? this.loraPreset,
      protocol: protocol ?? this.protocol,
      pingIntervalSec: pingIntervalSec ?? this.pingIntervalSec,
      packetAirtimeMs: packetAirtimeMs ?? this.packetAirtimeMs,
      mobileRigId: mobileRigId ?? this.mobileRigId,
      baseRigId: baseRigId ?? this.baseRigId,
      mobileRigJson: mobileRigJson ?? this.mobileRigJson,
      baseRigJson: baseRigJson ?? this.baseRigJson,
      radioAirUtilTx: radioAirUtilTx ?? this.radioAirUtilTx,
      radioChannelUtil: radioChannelUtil ?? this.radioChannelUtil,
      beaconKind: beaconKind ?? this.beaconKind,
      beaconIntervalSec: beaconIntervalSec ?? this.beaconIntervalSec,
      region: region ?? this.region,
      frequencySlot: frequencySlot ?? this.frequencySlot,
      txPowerDbm: txPowerDbm ?? this.txPowerDbm,
      hopLimit: hopLimit ?? this.hopLimit,
      frequencyMhz: frequencyMhz ?? this.frequencyMhz,
      baseTxPowerDbm: baseTxPowerDbm ?? this.baseTxPowerDbm,
      testStepId: testStepId ?? this.testStepId,
      runId: runId ?? this.runId,
      probeKind: probeKind ?? this.probeKind,
      lostWindowSec: lostWindowSec ?? this.lostWindowSec,
      rangeTestActive: rangeTestActive ?? this.rangeTestActive,
      packetCount: packetCount ?? this.packetCount,
      mode: mode ?? this.mode,
      recordedWithPro: recordedWithPro ?? this.recordedWithPro,
      uuid: uuid ?? this.uuid,
      channelName: channelName ?? this.channelName,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (coverageMapId.present) {
      map['coverage_map_id'] = Variable<int>(coverageMapId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<bool>(isActive.value);
    }
    if (remoteNodeId.present) {
      map['remote_node_id'] = Variable<int>(remoteNodeId.value);
    }
    if (baseNodeId.present) {
      map['base_node_id'] = Variable<int>(baseNodeId.value);
    }
    if (hwAntenna.present) {
      map['hw_antenna'] = Variable<String>(hwAntenna.value);
    }
    if (hwNodeModel.present) {
      map['hw_node_model'] = Variable<String>(hwNodeModel.value);
    }
    if (hwNotes.present) {
      map['hw_notes'] = Variable<String>(hwNotes.value);
    }
    if (loraPreset.present) {
      map['lora_preset'] = Variable<String>(loraPreset.value);
    }
    if (protocol.present) {
      map['protocol'] = Variable<String>(protocol.value);
    }
    if (pingIntervalSec.present) {
      map['ping_interval_sec'] = Variable<int>(pingIntervalSec.value);
    }
    if (packetAirtimeMs.present) {
      map['packet_airtime_ms'] = Variable<double>(packetAirtimeMs.value);
    }
    if (mobileRigId.present) {
      map['mobile_rig_id'] = Variable<int>(mobileRigId.value);
    }
    if (baseRigId.present) {
      map['base_rig_id'] = Variable<int>(baseRigId.value);
    }
    if (mobileRigJson.present) {
      map['mobile_rig_json'] = Variable<String>(mobileRigJson.value);
    }
    if (baseRigJson.present) {
      map['base_rig_json'] = Variable<String>(baseRigJson.value);
    }
    if (radioAirUtilTx.present) {
      map['radio_air_util_tx'] = Variable<double>(radioAirUtilTx.value);
    }
    if (radioChannelUtil.present) {
      map['radio_channel_util'] = Variable<double>(radioChannelUtil.value);
    }
    if (beaconKind.present) {
      map['beacon_kind'] = Variable<String>(beaconKind.value);
    }
    if (beaconIntervalSec.present) {
      map['beacon_interval_sec'] = Variable<int>(beaconIntervalSec.value);
    }
    if (region.present) {
      map['region'] = Variable<String>(region.value);
    }
    if (frequencySlot.present) {
      map['frequency_slot'] = Variable<int>(frequencySlot.value);
    }
    if (txPowerDbm.present) {
      map['tx_power_dbm'] = Variable<int>(txPowerDbm.value);
    }
    if (hopLimit.present) {
      map['hop_limit'] = Variable<int>(hopLimit.value);
    }
    if (frequencyMhz.present) {
      map['frequency_mhz'] = Variable<double>(frequencyMhz.value);
    }
    if (baseTxPowerDbm.present) {
      map['base_tx_power_dbm'] = Variable<int>(baseTxPowerDbm.value);
    }
    if (testStepId.present) {
      map['test_step_id'] = Variable<int>(testStepId.value);
    }
    if (runId.present) {
      map['run_id'] = Variable<int>(runId.value);
    }
    if (probeKind.present) {
      map['probe_kind'] = Variable<String>(probeKind.value);
    }
    if (lostWindowSec.present) {
      map['lost_window_sec'] = Variable<int>(lostWindowSec.value);
    }
    if (rangeTestActive.present) {
      map['range_test_active'] = Variable<bool>(rangeTestActive.value);
    }
    if (packetCount.present) {
      map['packet_count'] = Variable<int>(packetCount.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (recordedWithPro.present) {
      map['recorded_with_pro'] = Variable<bool>(recordedWithPro.value);
    }
    if (uuid.present) {
      map['uuid'] = Variable<String>(uuid.value);
    }
    if (channelName.present) {
      map['channel_name'] = Variable<String>(channelName.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionsCompanion(')
          ..write('id: $id, ')
          ..write('coverageMapId: $coverageMapId, ')
          ..write('name: $name, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('isActive: $isActive, ')
          ..write('remoteNodeId: $remoteNodeId, ')
          ..write('baseNodeId: $baseNodeId, ')
          ..write('hwAntenna: $hwAntenna, ')
          ..write('hwNodeModel: $hwNodeModel, ')
          ..write('hwNotes: $hwNotes, ')
          ..write('loraPreset: $loraPreset, ')
          ..write('protocol: $protocol, ')
          ..write('pingIntervalSec: $pingIntervalSec, ')
          ..write('packetAirtimeMs: $packetAirtimeMs, ')
          ..write('mobileRigId: $mobileRigId, ')
          ..write('baseRigId: $baseRigId, ')
          ..write('mobileRigJson: $mobileRigJson, ')
          ..write('baseRigJson: $baseRigJson, ')
          ..write('radioAirUtilTx: $radioAirUtilTx, ')
          ..write('radioChannelUtil: $radioChannelUtil, ')
          ..write('beaconKind: $beaconKind, ')
          ..write('beaconIntervalSec: $beaconIntervalSec, ')
          ..write('region: $region, ')
          ..write('frequencySlot: $frequencySlot, ')
          ..write('txPowerDbm: $txPowerDbm, ')
          ..write('hopLimit: $hopLimit, ')
          ..write('frequencyMhz: $frequencyMhz, ')
          ..write('baseTxPowerDbm: $baseTxPowerDbm, ')
          ..write('testStepId: $testStepId, ')
          ..write('runId: $runId, ')
          ..write('probeKind: $probeKind, ')
          ..write('lostWindowSec: $lostWindowSec, ')
          ..write('rangeTestActive: $rangeTestActive, ')
          ..write('packetCount: $packetCount, ')
          ..write('mode: $mode, ')
          ..write('recordedWithPro: $recordedWithPro, ')
          ..write('uuid: $uuid, ')
          ..write('channelName: $channelName')
          ..write(')'))
        .toString();
  }
}

class $PacketEventsTable extends PacketEvents
    with TableInfo<$PacketEventsTable, PacketEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PacketEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _sessionIdMeta =
      const VerificationMeta('sessionId');
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
      'session_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES sessions (id)'));
  static const VerificationMeta _timestampMeta =
      const VerificationMeta('timestamp');
  @override
  late final GeneratedColumn<DateTime> timestamp = GeneratedColumn<DateTime>(
      'timestamp', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _directionMeta =
      const VerificationMeta('direction');
  @override
  late final GeneratedColumn<String> direction = GeneratedColumn<String>(
      'direction', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sourceNodeIdMeta =
      const VerificationMeta('sourceNodeId');
  @override
  late final GeneratedColumn<int> sourceNodeId = GeneratedColumn<int>(
      'source_node_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES nodes (id)'));
  static const VerificationMeta _rxSnrMeta = const VerificationMeta('rxSnr');
  @override
  late final GeneratedColumn<double> rxSnr = GeneratedColumn<double>(
      'rx_snr', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _rxRssiMeta = const VerificationMeta('rxRssi');
  @override
  late final GeneratedColumn<int> rxRssi = GeneratedColumn<int>(
      'rx_rssi', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _hopCountMeta =
      const VerificationMeta('hopCount');
  @override
  late final GeneratedColumn<int> hopCount = GeneratedColumn<int>(
      'hop_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _rxLatMeta = const VerificationMeta('rxLat');
  @override
  late final GeneratedColumn<double> rxLat = GeneratedColumn<double>(
      'rx_lat', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _rxLonMeta = const VerificationMeta('rxLon');
  @override
  late final GeneratedColumn<double> rxLon = GeneratedColumn<double>(
      'rx_lon', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _rxAltMeta = const VerificationMeta('rxAlt');
  @override
  late final GeneratedColumn<double> rxAlt = GeneratedColumn<double>(
      'rx_alt', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _gpsAccuracyMeta =
      const VerificationMeta('gpsAccuracy');
  @override
  late final GeneratedColumn<double> gpsAccuracy = GeneratedColumn<double>(
      'gps_accuracy', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _packetTypeMeta =
      const VerificationMeta('packetType');
  @override
  late final GeneratedColumn<String> packetType = GeneratedColumn<String>(
      'packet_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _meshPacketIdMeta =
      const VerificationMeta('meshPacketId');
  @override
  late final GeneratedColumn<int> meshPacketId = GeneratedColumn<int>(
      'mesh_packet_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _channelIndexMeta =
      const VerificationMeta('channelIndex');
  @override
  late final GeneratedColumn<int> channelIndex = GeneratedColumn<int>(
      'channel_index', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _viaMqttMeta =
      const VerificationMeta('viaMqtt');
  @override
  late final GeneratedColumn<bool> viaMqtt = GeneratedColumn<bool>(
      'via_mqtt', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("via_mqtt" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
      'seq', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _sourceKindMeta =
      const VerificationMeta('sourceKind');
  @override
  late final GeneratedColumn<String> sourceKind = GeneratedColumn<String>(
      'source_kind', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('passive'));
  static const VerificationMeta _baseChannelUtilMeta =
      const VerificationMeta('baseChannelUtil');
  @override
  late final GeneratedColumn<double> baseChannelUtil = GeneratedColumn<double>(
      'base_channel_util', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _uplinkSnrMeta =
      const VerificationMeta('uplinkSnr');
  @override
  late final GeneratedColumn<double> uplinkSnr = GeneratedColumn<double>(
      'uplink_snr', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _fromNodeNumMeta =
      const VerificationMeta('fromNodeNum');
  @override
  late final GeneratedColumn<int> fromNodeNum = GeneratedColumn<int>(
      'from_node_num', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _toNodeNumMeta =
      const VerificationMeta('toNodeNum');
  @override
  late final GeneratedColumn<int> toNodeNum = GeneratedColumn<int>(
      'to_node_num', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _hopStartMeta =
      const VerificationMeta('hopStart');
  @override
  late final GeneratedColumn<int> hopStart = GeneratedColumn<int>(
      'hop_start', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _hopLimitMeta =
      const VerificationMeta('hopLimit');
  @override
  late final GeneratedColumn<int> hopLimit = GeneratedColumn<int>(
      'hop_limit', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _relayNodeMeta =
      const VerificationMeta('relayNode');
  @override
  late final GeneratedColumn<int> relayNode = GeneratedColumn<int>(
      'relay_node', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _uplinkRssiMeta =
      const VerificationMeta('uplinkRssi');
  @override
  late final GeneratedColumn<int> uplinkRssi = GeneratedColumn<int>(
      'uplink_rssi', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _uplinkHopCountMeta =
      const VerificationMeta('uplinkHopCount');
  @override
  late final GeneratedColumn<int> uplinkHopCount = GeneratedColumn<int>(
      'uplink_hop_count', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _uplinkRelayMeta =
      const VerificationMeta('uplinkRelay');
  @override
  late final GeneratedColumn<int> uplinkRelay = GeneratedColumn<int>(
      'uplink_relay', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _baseRxAtMeta =
      const VerificationMeta('baseRxAt');
  @override
  late final GeneratedColumn<DateTime> baseRxAt = GeneratedColumn<DateTime>(
      'base_rx_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _outLegMsMeta =
      const VerificationMeta('outLegMs');
  @override
  late final GeneratedColumn<int> outLegMs = GeneratedColumn<int>(
      'out_leg_ms', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _backLegMsMeta =
      const VerificationMeta('backLegMs');
  @override
  late final GeneratedColumn<int> backLegMs = GeneratedColumn<int>(
      'back_leg_ms', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _baseProcessingMsMeta =
      const VerificationMeta('baseProcessingMs');
  @override
  late final GeneratedColumn<int> baseProcessingMs = GeneratedColumn<int>(
      'base_processing_ms', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _baseTxPowerDbmMeta =
      const VerificationMeta('baseTxPowerDbm');
  @override
  late final GeneratedColumn<int> baseTxPowerDbm = GeneratedColumn<int>(
      'base_tx_power_dbm', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _baseDeviceRoleMeta =
      const VerificationMeta('baseDeviceRole');
  @override
  late final GeneratedColumn<String> baseDeviceRole = GeneratedColumn<String>(
      'base_device_role', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _relayRxSnrMeta =
      const VerificationMeta('relayRxSnr');
  @override
  late final GeneratedColumn<double> relayRxSnr = GeneratedColumn<double>(
      'relay_rx_snr', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _relayRxRssiMeta =
      const VerificationMeta('relayRxRssi');
  @override
  late final GeneratedColumn<int> relayRxRssi = GeneratedColumn<int>(
      'relay_rx_rssi', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _routeOutMeta =
      const VerificationMeta('routeOut');
  @override
  late final GeneratedColumn<String> routeOut = GeneratedColumn<String>(
      'route_out', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _routeBackMeta =
      const VerificationMeta('routeBack');
  @override
  late final GeneratedColumn<String> routeBack = GeneratedColumn<String>(
      'route_back', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _snrOutHopsMeta =
      const VerificationMeta('snrOutHops');
  @override
  late final GeneratedColumn<String> snrOutHops = GeneratedColumn<String>(
      'snr_out_hops', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _snrBackHopsMeta =
      const VerificationMeta('snrBackHops');
  @override
  late final GeneratedColumn<String> snrBackHops = GeneratedColumn<String>(
      'snr_back_hops', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _traceErrorMeta =
      const VerificationMeta('traceError');
  @override
  late final GeneratedColumn<String> traceError = GeneratedColumn<String>(
      'trace_error', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _radioRxTimeMeta =
      const VerificationMeta('radioRxTime');
  @override
  late final GeneratedColumn<DateTime> radioRxTime = GeneratedColumn<DateTime>(
      'radio_rx_time', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        sessionId,
        timestamp,
        direction,
        sourceNodeId,
        rxSnr,
        rxRssi,
        hopCount,
        rxLat,
        rxLon,
        rxAlt,
        gpsAccuracy,
        packetType,
        meshPacketId,
        channelIndex,
        viaMqtt,
        seq,
        sourceKind,
        baseChannelUtil,
        uplinkSnr,
        fromNodeNum,
        toNodeNum,
        hopStart,
        hopLimit,
        relayNode,
        uplinkRssi,
        uplinkHopCount,
        uplinkRelay,
        baseRxAt,
        outLegMs,
        backLegMs,
        baseProcessingMs,
        baseTxPowerDbm,
        baseDeviceRole,
        relayRxSnr,
        relayRxRssi,
        routeOut,
        routeBack,
        snrOutHops,
        snrBackHops,
        traceError,
        radioRxTime
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'packet_events';
  @override
  VerificationContext validateIntegrity(Insertable<PacketEvent> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(_sessionIdMeta,
          sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta));
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(_timestampMeta,
          timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta));
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('direction')) {
      context.handle(_directionMeta,
          direction.isAcceptableOrUnknown(data['direction']!, _directionMeta));
    } else if (isInserting) {
      context.missing(_directionMeta);
    }
    if (data.containsKey('source_node_id')) {
      context.handle(
          _sourceNodeIdMeta,
          sourceNodeId.isAcceptableOrUnknown(
              data['source_node_id']!, _sourceNodeIdMeta));
    } else if (isInserting) {
      context.missing(_sourceNodeIdMeta);
    }
    if (data.containsKey('rx_snr')) {
      context.handle(
          _rxSnrMeta, rxSnr.isAcceptableOrUnknown(data['rx_snr']!, _rxSnrMeta));
    }
    if (data.containsKey('rx_rssi')) {
      context.handle(_rxRssiMeta,
          rxRssi.isAcceptableOrUnknown(data['rx_rssi']!, _rxRssiMeta));
    }
    if (data.containsKey('hop_count')) {
      context.handle(_hopCountMeta,
          hopCount.isAcceptableOrUnknown(data['hop_count']!, _hopCountMeta));
    }
    if (data.containsKey('rx_lat')) {
      context.handle(
          _rxLatMeta, rxLat.isAcceptableOrUnknown(data['rx_lat']!, _rxLatMeta));
    }
    if (data.containsKey('rx_lon')) {
      context.handle(
          _rxLonMeta, rxLon.isAcceptableOrUnknown(data['rx_lon']!, _rxLonMeta));
    }
    if (data.containsKey('rx_alt')) {
      context.handle(
          _rxAltMeta, rxAlt.isAcceptableOrUnknown(data['rx_alt']!, _rxAltMeta));
    }
    if (data.containsKey('gps_accuracy')) {
      context.handle(
          _gpsAccuracyMeta,
          gpsAccuracy.isAcceptableOrUnknown(
              data['gps_accuracy']!, _gpsAccuracyMeta));
    }
    if (data.containsKey('packet_type')) {
      context.handle(
          _packetTypeMeta,
          packetType.isAcceptableOrUnknown(
              data['packet_type']!, _packetTypeMeta));
    } else if (isInserting) {
      context.missing(_packetTypeMeta);
    }
    if (data.containsKey('mesh_packet_id')) {
      context.handle(
          _meshPacketIdMeta,
          meshPacketId.isAcceptableOrUnknown(
              data['mesh_packet_id']!, _meshPacketIdMeta));
    }
    if (data.containsKey('channel_index')) {
      context.handle(
          _channelIndexMeta,
          channelIndex.isAcceptableOrUnknown(
              data['channel_index']!, _channelIndexMeta));
    }
    if (data.containsKey('via_mqtt')) {
      context.handle(_viaMqttMeta,
          viaMqtt.isAcceptableOrUnknown(data['via_mqtt']!, _viaMqttMeta));
    }
    if (data.containsKey('seq')) {
      context.handle(
          _seqMeta, seq.isAcceptableOrUnknown(data['seq']!, _seqMeta));
    }
    if (data.containsKey('source_kind')) {
      context.handle(
          _sourceKindMeta,
          sourceKind.isAcceptableOrUnknown(
              data['source_kind']!, _sourceKindMeta));
    }
    if (data.containsKey('base_channel_util')) {
      context.handle(
          _baseChannelUtilMeta,
          baseChannelUtil.isAcceptableOrUnknown(
              data['base_channel_util']!, _baseChannelUtilMeta));
    }
    if (data.containsKey('uplink_snr')) {
      context.handle(_uplinkSnrMeta,
          uplinkSnr.isAcceptableOrUnknown(data['uplink_snr']!, _uplinkSnrMeta));
    }
    if (data.containsKey('from_node_num')) {
      context.handle(
          _fromNodeNumMeta,
          fromNodeNum.isAcceptableOrUnknown(
              data['from_node_num']!, _fromNodeNumMeta));
    }
    if (data.containsKey('to_node_num')) {
      context.handle(
          _toNodeNumMeta,
          toNodeNum.isAcceptableOrUnknown(
              data['to_node_num']!, _toNodeNumMeta));
    }
    if (data.containsKey('hop_start')) {
      context.handle(_hopStartMeta,
          hopStart.isAcceptableOrUnknown(data['hop_start']!, _hopStartMeta));
    }
    if (data.containsKey('hop_limit')) {
      context.handle(_hopLimitMeta,
          hopLimit.isAcceptableOrUnknown(data['hop_limit']!, _hopLimitMeta));
    }
    if (data.containsKey('relay_node')) {
      context.handle(_relayNodeMeta,
          relayNode.isAcceptableOrUnknown(data['relay_node']!, _relayNodeMeta));
    }
    if (data.containsKey('uplink_rssi')) {
      context.handle(
          _uplinkRssiMeta,
          uplinkRssi.isAcceptableOrUnknown(
              data['uplink_rssi']!, _uplinkRssiMeta));
    }
    if (data.containsKey('uplink_hop_count')) {
      context.handle(
          _uplinkHopCountMeta,
          uplinkHopCount.isAcceptableOrUnknown(
              data['uplink_hop_count']!, _uplinkHopCountMeta));
    }
    if (data.containsKey('uplink_relay')) {
      context.handle(
          _uplinkRelayMeta,
          uplinkRelay.isAcceptableOrUnknown(
              data['uplink_relay']!, _uplinkRelayMeta));
    }
    if (data.containsKey('base_rx_at')) {
      context.handle(_baseRxAtMeta,
          baseRxAt.isAcceptableOrUnknown(data['base_rx_at']!, _baseRxAtMeta));
    }
    if (data.containsKey('out_leg_ms')) {
      context.handle(_outLegMsMeta,
          outLegMs.isAcceptableOrUnknown(data['out_leg_ms']!, _outLegMsMeta));
    }
    if (data.containsKey('back_leg_ms')) {
      context.handle(
          _backLegMsMeta,
          backLegMs.isAcceptableOrUnknown(
              data['back_leg_ms']!, _backLegMsMeta));
    }
    if (data.containsKey('base_processing_ms')) {
      context.handle(
          _baseProcessingMsMeta,
          baseProcessingMs.isAcceptableOrUnknown(
              data['base_processing_ms']!, _baseProcessingMsMeta));
    }
    if (data.containsKey('base_tx_power_dbm')) {
      context.handle(
          _baseTxPowerDbmMeta,
          baseTxPowerDbm.isAcceptableOrUnknown(
              data['base_tx_power_dbm']!, _baseTxPowerDbmMeta));
    }
    if (data.containsKey('base_device_role')) {
      context.handle(
          _baseDeviceRoleMeta,
          baseDeviceRole.isAcceptableOrUnknown(
              data['base_device_role']!, _baseDeviceRoleMeta));
    }
    if (data.containsKey('relay_rx_snr')) {
      context.handle(
          _relayRxSnrMeta,
          relayRxSnr.isAcceptableOrUnknown(
              data['relay_rx_snr']!, _relayRxSnrMeta));
    }
    if (data.containsKey('relay_rx_rssi')) {
      context.handle(
          _relayRxRssiMeta,
          relayRxRssi.isAcceptableOrUnknown(
              data['relay_rx_rssi']!, _relayRxRssiMeta));
    }
    if (data.containsKey('route_out')) {
      context.handle(_routeOutMeta,
          routeOut.isAcceptableOrUnknown(data['route_out']!, _routeOutMeta));
    }
    if (data.containsKey('route_back')) {
      context.handle(_routeBackMeta,
          routeBack.isAcceptableOrUnknown(data['route_back']!, _routeBackMeta));
    }
    if (data.containsKey('snr_out_hops')) {
      context.handle(
          _snrOutHopsMeta,
          snrOutHops.isAcceptableOrUnknown(
              data['snr_out_hops']!, _snrOutHopsMeta));
    }
    if (data.containsKey('snr_back_hops')) {
      context.handle(
          _snrBackHopsMeta,
          snrBackHops.isAcceptableOrUnknown(
              data['snr_back_hops']!, _snrBackHopsMeta));
    }
    if (data.containsKey('trace_error')) {
      context.handle(
          _traceErrorMeta,
          traceError.isAcceptableOrUnknown(
              data['trace_error']!, _traceErrorMeta));
    }
    if (data.containsKey('radio_rx_time')) {
      context.handle(
          _radioRxTimeMeta,
          radioRxTime.isAcceptableOrUnknown(
              data['radio_rx_time']!, _radioRxTimeMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PacketEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PacketEvent(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sessionId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}session_id'])!,
      timestamp: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}timestamp'])!,
      direction: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}direction'])!,
      sourceNodeId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}source_node_id'])!,
      rxSnr: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}rx_snr']),
      rxRssi: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}rx_rssi']),
      hopCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hop_count'])!,
      rxLat: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}rx_lat']),
      rxLon: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}rx_lon']),
      rxAlt: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}rx_alt']),
      gpsAccuracy: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}gps_accuracy']),
      packetType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}packet_type'])!,
      meshPacketId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}mesh_packet_id']),
      channelIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}channel_index'])!,
      viaMqtt: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}via_mqtt'])!,
      seq: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}seq']),
      sourceKind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source_kind'])!,
      baseChannelUtil: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}base_channel_util']),
      uplinkSnr: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}uplink_snr']),
      fromNodeNum: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}from_node_num']),
      toNodeNum: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}to_node_num']),
      hopStart: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hop_start']),
      hopLimit: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hop_limit']),
      relayNode: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}relay_node']),
      uplinkRssi: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}uplink_rssi']),
      uplinkHopCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}uplink_hop_count']),
      uplinkRelay: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}uplink_relay']),
      baseRxAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}base_rx_at']),
      outLegMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}out_leg_ms']),
      backLegMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}back_leg_ms']),
      baseProcessingMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}base_processing_ms']),
      baseTxPowerDbm: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}base_tx_power_dbm']),
      baseDeviceRole: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}base_device_role']),
      relayRxSnr: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}relay_rx_snr']),
      relayRxRssi: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}relay_rx_rssi']),
      routeOut: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}route_out']),
      routeBack: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}route_back']),
      snrOutHops: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}snr_out_hops']),
      snrBackHops: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}snr_back_hops']),
      traceError: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}trace_error']),
      radioRxTime: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}radio_rx_time']),
    );
  }

  @override
  $PacketEventsTable createAlias(String alias) {
    return $PacketEventsTable(attachedDatabase, alias);
  }
}

class PacketEvent extends DataClass implements Insertable<PacketEvent> {
  final int id;
  final int sessionId;
  final DateTime timestamp;
  final String direction;
  final int sourceNodeId;
  final double? rxSnr;
  final int? rxRssi;
  final int hopCount;
  final double? rxLat;
  final double? rxLon;
  final double? rxAlt;
  final double? gpsAccuracy;
  final String packetType;
  final int? meshPacketId;
  final int channelIndex;
  final bool viaMqtt;

  /// Beacon sequence number (Range Test `seq N`); null for anything else
  /// (schema v7).
  final int? seq;

  /// What produced the row (schema v7): `range_test | telemetry | position |
  /// ack | traceroute | passive | telemetry_miss | log_only`. Rows from
  /// before v7 and ordinary non-beacon packets are `passive`; `log_only`
  /// rows (schema v10) are packets whose over-the-air origin is unknown,
  /// kept for the log but never a coverage sample (`SourceKind.notSamples`).
  final String sourceKind;

  /// The sender's own channel utilisation (%) from a telemetry beacon:
  /// busy/noise context at the base end (schema v7).
  final double? baseChannelUtil;

  /// How well the base heard our ping (mobile → base, dB), on ping reply
  /// rows when the protocol reports it (MeshCore trace hop SNR). Null
  /// otherwise (schema v10).
  final double? uplinkSnr;

  /// Mesh node numbers of the sender and the destination as the packet
  /// carried them (denormalised: exports and merges need no node join).
  final int? fromNodeNum;
  final int? toNodeNum;

  /// Raw hop fields of the received packet (`hop_count` is derived;
  /// `hop_start` 0 = hops unknown).
  final int? hopStart;
  final int? hopLimit;

  /// One-byte id of the node whose transmission we heard (Meshtastic
  /// `relay_node`, the last byte of its node number). On ping reply rows:
  /// the back leg's last relay.
  final int? relayNode;

  /// Ping reply rows, the out leg (you → base) as the base logger reports
  /// it, and the base side: RSSI, hops and last relay byte of the probe as
  /// the base heard it, when the base received it, leg times and the
  /// base's processing time (ms), the base's TX power and device role.
  /// Filled by the two-way probe (T3).
  final int? uplinkRssi;
  final int? uplinkHopCount;
  final int? uplinkRelay;
  final DateTime? baseRxAt;
  final int? outLegMs;
  final int? backLegMs;
  final int? baseProcessingMs;
  final int? baseTxPowerDbm;
  final String? baseDeviceRole;

  /// A relayed or implicit ping reply's signal: how our radio heard the
  /// last link (relay → us), never the base's. `rx_snr` / `rx_rssi` stay
  /// null on such rows so nothing reads it as the base's signal.
  final double? relayRxSnr;
  final int? relayRxRssi;

  /// A trace route row (`source_kind = 'traceroute'`, "Trace route now"):
  /// the paths as text in the shared spec's form ("You → Solar (6 dB) →
  /// Base (−2 dB)"), the SNR at each receiver on the way out / back
  /// (`;`-separated dB, `?` unknown; the last one is the target's / ours)
  /// and, when the trace failed, why (`TIMEOUT`, a routing error name…).
  /// Relays passed: `uplink_hop_count` (out) and `hop_count` (back).
  final String? routeOut;
  final String? routeBack;
  final String? snrOutHops;
  final String? snrBackHops;
  final String? traceError;

  /// When the radio says it received the packet (its own clock, Meshtastic
  /// `rx_time`; schema v15): for merging with another device's log. Null
  /// when the radio didn't say.
  final DateTime? radioRxTime;
  const PacketEvent(
      {required this.id,
      required this.sessionId,
      required this.timestamp,
      required this.direction,
      required this.sourceNodeId,
      this.rxSnr,
      this.rxRssi,
      required this.hopCount,
      this.rxLat,
      this.rxLon,
      this.rxAlt,
      this.gpsAccuracy,
      required this.packetType,
      this.meshPacketId,
      required this.channelIndex,
      required this.viaMqtt,
      this.seq,
      required this.sourceKind,
      this.baseChannelUtil,
      this.uplinkSnr,
      this.fromNodeNum,
      this.toNodeNum,
      this.hopStart,
      this.hopLimit,
      this.relayNode,
      this.uplinkRssi,
      this.uplinkHopCount,
      this.uplinkRelay,
      this.baseRxAt,
      this.outLegMs,
      this.backLegMs,
      this.baseProcessingMs,
      this.baseTxPowerDbm,
      this.baseDeviceRole,
      this.relayRxSnr,
      this.relayRxRssi,
      this.routeOut,
      this.routeBack,
      this.snrOutHops,
      this.snrBackHops,
      this.traceError,
      this.radioRxTime});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_id'] = Variable<int>(sessionId);
    map['timestamp'] = Variable<DateTime>(timestamp);
    map['direction'] = Variable<String>(direction);
    map['source_node_id'] = Variable<int>(sourceNodeId);
    if (!nullToAbsent || rxSnr != null) {
      map['rx_snr'] = Variable<double>(rxSnr);
    }
    if (!nullToAbsent || rxRssi != null) {
      map['rx_rssi'] = Variable<int>(rxRssi);
    }
    map['hop_count'] = Variable<int>(hopCount);
    if (!nullToAbsent || rxLat != null) {
      map['rx_lat'] = Variable<double>(rxLat);
    }
    if (!nullToAbsent || rxLon != null) {
      map['rx_lon'] = Variable<double>(rxLon);
    }
    if (!nullToAbsent || rxAlt != null) {
      map['rx_alt'] = Variable<double>(rxAlt);
    }
    if (!nullToAbsent || gpsAccuracy != null) {
      map['gps_accuracy'] = Variable<double>(gpsAccuracy);
    }
    map['packet_type'] = Variable<String>(packetType);
    if (!nullToAbsent || meshPacketId != null) {
      map['mesh_packet_id'] = Variable<int>(meshPacketId);
    }
    map['channel_index'] = Variable<int>(channelIndex);
    map['via_mqtt'] = Variable<bool>(viaMqtt);
    if (!nullToAbsent || seq != null) {
      map['seq'] = Variable<int>(seq);
    }
    map['source_kind'] = Variable<String>(sourceKind);
    if (!nullToAbsent || baseChannelUtil != null) {
      map['base_channel_util'] = Variable<double>(baseChannelUtil);
    }
    if (!nullToAbsent || uplinkSnr != null) {
      map['uplink_snr'] = Variable<double>(uplinkSnr);
    }
    if (!nullToAbsent || fromNodeNum != null) {
      map['from_node_num'] = Variable<int>(fromNodeNum);
    }
    if (!nullToAbsent || toNodeNum != null) {
      map['to_node_num'] = Variable<int>(toNodeNum);
    }
    if (!nullToAbsent || hopStart != null) {
      map['hop_start'] = Variable<int>(hopStart);
    }
    if (!nullToAbsent || hopLimit != null) {
      map['hop_limit'] = Variable<int>(hopLimit);
    }
    if (!nullToAbsent || relayNode != null) {
      map['relay_node'] = Variable<int>(relayNode);
    }
    if (!nullToAbsent || uplinkRssi != null) {
      map['uplink_rssi'] = Variable<int>(uplinkRssi);
    }
    if (!nullToAbsent || uplinkHopCount != null) {
      map['uplink_hop_count'] = Variable<int>(uplinkHopCount);
    }
    if (!nullToAbsent || uplinkRelay != null) {
      map['uplink_relay'] = Variable<int>(uplinkRelay);
    }
    if (!nullToAbsent || baseRxAt != null) {
      map['base_rx_at'] = Variable<DateTime>(baseRxAt);
    }
    if (!nullToAbsent || outLegMs != null) {
      map['out_leg_ms'] = Variable<int>(outLegMs);
    }
    if (!nullToAbsent || backLegMs != null) {
      map['back_leg_ms'] = Variable<int>(backLegMs);
    }
    if (!nullToAbsent || baseProcessingMs != null) {
      map['base_processing_ms'] = Variable<int>(baseProcessingMs);
    }
    if (!nullToAbsent || baseTxPowerDbm != null) {
      map['base_tx_power_dbm'] = Variable<int>(baseTxPowerDbm);
    }
    if (!nullToAbsent || baseDeviceRole != null) {
      map['base_device_role'] = Variable<String>(baseDeviceRole);
    }
    if (!nullToAbsent || relayRxSnr != null) {
      map['relay_rx_snr'] = Variable<double>(relayRxSnr);
    }
    if (!nullToAbsent || relayRxRssi != null) {
      map['relay_rx_rssi'] = Variable<int>(relayRxRssi);
    }
    if (!nullToAbsent || routeOut != null) {
      map['route_out'] = Variable<String>(routeOut);
    }
    if (!nullToAbsent || routeBack != null) {
      map['route_back'] = Variable<String>(routeBack);
    }
    if (!nullToAbsent || snrOutHops != null) {
      map['snr_out_hops'] = Variable<String>(snrOutHops);
    }
    if (!nullToAbsent || snrBackHops != null) {
      map['snr_back_hops'] = Variable<String>(snrBackHops);
    }
    if (!nullToAbsent || traceError != null) {
      map['trace_error'] = Variable<String>(traceError);
    }
    if (!nullToAbsent || radioRxTime != null) {
      map['radio_rx_time'] = Variable<DateTime>(radioRxTime);
    }
    return map;
  }

  PacketEventsCompanion toCompanion(bool nullToAbsent) {
    return PacketEventsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      timestamp: Value(timestamp),
      direction: Value(direction),
      sourceNodeId: Value(sourceNodeId),
      rxSnr:
          rxSnr == null && nullToAbsent ? const Value.absent() : Value(rxSnr),
      rxRssi:
          rxRssi == null && nullToAbsent ? const Value.absent() : Value(rxRssi),
      hopCount: Value(hopCount),
      rxLat:
          rxLat == null && nullToAbsent ? const Value.absent() : Value(rxLat),
      rxLon:
          rxLon == null && nullToAbsent ? const Value.absent() : Value(rxLon),
      rxAlt:
          rxAlt == null && nullToAbsent ? const Value.absent() : Value(rxAlt),
      gpsAccuracy: gpsAccuracy == null && nullToAbsent
          ? const Value.absent()
          : Value(gpsAccuracy),
      packetType: Value(packetType),
      meshPacketId: meshPacketId == null && nullToAbsent
          ? const Value.absent()
          : Value(meshPacketId),
      channelIndex: Value(channelIndex),
      viaMqtt: Value(viaMqtt),
      seq: seq == null && nullToAbsent ? const Value.absent() : Value(seq),
      sourceKind: Value(sourceKind),
      baseChannelUtil: baseChannelUtil == null && nullToAbsent
          ? const Value.absent()
          : Value(baseChannelUtil),
      uplinkSnr: uplinkSnr == null && nullToAbsent
          ? const Value.absent()
          : Value(uplinkSnr),
      fromNodeNum: fromNodeNum == null && nullToAbsent
          ? const Value.absent()
          : Value(fromNodeNum),
      toNodeNum: toNodeNum == null && nullToAbsent
          ? const Value.absent()
          : Value(toNodeNum),
      hopStart: hopStart == null && nullToAbsent
          ? const Value.absent()
          : Value(hopStart),
      hopLimit: hopLimit == null && nullToAbsent
          ? const Value.absent()
          : Value(hopLimit),
      relayNode: relayNode == null && nullToAbsent
          ? const Value.absent()
          : Value(relayNode),
      uplinkRssi: uplinkRssi == null && nullToAbsent
          ? const Value.absent()
          : Value(uplinkRssi),
      uplinkHopCount: uplinkHopCount == null && nullToAbsent
          ? const Value.absent()
          : Value(uplinkHopCount),
      uplinkRelay: uplinkRelay == null && nullToAbsent
          ? const Value.absent()
          : Value(uplinkRelay),
      baseRxAt: baseRxAt == null && nullToAbsent
          ? const Value.absent()
          : Value(baseRxAt),
      outLegMs: outLegMs == null && nullToAbsent
          ? const Value.absent()
          : Value(outLegMs),
      backLegMs: backLegMs == null && nullToAbsent
          ? const Value.absent()
          : Value(backLegMs),
      baseProcessingMs: baseProcessingMs == null && nullToAbsent
          ? const Value.absent()
          : Value(baseProcessingMs),
      baseTxPowerDbm: baseTxPowerDbm == null && nullToAbsent
          ? const Value.absent()
          : Value(baseTxPowerDbm),
      baseDeviceRole: baseDeviceRole == null && nullToAbsent
          ? const Value.absent()
          : Value(baseDeviceRole),
      relayRxSnr: relayRxSnr == null && nullToAbsent
          ? const Value.absent()
          : Value(relayRxSnr),
      relayRxRssi: relayRxRssi == null && nullToAbsent
          ? const Value.absent()
          : Value(relayRxRssi),
      routeOut: routeOut == null && nullToAbsent
          ? const Value.absent()
          : Value(routeOut),
      routeBack: routeBack == null && nullToAbsent
          ? const Value.absent()
          : Value(routeBack),
      snrOutHops: snrOutHops == null && nullToAbsent
          ? const Value.absent()
          : Value(snrOutHops),
      snrBackHops: snrBackHops == null && nullToAbsent
          ? const Value.absent()
          : Value(snrBackHops),
      traceError: traceError == null && nullToAbsent
          ? const Value.absent()
          : Value(traceError),
      radioRxTime: radioRxTime == null && nullToAbsent
          ? const Value.absent()
          : Value(radioRxTime),
    );
  }

  factory PacketEvent.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PacketEvent(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      timestamp: serializer.fromJson<DateTime>(json['timestamp']),
      direction: serializer.fromJson<String>(json['direction']),
      sourceNodeId: serializer.fromJson<int>(json['sourceNodeId']),
      rxSnr: serializer.fromJson<double?>(json['rxSnr']),
      rxRssi: serializer.fromJson<int?>(json['rxRssi']),
      hopCount: serializer.fromJson<int>(json['hopCount']),
      rxLat: serializer.fromJson<double?>(json['rxLat']),
      rxLon: serializer.fromJson<double?>(json['rxLon']),
      rxAlt: serializer.fromJson<double?>(json['rxAlt']),
      gpsAccuracy: serializer.fromJson<double?>(json['gpsAccuracy']),
      packetType: serializer.fromJson<String>(json['packetType']),
      meshPacketId: serializer.fromJson<int?>(json['meshPacketId']),
      channelIndex: serializer.fromJson<int>(json['channelIndex']),
      viaMqtt: serializer.fromJson<bool>(json['viaMqtt']),
      seq: serializer.fromJson<int?>(json['seq']),
      sourceKind: serializer.fromJson<String>(json['sourceKind']),
      baseChannelUtil: serializer.fromJson<double?>(json['baseChannelUtil']),
      uplinkSnr: serializer.fromJson<double?>(json['uplinkSnr']),
      fromNodeNum: serializer.fromJson<int?>(json['fromNodeNum']),
      toNodeNum: serializer.fromJson<int?>(json['toNodeNum']),
      hopStart: serializer.fromJson<int?>(json['hopStart']),
      hopLimit: serializer.fromJson<int?>(json['hopLimit']),
      relayNode: serializer.fromJson<int?>(json['relayNode']),
      uplinkRssi: serializer.fromJson<int?>(json['uplinkRssi']),
      uplinkHopCount: serializer.fromJson<int?>(json['uplinkHopCount']),
      uplinkRelay: serializer.fromJson<int?>(json['uplinkRelay']),
      baseRxAt: serializer.fromJson<DateTime?>(json['baseRxAt']),
      outLegMs: serializer.fromJson<int?>(json['outLegMs']),
      backLegMs: serializer.fromJson<int?>(json['backLegMs']),
      baseProcessingMs: serializer.fromJson<int?>(json['baseProcessingMs']),
      baseTxPowerDbm: serializer.fromJson<int?>(json['baseTxPowerDbm']),
      baseDeviceRole: serializer.fromJson<String?>(json['baseDeviceRole']),
      relayRxSnr: serializer.fromJson<double?>(json['relayRxSnr']),
      relayRxRssi: serializer.fromJson<int?>(json['relayRxRssi']),
      routeOut: serializer.fromJson<String?>(json['routeOut']),
      routeBack: serializer.fromJson<String?>(json['routeBack']),
      snrOutHops: serializer.fromJson<String?>(json['snrOutHops']),
      snrBackHops: serializer.fromJson<String?>(json['snrBackHops']),
      traceError: serializer.fromJson<String?>(json['traceError']),
      radioRxTime: serializer.fromJson<DateTime?>(json['radioRxTime']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<int>(sessionId),
      'timestamp': serializer.toJson<DateTime>(timestamp),
      'direction': serializer.toJson<String>(direction),
      'sourceNodeId': serializer.toJson<int>(sourceNodeId),
      'rxSnr': serializer.toJson<double?>(rxSnr),
      'rxRssi': serializer.toJson<int?>(rxRssi),
      'hopCount': serializer.toJson<int>(hopCount),
      'rxLat': serializer.toJson<double?>(rxLat),
      'rxLon': serializer.toJson<double?>(rxLon),
      'rxAlt': serializer.toJson<double?>(rxAlt),
      'gpsAccuracy': serializer.toJson<double?>(gpsAccuracy),
      'packetType': serializer.toJson<String>(packetType),
      'meshPacketId': serializer.toJson<int?>(meshPacketId),
      'channelIndex': serializer.toJson<int>(channelIndex),
      'viaMqtt': serializer.toJson<bool>(viaMqtt),
      'seq': serializer.toJson<int?>(seq),
      'sourceKind': serializer.toJson<String>(sourceKind),
      'baseChannelUtil': serializer.toJson<double?>(baseChannelUtil),
      'uplinkSnr': serializer.toJson<double?>(uplinkSnr),
      'fromNodeNum': serializer.toJson<int?>(fromNodeNum),
      'toNodeNum': serializer.toJson<int?>(toNodeNum),
      'hopStart': serializer.toJson<int?>(hopStart),
      'hopLimit': serializer.toJson<int?>(hopLimit),
      'relayNode': serializer.toJson<int?>(relayNode),
      'uplinkRssi': serializer.toJson<int?>(uplinkRssi),
      'uplinkHopCount': serializer.toJson<int?>(uplinkHopCount),
      'uplinkRelay': serializer.toJson<int?>(uplinkRelay),
      'baseRxAt': serializer.toJson<DateTime?>(baseRxAt),
      'outLegMs': serializer.toJson<int?>(outLegMs),
      'backLegMs': serializer.toJson<int?>(backLegMs),
      'baseProcessingMs': serializer.toJson<int?>(baseProcessingMs),
      'baseTxPowerDbm': serializer.toJson<int?>(baseTxPowerDbm),
      'baseDeviceRole': serializer.toJson<String?>(baseDeviceRole),
      'relayRxSnr': serializer.toJson<double?>(relayRxSnr),
      'relayRxRssi': serializer.toJson<int?>(relayRxRssi),
      'routeOut': serializer.toJson<String?>(routeOut),
      'routeBack': serializer.toJson<String?>(routeBack),
      'snrOutHops': serializer.toJson<String?>(snrOutHops),
      'snrBackHops': serializer.toJson<String?>(snrBackHops),
      'traceError': serializer.toJson<String?>(traceError),
      'radioRxTime': serializer.toJson<DateTime?>(radioRxTime),
    };
  }

  PacketEvent copyWith(
          {int? id,
          int? sessionId,
          DateTime? timestamp,
          String? direction,
          int? sourceNodeId,
          Value<double?> rxSnr = const Value.absent(),
          Value<int?> rxRssi = const Value.absent(),
          int? hopCount,
          Value<double?> rxLat = const Value.absent(),
          Value<double?> rxLon = const Value.absent(),
          Value<double?> rxAlt = const Value.absent(),
          Value<double?> gpsAccuracy = const Value.absent(),
          String? packetType,
          Value<int?> meshPacketId = const Value.absent(),
          int? channelIndex,
          bool? viaMqtt,
          Value<int?> seq = const Value.absent(),
          String? sourceKind,
          Value<double?> baseChannelUtil = const Value.absent(),
          Value<double?> uplinkSnr = const Value.absent(),
          Value<int?> fromNodeNum = const Value.absent(),
          Value<int?> toNodeNum = const Value.absent(),
          Value<int?> hopStart = const Value.absent(),
          Value<int?> hopLimit = const Value.absent(),
          Value<int?> relayNode = const Value.absent(),
          Value<int?> uplinkRssi = const Value.absent(),
          Value<int?> uplinkHopCount = const Value.absent(),
          Value<int?> uplinkRelay = const Value.absent(),
          Value<DateTime?> baseRxAt = const Value.absent(),
          Value<int?> outLegMs = const Value.absent(),
          Value<int?> backLegMs = const Value.absent(),
          Value<int?> baseProcessingMs = const Value.absent(),
          Value<int?> baseTxPowerDbm = const Value.absent(),
          Value<String?> baseDeviceRole = const Value.absent(),
          Value<double?> relayRxSnr = const Value.absent(),
          Value<int?> relayRxRssi = const Value.absent(),
          Value<String?> routeOut = const Value.absent(),
          Value<String?> routeBack = const Value.absent(),
          Value<String?> snrOutHops = const Value.absent(),
          Value<String?> snrBackHops = const Value.absent(),
          Value<String?> traceError = const Value.absent(),
          Value<DateTime?> radioRxTime = const Value.absent()}) =>
      PacketEvent(
        id: id ?? this.id,
        sessionId: sessionId ?? this.sessionId,
        timestamp: timestamp ?? this.timestamp,
        direction: direction ?? this.direction,
        sourceNodeId: sourceNodeId ?? this.sourceNodeId,
        rxSnr: rxSnr.present ? rxSnr.value : this.rxSnr,
        rxRssi: rxRssi.present ? rxRssi.value : this.rxRssi,
        hopCount: hopCount ?? this.hopCount,
        rxLat: rxLat.present ? rxLat.value : this.rxLat,
        rxLon: rxLon.present ? rxLon.value : this.rxLon,
        rxAlt: rxAlt.present ? rxAlt.value : this.rxAlt,
        gpsAccuracy: gpsAccuracy.present ? gpsAccuracy.value : this.gpsAccuracy,
        packetType: packetType ?? this.packetType,
        meshPacketId:
            meshPacketId.present ? meshPacketId.value : this.meshPacketId,
        channelIndex: channelIndex ?? this.channelIndex,
        viaMqtt: viaMqtt ?? this.viaMqtt,
        seq: seq.present ? seq.value : this.seq,
        sourceKind: sourceKind ?? this.sourceKind,
        baseChannelUtil: baseChannelUtil.present
            ? baseChannelUtil.value
            : this.baseChannelUtil,
        uplinkSnr: uplinkSnr.present ? uplinkSnr.value : this.uplinkSnr,
        fromNodeNum: fromNodeNum.present ? fromNodeNum.value : this.fromNodeNum,
        toNodeNum: toNodeNum.present ? toNodeNum.value : this.toNodeNum,
        hopStart: hopStart.present ? hopStart.value : this.hopStart,
        hopLimit: hopLimit.present ? hopLimit.value : this.hopLimit,
        relayNode: relayNode.present ? relayNode.value : this.relayNode,
        uplinkRssi: uplinkRssi.present ? uplinkRssi.value : this.uplinkRssi,
        uplinkHopCount:
            uplinkHopCount.present ? uplinkHopCount.value : this.uplinkHopCount,
        uplinkRelay: uplinkRelay.present ? uplinkRelay.value : this.uplinkRelay,
        baseRxAt: baseRxAt.present ? baseRxAt.value : this.baseRxAt,
        outLegMs: outLegMs.present ? outLegMs.value : this.outLegMs,
        backLegMs: backLegMs.present ? backLegMs.value : this.backLegMs,
        baseProcessingMs: baseProcessingMs.present
            ? baseProcessingMs.value
            : this.baseProcessingMs,
        baseTxPowerDbm:
            baseTxPowerDbm.present ? baseTxPowerDbm.value : this.baseTxPowerDbm,
        baseDeviceRole:
            baseDeviceRole.present ? baseDeviceRole.value : this.baseDeviceRole,
        relayRxSnr: relayRxSnr.present ? relayRxSnr.value : this.relayRxSnr,
        relayRxRssi: relayRxRssi.present ? relayRxRssi.value : this.relayRxRssi,
        routeOut: routeOut.present ? routeOut.value : this.routeOut,
        routeBack: routeBack.present ? routeBack.value : this.routeBack,
        snrOutHops: snrOutHops.present ? snrOutHops.value : this.snrOutHops,
        snrBackHops: snrBackHops.present ? snrBackHops.value : this.snrBackHops,
        traceError: traceError.present ? traceError.value : this.traceError,
        radioRxTime: radioRxTime.present ? radioRxTime.value : this.radioRxTime,
      );
  PacketEvent copyWithCompanion(PacketEventsCompanion data) {
    return PacketEvent(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      direction: data.direction.present ? data.direction.value : this.direction,
      sourceNodeId: data.sourceNodeId.present
          ? data.sourceNodeId.value
          : this.sourceNodeId,
      rxSnr: data.rxSnr.present ? data.rxSnr.value : this.rxSnr,
      rxRssi: data.rxRssi.present ? data.rxRssi.value : this.rxRssi,
      hopCount: data.hopCount.present ? data.hopCount.value : this.hopCount,
      rxLat: data.rxLat.present ? data.rxLat.value : this.rxLat,
      rxLon: data.rxLon.present ? data.rxLon.value : this.rxLon,
      rxAlt: data.rxAlt.present ? data.rxAlt.value : this.rxAlt,
      gpsAccuracy:
          data.gpsAccuracy.present ? data.gpsAccuracy.value : this.gpsAccuracy,
      packetType:
          data.packetType.present ? data.packetType.value : this.packetType,
      meshPacketId: data.meshPacketId.present
          ? data.meshPacketId.value
          : this.meshPacketId,
      channelIndex: data.channelIndex.present
          ? data.channelIndex.value
          : this.channelIndex,
      viaMqtt: data.viaMqtt.present ? data.viaMqtt.value : this.viaMqtt,
      seq: data.seq.present ? data.seq.value : this.seq,
      sourceKind:
          data.sourceKind.present ? data.sourceKind.value : this.sourceKind,
      baseChannelUtil: data.baseChannelUtil.present
          ? data.baseChannelUtil.value
          : this.baseChannelUtil,
      uplinkSnr: data.uplinkSnr.present ? data.uplinkSnr.value : this.uplinkSnr,
      fromNodeNum:
          data.fromNodeNum.present ? data.fromNodeNum.value : this.fromNodeNum,
      toNodeNum: data.toNodeNum.present ? data.toNodeNum.value : this.toNodeNum,
      hopStart: data.hopStart.present ? data.hopStart.value : this.hopStart,
      hopLimit: data.hopLimit.present ? data.hopLimit.value : this.hopLimit,
      relayNode: data.relayNode.present ? data.relayNode.value : this.relayNode,
      uplinkRssi:
          data.uplinkRssi.present ? data.uplinkRssi.value : this.uplinkRssi,
      uplinkHopCount: data.uplinkHopCount.present
          ? data.uplinkHopCount.value
          : this.uplinkHopCount,
      uplinkRelay:
          data.uplinkRelay.present ? data.uplinkRelay.value : this.uplinkRelay,
      baseRxAt: data.baseRxAt.present ? data.baseRxAt.value : this.baseRxAt,
      outLegMs: data.outLegMs.present ? data.outLegMs.value : this.outLegMs,
      backLegMs: data.backLegMs.present ? data.backLegMs.value : this.backLegMs,
      baseProcessingMs: data.baseProcessingMs.present
          ? data.baseProcessingMs.value
          : this.baseProcessingMs,
      baseTxPowerDbm: data.baseTxPowerDbm.present
          ? data.baseTxPowerDbm.value
          : this.baseTxPowerDbm,
      baseDeviceRole: data.baseDeviceRole.present
          ? data.baseDeviceRole.value
          : this.baseDeviceRole,
      relayRxSnr:
          data.relayRxSnr.present ? data.relayRxSnr.value : this.relayRxSnr,
      relayRxRssi:
          data.relayRxRssi.present ? data.relayRxRssi.value : this.relayRxRssi,
      routeOut: data.routeOut.present ? data.routeOut.value : this.routeOut,
      routeBack: data.routeBack.present ? data.routeBack.value : this.routeBack,
      snrOutHops:
          data.snrOutHops.present ? data.snrOutHops.value : this.snrOutHops,
      snrBackHops:
          data.snrBackHops.present ? data.snrBackHops.value : this.snrBackHops,
      traceError:
          data.traceError.present ? data.traceError.value : this.traceError,
      radioRxTime:
          data.radioRxTime.present ? data.radioRxTime.value : this.radioRxTime,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PacketEvent(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('timestamp: $timestamp, ')
          ..write('direction: $direction, ')
          ..write('sourceNodeId: $sourceNodeId, ')
          ..write('rxSnr: $rxSnr, ')
          ..write('rxRssi: $rxRssi, ')
          ..write('hopCount: $hopCount, ')
          ..write('rxLat: $rxLat, ')
          ..write('rxLon: $rxLon, ')
          ..write('rxAlt: $rxAlt, ')
          ..write('gpsAccuracy: $gpsAccuracy, ')
          ..write('packetType: $packetType, ')
          ..write('meshPacketId: $meshPacketId, ')
          ..write('channelIndex: $channelIndex, ')
          ..write('viaMqtt: $viaMqtt, ')
          ..write('seq: $seq, ')
          ..write('sourceKind: $sourceKind, ')
          ..write('baseChannelUtil: $baseChannelUtil, ')
          ..write('uplinkSnr: $uplinkSnr, ')
          ..write('fromNodeNum: $fromNodeNum, ')
          ..write('toNodeNum: $toNodeNum, ')
          ..write('hopStart: $hopStart, ')
          ..write('hopLimit: $hopLimit, ')
          ..write('relayNode: $relayNode, ')
          ..write('uplinkRssi: $uplinkRssi, ')
          ..write('uplinkHopCount: $uplinkHopCount, ')
          ..write('uplinkRelay: $uplinkRelay, ')
          ..write('baseRxAt: $baseRxAt, ')
          ..write('outLegMs: $outLegMs, ')
          ..write('backLegMs: $backLegMs, ')
          ..write('baseProcessingMs: $baseProcessingMs, ')
          ..write('baseTxPowerDbm: $baseTxPowerDbm, ')
          ..write('baseDeviceRole: $baseDeviceRole, ')
          ..write('relayRxSnr: $relayRxSnr, ')
          ..write('relayRxRssi: $relayRxRssi, ')
          ..write('routeOut: $routeOut, ')
          ..write('routeBack: $routeBack, ')
          ..write('snrOutHops: $snrOutHops, ')
          ..write('snrBackHops: $snrBackHops, ')
          ..write('traceError: $traceError, ')
          ..write('radioRxTime: $radioRxTime')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        sessionId,
        timestamp,
        direction,
        sourceNodeId,
        rxSnr,
        rxRssi,
        hopCount,
        rxLat,
        rxLon,
        rxAlt,
        gpsAccuracy,
        packetType,
        meshPacketId,
        channelIndex,
        viaMqtt,
        seq,
        sourceKind,
        baseChannelUtil,
        uplinkSnr,
        fromNodeNum,
        toNodeNum,
        hopStart,
        hopLimit,
        relayNode,
        uplinkRssi,
        uplinkHopCount,
        uplinkRelay,
        baseRxAt,
        outLegMs,
        backLegMs,
        baseProcessingMs,
        baseTxPowerDbm,
        baseDeviceRole,
        relayRxSnr,
        relayRxRssi,
        routeOut,
        routeBack,
        snrOutHops,
        snrBackHops,
        traceError,
        radioRxTime
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PacketEvent &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.timestamp == this.timestamp &&
          other.direction == this.direction &&
          other.sourceNodeId == this.sourceNodeId &&
          other.rxSnr == this.rxSnr &&
          other.rxRssi == this.rxRssi &&
          other.hopCount == this.hopCount &&
          other.rxLat == this.rxLat &&
          other.rxLon == this.rxLon &&
          other.rxAlt == this.rxAlt &&
          other.gpsAccuracy == this.gpsAccuracy &&
          other.packetType == this.packetType &&
          other.meshPacketId == this.meshPacketId &&
          other.channelIndex == this.channelIndex &&
          other.viaMqtt == this.viaMqtt &&
          other.seq == this.seq &&
          other.sourceKind == this.sourceKind &&
          other.baseChannelUtil == this.baseChannelUtil &&
          other.uplinkSnr == this.uplinkSnr &&
          other.fromNodeNum == this.fromNodeNum &&
          other.toNodeNum == this.toNodeNum &&
          other.hopStart == this.hopStart &&
          other.hopLimit == this.hopLimit &&
          other.relayNode == this.relayNode &&
          other.uplinkRssi == this.uplinkRssi &&
          other.uplinkHopCount == this.uplinkHopCount &&
          other.uplinkRelay == this.uplinkRelay &&
          other.baseRxAt == this.baseRxAt &&
          other.outLegMs == this.outLegMs &&
          other.backLegMs == this.backLegMs &&
          other.baseProcessingMs == this.baseProcessingMs &&
          other.baseTxPowerDbm == this.baseTxPowerDbm &&
          other.baseDeviceRole == this.baseDeviceRole &&
          other.relayRxSnr == this.relayRxSnr &&
          other.relayRxRssi == this.relayRxRssi &&
          other.routeOut == this.routeOut &&
          other.routeBack == this.routeBack &&
          other.snrOutHops == this.snrOutHops &&
          other.snrBackHops == this.snrBackHops &&
          other.traceError == this.traceError &&
          other.radioRxTime == this.radioRxTime);
}

class PacketEventsCompanion extends UpdateCompanion<PacketEvent> {
  final Value<int> id;
  final Value<int> sessionId;
  final Value<DateTime> timestamp;
  final Value<String> direction;
  final Value<int> sourceNodeId;
  final Value<double?> rxSnr;
  final Value<int?> rxRssi;
  final Value<int> hopCount;
  final Value<double?> rxLat;
  final Value<double?> rxLon;
  final Value<double?> rxAlt;
  final Value<double?> gpsAccuracy;
  final Value<String> packetType;
  final Value<int?> meshPacketId;
  final Value<int> channelIndex;
  final Value<bool> viaMqtt;
  final Value<int?> seq;
  final Value<String> sourceKind;
  final Value<double?> baseChannelUtil;
  final Value<double?> uplinkSnr;
  final Value<int?> fromNodeNum;
  final Value<int?> toNodeNum;
  final Value<int?> hopStart;
  final Value<int?> hopLimit;
  final Value<int?> relayNode;
  final Value<int?> uplinkRssi;
  final Value<int?> uplinkHopCount;
  final Value<int?> uplinkRelay;
  final Value<DateTime?> baseRxAt;
  final Value<int?> outLegMs;
  final Value<int?> backLegMs;
  final Value<int?> baseProcessingMs;
  final Value<int?> baseTxPowerDbm;
  final Value<String?> baseDeviceRole;
  final Value<double?> relayRxSnr;
  final Value<int?> relayRxRssi;
  final Value<String?> routeOut;
  final Value<String?> routeBack;
  final Value<String?> snrOutHops;
  final Value<String?> snrBackHops;
  final Value<String?> traceError;
  final Value<DateTime?> radioRxTime;
  const PacketEventsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.direction = const Value.absent(),
    this.sourceNodeId = const Value.absent(),
    this.rxSnr = const Value.absent(),
    this.rxRssi = const Value.absent(),
    this.hopCount = const Value.absent(),
    this.rxLat = const Value.absent(),
    this.rxLon = const Value.absent(),
    this.rxAlt = const Value.absent(),
    this.gpsAccuracy = const Value.absent(),
    this.packetType = const Value.absent(),
    this.meshPacketId = const Value.absent(),
    this.channelIndex = const Value.absent(),
    this.viaMqtt = const Value.absent(),
    this.seq = const Value.absent(),
    this.sourceKind = const Value.absent(),
    this.baseChannelUtil = const Value.absent(),
    this.uplinkSnr = const Value.absent(),
    this.fromNodeNum = const Value.absent(),
    this.toNodeNum = const Value.absent(),
    this.hopStart = const Value.absent(),
    this.hopLimit = const Value.absent(),
    this.relayNode = const Value.absent(),
    this.uplinkRssi = const Value.absent(),
    this.uplinkHopCount = const Value.absent(),
    this.uplinkRelay = const Value.absent(),
    this.baseRxAt = const Value.absent(),
    this.outLegMs = const Value.absent(),
    this.backLegMs = const Value.absent(),
    this.baseProcessingMs = const Value.absent(),
    this.baseTxPowerDbm = const Value.absent(),
    this.baseDeviceRole = const Value.absent(),
    this.relayRxSnr = const Value.absent(),
    this.relayRxRssi = const Value.absent(),
    this.routeOut = const Value.absent(),
    this.routeBack = const Value.absent(),
    this.snrOutHops = const Value.absent(),
    this.snrBackHops = const Value.absent(),
    this.traceError = const Value.absent(),
    this.radioRxTime = const Value.absent(),
  });
  PacketEventsCompanion.insert({
    this.id = const Value.absent(),
    required int sessionId,
    required DateTime timestamp,
    required String direction,
    required int sourceNodeId,
    this.rxSnr = const Value.absent(),
    this.rxRssi = const Value.absent(),
    this.hopCount = const Value.absent(),
    this.rxLat = const Value.absent(),
    this.rxLon = const Value.absent(),
    this.rxAlt = const Value.absent(),
    this.gpsAccuracy = const Value.absent(),
    required String packetType,
    this.meshPacketId = const Value.absent(),
    this.channelIndex = const Value.absent(),
    this.viaMqtt = const Value.absent(),
    this.seq = const Value.absent(),
    this.sourceKind = const Value.absent(),
    this.baseChannelUtil = const Value.absent(),
    this.uplinkSnr = const Value.absent(),
    this.fromNodeNum = const Value.absent(),
    this.toNodeNum = const Value.absent(),
    this.hopStart = const Value.absent(),
    this.hopLimit = const Value.absent(),
    this.relayNode = const Value.absent(),
    this.uplinkRssi = const Value.absent(),
    this.uplinkHopCount = const Value.absent(),
    this.uplinkRelay = const Value.absent(),
    this.baseRxAt = const Value.absent(),
    this.outLegMs = const Value.absent(),
    this.backLegMs = const Value.absent(),
    this.baseProcessingMs = const Value.absent(),
    this.baseTxPowerDbm = const Value.absent(),
    this.baseDeviceRole = const Value.absent(),
    this.relayRxSnr = const Value.absent(),
    this.relayRxRssi = const Value.absent(),
    this.routeOut = const Value.absent(),
    this.routeBack = const Value.absent(),
    this.snrOutHops = const Value.absent(),
    this.snrBackHops = const Value.absent(),
    this.traceError = const Value.absent(),
    this.radioRxTime = const Value.absent(),
  })  : sessionId = Value(sessionId),
        timestamp = Value(timestamp),
        direction = Value(direction),
        sourceNodeId = Value(sourceNodeId),
        packetType = Value(packetType);
  static Insertable<PacketEvent> custom({
    Expression<int>? id,
    Expression<int>? sessionId,
    Expression<DateTime>? timestamp,
    Expression<String>? direction,
    Expression<int>? sourceNodeId,
    Expression<double>? rxSnr,
    Expression<int>? rxRssi,
    Expression<int>? hopCount,
    Expression<double>? rxLat,
    Expression<double>? rxLon,
    Expression<double>? rxAlt,
    Expression<double>? gpsAccuracy,
    Expression<String>? packetType,
    Expression<int>? meshPacketId,
    Expression<int>? channelIndex,
    Expression<bool>? viaMqtt,
    Expression<int>? seq,
    Expression<String>? sourceKind,
    Expression<double>? baseChannelUtil,
    Expression<double>? uplinkSnr,
    Expression<int>? fromNodeNum,
    Expression<int>? toNodeNum,
    Expression<int>? hopStart,
    Expression<int>? hopLimit,
    Expression<int>? relayNode,
    Expression<int>? uplinkRssi,
    Expression<int>? uplinkHopCount,
    Expression<int>? uplinkRelay,
    Expression<DateTime>? baseRxAt,
    Expression<int>? outLegMs,
    Expression<int>? backLegMs,
    Expression<int>? baseProcessingMs,
    Expression<int>? baseTxPowerDbm,
    Expression<String>? baseDeviceRole,
    Expression<double>? relayRxSnr,
    Expression<int>? relayRxRssi,
    Expression<String>? routeOut,
    Expression<String>? routeBack,
    Expression<String>? snrOutHops,
    Expression<String>? snrBackHops,
    Expression<String>? traceError,
    Expression<DateTime>? radioRxTime,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (timestamp != null) 'timestamp': timestamp,
      if (direction != null) 'direction': direction,
      if (sourceNodeId != null) 'source_node_id': sourceNodeId,
      if (rxSnr != null) 'rx_snr': rxSnr,
      if (rxRssi != null) 'rx_rssi': rxRssi,
      if (hopCount != null) 'hop_count': hopCount,
      if (rxLat != null) 'rx_lat': rxLat,
      if (rxLon != null) 'rx_lon': rxLon,
      if (rxAlt != null) 'rx_alt': rxAlt,
      if (gpsAccuracy != null) 'gps_accuracy': gpsAccuracy,
      if (packetType != null) 'packet_type': packetType,
      if (meshPacketId != null) 'mesh_packet_id': meshPacketId,
      if (channelIndex != null) 'channel_index': channelIndex,
      if (viaMqtt != null) 'via_mqtt': viaMqtt,
      if (seq != null) 'seq': seq,
      if (sourceKind != null) 'source_kind': sourceKind,
      if (baseChannelUtil != null) 'base_channel_util': baseChannelUtil,
      if (uplinkSnr != null) 'uplink_snr': uplinkSnr,
      if (fromNodeNum != null) 'from_node_num': fromNodeNum,
      if (toNodeNum != null) 'to_node_num': toNodeNum,
      if (hopStart != null) 'hop_start': hopStart,
      if (hopLimit != null) 'hop_limit': hopLimit,
      if (relayNode != null) 'relay_node': relayNode,
      if (uplinkRssi != null) 'uplink_rssi': uplinkRssi,
      if (uplinkHopCount != null) 'uplink_hop_count': uplinkHopCount,
      if (uplinkRelay != null) 'uplink_relay': uplinkRelay,
      if (baseRxAt != null) 'base_rx_at': baseRxAt,
      if (outLegMs != null) 'out_leg_ms': outLegMs,
      if (backLegMs != null) 'back_leg_ms': backLegMs,
      if (baseProcessingMs != null) 'base_processing_ms': baseProcessingMs,
      if (baseTxPowerDbm != null) 'base_tx_power_dbm': baseTxPowerDbm,
      if (baseDeviceRole != null) 'base_device_role': baseDeviceRole,
      if (relayRxSnr != null) 'relay_rx_snr': relayRxSnr,
      if (relayRxRssi != null) 'relay_rx_rssi': relayRxRssi,
      if (routeOut != null) 'route_out': routeOut,
      if (routeBack != null) 'route_back': routeBack,
      if (snrOutHops != null) 'snr_out_hops': snrOutHops,
      if (snrBackHops != null) 'snr_back_hops': snrBackHops,
      if (traceError != null) 'trace_error': traceError,
      if (radioRxTime != null) 'radio_rx_time': radioRxTime,
    });
  }

  PacketEventsCompanion copyWith(
      {Value<int>? id,
      Value<int>? sessionId,
      Value<DateTime>? timestamp,
      Value<String>? direction,
      Value<int>? sourceNodeId,
      Value<double?>? rxSnr,
      Value<int?>? rxRssi,
      Value<int>? hopCount,
      Value<double?>? rxLat,
      Value<double?>? rxLon,
      Value<double?>? rxAlt,
      Value<double?>? gpsAccuracy,
      Value<String>? packetType,
      Value<int?>? meshPacketId,
      Value<int>? channelIndex,
      Value<bool>? viaMqtt,
      Value<int?>? seq,
      Value<String>? sourceKind,
      Value<double?>? baseChannelUtil,
      Value<double?>? uplinkSnr,
      Value<int?>? fromNodeNum,
      Value<int?>? toNodeNum,
      Value<int?>? hopStart,
      Value<int?>? hopLimit,
      Value<int?>? relayNode,
      Value<int?>? uplinkRssi,
      Value<int?>? uplinkHopCount,
      Value<int?>? uplinkRelay,
      Value<DateTime?>? baseRxAt,
      Value<int?>? outLegMs,
      Value<int?>? backLegMs,
      Value<int?>? baseProcessingMs,
      Value<int?>? baseTxPowerDbm,
      Value<String?>? baseDeviceRole,
      Value<double?>? relayRxSnr,
      Value<int?>? relayRxRssi,
      Value<String?>? routeOut,
      Value<String?>? routeBack,
      Value<String?>? snrOutHops,
      Value<String?>? snrBackHops,
      Value<String?>? traceError,
      Value<DateTime?>? radioRxTime}) {
    return PacketEventsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      timestamp: timestamp ?? this.timestamp,
      direction: direction ?? this.direction,
      sourceNodeId: sourceNodeId ?? this.sourceNodeId,
      rxSnr: rxSnr ?? this.rxSnr,
      rxRssi: rxRssi ?? this.rxRssi,
      hopCount: hopCount ?? this.hopCount,
      rxLat: rxLat ?? this.rxLat,
      rxLon: rxLon ?? this.rxLon,
      rxAlt: rxAlt ?? this.rxAlt,
      gpsAccuracy: gpsAccuracy ?? this.gpsAccuracy,
      packetType: packetType ?? this.packetType,
      meshPacketId: meshPacketId ?? this.meshPacketId,
      channelIndex: channelIndex ?? this.channelIndex,
      viaMqtt: viaMqtt ?? this.viaMqtt,
      seq: seq ?? this.seq,
      sourceKind: sourceKind ?? this.sourceKind,
      baseChannelUtil: baseChannelUtil ?? this.baseChannelUtil,
      uplinkSnr: uplinkSnr ?? this.uplinkSnr,
      fromNodeNum: fromNodeNum ?? this.fromNodeNum,
      toNodeNum: toNodeNum ?? this.toNodeNum,
      hopStart: hopStart ?? this.hopStart,
      hopLimit: hopLimit ?? this.hopLimit,
      relayNode: relayNode ?? this.relayNode,
      uplinkRssi: uplinkRssi ?? this.uplinkRssi,
      uplinkHopCount: uplinkHopCount ?? this.uplinkHopCount,
      uplinkRelay: uplinkRelay ?? this.uplinkRelay,
      baseRxAt: baseRxAt ?? this.baseRxAt,
      outLegMs: outLegMs ?? this.outLegMs,
      backLegMs: backLegMs ?? this.backLegMs,
      baseProcessingMs: baseProcessingMs ?? this.baseProcessingMs,
      baseTxPowerDbm: baseTxPowerDbm ?? this.baseTxPowerDbm,
      baseDeviceRole: baseDeviceRole ?? this.baseDeviceRole,
      relayRxSnr: relayRxSnr ?? this.relayRxSnr,
      relayRxRssi: relayRxRssi ?? this.relayRxRssi,
      routeOut: routeOut ?? this.routeOut,
      routeBack: routeBack ?? this.routeBack,
      snrOutHops: snrOutHops ?? this.snrOutHops,
      snrBackHops: snrBackHops ?? this.snrBackHops,
      traceError: traceError ?? this.traceError,
      radioRxTime: radioRxTime ?? this.radioRxTime,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<DateTime>(timestamp.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(direction.value);
    }
    if (sourceNodeId.present) {
      map['source_node_id'] = Variable<int>(sourceNodeId.value);
    }
    if (rxSnr.present) {
      map['rx_snr'] = Variable<double>(rxSnr.value);
    }
    if (rxRssi.present) {
      map['rx_rssi'] = Variable<int>(rxRssi.value);
    }
    if (hopCount.present) {
      map['hop_count'] = Variable<int>(hopCount.value);
    }
    if (rxLat.present) {
      map['rx_lat'] = Variable<double>(rxLat.value);
    }
    if (rxLon.present) {
      map['rx_lon'] = Variable<double>(rxLon.value);
    }
    if (rxAlt.present) {
      map['rx_alt'] = Variable<double>(rxAlt.value);
    }
    if (gpsAccuracy.present) {
      map['gps_accuracy'] = Variable<double>(gpsAccuracy.value);
    }
    if (packetType.present) {
      map['packet_type'] = Variable<String>(packetType.value);
    }
    if (meshPacketId.present) {
      map['mesh_packet_id'] = Variable<int>(meshPacketId.value);
    }
    if (channelIndex.present) {
      map['channel_index'] = Variable<int>(channelIndex.value);
    }
    if (viaMqtt.present) {
      map['via_mqtt'] = Variable<bool>(viaMqtt.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (sourceKind.present) {
      map['source_kind'] = Variable<String>(sourceKind.value);
    }
    if (baseChannelUtil.present) {
      map['base_channel_util'] = Variable<double>(baseChannelUtil.value);
    }
    if (uplinkSnr.present) {
      map['uplink_snr'] = Variable<double>(uplinkSnr.value);
    }
    if (fromNodeNum.present) {
      map['from_node_num'] = Variable<int>(fromNodeNum.value);
    }
    if (toNodeNum.present) {
      map['to_node_num'] = Variable<int>(toNodeNum.value);
    }
    if (hopStart.present) {
      map['hop_start'] = Variable<int>(hopStart.value);
    }
    if (hopLimit.present) {
      map['hop_limit'] = Variable<int>(hopLimit.value);
    }
    if (relayNode.present) {
      map['relay_node'] = Variable<int>(relayNode.value);
    }
    if (uplinkRssi.present) {
      map['uplink_rssi'] = Variable<int>(uplinkRssi.value);
    }
    if (uplinkHopCount.present) {
      map['uplink_hop_count'] = Variable<int>(uplinkHopCount.value);
    }
    if (uplinkRelay.present) {
      map['uplink_relay'] = Variable<int>(uplinkRelay.value);
    }
    if (baseRxAt.present) {
      map['base_rx_at'] = Variable<DateTime>(baseRxAt.value);
    }
    if (outLegMs.present) {
      map['out_leg_ms'] = Variable<int>(outLegMs.value);
    }
    if (backLegMs.present) {
      map['back_leg_ms'] = Variable<int>(backLegMs.value);
    }
    if (baseProcessingMs.present) {
      map['base_processing_ms'] = Variable<int>(baseProcessingMs.value);
    }
    if (baseTxPowerDbm.present) {
      map['base_tx_power_dbm'] = Variable<int>(baseTxPowerDbm.value);
    }
    if (baseDeviceRole.present) {
      map['base_device_role'] = Variable<String>(baseDeviceRole.value);
    }
    if (relayRxSnr.present) {
      map['relay_rx_snr'] = Variable<double>(relayRxSnr.value);
    }
    if (relayRxRssi.present) {
      map['relay_rx_rssi'] = Variable<int>(relayRxRssi.value);
    }
    if (routeOut.present) {
      map['route_out'] = Variable<String>(routeOut.value);
    }
    if (routeBack.present) {
      map['route_back'] = Variable<String>(routeBack.value);
    }
    if (snrOutHops.present) {
      map['snr_out_hops'] = Variable<String>(snrOutHops.value);
    }
    if (snrBackHops.present) {
      map['snr_back_hops'] = Variable<String>(snrBackHops.value);
    }
    if (traceError.present) {
      map['trace_error'] = Variable<String>(traceError.value);
    }
    if (radioRxTime.present) {
      map['radio_rx_time'] = Variable<DateTime>(radioRxTime.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PacketEventsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('timestamp: $timestamp, ')
          ..write('direction: $direction, ')
          ..write('sourceNodeId: $sourceNodeId, ')
          ..write('rxSnr: $rxSnr, ')
          ..write('rxRssi: $rxRssi, ')
          ..write('hopCount: $hopCount, ')
          ..write('rxLat: $rxLat, ')
          ..write('rxLon: $rxLon, ')
          ..write('rxAlt: $rxAlt, ')
          ..write('gpsAccuracy: $gpsAccuracy, ')
          ..write('packetType: $packetType, ')
          ..write('meshPacketId: $meshPacketId, ')
          ..write('channelIndex: $channelIndex, ')
          ..write('viaMqtt: $viaMqtt, ')
          ..write('seq: $seq, ')
          ..write('sourceKind: $sourceKind, ')
          ..write('baseChannelUtil: $baseChannelUtil, ')
          ..write('uplinkSnr: $uplinkSnr, ')
          ..write('fromNodeNum: $fromNodeNum, ')
          ..write('toNodeNum: $toNodeNum, ')
          ..write('hopStart: $hopStart, ')
          ..write('hopLimit: $hopLimit, ')
          ..write('relayNode: $relayNode, ')
          ..write('uplinkRssi: $uplinkRssi, ')
          ..write('uplinkHopCount: $uplinkHopCount, ')
          ..write('uplinkRelay: $uplinkRelay, ')
          ..write('baseRxAt: $baseRxAt, ')
          ..write('outLegMs: $outLegMs, ')
          ..write('backLegMs: $backLegMs, ')
          ..write('baseProcessingMs: $baseProcessingMs, ')
          ..write('baseTxPowerDbm: $baseTxPowerDbm, ')
          ..write('baseDeviceRole: $baseDeviceRole, ')
          ..write('relayRxSnr: $relayRxSnr, ')
          ..write('relayRxRssi: $relayRxRssi, ')
          ..write('routeOut: $routeOut, ')
          ..write('routeBack: $routeBack, ')
          ..write('snrOutHops: $snrOutHops, ')
          ..write('snrBackHops: $snrBackHops, ')
          ..write('traceError: $traceError, ')
          ..write('radioRxTime: $radioRxTime')
          ..write(')'))
        .toString();
  }
}

class $PingCorrelationsTable extends PingCorrelations
    with TableInfo<$PingCorrelationsTable, PingCorrelation> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PingCorrelationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _txEventIdMeta =
      const VerificationMeta('txEventId');
  @override
  late final GeneratedColumn<int> txEventId = GeneratedColumn<int>(
      'tx_event_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES packet_events (id)'));
  static const VerificationMeta _ackEventIdMeta =
      const VerificationMeta('ackEventId');
  @override
  late final GeneratedColumn<int> ackEventId = GeneratedColumn<int>(
      'ack_event_id', aliasedName, true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES packet_events (id)'));
  static const VerificationMeta _roundTripMsMeta =
      const VerificationMeta('roundTripMs');
  @override
  late final GeneratedColumn<int> roundTripMs = GeneratedColumn<int>(
      'round_trip_ms', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _ackStatusMeta =
      const VerificationMeta('ackStatus');
  @override
  late final GeneratedColumn<String> ackStatus = GeneratedColumn<String>(
      'ack_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('timeout'));
  @override
  List<GeneratedColumn> get $columns =>
      [id, txEventId, ackEventId, roundTripMs, ackStatus];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ping_correlations';
  @override
  VerificationContext validateIntegrity(Insertable<PingCorrelation> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('tx_event_id')) {
      context.handle(
          _txEventIdMeta,
          txEventId.isAcceptableOrUnknown(
              data['tx_event_id']!, _txEventIdMeta));
    } else if (isInserting) {
      context.missing(_txEventIdMeta);
    }
    if (data.containsKey('ack_event_id')) {
      context.handle(
          _ackEventIdMeta,
          ackEventId.isAcceptableOrUnknown(
              data['ack_event_id']!, _ackEventIdMeta));
    }
    if (data.containsKey('round_trip_ms')) {
      context.handle(
          _roundTripMsMeta,
          roundTripMs.isAcceptableOrUnknown(
              data['round_trip_ms']!, _roundTripMsMeta));
    }
    if (data.containsKey('ack_status')) {
      context.handle(_ackStatusMeta,
          ackStatus.isAcceptableOrUnknown(data['ack_status']!, _ackStatusMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PingCorrelation map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PingCorrelation(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      txEventId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}tx_event_id'])!,
      ackEventId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}ack_event_id']),
      roundTripMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}round_trip_ms']),
      ackStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ack_status'])!,
    );
  }

  @override
  $PingCorrelationsTable createAlias(String alias) {
    return $PingCorrelationsTable(attachedDatabase, alias);
  }
}

class PingCorrelation extends DataClass implements Insertable<PingCorrelation> {
  final int id;
  final int txEventId;
  final int? ackEventId;
  final int? roundTripMs;
  final String ackStatus;
  const PingCorrelation(
      {required this.id,
      required this.txEventId,
      this.ackEventId,
      this.roundTripMs,
      required this.ackStatus});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['tx_event_id'] = Variable<int>(txEventId);
    if (!nullToAbsent || ackEventId != null) {
      map['ack_event_id'] = Variable<int>(ackEventId);
    }
    if (!nullToAbsent || roundTripMs != null) {
      map['round_trip_ms'] = Variable<int>(roundTripMs);
    }
    map['ack_status'] = Variable<String>(ackStatus);
    return map;
  }

  PingCorrelationsCompanion toCompanion(bool nullToAbsent) {
    return PingCorrelationsCompanion(
      id: Value(id),
      txEventId: Value(txEventId),
      ackEventId: ackEventId == null && nullToAbsent
          ? const Value.absent()
          : Value(ackEventId),
      roundTripMs: roundTripMs == null && nullToAbsent
          ? const Value.absent()
          : Value(roundTripMs),
      ackStatus: Value(ackStatus),
    );
  }

  factory PingCorrelation.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PingCorrelation(
      id: serializer.fromJson<int>(json['id']),
      txEventId: serializer.fromJson<int>(json['txEventId']),
      ackEventId: serializer.fromJson<int?>(json['ackEventId']),
      roundTripMs: serializer.fromJson<int?>(json['roundTripMs']),
      ackStatus: serializer.fromJson<String>(json['ackStatus']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'txEventId': serializer.toJson<int>(txEventId),
      'ackEventId': serializer.toJson<int?>(ackEventId),
      'roundTripMs': serializer.toJson<int?>(roundTripMs),
      'ackStatus': serializer.toJson<String>(ackStatus),
    };
  }

  PingCorrelation copyWith(
          {int? id,
          int? txEventId,
          Value<int?> ackEventId = const Value.absent(),
          Value<int?> roundTripMs = const Value.absent(),
          String? ackStatus}) =>
      PingCorrelation(
        id: id ?? this.id,
        txEventId: txEventId ?? this.txEventId,
        ackEventId: ackEventId.present ? ackEventId.value : this.ackEventId,
        roundTripMs: roundTripMs.present ? roundTripMs.value : this.roundTripMs,
        ackStatus: ackStatus ?? this.ackStatus,
      );
  PingCorrelation copyWithCompanion(PingCorrelationsCompanion data) {
    return PingCorrelation(
      id: data.id.present ? data.id.value : this.id,
      txEventId: data.txEventId.present ? data.txEventId.value : this.txEventId,
      ackEventId:
          data.ackEventId.present ? data.ackEventId.value : this.ackEventId,
      roundTripMs:
          data.roundTripMs.present ? data.roundTripMs.value : this.roundTripMs,
      ackStatus: data.ackStatus.present ? data.ackStatus.value : this.ackStatus,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PingCorrelation(')
          ..write('id: $id, ')
          ..write('txEventId: $txEventId, ')
          ..write('ackEventId: $ackEventId, ')
          ..write('roundTripMs: $roundTripMs, ')
          ..write('ackStatus: $ackStatus')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, txEventId, ackEventId, roundTripMs, ackStatus);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PingCorrelation &&
          other.id == this.id &&
          other.txEventId == this.txEventId &&
          other.ackEventId == this.ackEventId &&
          other.roundTripMs == this.roundTripMs &&
          other.ackStatus == this.ackStatus);
}

class PingCorrelationsCompanion extends UpdateCompanion<PingCorrelation> {
  final Value<int> id;
  final Value<int> txEventId;
  final Value<int?> ackEventId;
  final Value<int?> roundTripMs;
  final Value<String> ackStatus;
  const PingCorrelationsCompanion({
    this.id = const Value.absent(),
    this.txEventId = const Value.absent(),
    this.ackEventId = const Value.absent(),
    this.roundTripMs = const Value.absent(),
    this.ackStatus = const Value.absent(),
  });
  PingCorrelationsCompanion.insert({
    this.id = const Value.absent(),
    required int txEventId,
    this.ackEventId = const Value.absent(),
    this.roundTripMs = const Value.absent(),
    this.ackStatus = const Value.absent(),
  }) : txEventId = Value(txEventId);
  static Insertable<PingCorrelation> custom({
    Expression<int>? id,
    Expression<int>? txEventId,
    Expression<int>? ackEventId,
    Expression<int>? roundTripMs,
    Expression<String>? ackStatus,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (txEventId != null) 'tx_event_id': txEventId,
      if (ackEventId != null) 'ack_event_id': ackEventId,
      if (roundTripMs != null) 'round_trip_ms': roundTripMs,
      if (ackStatus != null) 'ack_status': ackStatus,
    });
  }

  PingCorrelationsCompanion copyWith(
      {Value<int>? id,
      Value<int>? txEventId,
      Value<int?>? ackEventId,
      Value<int?>? roundTripMs,
      Value<String>? ackStatus}) {
    return PingCorrelationsCompanion(
      id: id ?? this.id,
      txEventId: txEventId ?? this.txEventId,
      ackEventId: ackEventId ?? this.ackEventId,
      roundTripMs: roundTripMs ?? this.roundTripMs,
      ackStatus: ackStatus ?? this.ackStatus,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (txEventId.present) {
      map['tx_event_id'] = Variable<int>(txEventId.value);
    }
    if (ackEventId.present) {
      map['ack_event_id'] = Variable<int>(ackEventId.value);
    }
    if (roundTripMs.present) {
      map['round_trip_ms'] = Variable<int>(roundTripMs.value);
    }
    if (ackStatus.present) {
      map['ack_status'] = Variable<String>(ackStatus.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PingCorrelationsCompanion(')
          ..write('id: $id, ')
          ..write('txEventId: $txEventId, ')
          ..write('ackEventId: $ackEventId, ')
          ..write('roundTripMs: $roundTripMs, ')
          ..write('ackStatus: $ackStatus')
          ..write(')'))
        .toString();
  }
}

class $RigProfilesTable extends RigProfiles
    with TableInfo<$RigProfilesTable, RigProfile> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RigProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
      'role', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('either'));
  static const VerificationMeta _radioModelMeta =
      const VerificationMeta('radioModel');
  @override
  late final GeneratedColumn<String> radioModel = GeneratedColumn<String>(
      'radio_model', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _antennaNameMeta =
      const VerificationMeta('antennaName');
  @override
  late final GeneratedColumn<String> antennaName = GeneratedColumn<String>(
      'antenna_name', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _antennaGainDbiMeta =
      const VerificationMeta('antennaGainDbi');
  @override
  late final GeneratedColumn<double> antennaGainDbi = GeneratedColumn<double>(
      'antenna_gain_dbi', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _cableTypeMeta =
      const VerificationMeta('cableType');
  @override
  late final GeneratedColumn<String> cableType = GeneratedColumn<String>(
      'cable_type', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('none'));
  static const VerificationMeta _cableLengthMMeta =
      const VerificationMeta('cableLengthM');
  @override
  late final GeneratedColumn<double> cableLengthM = GeneratedColumn<double>(
      'cable_length_m', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _connectorCountMeta =
      const VerificationMeta('connectorCount');
  @override
  late final GeneratedColumn<int> connectorCount = GeneratedColumn<int>(
      'connector_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _connectorLossDbMeta =
      const VerificationMeta('connectorLossDb');
  @override
  late final GeneratedColumn<double> connectorLossDb = GeneratedColumn<double>(
      'connector_loss_db', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0.1));
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _archivedMeta =
      const VerificationMeta('archived');
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
      'archived', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("archived" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        name,
        role,
        radioModel,
        antennaName,
        antennaGainDbi,
        cableType,
        cableLengthM,
        connectorCount,
        connectorLossDb,
        notes,
        createdAt,
        updatedAt,
        archived
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rig_profiles';
  @override
  VerificationContext validateIntegrity(Insertable<RigProfile> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('role')) {
      context.handle(
          _roleMeta, role.isAcceptableOrUnknown(data['role']!, _roleMeta));
    }
    if (data.containsKey('radio_model')) {
      context.handle(
          _radioModelMeta,
          radioModel.isAcceptableOrUnknown(
              data['radio_model']!, _radioModelMeta));
    }
    if (data.containsKey('antenna_name')) {
      context.handle(
          _antennaNameMeta,
          antennaName.isAcceptableOrUnknown(
              data['antenna_name']!, _antennaNameMeta));
    }
    if (data.containsKey('antenna_gain_dbi')) {
      context.handle(
          _antennaGainDbiMeta,
          antennaGainDbi.isAcceptableOrUnknown(
              data['antenna_gain_dbi']!, _antennaGainDbiMeta));
    }
    if (data.containsKey('cable_type')) {
      context.handle(_cableTypeMeta,
          cableType.isAcceptableOrUnknown(data['cable_type']!, _cableTypeMeta));
    }
    if (data.containsKey('cable_length_m')) {
      context.handle(
          _cableLengthMMeta,
          cableLengthM.isAcceptableOrUnknown(
              data['cable_length_m']!, _cableLengthMMeta));
    }
    if (data.containsKey('connector_count')) {
      context.handle(
          _connectorCountMeta,
          connectorCount.isAcceptableOrUnknown(
              data['connector_count']!, _connectorCountMeta));
    }
    if (data.containsKey('connector_loss_db')) {
      context.handle(
          _connectorLossDbMeta,
          connectorLossDb.isAcceptableOrUnknown(
              data['connector_loss_db']!, _connectorLossDbMeta));
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('archived')) {
      context.handle(_archivedMeta,
          archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RigProfile map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RigProfile(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      role: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}role'])!,
      radioModel: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}radio_model'])!,
      antennaName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}antenna_name'])!,
      antennaGainDbi: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}antenna_gain_dbi'])!,
      cableType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}cable_type'])!,
      cableLengthM: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}cable_length_m'])!,
      connectorCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}connector_count'])!,
      connectorLossDb: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}connector_loss_db'])!,
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      archived: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}archived'])!,
    );
  }

  @override
  $RigProfilesTable createAlias(String alias) {
    return $RigProfilesTable(attachedDatabase, alias);
  }
}

class RigProfile extends DataClass implements Insertable<RigProfile> {
  final int id;
  final String name;
  final String role;
  final String radioModel;
  final String antennaName;
  final double antennaGainDbi;
  final String cableType;
  final double cableLengthM;
  final int connectorCount;
  final double connectorLossDb;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool archived;
  const RigProfile(
      {required this.id,
      required this.name,
      required this.role,
      required this.radioModel,
      required this.antennaName,
      required this.antennaGainDbi,
      required this.cableType,
      required this.cableLengthM,
      required this.connectorCount,
      required this.connectorLossDb,
      required this.notes,
      required this.createdAt,
      required this.updatedAt,
      required this.archived});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['role'] = Variable<String>(role);
    map['radio_model'] = Variable<String>(radioModel);
    map['antenna_name'] = Variable<String>(antennaName);
    map['antenna_gain_dbi'] = Variable<double>(antennaGainDbi);
    map['cable_type'] = Variable<String>(cableType);
    map['cable_length_m'] = Variable<double>(cableLengthM);
    map['connector_count'] = Variable<int>(connectorCount);
    map['connector_loss_db'] = Variable<double>(connectorLossDb);
    map['notes'] = Variable<String>(notes);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['archived'] = Variable<bool>(archived);
    return map;
  }

  RigProfilesCompanion toCompanion(bool nullToAbsent) {
    return RigProfilesCompanion(
      id: Value(id),
      name: Value(name),
      role: Value(role),
      radioModel: Value(radioModel),
      antennaName: Value(antennaName),
      antennaGainDbi: Value(antennaGainDbi),
      cableType: Value(cableType),
      cableLengthM: Value(cableLengthM),
      connectorCount: Value(connectorCount),
      connectorLossDb: Value(connectorLossDb),
      notes: Value(notes),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      archived: Value(archived),
    );
  }

  factory RigProfile.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RigProfile(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      role: serializer.fromJson<String>(json['role']),
      radioModel: serializer.fromJson<String>(json['radioModel']),
      antennaName: serializer.fromJson<String>(json['antennaName']),
      antennaGainDbi: serializer.fromJson<double>(json['antennaGainDbi']),
      cableType: serializer.fromJson<String>(json['cableType']),
      cableLengthM: serializer.fromJson<double>(json['cableLengthM']),
      connectorCount: serializer.fromJson<int>(json['connectorCount']),
      connectorLossDb: serializer.fromJson<double>(json['connectorLossDb']),
      notes: serializer.fromJson<String>(json['notes']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      archived: serializer.fromJson<bool>(json['archived']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'role': serializer.toJson<String>(role),
      'radioModel': serializer.toJson<String>(radioModel),
      'antennaName': serializer.toJson<String>(antennaName),
      'antennaGainDbi': serializer.toJson<double>(antennaGainDbi),
      'cableType': serializer.toJson<String>(cableType),
      'cableLengthM': serializer.toJson<double>(cableLengthM),
      'connectorCount': serializer.toJson<int>(connectorCount),
      'connectorLossDb': serializer.toJson<double>(connectorLossDb),
      'notes': serializer.toJson<String>(notes),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'archived': serializer.toJson<bool>(archived),
    };
  }

  RigProfile copyWith(
          {int? id,
          String? name,
          String? role,
          String? radioModel,
          String? antennaName,
          double? antennaGainDbi,
          String? cableType,
          double? cableLengthM,
          int? connectorCount,
          double? connectorLossDb,
          String? notes,
          DateTime? createdAt,
          DateTime? updatedAt,
          bool? archived}) =>
      RigProfile(
        id: id ?? this.id,
        name: name ?? this.name,
        role: role ?? this.role,
        radioModel: radioModel ?? this.radioModel,
        antennaName: antennaName ?? this.antennaName,
        antennaGainDbi: antennaGainDbi ?? this.antennaGainDbi,
        cableType: cableType ?? this.cableType,
        cableLengthM: cableLengthM ?? this.cableLengthM,
        connectorCount: connectorCount ?? this.connectorCount,
        connectorLossDb: connectorLossDb ?? this.connectorLossDb,
        notes: notes ?? this.notes,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        archived: archived ?? this.archived,
      );
  RigProfile copyWithCompanion(RigProfilesCompanion data) {
    return RigProfile(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      role: data.role.present ? data.role.value : this.role,
      radioModel:
          data.radioModel.present ? data.radioModel.value : this.radioModel,
      antennaName:
          data.antennaName.present ? data.antennaName.value : this.antennaName,
      antennaGainDbi: data.antennaGainDbi.present
          ? data.antennaGainDbi.value
          : this.antennaGainDbi,
      cableType: data.cableType.present ? data.cableType.value : this.cableType,
      cableLengthM: data.cableLengthM.present
          ? data.cableLengthM.value
          : this.cableLengthM,
      connectorCount: data.connectorCount.present
          ? data.connectorCount.value
          : this.connectorCount,
      connectorLossDb: data.connectorLossDb.present
          ? data.connectorLossDb.value
          : this.connectorLossDb,
      notes: data.notes.present ? data.notes.value : this.notes,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      archived: data.archived.present ? data.archived.value : this.archived,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RigProfile(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('role: $role, ')
          ..write('radioModel: $radioModel, ')
          ..write('antennaName: $antennaName, ')
          ..write('antennaGainDbi: $antennaGainDbi, ')
          ..write('cableType: $cableType, ')
          ..write('cableLengthM: $cableLengthM, ')
          ..write('connectorCount: $connectorCount, ')
          ..write('connectorLossDb: $connectorLossDb, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('archived: $archived')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      name,
      role,
      radioModel,
      antennaName,
      antennaGainDbi,
      cableType,
      cableLengthM,
      connectorCount,
      connectorLossDb,
      notes,
      createdAt,
      updatedAt,
      archived);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RigProfile &&
          other.id == this.id &&
          other.name == this.name &&
          other.role == this.role &&
          other.radioModel == this.radioModel &&
          other.antennaName == this.antennaName &&
          other.antennaGainDbi == this.antennaGainDbi &&
          other.cableType == this.cableType &&
          other.cableLengthM == this.cableLengthM &&
          other.connectorCount == this.connectorCount &&
          other.connectorLossDb == this.connectorLossDb &&
          other.notes == this.notes &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.archived == this.archived);
}

class RigProfilesCompanion extends UpdateCompanion<RigProfile> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> role;
  final Value<String> radioModel;
  final Value<String> antennaName;
  final Value<double> antennaGainDbi;
  final Value<String> cableType;
  final Value<double> cableLengthM;
  final Value<int> connectorCount;
  final Value<double> connectorLossDb;
  final Value<String> notes;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<bool> archived;
  const RigProfilesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.role = const Value.absent(),
    this.radioModel = const Value.absent(),
    this.antennaName = const Value.absent(),
    this.antennaGainDbi = const Value.absent(),
    this.cableType = const Value.absent(),
    this.cableLengthM = const Value.absent(),
    this.connectorCount = const Value.absent(),
    this.connectorLossDb = const Value.absent(),
    this.notes = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.archived = const Value.absent(),
  });
  RigProfilesCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.role = const Value.absent(),
    this.radioModel = const Value.absent(),
    this.antennaName = const Value.absent(),
    this.antennaGainDbi = const Value.absent(),
    this.cableType = const Value.absent(),
    this.cableLengthM = const Value.absent(),
    this.connectorCount = const Value.absent(),
    this.connectorLossDb = const Value.absent(),
    this.notes = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.archived = const Value.absent(),
  })  : name = Value(name),
        createdAt = Value(createdAt),
        updatedAt = Value(updatedAt);
  static Insertable<RigProfile> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? role,
    Expression<String>? radioModel,
    Expression<String>? antennaName,
    Expression<double>? antennaGainDbi,
    Expression<String>? cableType,
    Expression<double>? cableLengthM,
    Expression<int>? connectorCount,
    Expression<double>? connectorLossDb,
    Expression<String>? notes,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<bool>? archived,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (role != null) 'role': role,
      if (radioModel != null) 'radio_model': radioModel,
      if (antennaName != null) 'antenna_name': antennaName,
      if (antennaGainDbi != null) 'antenna_gain_dbi': antennaGainDbi,
      if (cableType != null) 'cable_type': cableType,
      if (cableLengthM != null) 'cable_length_m': cableLengthM,
      if (connectorCount != null) 'connector_count': connectorCount,
      if (connectorLossDb != null) 'connector_loss_db': connectorLossDb,
      if (notes != null) 'notes': notes,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (archived != null) 'archived': archived,
    });
  }

  RigProfilesCompanion copyWith(
      {Value<int>? id,
      Value<String>? name,
      Value<String>? role,
      Value<String>? radioModel,
      Value<String>? antennaName,
      Value<double>? antennaGainDbi,
      Value<String>? cableType,
      Value<double>? cableLengthM,
      Value<int>? connectorCount,
      Value<double>? connectorLossDb,
      Value<String>? notes,
      Value<DateTime>? createdAt,
      Value<DateTime>? updatedAt,
      Value<bool>? archived}) {
    return RigProfilesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
      radioModel: radioModel ?? this.radioModel,
      antennaName: antennaName ?? this.antennaName,
      antennaGainDbi: antennaGainDbi ?? this.antennaGainDbi,
      cableType: cableType ?? this.cableType,
      cableLengthM: cableLengthM ?? this.cableLengthM,
      connectorCount: connectorCount ?? this.connectorCount,
      connectorLossDb: connectorLossDb ?? this.connectorLossDb,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      archived: archived ?? this.archived,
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
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (radioModel.present) {
      map['radio_model'] = Variable<String>(radioModel.value);
    }
    if (antennaName.present) {
      map['antenna_name'] = Variable<String>(antennaName.value);
    }
    if (antennaGainDbi.present) {
      map['antenna_gain_dbi'] = Variable<double>(antennaGainDbi.value);
    }
    if (cableType.present) {
      map['cable_type'] = Variable<String>(cableType.value);
    }
    if (cableLengthM.present) {
      map['cable_length_m'] = Variable<double>(cableLengthM.value);
    }
    if (connectorCount.present) {
      map['connector_count'] = Variable<int>(connectorCount.value);
    }
    if (connectorLossDb.present) {
      map['connector_loss_db'] = Variable<double>(connectorLossDb.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RigProfilesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('role: $role, ')
          ..write('radioModel: $radioModel, ')
          ..write('antennaName: $antennaName, ')
          ..write('antennaGainDbi: $antennaGainDbi, ')
          ..write('cableType: $cableType, ')
          ..write('cableLengthM: $cableLengthM, ')
          ..write('connectorCount: $connectorCount, ')
          ..write('connectorLossDb: $connectorLossDb, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('archived: $archived')
          ..write(')'))
        .toString();
  }
}

class $TestPlansTable extends TestPlans
    with TableInfo<$TestPlansTable, TestPlan> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TestPlansTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _coverageMapIdMeta =
      const VerificationMeta('coverageMapId');
  @override
  late final GeneratedColumn<int> coverageMapId = GeneratedColumn<int>(
      'coverage_map_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES coverage_maps (id)'));
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _templateMeta =
      const VerificationMeta('template');
  @override
  late final GeneratedColumn<String> template = GeneratedColumn<String>(
      'template', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _intentJsonMeta =
      const VerificationMeta('intentJson');
  @override
  late final GeneratedColumn<String> intentJson = GeneratedColumn<String>(
      'intent_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('draft'));
  static const VerificationMeta _currentStepMeta =
      const VerificationMeta('currentStep');
  @override
  late final GeneratedColumn<int> currentStep = GeneratedColumn<int>(
      'current_step', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _remoteChangesMeta =
      const VerificationMeta('remoteChanges');
  @override
  late final GeneratedColumn<bool> remoteChanges = GeneratedColumn<bool>(
      'remote_changes', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("remote_changes" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _finishedAtMeta =
      const VerificationMeta('finishedAt');
  @override
  late final GeneratedColumn<DateTime> finishedAt = GeneratedColumn<DateTime>(
      'finished_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _resultJsonMeta =
      const VerificationMeta('resultJson');
  @override
  late final GeneratedColumn<String> resultJson = GeneratedColumn<String>(
      'result_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _aiResultJsonMeta =
      const VerificationMeta('aiResultJson');
  @override
  late final GeneratedColumn<String> aiResultJson = GeneratedColumn<String>(
      'ai_result_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        coverageMapId,
        title,
        template,
        intentJson,
        status,
        currentStep,
        remoteChanges,
        createdAt,
        finishedAt,
        resultJson,
        aiResultJson
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'test_plans';
  @override
  VerificationContext validateIntegrity(Insertable<TestPlan> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('coverage_map_id')) {
      context.handle(
          _coverageMapIdMeta,
          coverageMapId.isAcceptableOrUnknown(
              data['coverage_map_id']!, _coverageMapIdMeta));
    } else if (isInserting) {
      context.missing(_coverageMapIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('template')) {
      context.handle(_templateMeta,
          template.isAcceptableOrUnknown(data['template']!, _templateMeta));
    } else if (isInserting) {
      context.missing(_templateMeta);
    }
    if (data.containsKey('intent_json')) {
      context.handle(
          _intentJsonMeta,
          intentJson.isAcceptableOrUnknown(
              data['intent_json']!, _intentJsonMeta));
    } else if (isInserting) {
      context.missing(_intentJsonMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('current_step')) {
      context.handle(
          _currentStepMeta,
          currentStep.isAcceptableOrUnknown(
              data['current_step']!, _currentStepMeta));
    }
    if (data.containsKey('remote_changes')) {
      context.handle(
          _remoteChangesMeta,
          remoteChanges.isAcceptableOrUnknown(
              data['remote_changes']!, _remoteChangesMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('finished_at')) {
      context.handle(
          _finishedAtMeta,
          finishedAt.isAcceptableOrUnknown(
              data['finished_at']!, _finishedAtMeta));
    }
    if (data.containsKey('result_json')) {
      context.handle(
          _resultJsonMeta,
          resultJson.isAcceptableOrUnknown(
              data['result_json']!, _resultJsonMeta));
    }
    if (data.containsKey('ai_result_json')) {
      context.handle(
          _aiResultJsonMeta,
          aiResultJson.isAcceptableOrUnknown(
              data['ai_result_json']!, _aiResultJsonMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TestPlan map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TestPlan(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      coverageMapId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}coverage_map_id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      template: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}template'])!,
      intentJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}intent_json'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      currentStep: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}current_step'])!,
      remoteChanges: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}remote_changes'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      finishedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}finished_at']),
      resultJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}result_json']),
      aiResultJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ai_result_json']),
    );
  }

  @override
  $TestPlansTable createAlias(String alias) {
    return $TestPlansTable(attachedDatabase, alias);
  }
}

class TestPlan extends DataClass implements Insertable<TestPlan> {
  final int id;
  final int coverageMapId;
  final String title;

  /// `PlanTemplate.name`.
  final String template;

  /// `PlanIntent.toJson()`.
  final String intentJson;

  /// `PlanStatus.name`: draft | running | paused | done | abandoned.
  final String status;

  /// Ordinal of the current step while running or paused.
  final int currentStep;

  /// The base is changed from a distance (Meshtastic remote admin) rather
  /// than by walking to it.
  final bool remoteChanges;
  final DateTime createdAt;
  final DateTime? finishedAt;

  /// `PlanAnalysisResult.toJson()` once analysed.
  final String? resultJson;

  /// Cached AI narrative, so reopening does not re-bill.
  final String? aiResultJson;
  const TestPlan(
      {required this.id,
      required this.coverageMapId,
      required this.title,
      required this.template,
      required this.intentJson,
      required this.status,
      required this.currentStep,
      required this.remoteChanges,
      required this.createdAt,
      this.finishedAt,
      this.resultJson,
      this.aiResultJson});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['coverage_map_id'] = Variable<int>(coverageMapId);
    map['title'] = Variable<String>(title);
    map['template'] = Variable<String>(template);
    map['intent_json'] = Variable<String>(intentJson);
    map['status'] = Variable<String>(status);
    map['current_step'] = Variable<int>(currentStep);
    map['remote_changes'] = Variable<bool>(remoteChanges);
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || finishedAt != null) {
      map['finished_at'] = Variable<DateTime>(finishedAt);
    }
    if (!nullToAbsent || resultJson != null) {
      map['result_json'] = Variable<String>(resultJson);
    }
    if (!nullToAbsent || aiResultJson != null) {
      map['ai_result_json'] = Variable<String>(aiResultJson);
    }
    return map;
  }

  TestPlansCompanion toCompanion(bool nullToAbsent) {
    return TestPlansCompanion(
      id: Value(id),
      coverageMapId: Value(coverageMapId),
      title: Value(title),
      template: Value(template),
      intentJson: Value(intentJson),
      status: Value(status),
      currentStep: Value(currentStep),
      remoteChanges: Value(remoteChanges),
      createdAt: Value(createdAt),
      finishedAt: finishedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(finishedAt),
      resultJson: resultJson == null && nullToAbsent
          ? const Value.absent()
          : Value(resultJson),
      aiResultJson: aiResultJson == null && nullToAbsent
          ? const Value.absent()
          : Value(aiResultJson),
    );
  }

  factory TestPlan.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TestPlan(
      id: serializer.fromJson<int>(json['id']),
      coverageMapId: serializer.fromJson<int>(json['coverageMapId']),
      title: serializer.fromJson<String>(json['title']),
      template: serializer.fromJson<String>(json['template']),
      intentJson: serializer.fromJson<String>(json['intentJson']),
      status: serializer.fromJson<String>(json['status']),
      currentStep: serializer.fromJson<int>(json['currentStep']),
      remoteChanges: serializer.fromJson<bool>(json['remoteChanges']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      finishedAt: serializer.fromJson<DateTime?>(json['finishedAt']),
      resultJson: serializer.fromJson<String?>(json['resultJson']),
      aiResultJson: serializer.fromJson<String?>(json['aiResultJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'coverageMapId': serializer.toJson<int>(coverageMapId),
      'title': serializer.toJson<String>(title),
      'template': serializer.toJson<String>(template),
      'intentJson': serializer.toJson<String>(intentJson),
      'status': serializer.toJson<String>(status),
      'currentStep': serializer.toJson<int>(currentStep),
      'remoteChanges': serializer.toJson<bool>(remoteChanges),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'finishedAt': serializer.toJson<DateTime?>(finishedAt),
      'resultJson': serializer.toJson<String?>(resultJson),
      'aiResultJson': serializer.toJson<String?>(aiResultJson),
    };
  }

  TestPlan copyWith(
          {int? id,
          int? coverageMapId,
          String? title,
          String? template,
          String? intentJson,
          String? status,
          int? currentStep,
          bool? remoteChanges,
          DateTime? createdAt,
          Value<DateTime?> finishedAt = const Value.absent(),
          Value<String?> resultJson = const Value.absent(),
          Value<String?> aiResultJson = const Value.absent()}) =>
      TestPlan(
        id: id ?? this.id,
        coverageMapId: coverageMapId ?? this.coverageMapId,
        title: title ?? this.title,
        template: template ?? this.template,
        intentJson: intentJson ?? this.intentJson,
        status: status ?? this.status,
        currentStep: currentStep ?? this.currentStep,
        remoteChanges: remoteChanges ?? this.remoteChanges,
        createdAt: createdAt ?? this.createdAt,
        finishedAt: finishedAt.present ? finishedAt.value : this.finishedAt,
        resultJson: resultJson.present ? resultJson.value : this.resultJson,
        aiResultJson:
            aiResultJson.present ? aiResultJson.value : this.aiResultJson,
      );
  TestPlan copyWithCompanion(TestPlansCompanion data) {
    return TestPlan(
      id: data.id.present ? data.id.value : this.id,
      coverageMapId: data.coverageMapId.present
          ? data.coverageMapId.value
          : this.coverageMapId,
      title: data.title.present ? data.title.value : this.title,
      template: data.template.present ? data.template.value : this.template,
      intentJson:
          data.intentJson.present ? data.intentJson.value : this.intentJson,
      status: data.status.present ? data.status.value : this.status,
      currentStep:
          data.currentStep.present ? data.currentStep.value : this.currentStep,
      remoteChanges: data.remoteChanges.present
          ? data.remoteChanges.value
          : this.remoteChanges,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      finishedAt:
          data.finishedAt.present ? data.finishedAt.value : this.finishedAt,
      resultJson:
          data.resultJson.present ? data.resultJson.value : this.resultJson,
      aiResultJson: data.aiResultJson.present
          ? data.aiResultJson.value
          : this.aiResultJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TestPlan(')
          ..write('id: $id, ')
          ..write('coverageMapId: $coverageMapId, ')
          ..write('title: $title, ')
          ..write('template: $template, ')
          ..write('intentJson: $intentJson, ')
          ..write('status: $status, ')
          ..write('currentStep: $currentStep, ')
          ..write('remoteChanges: $remoteChanges, ')
          ..write('createdAt: $createdAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('resultJson: $resultJson, ')
          ..write('aiResultJson: $aiResultJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      coverageMapId,
      title,
      template,
      intentJson,
      status,
      currentStep,
      remoteChanges,
      createdAt,
      finishedAt,
      resultJson,
      aiResultJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TestPlan &&
          other.id == this.id &&
          other.coverageMapId == this.coverageMapId &&
          other.title == this.title &&
          other.template == this.template &&
          other.intentJson == this.intentJson &&
          other.status == this.status &&
          other.currentStep == this.currentStep &&
          other.remoteChanges == this.remoteChanges &&
          other.createdAt == this.createdAt &&
          other.finishedAt == this.finishedAt &&
          other.resultJson == this.resultJson &&
          other.aiResultJson == this.aiResultJson);
}

class TestPlansCompanion extends UpdateCompanion<TestPlan> {
  final Value<int> id;
  final Value<int> coverageMapId;
  final Value<String> title;
  final Value<String> template;
  final Value<String> intentJson;
  final Value<String> status;
  final Value<int> currentStep;
  final Value<bool> remoteChanges;
  final Value<DateTime> createdAt;
  final Value<DateTime?> finishedAt;
  final Value<String?> resultJson;
  final Value<String?> aiResultJson;
  const TestPlansCompanion({
    this.id = const Value.absent(),
    this.coverageMapId = const Value.absent(),
    this.title = const Value.absent(),
    this.template = const Value.absent(),
    this.intentJson = const Value.absent(),
    this.status = const Value.absent(),
    this.currentStep = const Value.absent(),
    this.remoteChanges = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.resultJson = const Value.absent(),
    this.aiResultJson = const Value.absent(),
  });
  TestPlansCompanion.insert({
    this.id = const Value.absent(),
    required int coverageMapId,
    required String title,
    required String template,
    required String intentJson,
    this.status = const Value.absent(),
    this.currentStep = const Value.absent(),
    this.remoteChanges = const Value.absent(),
    required DateTime createdAt,
    this.finishedAt = const Value.absent(),
    this.resultJson = const Value.absent(),
    this.aiResultJson = const Value.absent(),
  })  : coverageMapId = Value(coverageMapId),
        title = Value(title),
        template = Value(template),
        intentJson = Value(intentJson),
        createdAt = Value(createdAt);
  static Insertable<TestPlan> custom({
    Expression<int>? id,
    Expression<int>? coverageMapId,
    Expression<String>? title,
    Expression<String>? template,
    Expression<String>? intentJson,
    Expression<String>? status,
    Expression<int>? currentStep,
    Expression<bool>? remoteChanges,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? finishedAt,
    Expression<String>? resultJson,
    Expression<String>? aiResultJson,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (coverageMapId != null) 'coverage_map_id': coverageMapId,
      if (title != null) 'title': title,
      if (template != null) 'template': template,
      if (intentJson != null) 'intent_json': intentJson,
      if (status != null) 'status': status,
      if (currentStep != null) 'current_step': currentStep,
      if (remoteChanges != null) 'remote_changes': remoteChanges,
      if (createdAt != null) 'created_at': createdAt,
      if (finishedAt != null) 'finished_at': finishedAt,
      if (resultJson != null) 'result_json': resultJson,
      if (aiResultJson != null) 'ai_result_json': aiResultJson,
    });
  }

  TestPlansCompanion copyWith(
      {Value<int>? id,
      Value<int>? coverageMapId,
      Value<String>? title,
      Value<String>? template,
      Value<String>? intentJson,
      Value<String>? status,
      Value<int>? currentStep,
      Value<bool>? remoteChanges,
      Value<DateTime>? createdAt,
      Value<DateTime?>? finishedAt,
      Value<String?>? resultJson,
      Value<String?>? aiResultJson}) {
    return TestPlansCompanion(
      id: id ?? this.id,
      coverageMapId: coverageMapId ?? this.coverageMapId,
      title: title ?? this.title,
      template: template ?? this.template,
      intentJson: intentJson ?? this.intentJson,
      status: status ?? this.status,
      currentStep: currentStep ?? this.currentStep,
      remoteChanges: remoteChanges ?? this.remoteChanges,
      createdAt: createdAt ?? this.createdAt,
      finishedAt: finishedAt ?? this.finishedAt,
      resultJson: resultJson ?? this.resultJson,
      aiResultJson: aiResultJson ?? this.aiResultJson,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (coverageMapId.present) {
      map['coverage_map_id'] = Variable<int>(coverageMapId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (template.present) {
      map['template'] = Variable<String>(template.value);
    }
    if (intentJson.present) {
      map['intent_json'] = Variable<String>(intentJson.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (currentStep.present) {
      map['current_step'] = Variable<int>(currentStep.value);
    }
    if (remoteChanges.present) {
      map['remote_changes'] = Variable<bool>(remoteChanges.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<DateTime>(finishedAt.value);
    }
    if (resultJson.present) {
      map['result_json'] = Variable<String>(resultJson.value);
    }
    if (aiResultJson.present) {
      map['ai_result_json'] = Variable<String>(aiResultJson.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TestPlansCompanion(')
          ..write('id: $id, ')
          ..write('coverageMapId: $coverageMapId, ')
          ..write('title: $title, ')
          ..write('template: $template, ')
          ..write('intentJson: $intentJson, ')
          ..write('status: $status, ')
          ..write('currentStep: $currentStep, ')
          ..write('remoteChanges: $remoteChanges, ')
          ..write('createdAt: $createdAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('resultJson: $resultJson, ')
          ..write('aiResultJson: $aiResultJson')
          ..write(')'))
        .toString();
  }
}

class $TestStepsTable extends TestSteps
    with TableInfo<$TestStepsTable, TestStep> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TestStepsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _planIdMeta = const VerificationMeta('planId');
  @override
  late final GeneratedColumn<int> planId = GeneratedColumn<int>(
      'plan_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES test_plans (id)'));
  static const VerificationMeta _ordinalMeta =
      const VerificationMeta('ordinal');
  @override
  late final GeneratedColumn<int> ordinal = GeneratedColumn<int>(
      'ordinal', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
      'kind', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _variantMeta =
      const VerificationMeta('variant');
  @override
  late final GeneratedColumn<int> variant = GeneratedColumn<int>(
      'variant', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _instructionMeta =
      const VerificationMeta('instruction');
  @override
  late final GeneratedColumn<String> instruction = GeneratedColumn<String>(
      'instruction', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _summaryMeta =
      const VerificationMeta('summary');
  @override
  late final GeneratedColumn<String> summary = GeneratedColumn<String>(
      'summary', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _paramsJsonMeta =
      const VerificationMeta('paramsJson');
  @override
  late final GeneratedColumn<String> paramsJson = GeneratedColumn<String>(
      'params_json', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('{}'));
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('todo'));
  static const VerificationMeta _sessionIdMeta =
      const VerificationMeta('sessionId');
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
      'session_id', aliasedName, true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES sessions (id)'));
  static const VerificationMeta _startedAtMeta =
      const VerificationMeta('startedAt');
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
      'started_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _endedAtMeta =
      const VerificationMeta('endedAt');
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
      'ended_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        planId,
        ordinal,
        kind,
        variant,
        title,
        instruction,
        summary,
        paramsJson,
        status,
        sessionId,
        startedAt,
        endedAt,
        note
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'test_steps';
  @override
  VerificationContext validateIntegrity(Insertable<TestStep> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('plan_id')) {
      context.handle(_planIdMeta,
          planId.isAcceptableOrUnknown(data['plan_id']!, _planIdMeta));
    } else if (isInserting) {
      context.missing(_planIdMeta);
    }
    if (data.containsKey('ordinal')) {
      context.handle(_ordinalMeta,
          ordinal.isAcceptableOrUnknown(data['ordinal']!, _ordinalMeta));
    } else if (isInserting) {
      context.missing(_ordinalMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('variant')) {
      context.handle(_variantMeta,
          variant.isAcceptableOrUnknown(data['variant']!, _variantMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('instruction')) {
      context.handle(
          _instructionMeta,
          instruction.isAcceptableOrUnknown(
              data['instruction']!, _instructionMeta));
    } else if (isInserting) {
      context.missing(_instructionMeta);
    }
    if (data.containsKey('summary')) {
      context.handle(_summaryMeta,
          summary.isAcceptableOrUnknown(data['summary']!, _summaryMeta));
    }
    if (data.containsKey('params_json')) {
      context.handle(
          _paramsJsonMeta,
          paramsJson.isAcceptableOrUnknown(
              data['params_json']!, _paramsJsonMeta));
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(_sessionIdMeta,
          sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta));
    }
    if (data.containsKey('started_at')) {
      context.handle(_startedAtMeta,
          startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta));
    }
    if (data.containsKey('ended_at')) {
      context.handle(_endedAtMeta,
          endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta));
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TestStep map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TestStep(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      planId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}plan_id'])!,
      ordinal: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}ordinal'])!,
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      variant: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}variant']),
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      instruction: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}instruction'])!,
      summary: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}summary'])!,
      paramsJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}params_json'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      sessionId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}session_id']),
      startedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}started_at']),
      endedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}ended_at']),
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note'])!,
    );
  }

  @override
  $TestStepsTable createAlias(String alias) {
    return $TestStepsTable(attachedDatabase, alias);
  }
}

class TestStep extends DataClass implements Insertable<TestStep> {
  final int id;
  final int planId;
  final int ordinal;

  /// `StepKind.name`.
  final String kind;

  /// Index into the intent's variants; null for preflight/goTo/analyze.
  final int? variant;
  final String title;
  final String instruction;
  final String summary;
  final String paramsJson;

  /// `StepStatus.name`: todo | active | done | skipped.
  final String status;

  /// The session a `walk` step recorded.
  final int? sessionId;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final String note;
  const TestStep(
      {required this.id,
      required this.planId,
      required this.ordinal,
      required this.kind,
      this.variant,
      required this.title,
      required this.instruction,
      required this.summary,
      required this.paramsJson,
      required this.status,
      this.sessionId,
      this.startedAt,
      this.endedAt,
      required this.note});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['plan_id'] = Variable<int>(planId);
    map['ordinal'] = Variable<int>(ordinal);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || variant != null) {
      map['variant'] = Variable<int>(variant);
    }
    map['title'] = Variable<String>(title);
    map['instruction'] = Variable<String>(instruction);
    map['summary'] = Variable<String>(summary);
    map['params_json'] = Variable<String>(paramsJson);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || sessionId != null) {
      map['session_id'] = Variable<int>(sessionId);
    }
    if (!nullToAbsent || startedAt != null) {
      map['started_at'] = Variable<DateTime>(startedAt);
    }
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    map['note'] = Variable<String>(note);
    return map;
  }

  TestStepsCompanion toCompanion(bool nullToAbsent) {
    return TestStepsCompanion(
      id: Value(id),
      planId: Value(planId),
      ordinal: Value(ordinal),
      kind: Value(kind),
      variant: variant == null && nullToAbsent
          ? const Value.absent()
          : Value(variant),
      title: Value(title),
      instruction: Value(instruction),
      summary: Value(summary),
      paramsJson: Value(paramsJson),
      status: Value(status),
      sessionId: sessionId == null && nullToAbsent
          ? const Value.absent()
          : Value(sessionId),
      startedAt: startedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      note: Value(note),
    );
  }

  factory TestStep.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TestStep(
      id: serializer.fromJson<int>(json['id']),
      planId: serializer.fromJson<int>(json['planId']),
      ordinal: serializer.fromJson<int>(json['ordinal']),
      kind: serializer.fromJson<String>(json['kind']),
      variant: serializer.fromJson<int?>(json['variant']),
      title: serializer.fromJson<String>(json['title']),
      instruction: serializer.fromJson<String>(json['instruction']),
      summary: serializer.fromJson<String>(json['summary']),
      paramsJson: serializer.fromJson<String>(json['paramsJson']),
      status: serializer.fromJson<String>(json['status']),
      sessionId: serializer.fromJson<int?>(json['sessionId']),
      startedAt: serializer.fromJson<DateTime?>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      note: serializer.fromJson<String>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'planId': serializer.toJson<int>(planId),
      'ordinal': serializer.toJson<int>(ordinal),
      'kind': serializer.toJson<String>(kind),
      'variant': serializer.toJson<int?>(variant),
      'title': serializer.toJson<String>(title),
      'instruction': serializer.toJson<String>(instruction),
      'summary': serializer.toJson<String>(summary),
      'paramsJson': serializer.toJson<String>(paramsJson),
      'status': serializer.toJson<String>(status),
      'sessionId': serializer.toJson<int?>(sessionId),
      'startedAt': serializer.toJson<DateTime?>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'note': serializer.toJson<String>(note),
    };
  }

  TestStep copyWith(
          {int? id,
          int? planId,
          int? ordinal,
          String? kind,
          Value<int?> variant = const Value.absent(),
          String? title,
          String? instruction,
          String? summary,
          String? paramsJson,
          String? status,
          Value<int?> sessionId = const Value.absent(),
          Value<DateTime?> startedAt = const Value.absent(),
          Value<DateTime?> endedAt = const Value.absent(),
          String? note}) =>
      TestStep(
        id: id ?? this.id,
        planId: planId ?? this.planId,
        ordinal: ordinal ?? this.ordinal,
        kind: kind ?? this.kind,
        variant: variant.present ? variant.value : this.variant,
        title: title ?? this.title,
        instruction: instruction ?? this.instruction,
        summary: summary ?? this.summary,
        paramsJson: paramsJson ?? this.paramsJson,
        status: status ?? this.status,
        sessionId: sessionId.present ? sessionId.value : this.sessionId,
        startedAt: startedAt.present ? startedAt.value : this.startedAt,
        endedAt: endedAt.present ? endedAt.value : this.endedAt,
        note: note ?? this.note,
      );
  TestStep copyWithCompanion(TestStepsCompanion data) {
    return TestStep(
      id: data.id.present ? data.id.value : this.id,
      planId: data.planId.present ? data.planId.value : this.planId,
      ordinal: data.ordinal.present ? data.ordinal.value : this.ordinal,
      kind: data.kind.present ? data.kind.value : this.kind,
      variant: data.variant.present ? data.variant.value : this.variant,
      title: data.title.present ? data.title.value : this.title,
      instruction:
          data.instruction.present ? data.instruction.value : this.instruction,
      summary: data.summary.present ? data.summary.value : this.summary,
      paramsJson:
          data.paramsJson.present ? data.paramsJson.value : this.paramsJson,
      status: data.status.present ? data.status.value : this.status,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TestStep(')
          ..write('id: $id, ')
          ..write('planId: $planId, ')
          ..write('ordinal: $ordinal, ')
          ..write('kind: $kind, ')
          ..write('variant: $variant, ')
          ..write('title: $title, ')
          ..write('instruction: $instruction, ')
          ..write('summary: $summary, ')
          ..write('paramsJson: $paramsJson, ')
          ..write('status: $status, ')
          ..write('sessionId: $sessionId, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      planId,
      ordinal,
      kind,
      variant,
      title,
      instruction,
      summary,
      paramsJson,
      status,
      sessionId,
      startedAt,
      endedAt,
      note);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TestStep &&
          other.id == this.id &&
          other.planId == this.planId &&
          other.ordinal == this.ordinal &&
          other.kind == this.kind &&
          other.variant == this.variant &&
          other.title == this.title &&
          other.instruction == this.instruction &&
          other.summary == this.summary &&
          other.paramsJson == this.paramsJson &&
          other.status == this.status &&
          other.sessionId == this.sessionId &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.note == this.note);
}

class TestStepsCompanion extends UpdateCompanion<TestStep> {
  final Value<int> id;
  final Value<int> planId;
  final Value<int> ordinal;
  final Value<String> kind;
  final Value<int?> variant;
  final Value<String> title;
  final Value<String> instruction;
  final Value<String> summary;
  final Value<String> paramsJson;
  final Value<String> status;
  final Value<int?> sessionId;
  final Value<DateTime?> startedAt;
  final Value<DateTime?> endedAt;
  final Value<String> note;
  const TestStepsCompanion({
    this.id = const Value.absent(),
    this.planId = const Value.absent(),
    this.ordinal = const Value.absent(),
    this.kind = const Value.absent(),
    this.variant = const Value.absent(),
    this.title = const Value.absent(),
    this.instruction = const Value.absent(),
    this.summary = const Value.absent(),
    this.paramsJson = const Value.absent(),
    this.status = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.note = const Value.absent(),
  });
  TestStepsCompanion.insert({
    this.id = const Value.absent(),
    required int planId,
    required int ordinal,
    required String kind,
    this.variant = const Value.absent(),
    required String title,
    required String instruction,
    this.summary = const Value.absent(),
    this.paramsJson = const Value.absent(),
    this.status = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.note = const Value.absent(),
  })  : planId = Value(planId),
        ordinal = Value(ordinal),
        kind = Value(kind),
        title = Value(title),
        instruction = Value(instruction);
  static Insertable<TestStep> custom({
    Expression<int>? id,
    Expression<int>? planId,
    Expression<int>? ordinal,
    Expression<String>? kind,
    Expression<int>? variant,
    Expression<String>? title,
    Expression<String>? instruction,
    Expression<String>? summary,
    Expression<String>? paramsJson,
    Expression<String>? status,
    Expression<int>? sessionId,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<String>? note,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (planId != null) 'plan_id': planId,
      if (ordinal != null) 'ordinal': ordinal,
      if (kind != null) 'kind': kind,
      if (variant != null) 'variant': variant,
      if (title != null) 'title': title,
      if (instruction != null) 'instruction': instruction,
      if (summary != null) 'summary': summary,
      if (paramsJson != null) 'params_json': paramsJson,
      if (status != null) 'status': status,
      if (sessionId != null) 'session_id': sessionId,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (note != null) 'note': note,
    });
  }

  TestStepsCompanion copyWith(
      {Value<int>? id,
      Value<int>? planId,
      Value<int>? ordinal,
      Value<String>? kind,
      Value<int?>? variant,
      Value<String>? title,
      Value<String>? instruction,
      Value<String>? summary,
      Value<String>? paramsJson,
      Value<String>? status,
      Value<int?>? sessionId,
      Value<DateTime?>? startedAt,
      Value<DateTime?>? endedAt,
      Value<String>? note}) {
    return TestStepsCompanion(
      id: id ?? this.id,
      planId: planId ?? this.planId,
      ordinal: ordinal ?? this.ordinal,
      kind: kind ?? this.kind,
      variant: variant ?? this.variant,
      title: title ?? this.title,
      instruction: instruction ?? this.instruction,
      summary: summary ?? this.summary,
      paramsJson: paramsJson ?? this.paramsJson,
      status: status ?? this.status,
      sessionId: sessionId ?? this.sessionId,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      note: note ?? this.note,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (planId.present) {
      map['plan_id'] = Variable<int>(planId.value);
    }
    if (ordinal.present) {
      map['ordinal'] = Variable<int>(ordinal.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (variant.present) {
      map['variant'] = Variable<int>(variant.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (instruction.present) {
      map['instruction'] = Variable<String>(instruction.value);
    }
    if (summary.present) {
      map['summary'] = Variable<String>(summary.value);
    }
    if (paramsJson.present) {
      map['params_json'] = Variable<String>(paramsJson.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TestStepsCompanion(')
          ..write('id: $id, ')
          ..write('planId: $planId, ')
          ..write('ordinal: $ordinal, ')
          ..write('kind: $kind, ')
          ..write('variant: $variant, ')
          ..write('title: $title, ')
          ..write('instruction: $instruction, ')
          ..write('summary: $summary, ')
          ..write('paramsJson: $paramsJson, ')
          ..write('status: $status, ')
          ..write('sessionId: $sessionId, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }
}

class $SessionRelaysTable extends SessionRelays
    with TableInfo<$SessionRelaysTable, SessionRelay> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionRelaysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _sessionIdMeta =
      const VerificationMeta('sessionId');
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
      'session_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES sessions (id)'));
  static const VerificationMeta _nodeNumMeta =
      const VerificationMeta('nodeNum');
  @override
  late final GeneratedColumn<int> nodeNum = GeneratedColumn<int>(
      'node_num', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
      'lat', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _lonMeta = const VerificationMeta('lon');
  @override
  late final GeneratedColumn<double> lon = GeneratedColumn<double>(
      'lon', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _positionSourceMeta =
      const VerificationMeta('positionSource');
  @override
  late final GeneratedColumn<String> positionSource = GeneratedColumn<String>(
      'position_source', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _positionAtMeta =
      const VerificationMeta('positionAt');
  @override
  late final GeneratedColumn<DateTime> positionAt = GeneratedColumn<DateTime>(
      'position_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _firstHeardAtMeta =
      const VerificationMeta('firstHeardAt');
  @override
  late final GeneratedColumn<DateTime> firstHeardAt = GeneratedColumn<DateTime>(
      'first_heard_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        sessionId,
        nodeNum,
        name,
        lat,
        lon,
        positionSource,
        positionAt,
        firstHeardAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_relays';
  @override
  VerificationContext validateIntegrity(Insertable<SessionRelay> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(_sessionIdMeta,
          sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta));
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('node_num')) {
      context.handle(_nodeNumMeta,
          nodeNum.isAcceptableOrUnknown(data['node_num']!, _nodeNumMeta));
    } else if (isInserting) {
      context.missing(_nodeNumMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    }
    if (data.containsKey('lat')) {
      context.handle(
          _latMeta, lat.isAcceptableOrUnknown(data['lat']!, _latMeta));
    }
    if (data.containsKey('lon')) {
      context.handle(
          _lonMeta, lon.isAcceptableOrUnknown(data['lon']!, _lonMeta));
    }
    if (data.containsKey('position_source')) {
      context.handle(
          _positionSourceMeta,
          positionSource.isAcceptableOrUnknown(
              data['position_source']!, _positionSourceMeta));
    }
    if (data.containsKey('position_at')) {
      context.handle(
          _positionAtMeta,
          positionAt.isAcceptableOrUnknown(
              data['position_at']!, _positionAtMeta));
    }
    if (data.containsKey('first_heard_at')) {
      context.handle(
          _firstHeardAtMeta,
          firstHeardAt.isAcceptableOrUnknown(
              data['first_heard_at']!, _firstHeardAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
        {sessionId, nodeNum},
      ];
  @override
  SessionRelay map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionRelay(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sessionId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}session_id'])!,
      nodeNum: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}node_num'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      lat: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}lat']),
      lon: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}lon']),
      positionSource: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}position_source']),
      positionAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}position_at']),
      firstHeardAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}first_heard_at']),
    );
  }

  @override
  $SessionRelaysTable createAlias(String alias) {
    return $SessionRelaysTable(attachedDatabase, alias);
  }
}

class SessionRelay extends DataClass implements Insertable<SessionRelay> {
  final int id;
  final int sessionId;

  /// Mesh node number of the relay.
  final int nodeNum;
  final String name;

  /// Where the relay stood during the session, and where that came from:
  /// `node_gps` (its own position reports) or `pin` ("I'm at this relay",
  /// or moved on the map). Null when unknown.
  final double? lat;
  final double? lon;
  final String? positionSource;
  final DateTime? positionAt;

  /// When the relay was first heard during the session; null = never.
  final DateTime? firstHeardAt;
  const SessionRelay(
      {required this.id,
      required this.sessionId,
      required this.nodeNum,
      required this.name,
      this.lat,
      this.lon,
      this.positionSource,
      this.positionAt,
      this.firstHeardAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_id'] = Variable<int>(sessionId);
    map['node_num'] = Variable<int>(nodeNum);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || lat != null) {
      map['lat'] = Variable<double>(lat);
    }
    if (!nullToAbsent || lon != null) {
      map['lon'] = Variable<double>(lon);
    }
    if (!nullToAbsent || positionSource != null) {
      map['position_source'] = Variable<String>(positionSource);
    }
    if (!nullToAbsent || positionAt != null) {
      map['position_at'] = Variable<DateTime>(positionAt);
    }
    if (!nullToAbsent || firstHeardAt != null) {
      map['first_heard_at'] = Variable<DateTime>(firstHeardAt);
    }
    return map;
  }

  SessionRelaysCompanion toCompanion(bool nullToAbsent) {
    return SessionRelaysCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      nodeNum: Value(nodeNum),
      name: Value(name),
      lat: lat == null && nullToAbsent ? const Value.absent() : Value(lat),
      lon: lon == null && nullToAbsent ? const Value.absent() : Value(lon),
      positionSource: positionSource == null && nullToAbsent
          ? const Value.absent()
          : Value(positionSource),
      positionAt: positionAt == null && nullToAbsent
          ? const Value.absent()
          : Value(positionAt),
      firstHeardAt: firstHeardAt == null && nullToAbsent
          ? const Value.absent()
          : Value(firstHeardAt),
    );
  }

  factory SessionRelay.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionRelay(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      nodeNum: serializer.fromJson<int>(json['nodeNum']),
      name: serializer.fromJson<String>(json['name']),
      lat: serializer.fromJson<double?>(json['lat']),
      lon: serializer.fromJson<double?>(json['lon']),
      positionSource: serializer.fromJson<String?>(json['positionSource']),
      positionAt: serializer.fromJson<DateTime?>(json['positionAt']),
      firstHeardAt: serializer.fromJson<DateTime?>(json['firstHeardAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<int>(sessionId),
      'nodeNum': serializer.toJson<int>(nodeNum),
      'name': serializer.toJson<String>(name),
      'lat': serializer.toJson<double?>(lat),
      'lon': serializer.toJson<double?>(lon),
      'positionSource': serializer.toJson<String?>(positionSource),
      'positionAt': serializer.toJson<DateTime?>(positionAt),
      'firstHeardAt': serializer.toJson<DateTime?>(firstHeardAt),
    };
  }

  SessionRelay copyWith(
          {int? id,
          int? sessionId,
          int? nodeNum,
          String? name,
          Value<double?> lat = const Value.absent(),
          Value<double?> lon = const Value.absent(),
          Value<String?> positionSource = const Value.absent(),
          Value<DateTime?> positionAt = const Value.absent(),
          Value<DateTime?> firstHeardAt = const Value.absent()}) =>
      SessionRelay(
        id: id ?? this.id,
        sessionId: sessionId ?? this.sessionId,
        nodeNum: nodeNum ?? this.nodeNum,
        name: name ?? this.name,
        lat: lat.present ? lat.value : this.lat,
        lon: lon.present ? lon.value : this.lon,
        positionSource:
            positionSource.present ? positionSource.value : this.positionSource,
        positionAt: positionAt.present ? positionAt.value : this.positionAt,
        firstHeardAt:
            firstHeardAt.present ? firstHeardAt.value : this.firstHeardAt,
      );
  SessionRelay copyWithCompanion(SessionRelaysCompanion data) {
    return SessionRelay(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      nodeNum: data.nodeNum.present ? data.nodeNum.value : this.nodeNum,
      name: data.name.present ? data.name.value : this.name,
      lat: data.lat.present ? data.lat.value : this.lat,
      lon: data.lon.present ? data.lon.value : this.lon,
      positionSource: data.positionSource.present
          ? data.positionSource.value
          : this.positionSource,
      positionAt:
          data.positionAt.present ? data.positionAt.value : this.positionAt,
      firstHeardAt: data.firstHeardAt.present
          ? data.firstHeardAt.value
          : this.firstHeardAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionRelay(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('nodeNum: $nodeNum, ')
          ..write('name: $name, ')
          ..write('lat: $lat, ')
          ..write('lon: $lon, ')
          ..write('positionSource: $positionSource, ')
          ..write('positionAt: $positionAt, ')
          ..write('firstHeardAt: $firstHeardAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, sessionId, nodeNum, name, lat, lon,
      positionSource, positionAt, firstHeardAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionRelay &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.nodeNum == this.nodeNum &&
          other.name == this.name &&
          other.lat == this.lat &&
          other.lon == this.lon &&
          other.positionSource == this.positionSource &&
          other.positionAt == this.positionAt &&
          other.firstHeardAt == this.firstHeardAt);
}

class SessionRelaysCompanion extends UpdateCompanion<SessionRelay> {
  final Value<int> id;
  final Value<int> sessionId;
  final Value<int> nodeNum;
  final Value<String> name;
  final Value<double?> lat;
  final Value<double?> lon;
  final Value<String?> positionSource;
  final Value<DateTime?> positionAt;
  final Value<DateTime?> firstHeardAt;
  const SessionRelaysCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.nodeNum = const Value.absent(),
    this.name = const Value.absent(),
    this.lat = const Value.absent(),
    this.lon = const Value.absent(),
    this.positionSource = const Value.absent(),
    this.positionAt = const Value.absent(),
    this.firstHeardAt = const Value.absent(),
  });
  SessionRelaysCompanion.insert({
    this.id = const Value.absent(),
    required int sessionId,
    required int nodeNum,
    this.name = const Value.absent(),
    this.lat = const Value.absent(),
    this.lon = const Value.absent(),
    this.positionSource = const Value.absent(),
    this.positionAt = const Value.absent(),
    this.firstHeardAt = const Value.absent(),
  })  : sessionId = Value(sessionId),
        nodeNum = Value(nodeNum);
  static Insertable<SessionRelay> custom({
    Expression<int>? id,
    Expression<int>? sessionId,
    Expression<int>? nodeNum,
    Expression<String>? name,
    Expression<double>? lat,
    Expression<double>? lon,
    Expression<String>? positionSource,
    Expression<DateTime>? positionAt,
    Expression<DateTime>? firstHeardAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (nodeNum != null) 'node_num': nodeNum,
      if (name != null) 'name': name,
      if (lat != null) 'lat': lat,
      if (lon != null) 'lon': lon,
      if (positionSource != null) 'position_source': positionSource,
      if (positionAt != null) 'position_at': positionAt,
      if (firstHeardAt != null) 'first_heard_at': firstHeardAt,
    });
  }

  SessionRelaysCompanion copyWith(
      {Value<int>? id,
      Value<int>? sessionId,
      Value<int>? nodeNum,
      Value<String>? name,
      Value<double?>? lat,
      Value<double?>? lon,
      Value<String?>? positionSource,
      Value<DateTime?>? positionAt,
      Value<DateTime?>? firstHeardAt}) {
    return SessionRelaysCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      nodeNum: nodeNum ?? this.nodeNum,
      name: name ?? this.name,
      lat: lat ?? this.lat,
      lon: lon ?? this.lon,
      positionSource: positionSource ?? this.positionSource,
      positionAt: positionAt ?? this.positionAt,
      firstHeardAt: firstHeardAt ?? this.firstHeardAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (nodeNum.present) {
      map['node_num'] = Variable<int>(nodeNum.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (lon.present) {
      map['lon'] = Variable<double>(lon.value);
    }
    if (positionSource.present) {
      map['position_source'] = Variable<String>(positionSource.value);
    }
    if (positionAt.present) {
      map['position_at'] = Variable<DateTime>(positionAt.value);
    }
    if (firstHeardAt.present) {
      map['first_heard_at'] = Variable<DateTime>(firstHeardAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionRelaysCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('nodeNum: $nodeNum, ')
          ..write('name: $name, ')
          ..write('lat: $lat, ')
          ..write('lon: $lon, ')
          ..write('positionSource: $positionSource, ')
          ..write('positionAt: $positionAt, ')
          ..write('firstHeardAt: $firstHeardAt')
          ..write(')'))
        .toString();
  }
}

class $BaseLogsTable extends BaseLogs with TableInfo<$BaseLogsTable, BaseLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BaseLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _uuidMeta = const VerificationMeta('uuid');
  @override
  late final GeneratedColumn<String> uuid = GeneratedColumn<String>(
      'uuid', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'));
  static const VerificationMeta _startedAtMeta =
      const VerificationMeta('startedAt');
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
      'started_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _endedAtMeta =
      const VerificationMeta('endedAt');
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
      'ended_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _stopReasonMeta =
      const VerificationMeta('stopReason');
  @override
  late final GeneratedColumn<String> stopReason = GeneratedColumn<String>(
      'stop_reason', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _nodeNumMeta =
      const VerificationMeta('nodeNum');
  @override
  late final GeneratedColumn<int> nodeNum = GeneratedColumn<int>(
      'node_num', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _nodeNameMeta =
      const VerificationMeta('nodeName');
  @override
  late final GeneratedColumn<String> nodeName = GeneratedColumn<String>(
      'node_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _protocolMeta =
      const VerificationMeta('protocol');
  @override
  late final GeneratedColumn<String> protocol = GeneratedColumn<String>(
      'protocol', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _loraPresetMeta =
      const VerificationMeta('loraPreset');
  @override
  late final GeneratedColumn<String> loraPreset = GeneratedColumn<String>(
      'lora_preset', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _regionMeta = const VerificationMeta('region');
  @override
  late final GeneratedColumn<String> region = GeneratedColumn<String>(
      'region', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _frequencyMhzMeta =
      const VerificationMeta('frequencyMhz');
  @override
  late final GeneratedColumn<double> frequencyMhz = GeneratedColumn<double>(
      'frequency_mhz', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _txPowerDbmMeta =
      const VerificationMeta('txPowerDbm');
  @override
  late final GeneratedColumn<int> txPowerDbm = GeneratedColumn<int>(
      'tx_power_dbm', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _deviceRoleMeta =
      const VerificationMeta('deviceRole');
  @override
  late final GeneratedColumn<String> deviceRole = GeneratedColumn<String>(
      'device_role', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _hopLimitMeta =
      const VerificationMeta('hopLimit');
  @override
  late final GeneratedColumn<int> hopLimit = GeneratedColumn<int>(
      'hop_limit', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _firmwareMeta =
      const VerificationMeta('firmware');
  @override
  late final GeneratedColumn<String> firmware = GeneratedColumn<String>(
      'firmware', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _hwModelMeta =
      const VerificationMeta('hwModel');
  @override
  late final GeneratedColumn<String> hwModel = GeneratedColumn<String>(
      'hw_model', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _baseLatMeta =
      const VerificationMeta('baseLat');
  @override
  late final GeneratedColumn<double> baseLat = GeneratedColumn<double>(
      'base_lat', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _baseLonMeta =
      const VerificationMeta('baseLon');
  @override
  late final GeneratedColumn<double> baseLon = GeneratedColumn<double>(
      'base_lon', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _basePosSourceMeta =
      const VerificationMeta('basePosSource');
  @override
  late final GeneratedColumn<String> basePosSource = GeneratedColumn<String>(
      'base_pos_source', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _baseAccuracyMMeta =
      const VerificationMeta('baseAccuracyM');
  @override
  late final GeneratedColumn<double> baseAccuracyM = GeneratedColumn<double>(
      'base_accuracy_m', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _installIdMeta =
      const VerificationMeta('installId');
  @override
  late final GeneratedColumn<String> installId = GeneratedColumn<String>(
      'install_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _appVersionMeta =
      const VerificationMeta('appVersion');
  @override
  late final GeneratedColumn<String> appVersion = GeneratedColumn<String>(
      'app_version', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _importedMeta =
      const VerificationMeta('imported');
  @override
  late final GeneratedColumn<bool> imported = GeneratedColumn<bool>(
      'imported', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("imported" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _importedAtMeta =
      const VerificationMeta('importedAt');
  @override
  late final GeneratedColumn<DateTime> importedAt = GeneratedColumn<DateTime>(
      'imported_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        uuid,
        startedAt,
        endedAt,
        stopReason,
        nodeNum,
        nodeName,
        protocol,
        loraPreset,
        region,
        frequencyMhz,
        txPowerDbm,
        deviceRole,
        hopLimit,
        firmware,
        hwModel,
        baseLat,
        baseLon,
        basePosSource,
        baseAccuracyM,
        installId,
        appVersion,
        imported,
        importedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'base_logs';
  @override
  VerificationContext validateIntegrity(Insertable<BaseLog> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('uuid')) {
      context.handle(
          _uuidMeta, uuid.isAcceptableOrUnknown(data['uuid']!, _uuidMeta));
    } else if (isInserting) {
      context.missing(_uuidMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(_startedAtMeta,
          startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta));
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(_endedAtMeta,
          endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta));
    }
    if (data.containsKey('stop_reason')) {
      context.handle(
          _stopReasonMeta,
          stopReason.isAcceptableOrUnknown(
              data['stop_reason']!, _stopReasonMeta));
    }
    if (data.containsKey('node_num')) {
      context.handle(_nodeNumMeta,
          nodeNum.isAcceptableOrUnknown(data['node_num']!, _nodeNumMeta));
    }
    if (data.containsKey('node_name')) {
      context.handle(_nodeNameMeta,
          nodeName.isAcceptableOrUnknown(data['node_name']!, _nodeNameMeta));
    }
    if (data.containsKey('protocol')) {
      context.handle(_protocolMeta,
          protocol.isAcceptableOrUnknown(data['protocol']!, _protocolMeta));
    }
    if (data.containsKey('lora_preset')) {
      context.handle(
          _loraPresetMeta,
          loraPreset.isAcceptableOrUnknown(
              data['lora_preset']!, _loraPresetMeta));
    }
    if (data.containsKey('region')) {
      context.handle(_regionMeta,
          region.isAcceptableOrUnknown(data['region']!, _regionMeta));
    }
    if (data.containsKey('frequency_mhz')) {
      context.handle(
          _frequencyMhzMeta,
          frequencyMhz.isAcceptableOrUnknown(
              data['frequency_mhz']!, _frequencyMhzMeta));
    }
    if (data.containsKey('tx_power_dbm')) {
      context.handle(
          _txPowerDbmMeta,
          txPowerDbm.isAcceptableOrUnknown(
              data['tx_power_dbm']!, _txPowerDbmMeta));
    }
    if (data.containsKey('device_role')) {
      context.handle(
          _deviceRoleMeta,
          deviceRole.isAcceptableOrUnknown(
              data['device_role']!, _deviceRoleMeta));
    }
    if (data.containsKey('hop_limit')) {
      context.handle(_hopLimitMeta,
          hopLimit.isAcceptableOrUnknown(data['hop_limit']!, _hopLimitMeta));
    }
    if (data.containsKey('firmware')) {
      context.handle(_firmwareMeta,
          firmware.isAcceptableOrUnknown(data['firmware']!, _firmwareMeta));
    }
    if (data.containsKey('hw_model')) {
      context.handle(_hwModelMeta,
          hwModel.isAcceptableOrUnknown(data['hw_model']!, _hwModelMeta));
    }
    if (data.containsKey('base_lat')) {
      context.handle(_baseLatMeta,
          baseLat.isAcceptableOrUnknown(data['base_lat']!, _baseLatMeta));
    }
    if (data.containsKey('base_lon')) {
      context.handle(_baseLonMeta,
          baseLon.isAcceptableOrUnknown(data['base_lon']!, _baseLonMeta));
    }
    if (data.containsKey('base_pos_source')) {
      context.handle(
          _basePosSourceMeta,
          basePosSource.isAcceptableOrUnknown(
              data['base_pos_source']!, _basePosSourceMeta));
    }
    if (data.containsKey('base_accuracy_m')) {
      context.handle(
          _baseAccuracyMMeta,
          baseAccuracyM.isAcceptableOrUnknown(
              data['base_accuracy_m']!, _baseAccuracyMMeta));
    }
    if (data.containsKey('install_id')) {
      context.handle(_installIdMeta,
          installId.isAcceptableOrUnknown(data['install_id']!, _installIdMeta));
    } else if (isInserting) {
      context.missing(_installIdMeta);
    }
    if (data.containsKey('app_version')) {
      context.handle(
          _appVersionMeta,
          appVersion.isAcceptableOrUnknown(
              data['app_version']!, _appVersionMeta));
    }
    if (data.containsKey('imported')) {
      context.handle(_importedMeta,
          imported.isAcceptableOrUnknown(data['imported']!, _importedMeta));
    }
    if (data.containsKey('imported_at')) {
      context.handle(
          _importedAtMeta,
          importedAt.isAcceptableOrUnknown(
              data['imported_at']!, _importedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BaseLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BaseLog(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      uuid: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}uuid'])!,
      startedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}started_at'])!,
      endedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}ended_at']),
      stopReason: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}stop_reason']),
      nodeNum: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}node_num']),
      nodeName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}node_name']),
      protocol: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}protocol']),
      loraPreset: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}lora_preset']),
      region: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}region']),
      frequencyMhz: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}frequency_mhz']),
      txPowerDbm: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}tx_power_dbm']),
      deviceRole: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}device_role']),
      hopLimit: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hop_limit']),
      firmware: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}firmware']),
      hwModel: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}hw_model']),
      baseLat: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}base_lat']),
      baseLon: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}base_lon']),
      basePosSource: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}base_pos_source']),
      baseAccuracyM: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}base_accuracy_m']),
      installId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}install_id'])!,
      appVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}app_version']),
      imported: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}imported'])!,
      importedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}imported_at']),
    );
  }

  @override
  $BaseLogsTable createAlias(String alias) {
    return $BaseLogsTable(attachedDatabase, alias);
  }
}

class BaseLog extends DataClass implements Insertable<BaseLog> {
  final int id;

  /// Random id of the run, the same on every device that holds it.
  final String uuid;
  final DateTime startedAt;

  /// Null while recording (an app restart resumes it).
  final DateTime? endedAt;

  /// Why it stopped by itself (storage), else null.
  final String? stopReason;

  /// The base node.
  final int? nodeNum;
  final String? nodeName;

  /// `meshtastic` | `meshcore`.
  final String? protocol;
  final String? loraPreset;
  final String? region;
  final double? frequencyMhz;
  final int? txPowerDbm;

  /// `CLIENT`, `ROUTER`, … as the node said.
  final String? deviceRole;
  final int? hopLimit;
  final String? firmware;
  final String? hwModel;

  /// Where the base stood, and where that came from (`device` / `node_gps`).
  final double? baseLat;
  final double? baseLon;
  final String? basePosSource;
  final double? baseAccuracyM;

  /// The install that recorded it (random, per install of the app).
  final String installId;
  final String? appVersion;

  /// Brought in from a `.meshlog` file (not recorded here).
  final bool imported;
  final DateTime? importedAt;
  const BaseLog(
      {required this.id,
      required this.uuid,
      required this.startedAt,
      this.endedAt,
      this.stopReason,
      this.nodeNum,
      this.nodeName,
      this.protocol,
      this.loraPreset,
      this.region,
      this.frequencyMhz,
      this.txPowerDbm,
      this.deviceRole,
      this.hopLimit,
      this.firmware,
      this.hwModel,
      this.baseLat,
      this.baseLon,
      this.basePosSource,
      this.baseAccuracyM,
      required this.installId,
      this.appVersion,
      required this.imported,
      this.importedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['uuid'] = Variable<String>(uuid);
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    if (!nullToAbsent || stopReason != null) {
      map['stop_reason'] = Variable<String>(stopReason);
    }
    if (!nullToAbsent || nodeNum != null) {
      map['node_num'] = Variable<int>(nodeNum);
    }
    if (!nullToAbsent || nodeName != null) {
      map['node_name'] = Variable<String>(nodeName);
    }
    if (!nullToAbsent || protocol != null) {
      map['protocol'] = Variable<String>(protocol);
    }
    if (!nullToAbsent || loraPreset != null) {
      map['lora_preset'] = Variable<String>(loraPreset);
    }
    if (!nullToAbsent || region != null) {
      map['region'] = Variable<String>(region);
    }
    if (!nullToAbsent || frequencyMhz != null) {
      map['frequency_mhz'] = Variable<double>(frequencyMhz);
    }
    if (!nullToAbsent || txPowerDbm != null) {
      map['tx_power_dbm'] = Variable<int>(txPowerDbm);
    }
    if (!nullToAbsent || deviceRole != null) {
      map['device_role'] = Variable<String>(deviceRole);
    }
    if (!nullToAbsent || hopLimit != null) {
      map['hop_limit'] = Variable<int>(hopLimit);
    }
    if (!nullToAbsent || firmware != null) {
      map['firmware'] = Variable<String>(firmware);
    }
    if (!nullToAbsent || hwModel != null) {
      map['hw_model'] = Variable<String>(hwModel);
    }
    if (!nullToAbsent || baseLat != null) {
      map['base_lat'] = Variable<double>(baseLat);
    }
    if (!nullToAbsent || baseLon != null) {
      map['base_lon'] = Variable<double>(baseLon);
    }
    if (!nullToAbsent || basePosSource != null) {
      map['base_pos_source'] = Variable<String>(basePosSource);
    }
    if (!nullToAbsent || baseAccuracyM != null) {
      map['base_accuracy_m'] = Variable<double>(baseAccuracyM);
    }
    map['install_id'] = Variable<String>(installId);
    if (!nullToAbsent || appVersion != null) {
      map['app_version'] = Variable<String>(appVersion);
    }
    map['imported'] = Variable<bool>(imported);
    if (!nullToAbsent || importedAt != null) {
      map['imported_at'] = Variable<DateTime>(importedAt);
    }
    return map;
  }

  BaseLogsCompanion toCompanion(bool nullToAbsent) {
    return BaseLogsCompanion(
      id: Value(id),
      uuid: Value(uuid),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      stopReason: stopReason == null && nullToAbsent
          ? const Value.absent()
          : Value(stopReason),
      nodeNum: nodeNum == null && nullToAbsent
          ? const Value.absent()
          : Value(nodeNum),
      nodeName: nodeName == null && nullToAbsent
          ? const Value.absent()
          : Value(nodeName),
      protocol: protocol == null && nullToAbsent
          ? const Value.absent()
          : Value(protocol),
      loraPreset: loraPreset == null && nullToAbsent
          ? const Value.absent()
          : Value(loraPreset),
      region:
          region == null && nullToAbsent ? const Value.absent() : Value(region),
      frequencyMhz: frequencyMhz == null && nullToAbsent
          ? const Value.absent()
          : Value(frequencyMhz),
      txPowerDbm: txPowerDbm == null && nullToAbsent
          ? const Value.absent()
          : Value(txPowerDbm),
      deviceRole: deviceRole == null && nullToAbsent
          ? const Value.absent()
          : Value(deviceRole),
      hopLimit: hopLimit == null && nullToAbsent
          ? const Value.absent()
          : Value(hopLimit),
      firmware: firmware == null && nullToAbsent
          ? const Value.absent()
          : Value(firmware),
      hwModel: hwModel == null && nullToAbsent
          ? const Value.absent()
          : Value(hwModel),
      baseLat: baseLat == null && nullToAbsent
          ? const Value.absent()
          : Value(baseLat),
      baseLon: baseLon == null && nullToAbsent
          ? const Value.absent()
          : Value(baseLon),
      basePosSource: basePosSource == null && nullToAbsent
          ? const Value.absent()
          : Value(basePosSource),
      baseAccuracyM: baseAccuracyM == null && nullToAbsent
          ? const Value.absent()
          : Value(baseAccuracyM),
      installId: Value(installId),
      appVersion: appVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(appVersion),
      imported: Value(imported),
      importedAt: importedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(importedAt),
    );
  }

  factory BaseLog.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BaseLog(
      id: serializer.fromJson<int>(json['id']),
      uuid: serializer.fromJson<String>(json['uuid']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      stopReason: serializer.fromJson<String?>(json['stopReason']),
      nodeNum: serializer.fromJson<int?>(json['nodeNum']),
      nodeName: serializer.fromJson<String?>(json['nodeName']),
      protocol: serializer.fromJson<String?>(json['protocol']),
      loraPreset: serializer.fromJson<String?>(json['loraPreset']),
      region: serializer.fromJson<String?>(json['region']),
      frequencyMhz: serializer.fromJson<double?>(json['frequencyMhz']),
      txPowerDbm: serializer.fromJson<int?>(json['txPowerDbm']),
      deviceRole: serializer.fromJson<String?>(json['deviceRole']),
      hopLimit: serializer.fromJson<int?>(json['hopLimit']),
      firmware: serializer.fromJson<String?>(json['firmware']),
      hwModel: serializer.fromJson<String?>(json['hwModel']),
      baseLat: serializer.fromJson<double?>(json['baseLat']),
      baseLon: serializer.fromJson<double?>(json['baseLon']),
      basePosSource: serializer.fromJson<String?>(json['basePosSource']),
      baseAccuracyM: serializer.fromJson<double?>(json['baseAccuracyM']),
      installId: serializer.fromJson<String>(json['installId']),
      appVersion: serializer.fromJson<String?>(json['appVersion']),
      imported: serializer.fromJson<bool>(json['imported']),
      importedAt: serializer.fromJson<DateTime?>(json['importedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'uuid': serializer.toJson<String>(uuid),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'stopReason': serializer.toJson<String?>(stopReason),
      'nodeNum': serializer.toJson<int?>(nodeNum),
      'nodeName': serializer.toJson<String?>(nodeName),
      'protocol': serializer.toJson<String?>(protocol),
      'loraPreset': serializer.toJson<String?>(loraPreset),
      'region': serializer.toJson<String?>(region),
      'frequencyMhz': serializer.toJson<double?>(frequencyMhz),
      'txPowerDbm': serializer.toJson<int?>(txPowerDbm),
      'deviceRole': serializer.toJson<String?>(deviceRole),
      'hopLimit': serializer.toJson<int?>(hopLimit),
      'firmware': serializer.toJson<String?>(firmware),
      'hwModel': serializer.toJson<String?>(hwModel),
      'baseLat': serializer.toJson<double?>(baseLat),
      'baseLon': serializer.toJson<double?>(baseLon),
      'basePosSource': serializer.toJson<String?>(basePosSource),
      'baseAccuracyM': serializer.toJson<double?>(baseAccuracyM),
      'installId': serializer.toJson<String>(installId),
      'appVersion': serializer.toJson<String?>(appVersion),
      'imported': serializer.toJson<bool>(imported),
      'importedAt': serializer.toJson<DateTime?>(importedAt),
    };
  }

  BaseLog copyWith(
          {int? id,
          String? uuid,
          DateTime? startedAt,
          Value<DateTime?> endedAt = const Value.absent(),
          Value<String?> stopReason = const Value.absent(),
          Value<int?> nodeNum = const Value.absent(),
          Value<String?> nodeName = const Value.absent(),
          Value<String?> protocol = const Value.absent(),
          Value<String?> loraPreset = const Value.absent(),
          Value<String?> region = const Value.absent(),
          Value<double?> frequencyMhz = const Value.absent(),
          Value<int?> txPowerDbm = const Value.absent(),
          Value<String?> deviceRole = const Value.absent(),
          Value<int?> hopLimit = const Value.absent(),
          Value<String?> firmware = const Value.absent(),
          Value<String?> hwModel = const Value.absent(),
          Value<double?> baseLat = const Value.absent(),
          Value<double?> baseLon = const Value.absent(),
          Value<String?> basePosSource = const Value.absent(),
          Value<double?> baseAccuracyM = const Value.absent(),
          String? installId,
          Value<String?> appVersion = const Value.absent(),
          bool? imported,
          Value<DateTime?> importedAt = const Value.absent()}) =>
      BaseLog(
        id: id ?? this.id,
        uuid: uuid ?? this.uuid,
        startedAt: startedAt ?? this.startedAt,
        endedAt: endedAt.present ? endedAt.value : this.endedAt,
        stopReason: stopReason.present ? stopReason.value : this.stopReason,
        nodeNum: nodeNum.present ? nodeNum.value : this.nodeNum,
        nodeName: nodeName.present ? nodeName.value : this.nodeName,
        protocol: protocol.present ? protocol.value : this.protocol,
        loraPreset: loraPreset.present ? loraPreset.value : this.loraPreset,
        region: region.present ? region.value : this.region,
        frequencyMhz:
            frequencyMhz.present ? frequencyMhz.value : this.frequencyMhz,
        txPowerDbm: txPowerDbm.present ? txPowerDbm.value : this.txPowerDbm,
        deviceRole: deviceRole.present ? deviceRole.value : this.deviceRole,
        hopLimit: hopLimit.present ? hopLimit.value : this.hopLimit,
        firmware: firmware.present ? firmware.value : this.firmware,
        hwModel: hwModel.present ? hwModel.value : this.hwModel,
        baseLat: baseLat.present ? baseLat.value : this.baseLat,
        baseLon: baseLon.present ? baseLon.value : this.baseLon,
        basePosSource:
            basePosSource.present ? basePosSource.value : this.basePosSource,
        baseAccuracyM:
            baseAccuracyM.present ? baseAccuracyM.value : this.baseAccuracyM,
        installId: installId ?? this.installId,
        appVersion: appVersion.present ? appVersion.value : this.appVersion,
        imported: imported ?? this.imported,
        importedAt: importedAt.present ? importedAt.value : this.importedAt,
      );
  BaseLog copyWithCompanion(BaseLogsCompanion data) {
    return BaseLog(
      id: data.id.present ? data.id.value : this.id,
      uuid: data.uuid.present ? data.uuid.value : this.uuid,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      stopReason:
          data.stopReason.present ? data.stopReason.value : this.stopReason,
      nodeNum: data.nodeNum.present ? data.nodeNum.value : this.nodeNum,
      nodeName: data.nodeName.present ? data.nodeName.value : this.nodeName,
      protocol: data.protocol.present ? data.protocol.value : this.protocol,
      loraPreset:
          data.loraPreset.present ? data.loraPreset.value : this.loraPreset,
      region: data.region.present ? data.region.value : this.region,
      frequencyMhz: data.frequencyMhz.present
          ? data.frequencyMhz.value
          : this.frequencyMhz,
      txPowerDbm:
          data.txPowerDbm.present ? data.txPowerDbm.value : this.txPowerDbm,
      deviceRole:
          data.deviceRole.present ? data.deviceRole.value : this.deviceRole,
      hopLimit: data.hopLimit.present ? data.hopLimit.value : this.hopLimit,
      firmware: data.firmware.present ? data.firmware.value : this.firmware,
      hwModel: data.hwModel.present ? data.hwModel.value : this.hwModel,
      baseLat: data.baseLat.present ? data.baseLat.value : this.baseLat,
      baseLon: data.baseLon.present ? data.baseLon.value : this.baseLon,
      basePosSource: data.basePosSource.present
          ? data.basePosSource.value
          : this.basePosSource,
      baseAccuracyM: data.baseAccuracyM.present
          ? data.baseAccuracyM.value
          : this.baseAccuracyM,
      installId: data.installId.present ? data.installId.value : this.installId,
      appVersion:
          data.appVersion.present ? data.appVersion.value : this.appVersion,
      imported: data.imported.present ? data.imported.value : this.imported,
      importedAt:
          data.importedAt.present ? data.importedAt.value : this.importedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BaseLog(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('stopReason: $stopReason, ')
          ..write('nodeNum: $nodeNum, ')
          ..write('nodeName: $nodeName, ')
          ..write('protocol: $protocol, ')
          ..write('loraPreset: $loraPreset, ')
          ..write('region: $region, ')
          ..write('frequencyMhz: $frequencyMhz, ')
          ..write('txPowerDbm: $txPowerDbm, ')
          ..write('deviceRole: $deviceRole, ')
          ..write('hopLimit: $hopLimit, ')
          ..write('firmware: $firmware, ')
          ..write('hwModel: $hwModel, ')
          ..write('baseLat: $baseLat, ')
          ..write('baseLon: $baseLon, ')
          ..write('basePosSource: $basePosSource, ')
          ..write('baseAccuracyM: $baseAccuracyM, ')
          ..write('installId: $installId, ')
          ..write('appVersion: $appVersion, ')
          ..write('imported: $imported, ')
          ..write('importedAt: $importedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        uuid,
        startedAt,
        endedAt,
        stopReason,
        nodeNum,
        nodeName,
        protocol,
        loraPreset,
        region,
        frequencyMhz,
        txPowerDbm,
        deviceRole,
        hopLimit,
        firmware,
        hwModel,
        baseLat,
        baseLon,
        basePosSource,
        baseAccuracyM,
        installId,
        appVersion,
        imported,
        importedAt
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BaseLog &&
          other.id == this.id &&
          other.uuid == this.uuid &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.stopReason == this.stopReason &&
          other.nodeNum == this.nodeNum &&
          other.nodeName == this.nodeName &&
          other.protocol == this.protocol &&
          other.loraPreset == this.loraPreset &&
          other.region == this.region &&
          other.frequencyMhz == this.frequencyMhz &&
          other.txPowerDbm == this.txPowerDbm &&
          other.deviceRole == this.deviceRole &&
          other.hopLimit == this.hopLimit &&
          other.firmware == this.firmware &&
          other.hwModel == this.hwModel &&
          other.baseLat == this.baseLat &&
          other.baseLon == this.baseLon &&
          other.basePosSource == this.basePosSource &&
          other.baseAccuracyM == this.baseAccuracyM &&
          other.installId == this.installId &&
          other.appVersion == this.appVersion &&
          other.imported == this.imported &&
          other.importedAt == this.importedAt);
}

class BaseLogsCompanion extends UpdateCompanion<BaseLog> {
  final Value<int> id;
  final Value<String> uuid;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<String?> stopReason;
  final Value<int?> nodeNum;
  final Value<String?> nodeName;
  final Value<String?> protocol;
  final Value<String?> loraPreset;
  final Value<String?> region;
  final Value<double?> frequencyMhz;
  final Value<int?> txPowerDbm;
  final Value<String?> deviceRole;
  final Value<int?> hopLimit;
  final Value<String?> firmware;
  final Value<String?> hwModel;
  final Value<double?> baseLat;
  final Value<double?> baseLon;
  final Value<String?> basePosSource;
  final Value<double?> baseAccuracyM;
  final Value<String> installId;
  final Value<String?> appVersion;
  final Value<bool> imported;
  final Value<DateTime?> importedAt;
  const BaseLogsCompanion({
    this.id = const Value.absent(),
    this.uuid = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.stopReason = const Value.absent(),
    this.nodeNum = const Value.absent(),
    this.nodeName = const Value.absent(),
    this.protocol = const Value.absent(),
    this.loraPreset = const Value.absent(),
    this.region = const Value.absent(),
    this.frequencyMhz = const Value.absent(),
    this.txPowerDbm = const Value.absent(),
    this.deviceRole = const Value.absent(),
    this.hopLimit = const Value.absent(),
    this.firmware = const Value.absent(),
    this.hwModel = const Value.absent(),
    this.baseLat = const Value.absent(),
    this.baseLon = const Value.absent(),
    this.basePosSource = const Value.absent(),
    this.baseAccuracyM = const Value.absent(),
    this.installId = const Value.absent(),
    this.appVersion = const Value.absent(),
    this.imported = const Value.absent(),
    this.importedAt = const Value.absent(),
  });
  BaseLogsCompanion.insert({
    this.id = const Value.absent(),
    required String uuid,
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    this.stopReason = const Value.absent(),
    this.nodeNum = const Value.absent(),
    this.nodeName = const Value.absent(),
    this.protocol = const Value.absent(),
    this.loraPreset = const Value.absent(),
    this.region = const Value.absent(),
    this.frequencyMhz = const Value.absent(),
    this.txPowerDbm = const Value.absent(),
    this.deviceRole = const Value.absent(),
    this.hopLimit = const Value.absent(),
    this.firmware = const Value.absent(),
    this.hwModel = const Value.absent(),
    this.baseLat = const Value.absent(),
    this.baseLon = const Value.absent(),
    this.basePosSource = const Value.absent(),
    this.baseAccuracyM = const Value.absent(),
    required String installId,
    this.appVersion = const Value.absent(),
    this.imported = const Value.absent(),
    this.importedAt = const Value.absent(),
  })  : uuid = Value(uuid),
        startedAt = Value(startedAt),
        installId = Value(installId);
  static Insertable<BaseLog> custom({
    Expression<int>? id,
    Expression<String>? uuid,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<String>? stopReason,
    Expression<int>? nodeNum,
    Expression<String>? nodeName,
    Expression<String>? protocol,
    Expression<String>? loraPreset,
    Expression<String>? region,
    Expression<double>? frequencyMhz,
    Expression<int>? txPowerDbm,
    Expression<String>? deviceRole,
    Expression<int>? hopLimit,
    Expression<String>? firmware,
    Expression<String>? hwModel,
    Expression<double>? baseLat,
    Expression<double>? baseLon,
    Expression<String>? basePosSource,
    Expression<double>? baseAccuracyM,
    Expression<String>? installId,
    Expression<String>? appVersion,
    Expression<bool>? imported,
    Expression<DateTime>? importedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (uuid != null) 'uuid': uuid,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (stopReason != null) 'stop_reason': stopReason,
      if (nodeNum != null) 'node_num': nodeNum,
      if (nodeName != null) 'node_name': nodeName,
      if (protocol != null) 'protocol': protocol,
      if (loraPreset != null) 'lora_preset': loraPreset,
      if (region != null) 'region': region,
      if (frequencyMhz != null) 'frequency_mhz': frequencyMhz,
      if (txPowerDbm != null) 'tx_power_dbm': txPowerDbm,
      if (deviceRole != null) 'device_role': deviceRole,
      if (hopLimit != null) 'hop_limit': hopLimit,
      if (firmware != null) 'firmware': firmware,
      if (hwModel != null) 'hw_model': hwModel,
      if (baseLat != null) 'base_lat': baseLat,
      if (baseLon != null) 'base_lon': baseLon,
      if (basePosSource != null) 'base_pos_source': basePosSource,
      if (baseAccuracyM != null) 'base_accuracy_m': baseAccuracyM,
      if (installId != null) 'install_id': installId,
      if (appVersion != null) 'app_version': appVersion,
      if (imported != null) 'imported': imported,
      if (importedAt != null) 'imported_at': importedAt,
    });
  }

  BaseLogsCompanion copyWith(
      {Value<int>? id,
      Value<String>? uuid,
      Value<DateTime>? startedAt,
      Value<DateTime?>? endedAt,
      Value<String?>? stopReason,
      Value<int?>? nodeNum,
      Value<String?>? nodeName,
      Value<String?>? protocol,
      Value<String?>? loraPreset,
      Value<String?>? region,
      Value<double?>? frequencyMhz,
      Value<int?>? txPowerDbm,
      Value<String?>? deviceRole,
      Value<int?>? hopLimit,
      Value<String?>? firmware,
      Value<String?>? hwModel,
      Value<double?>? baseLat,
      Value<double?>? baseLon,
      Value<String?>? basePosSource,
      Value<double?>? baseAccuracyM,
      Value<String>? installId,
      Value<String?>? appVersion,
      Value<bool>? imported,
      Value<DateTime?>? importedAt}) {
    return BaseLogsCompanion(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      stopReason: stopReason ?? this.stopReason,
      nodeNum: nodeNum ?? this.nodeNum,
      nodeName: nodeName ?? this.nodeName,
      protocol: protocol ?? this.protocol,
      loraPreset: loraPreset ?? this.loraPreset,
      region: region ?? this.region,
      frequencyMhz: frequencyMhz ?? this.frequencyMhz,
      txPowerDbm: txPowerDbm ?? this.txPowerDbm,
      deviceRole: deviceRole ?? this.deviceRole,
      hopLimit: hopLimit ?? this.hopLimit,
      firmware: firmware ?? this.firmware,
      hwModel: hwModel ?? this.hwModel,
      baseLat: baseLat ?? this.baseLat,
      baseLon: baseLon ?? this.baseLon,
      basePosSource: basePosSource ?? this.basePosSource,
      baseAccuracyM: baseAccuracyM ?? this.baseAccuracyM,
      installId: installId ?? this.installId,
      appVersion: appVersion ?? this.appVersion,
      imported: imported ?? this.imported,
      importedAt: importedAt ?? this.importedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (uuid.present) {
      map['uuid'] = Variable<String>(uuid.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (stopReason.present) {
      map['stop_reason'] = Variable<String>(stopReason.value);
    }
    if (nodeNum.present) {
      map['node_num'] = Variable<int>(nodeNum.value);
    }
    if (nodeName.present) {
      map['node_name'] = Variable<String>(nodeName.value);
    }
    if (protocol.present) {
      map['protocol'] = Variable<String>(protocol.value);
    }
    if (loraPreset.present) {
      map['lora_preset'] = Variable<String>(loraPreset.value);
    }
    if (region.present) {
      map['region'] = Variable<String>(region.value);
    }
    if (frequencyMhz.present) {
      map['frequency_mhz'] = Variable<double>(frequencyMhz.value);
    }
    if (txPowerDbm.present) {
      map['tx_power_dbm'] = Variable<int>(txPowerDbm.value);
    }
    if (deviceRole.present) {
      map['device_role'] = Variable<String>(deviceRole.value);
    }
    if (hopLimit.present) {
      map['hop_limit'] = Variable<int>(hopLimit.value);
    }
    if (firmware.present) {
      map['firmware'] = Variable<String>(firmware.value);
    }
    if (hwModel.present) {
      map['hw_model'] = Variable<String>(hwModel.value);
    }
    if (baseLat.present) {
      map['base_lat'] = Variable<double>(baseLat.value);
    }
    if (baseLon.present) {
      map['base_lon'] = Variable<double>(baseLon.value);
    }
    if (basePosSource.present) {
      map['base_pos_source'] = Variable<String>(basePosSource.value);
    }
    if (baseAccuracyM.present) {
      map['base_accuracy_m'] = Variable<double>(baseAccuracyM.value);
    }
    if (installId.present) {
      map['install_id'] = Variable<String>(installId.value);
    }
    if (appVersion.present) {
      map['app_version'] = Variable<String>(appVersion.value);
    }
    if (imported.present) {
      map['imported'] = Variable<bool>(imported.value);
    }
    if (importedAt.present) {
      map['imported_at'] = Variable<DateTime>(importedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BaseLogsCompanion(')
          ..write('id: $id, ')
          ..write('uuid: $uuid, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('stopReason: $stopReason, ')
          ..write('nodeNum: $nodeNum, ')
          ..write('nodeName: $nodeName, ')
          ..write('protocol: $protocol, ')
          ..write('loraPreset: $loraPreset, ')
          ..write('region: $region, ')
          ..write('frequencyMhz: $frequencyMhz, ')
          ..write('txPowerDbm: $txPowerDbm, ')
          ..write('deviceRole: $deviceRole, ')
          ..write('hopLimit: $hopLimit, ')
          ..write('firmware: $firmware, ')
          ..write('hwModel: $hwModel, ')
          ..write('baseLat: $baseLat, ')
          ..write('baseLon: $baseLon, ')
          ..write('basePosSource: $basePosSource, ')
          ..write('baseAccuracyM: $baseAccuracyM, ')
          ..write('installId: $installId, ')
          ..write('appVersion: $appVersion, ')
          ..write('imported: $imported, ')
          ..write('importedAt: $importedAt')
          ..write(')'))
        .toString();
  }
}

class $BaseLogPacketsTable extends BaseLogPackets
    with TableInfo<$BaseLogPacketsTable, BaseLogPacket> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BaseLogPacketsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _logIdMeta = const VerificationMeta('logId');
  @override
  late final GeneratedColumn<int> logId = GeneratedColumn<int>(
      'log_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES base_logs (id)'));
  static const VerificationMeta _timestampMeta =
      const VerificationMeta('timestamp');
  @override
  late final GeneratedColumn<DateTime> timestamp = GeneratedColumn<DateTime>(
      'timestamp', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _fromNodeNumMeta =
      const VerificationMeta('fromNodeNum');
  @override
  late final GeneratedColumn<int> fromNodeNum = GeneratedColumn<int>(
      'from_node_num', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _toNodeNumMeta =
      const VerificationMeta('toNodeNum');
  @override
  late final GeneratedColumn<int> toNodeNum = GeneratedColumn<int>(
      'to_node_num', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _packetTypeMeta =
      const VerificationMeta('packetType');
  @override
  late final GeneratedColumn<String> packetType = GeneratedColumn<String>(
      'packet_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _channelIndexMeta =
      const VerificationMeta('channelIndex');
  @override
  late final GeneratedColumn<int> channelIndex = GeneratedColumn<int>(
      'channel_index', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _hopCountMeta =
      const VerificationMeta('hopCount');
  @override
  late final GeneratedColumn<int> hopCount = GeneratedColumn<int>(
      'hop_count', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _hopStartMeta =
      const VerificationMeta('hopStart');
  @override
  late final GeneratedColumn<int> hopStart = GeneratedColumn<int>(
      'hop_start', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _hopLimitMeta =
      const VerificationMeta('hopLimit');
  @override
  late final GeneratedColumn<int> hopLimit = GeneratedColumn<int>(
      'hop_limit', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _relayNodeMeta =
      const VerificationMeta('relayNode');
  @override
  late final GeneratedColumn<int> relayNode = GeneratedColumn<int>(
      'relay_node', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _rxSnrMeta = const VerificationMeta('rxSnr');
  @override
  late final GeneratedColumn<double> rxSnr = GeneratedColumn<double>(
      'rx_snr', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _rxRssiMeta = const VerificationMeta('rxRssi');
  @override
  late final GeneratedColumn<int> rxRssi = GeneratedColumn<int>(
      'rx_rssi', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _payloadBytesMeta =
      const VerificationMeta('payloadBytes');
  @override
  late final GeneratedColumn<int> payloadBytes = GeneratedColumn<int>(
      'payload_bytes', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _meshPacketIdMeta =
      const VerificationMeta('meshPacketId');
  @override
  late final GeneratedColumn<int> meshPacketId = GeneratedColumn<int>(
      'mesh_packet_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _wantAckMeta =
      const VerificationMeta('wantAck');
  @override
  late final GeneratedColumn<bool> wantAck = GeneratedColumn<bool>(
      'want_ack', aliasedName, true,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("want_ack" IN (0, 1))'));
  static const VerificationMeta _viaMqttMeta =
      const VerificationMeta('viaMqtt');
  @override
  late final GeneratedColumn<bool> viaMqtt = GeneratedColumn<bool>(
      'via_mqtt', aliasedName, true,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("via_mqtt" IN (0, 1))'));
  static const VerificationMeta _strangerMeta =
      const VerificationMeta('stranger');
  @override
  late final GeneratedColumn<bool> stranger = GeneratedColumn<bool>(
      'stranger', aliasedName, true,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("stranger" IN (0, 1))'));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        logId,
        timestamp,
        fromNodeNum,
        toNodeNum,
        packetType,
        channelIndex,
        hopCount,
        hopStart,
        hopLimit,
        relayNode,
        rxSnr,
        rxRssi,
        payloadBytes,
        meshPacketId,
        wantAck,
        viaMqtt,
        stranger
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'base_log_packets';
  @override
  VerificationContext validateIntegrity(Insertable<BaseLogPacket> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('log_id')) {
      context.handle(
          _logIdMeta, logId.isAcceptableOrUnknown(data['log_id']!, _logIdMeta));
    } else if (isInserting) {
      context.missing(_logIdMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(_timestampMeta,
          timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta));
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('from_node_num')) {
      context.handle(
          _fromNodeNumMeta,
          fromNodeNum.isAcceptableOrUnknown(
              data['from_node_num']!, _fromNodeNumMeta));
    } else if (isInserting) {
      context.missing(_fromNodeNumMeta);
    }
    if (data.containsKey('to_node_num')) {
      context.handle(
          _toNodeNumMeta,
          toNodeNum.isAcceptableOrUnknown(
              data['to_node_num']!, _toNodeNumMeta));
    }
    if (data.containsKey('packet_type')) {
      context.handle(
          _packetTypeMeta,
          packetType.isAcceptableOrUnknown(
              data['packet_type']!, _packetTypeMeta));
    } else if (isInserting) {
      context.missing(_packetTypeMeta);
    }
    if (data.containsKey('channel_index')) {
      context.handle(
          _channelIndexMeta,
          channelIndex.isAcceptableOrUnknown(
              data['channel_index']!, _channelIndexMeta));
    }
    if (data.containsKey('hop_count')) {
      context.handle(_hopCountMeta,
          hopCount.isAcceptableOrUnknown(data['hop_count']!, _hopCountMeta));
    }
    if (data.containsKey('hop_start')) {
      context.handle(_hopStartMeta,
          hopStart.isAcceptableOrUnknown(data['hop_start']!, _hopStartMeta));
    }
    if (data.containsKey('hop_limit')) {
      context.handle(_hopLimitMeta,
          hopLimit.isAcceptableOrUnknown(data['hop_limit']!, _hopLimitMeta));
    }
    if (data.containsKey('relay_node')) {
      context.handle(_relayNodeMeta,
          relayNode.isAcceptableOrUnknown(data['relay_node']!, _relayNodeMeta));
    }
    if (data.containsKey('rx_snr')) {
      context.handle(
          _rxSnrMeta, rxSnr.isAcceptableOrUnknown(data['rx_snr']!, _rxSnrMeta));
    }
    if (data.containsKey('rx_rssi')) {
      context.handle(_rxRssiMeta,
          rxRssi.isAcceptableOrUnknown(data['rx_rssi']!, _rxRssiMeta));
    }
    if (data.containsKey('payload_bytes')) {
      context.handle(
          _payloadBytesMeta,
          payloadBytes.isAcceptableOrUnknown(
              data['payload_bytes']!, _payloadBytesMeta));
    }
    if (data.containsKey('mesh_packet_id')) {
      context.handle(
          _meshPacketIdMeta,
          meshPacketId.isAcceptableOrUnknown(
              data['mesh_packet_id']!, _meshPacketIdMeta));
    }
    if (data.containsKey('want_ack')) {
      context.handle(_wantAckMeta,
          wantAck.isAcceptableOrUnknown(data['want_ack']!, _wantAckMeta));
    }
    if (data.containsKey('via_mqtt')) {
      context.handle(_viaMqttMeta,
          viaMqtt.isAcceptableOrUnknown(data['via_mqtt']!, _viaMqttMeta));
    }
    if (data.containsKey('stranger')) {
      context.handle(_strangerMeta,
          stranger.isAcceptableOrUnknown(data['stranger']!, _strangerMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BaseLogPacket map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BaseLogPacket(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      logId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}log_id'])!,
      timestamp: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}timestamp'])!,
      fromNodeNum: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}from_node_num'])!,
      toNodeNum: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}to_node_num']),
      packetType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}packet_type'])!,
      channelIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}channel_index']),
      hopCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hop_count']),
      hopStart: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hop_start']),
      hopLimit: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hop_limit']),
      relayNode: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}relay_node']),
      rxSnr: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}rx_snr']),
      rxRssi: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}rx_rssi']),
      payloadBytes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}payload_bytes']),
      meshPacketId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}mesh_packet_id']),
      wantAck: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}want_ack']),
      viaMqtt: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}via_mqtt']),
      stranger: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}stranger']),
    );
  }

  @override
  $BaseLogPacketsTable createAlias(String alias) {
    return $BaseLogPacketsTable(attachedDatabase, alias);
  }
}

class BaseLogPacket extends DataClass implements Insertable<BaseLogPacket> {
  final int id;
  final int logId;
  final DateTime timestamp;
  final int fromNodeNum;
  final int? toNodeNum;

  /// `PacketType` string, or `encrypted` when the node couldn't read it.
  final String packetType;
  final int? channelIndex;

  /// `hop_start − hop_limit`; null when unknown.
  final int? hopCount;
  final int? hopStart;
  final int? hopLimit;

  /// Last relay's byte, only when relayed.
  final int? relayNode;
  final double? rxSnr;
  final int? rxRssi;
  final int? payloadBytes;
  final int? meshPacketId;
  final bool? wantAck;
  final bool? viaMqtt;

  /// The sender isn't one of the test mesh's nodes, as far as the logging
  /// device knew.
  final bool? stranger;
  const BaseLogPacket(
      {required this.id,
      required this.logId,
      required this.timestamp,
      required this.fromNodeNum,
      this.toNodeNum,
      required this.packetType,
      this.channelIndex,
      this.hopCount,
      this.hopStart,
      this.hopLimit,
      this.relayNode,
      this.rxSnr,
      this.rxRssi,
      this.payloadBytes,
      this.meshPacketId,
      this.wantAck,
      this.viaMqtt,
      this.stranger});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['log_id'] = Variable<int>(logId);
    map['timestamp'] = Variable<DateTime>(timestamp);
    map['from_node_num'] = Variable<int>(fromNodeNum);
    if (!nullToAbsent || toNodeNum != null) {
      map['to_node_num'] = Variable<int>(toNodeNum);
    }
    map['packet_type'] = Variable<String>(packetType);
    if (!nullToAbsent || channelIndex != null) {
      map['channel_index'] = Variable<int>(channelIndex);
    }
    if (!nullToAbsent || hopCount != null) {
      map['hop_count'] = Variable<int>(hopCount);
    }
    if (!nullToAbsent || hopStart != null) {
      map['hop_start'] = Variable<int>(hopStart);
    }
    if (!nullToAbsent || hopLimit != null) {
      map['hop_limit'] = Variable<int>(hopLimit);
    }
    if (!nullToAbsent || relayNode != null) {
      map['relay_node'] = Variable<int>(relayNode);
    }
    if (!nullToAbsent || rxSnr != null) {
      map['rx_snr'] = Variable<double>(rxSnr);
    }
    if (!nullToAbsent || rxRssi != null) {
      map['rx_rssi'] = Variable<int>(rxRssi);
    }
    if (!nullToAbsent || payloadBytes != null) {
      map['payload_bytes'] = Variable<int>(payloadBytes);
    }
    if (!nullToAbsent || meshPacketId != null) {
      map['mesh_packet_id'] = Variable<int>(meshPacketId);
    }
    if (!nullToAbsent || wantAck != null) {
      map['want_ack'] = Variable<bool>(wantAck);
    }
    if (!nullToAbsent || viaMqtt != null) {
      map['via_mqtt'] = Variable<bool>(viaMqtt);
    }
    if (!nullToAbsent || stranger != null) {
      map['stranger'] = Variable<bool>(stranger);
    }
    return map;
  }

  BaseLogPacketsCompanion toCompanion(bool nullToAbsent) {
    return BaseLogPacketsCompanion(
      id: Value(id),
      logId: Value(logId),
      timestamp: Value(timestamp),
      fromNodeNum: Value(fromNodeNum),
      toNodeNum: toNodeNum == null && nullToAbsent
          ? const Value.absent()
          : Value(toNodeNum),
      packetType: Value(packetType),
      channelIndex: channelIndex == null && nullToAbsent
          ? const Value.absent()
          : Value(channelIndex),
      hopCount: hopCount == null && nullToAbsent
          ? const Value.absent()
          : Value(hopCount),
      hopStart: hopStart == null && nullToAbsent
          ? const Value.absent()
          : Value(hopStart),
      hopLimit: hopLimit == null && nullToAbsent
          ? const Value.absent()
          : Value(hopLimit),
      relayNode: relayNode == null && nullToAbsent
          ? const Value.absent()
          : Value(relayNode),
      rxSnr:
          rxSnr == null && nullToAbsent ? const Value.absent() : Value(rxSnr),
      rxRssi:
          rxRssi == null && nullToAbsent ? const Value.absent() : Value(rxRssi),
      payloadBytes: payloadBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(payloadBytes),
      meshPacketId: meshPacketId == null && nullToAbsent
          ? const Value.absent()
          : Value(meshPacketId),
      wantAck: wantAck == null && nullToAbsent
          ? const Value.absent()
          : Value(wantAck),
      viaMqtt: viaMqtt == null && nullToAbsent
          ? const Value.absent()
          : Value(viaMqtt),
      stranger: stranger == null && nullToAbsent
          ? const Value.absent()
          : Value(stranger),
    );
  }

  factory BaseLogPacket.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BaseLogPacket(
      id: serializer.fromJson<int>(json['id']),
      logId: serializer.fromJson<int>(json['logId']),
      timestamp: serializer.fromJson<DateTime>(json['timestamp']),
      fromNodeNum: serializer.fromJson<int>(json['fromNodeNum']),
      toNodeNum: serializer.fromJson<int?>(json['toNodeNum']),
      packetType: serializer.fromJson<String>(json['packetType']),
      channelIndex: serializer.fromJson<int?>(json['channelIndex']),
      hopCount: serializer.fromJson<int?>(json['hopCount']),
      hopStart: serializer.fromJson<int?>(json['hopStart']),
      hopLimit: serializer.fromJson<int?>(json['hopLimit']),
      relayNode: serializer.fromJson<int?>(json['relayNode']),
      rxSnr: serializer.fromJson<double?>(json['rxSnr']),
      rxRssi: serializer.fromJson<int?>(json['rxRssi']),
      payloadBytes: serializer.fromJson<int?>(json['payloadBytes']),
      meshPacketId: serializer.fromJson<int?>(json['meshPacketId']),
      wantAck: serializer.fromJson<bool?>(json['wantAck']),
      viaMqtt: serializer.fromJson<bool?>(json['viaMqtt']),
      stranger: serializer.fromJson<bool?>(json['stranger']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'logId': serializer.toJson<int>(logId),
      'timestamp': serializer.toJson<DateTime>(timestamp),
      'fromNodeNum': serializer.toJson<int>(fromNodeNum),
      'toNodeNum': serializer.toJson<int?>(toNodeNum),
      'packetType': serializer.toJson<String>(packetType),
      'channelIndex': serializer.toJson<int?>(channelIndex),
      'hopCount': serializer.toJson<int?>(hopCount),
      'hopStart': serializer.toJson<int?>(hopStart),
      'hopLimit': serializer.toJson<int?>(hopLimit),
      'relayNode': serializer.toJson<int?>(relayNode),
      'rxSnr': serializer.toJson<double?>(rxSnr),
      'rxRssi': serializer.toJson<int?>(rxRssi),
      'payloadBytes': serializer.toJson<int?>(payloadBytes),
      'meshPacketId': serializer.toJson<int?>(meshPacketId),
      'wantAck': serializer.toJson<bool?>(wantAck),
      'viaMqtt': serializer.toJson<bool?>(viaMqtt),
      'stranger': serializer.toJson<bool?>(stranger),
    };
  }

  BaseLogPacket copyWith(
          {int? id,
          int? logId,
          DateTime? timestamp,
          int? fromNodeNum,
          Value<int?> toNodeNum = const Value.absent(),
          String? packetType,
          Value<int?> channelIndex = const Value.absent(),
          Value<int?> hopCount = const Value.absent(),
          Value<int?> hopStart = const Value.absent(),
          Value<int?> hopLimit = const Value.absent(),
          Value<int?> relayNode = const Value.absent(),
          Value<double?> rxSnr = const Value.absent(),
          Value<int?> rxRssi = const Value.absent(),
          Value<int?> payloadBytes = const Value.absent(),
          Value<int?> meshPacketId = const Value.absent(),
          Value<bool?> wantAck = const Value.absent(),
          Value<bool?> viaMqtt = const Value.absent(),
          Value<bool?> stranger = const Value.absent()}) =>
      BaseLogPacket(
        id: id ?? this.id,
        logId: logId ?? this.logId,
        timestamp: timestamp ?? this.timestamp,
        fromNodeNum: fromNodeNum ?? this.fromNodeNum,
        toNodeNum: toNodeNum.present ? toNodeNum.value : this.toNodeNum,
        packetType: packetType ?? this.packetType,
        channelIndex:
            channelIndex.present ? channelIndex.value : this.channelIndex,
        hopCount: hopCount.present ? hopCount.value : this.hopCount,
        hopStart: hopStart.present ? hopStart.value : this.hopStart,
        hopLimit: hopLimit.present ? hopLimit.value : this.hopLimit,
        relayNode: relayNode.present ? relayNode.value : this.relayNode,
        rxSnr: rxSnr.present ? rxSnr.value : this.rxSnr,
        rxRssi: rxRssi.present ? rxRssi.value : this.rxRssi,
        payloadBytes:
            payloadBytes.present ? payloadBytes.value : this.payloadBytes,
        meshPacketId:
            meshPacketId.present ? meshPacketId.value : this.meshPacketId,
        wantAck: wantAck.present ? wantAck.value : this.wantAck,
        viaMqtt: viaMqtt.present ? viaMqtt.value : this.viaMqtt,
        stranger: stranger.present ? stranger.value : this.stranger,
      );
  BaseLogPacket copyWithCompanion(BaseLogPacketsCompanion data) {
    return BaseLogPacket(
      id: data.id.present ? data.id.value : this.id,
      logId: data.logId.present ? data.logId.value : this.logId,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      fromNodeNum:
          data.fromNodeNum.present ? data.fromNodeNum.value : this.fromNodeNum,
      toNodeNum: data.toNodeNum.present ? data.toNodeNum.value : this.toNodeNum,
      packetType:
          data.packetType.present ? data.packetType.value : this.packetType,
      channelIndex: data.channelIndex.present
          ? data.channelIndex.value
          : this.channelIndex,
      hopCount: data.hopCount.present ? data.hopCount.value : this.hopCount,
      hopStart: data.hopStart.present ? data.hopStart.value : this.hopStart,
      hopLimit: data.hopLimit.present ? data.hopLimit.value : this.hopLimit,
      relayNode: data.relayNode.present ? data.relayNode.value : this.relayNode,
      rxSnr: data.rxSnr.present ? data.rxSnr.value : this.rxSnr,
      rxRssi: data.rxRssi.present ? data.rxRssi.value : this.rxRssi,
      payloadBytes: data.payloadBytes.present
          ? data.payloadBytes.value
          : this.payloadBytes,
      meshPacketId: data.meshPacketId.present
          ? data.meshPacketId.value
          : this.meshPacketId,
      wantAck: data.wantAck.present ? data.wantAck.value : this.wantAck,
      viaMqtt: data.viaMqtt.present ? data.viaMqtt.value : this.viaMqtt,
      stranger: data.stranger.present ? data.stranger.value : this.stranger,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BaseLogPacket(')
          ..write('id: $id, ')
          ..write('logId: $logId, ')
          ..write('timestamp: $timestamp, ')
          ..write('fromNodeNum: $fromNodeNum, ')
          ..write('toNodeNum: $toNodeNum, ')
          ..write('packetType: $packetType, ')
          ..write('channelIndex: $channelIndex, ')
          ..write('hopCount: $hopCount, ')
          ..write('hopStart: $hopStart, ')
          ..write('hopLimit: $hopLimit, ')
          ..write('relayNode: $relayNode, ')
          ..write('rxSnr: $rxSnr, ')
          ..write('rxRssi: $rxRssi, ')
          ..write('payloadBytes: $payloadBytes, ')
          ..write('meshPacketId: $meshPacketId, ')
          ..write('wantAck: $wantAck, ')
          ..write('viaMqtt: $viaMqtt, ')
          ..write('stranger: $stranger')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      logId,
      timestamp,
      fromNodeNum,
      toNodeNum,
      packetType,
      channelIndex,
      hopCount,
      hopStart,
      hopLimit,
      relayNode,
      rxSnr,
      rxRssi,
      payloadBytes,
      meshPacketId,
      wantAck,
      viaMqtt,
      stranger);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BaseLogPacket &&
          other.id == this.id &&
          other.logId == this.logId &&
          other.timestamp == this.timestamp &&
          other.fromNodeNum == this.fromNodeNum &&
          other.toNodeNum == this.toNodeNum &&
          other.packetType == this.packetType &&
          other.channelIndex == this.channelIndex &&
          other.hopCount == this.hopCount &&
          other.hopStart == this.hopStart &&
          other.hopLimit == this.hopLimit &&
          other.relayNode == this.relayNode &&
          other.rxSnr == this.rxSnr &&
          other.rxRssi == this.rxRssi &&
          other.payloadBytes == this.payloadBytes &&
          other.meshPacketId == this.meshPacketId &&
          other.wantAck == this.wantAck &&
          other.viaMqtt == this.viaMqtt &&
          other.stranger == this.stranger);
}

class BaseLogPacketsCompanion extends UpdateCompanion<BaseLogPacket> {
  final Value<int> id;
  final Value<int> logId;
  final Value<DateTime> timestamp;
  final Value<int> fromNodeNum;
  final Value<int?> toNodeNum;
  final Value<String> packetType;
  final Value<int?> channelIndex;
  final Value<int?> hopCount;
  final Value<int?> hopStart;
  final Value<int?> hopLimit;
  final Value<int?> relayNode;
  final Value<double?> rxSnr;
  final Value<int?> rxRssi;
  final Value<int?> payloadBytes;
  final Value<int?> meshPacketId;
  final Value<bool?> wantAck;
  final Value<bool?> viaMqtt;
  final Value<bool?> stranger;
  const BaseLogPacketsCompanion({
    this.id = const Value.absent(),
    this.logId = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.fromNodeNum = const Value.absent(),
    this.toNodeNum = const Value.absent(),
    this.packetType = const Value.absent(),
    this.channelIndex = const Value.absent(),
    this.hopCount = const Value.absent(),
    this.hopStart = const Value.absent(),
    this.hopLimit = const Value.absent(),
    this.relayNode = const Value.absent(),
    this.rxSnr = const Value.absent(),
    this.rxRssi = const Value.absent(),
    this.payloadBytes = const Value.absent(),
    this.meshPacketId = const Value.absent(),
    this.wantAck = const Value.absent(),
    this.viaMqtt = const Value.absent(),
    this.stranger = const Value.absent(),
  });
  BaseLogPacketsCompanion.insert({
    this.id = const Value.absent(),
    required int logId,
    required DateTime timestamp,
    required int fromNodeNum,
    this.toNodeNum = const Value.absent(),
    required String packetType,
    this.channelIndex = const Value.absent(),
    this.hopCount = const Value.absent(),
    this.hopStart = const Value.absent(),
    this.hopLimit = const Value.absent(),
    this.relayNode = const Value.absent(),
    this.rxSnr = const Value.absent(),
    this.rxRssi = const Value.absent(),
    this.payloadBytes = const Value.absent(),
    this.meshPacketId = const Value.absent(),
    this.wantAck = const Value.absent(),
    this.viaMqtt = const Value.absent(),
    this.stranger = const Value.absent(),
  })  : logId = Value(logId),
        timestamp = Value(timestamp),
        fromNodeNum = Value(fromNodeNum),
        packetType = Value(packetType);
  static Insertable<BaseLogPacket> custom({
    Expression<int>? id,
    Expression<int>? logId,
    Expression<DateTime>? timestamp,
    Expression<int>? fromNodeNum,
    Expression<int>? toNodeNum,
    Expression<String>? packetType,
    Expression<int>? channelIndex,
    Expression<int>? hopCount,
    Expression<int>? hopStart,
    Expression<int>? hopLimit,
    Expression<int>? relayNode,
    Expression<double>? rxSnr,
    Expression<int>? rxRssi,
    Expression<int>? payloadBytes,
    Expression<int>? meshPacketId,
    Expression<bool>? wantAck,
    Expression<bool>? viaMqtt,
    Expression<bool>? stranger,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (logId != null) 'log_id': logId,
      if (timestamp != null) 'timestamp': timestamp,
      if (fromNodeNum != null) 'from_node_num': fromNodeNum,
      if (toNodeNum != null) 'to_node_num': toNodeNum,
      if (packetType != null) 'packet_type': packetType,
      if (channelIndex != null) 'channel_index': channelIndex,
      if (hopCount != null) 'hop_count': hopCount,
      if (hopStart != null) 'hop_start': hopStart,
      if (hopLimit != null) 'hop_limit': hopLimit,
      if (relayNode != null) 'relay_node': relayNode,
      if (rxSnr != null) 'rx_snr': rxSnr,
      if (rxRssi != null) 'rx_rssi': rxRssi,
      if (payloadBytes != null) 'payload_bytes': payloadBytes,
      if (meshPacketId != null) 'mesh_packet_id': meshPacketId,
      if (wantAck != null) 'want_ack': wantAck,
      if (viaMqtt != null) 'via_mqtt': viaMqtt,
      if (stranger != null) 'stranger': stranger,
    });
  }

  BaseLogPacketsCompanion copyWith(
      {Value<int>? id,
      Value<int>? logId,
      Value<DateTime>? timestamp,
      Value<int>? fromNodeNum,
      Value<int?>? toNodeNum,
      Value<String>? packetType,
      Value<int?>? channelIndex,
      Value<int?>? hopCount,
      Value<int?>? hopStart,
      Value<int?>? hopLimit,
      Value<int?>? relayNode,
      Value<double?>? rxSnr,
      Value<int?>? rxRssi,
      Value<int?>? payloadBytes,
      Value<int?>? meshPacketId,
      Value<bool?>? wantAck,
      Value<bool?>? viaMqtt,
      Value<bool?>? stranger}) {
    return BaseLogPacketsCompanion(
      id: id ?? this.id,
      logId: logId ?? this.logId,
      timestamp: timestamp ?? this.timestamp,
      fromNodeNum: fromNodeNum ?? this.fromNodeNum,
      toNodeNum: toNodeNum ?? this.toNodeNum,
      packetType: packetType ?? this.packetType,
      channelIndex: channelIndex ?? this.channelIndex,
      hopCount: hopCount ?? this.hopCount,
      hopStart: hopStart ?? this.hopStart,
      hopLimit: hopLimit ?? this.hopLimit,
      relayNode: relayNode ?? this.relayNode,
      rxSnr: rxSnr ?? this.rxSnr,
      rxRssi: rxRssi ?? this.rxRssi,
      payloadBytes: payloadBytes ?? this.payloadBytes,
      meshPacketId: meshPacketId ?? this.meshPacketId,
      wantAck: wantAck ?? this.wantAck,
      viaMqtt: viaMqtt ?? this.viaMqtt,
      stranger: stranger ?? this.stranger,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (logId.present) {
      map['log_id'] = Variable<int>(logId.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<DateTime>(timestamp.value);
    }
    if (fromNodeNum.present) {
      map['from_node_num'] = Variable<int>(fromNodeNum.value);
    }
    if (toNodeNum.present) {
      map['to_node_num'] = Variable<int>(toNodeNum.value);
    }
    if (packetType.present) {
      map['packet_type'] = Variable<String>(packetType.value);
    }
    if (channelIndex.present) {
      map['channel_index'] = Variable<int>(channelIndex.value);
    }
    if (hopCount.present) {
      map['hop_count'] = Variable<int>(hopCount.value);
    }
    if (hopStart.present) {
      map['hop_start'] = Variable<int>(hopStart.value);
    }
    if (hopLimit.present) {
      map['hop_limit'] = Variable<int>(hopLimit.value);
    }
    if (relayNode.present) {
      map['relay_node'] = Variable<int>(relayNode.value);
    }
    if (rxSnr.present) {
      map['rx_snr'] = Variable<double>(rxSnr.value);
    }
    if (rxRssi.present) {
      map['rx_rssi'] = Variable<int>(rxRssi.value);
    }
    if (payloadBytes.present) {
      map['payload_bytes'] = Variable<int>(payloadBytes.value);
    }
    if (meshPacketId.present) {
      map['mesh_packet_id'] = Variable<int>(meshPacketId.value);
    }
    if (wantAck.present) {
      map['want_ack'] = Variable<bool>(wantAck.value);
    }
    if (viaMqtt.present) {
      map['via_mqtt'] = Variable<bool>(viaMqtt.value);
    }
    if (stranger.present) {
      map['stranger'] = Variable<bool>(stranger.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BaseLogPacketsCompanion(')
          ..write('id: $id, ')
          ..write('logId: $logId, ')
          ..write('timestamp: $timestamp, ')
          ..write('fromNodeNum: $fromNodeNum, ')
          ..write('toNodeNum: $toNodeNum, ')
          ..write('packetType: $packetType, ')
          ..write('channelIndex: $channelIndex, ')
          ..write('hopCount: $hopCount, ')
          ..write('hopStart: $hopStart, ')
          ..write('hopLimit: $hopLimit, ')
          ..write('relayNode: $relayNode, ')
          ..write('rxSnr: $rxSnr, ')
          ..write('rxRssi: $rxRssi, ')
          ..write('payloadBytes: $payloadBytes, ')
          ..write('meshPacketId: $meshPacketId, ')
          ..write('wantAck: $wantAck, ')
          ..write('viaMqtt: $viaMqtt, ')
          ..write('stranger: $stranger')
          ..write(')'))
        .toString();
  }
}

class $BaseLogProbesTable extends BaseLogProbes
    with TableInfo<$BaseLogProbesTable, BaseLogProbe> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BaseLogProbesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _logIdMeta = const VerificationMeta('logId');
  @override
  late final GeneratedColumn<int> logId = GeneratedColumn<int>(
      'log_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES base_logs (id)'));
  static const VerificationMeta _timestampMeta =
      const VerificationMeta('timestamp');
  @override
  late final GeneratedColumn<DateTime> timestamp = GeneratedColumn<DateTime>(
      'timestamp', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _runIdMeta = const VerificationMeta('runId');
  @override
  late final GeneratedColumn<int> runId = GeneratedColumn<int>(
      'run_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
      'seq', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _fromNodeNumMeta =
      const VerificationMeta('fromNodeNum');
  @override
  late final GeneratedColumn<int> fromNodeNum = GeneratedColumn<int>(
      'from_node_num', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _hopCountMeta =
      const VerificationMeta('hopCount');
  @override
  late final GeneratedColumn<int> hopCount = GeneratedColumn<int>(
      'hop_count', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _relayNodeMeta =
      const VerificationMeta('relayNode');
  @override
  late final GeneratedColumn<int> relayNode = GeneratedColumn<int>(
      'relay_node', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _rxSnrMeta = const VerificationMeta('rxSnr');
  @override
  late final GeneratedColumn<double> rxSnr = GeneratedColumn<double>(
      'rx_snr', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _rxRssiMeta = const VerificationMeta('rxRssi');
  @override
  late final GeneratedColumn<int> rxRssi = GeneratedColumn<int>(
      'rx_rssi', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _fromTxPowerDbmMeta =
      const VerificationMeta('fromTxPowerDbm');
  @override
  late final GeneratedColumn<int> fromTxPowerDbm = GeneratedColumn<int>(
      'from_tx_power_dbm', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _fromRoleMeta =
      const VerificationMeta('fromRole');
  @override
  late final GeneratedColumn<int> fromRole = GeneratedColumn<int>(
      'from_role', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _processingMsMeta =
      const VerificationMeta('processingMs');
  @override
  late final GeneratedColumn<int> processingMs = GeneratedColumn<int>(
      'processing_ms', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _answeredMeta =
      const VerificationMeta('answered');
  @override
  late final GeneratedColumn<bool> answered = GeneratedColumn<bool>(
      'answered', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("answered" IN (0, 1))'));
  static const VerificationMeta _errorMeta = const VerificationMeta('error');
  @override
  late final GeneratedColumn<String> error = GeneratedColumn<String>(
      'error', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _pongPacketIdMeta =
      const VerificationMeta('pongPacketId');
  @override
  late final GeneratedColumn<int> pongPacketId = GeneratedColumn<int>(
      'pong_packet_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        logId,
        timestamp,
        runId,
        seq,
        fromNodeNum,
        hopCount,
        relayNode,
        rxSnr,
        rxRssi,
        fromTxPowerDbm,
        fromRole,
        processingMs,
        answered,
        error,
        pongPacketId
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'base_log_probes';
  @override
  VerificationContext validateIntegrity(Insertable<BaseLogProbe> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('log_id')) {
      context.handle(
          _logIdMeta, logId.isAcceptableOrUnknown(data['log_id']!, _logIdMeta));
    } else if (isInserting) {
      context.missing(_logIdMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(_timestampMeta,
          timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta));
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('run_id')) {
      context.handle(
          _runIdMeta, runId.isAcceptableOrUnknown(data['run_id']!, _runIdMeta));
    } else if (isInserting) {
      context.missing(_runIdMeta);
    }
    if (data.containsKey('seq')) {
      context.handle(
          _seqMeta, seq.isAcceptableOrUnknown(data['seq']!, _seqMeta));
    } else if (isInserting) {
      context.missing(_seqMeta);
    }
    if (data.containsKey('from_node_num')) {
      context.handle(
          _fromNodeNumMeta,
          fromNodeNum.isAcceptableOrUnknown(
              data['from_node_num']!, _fromNodeNumMeta));
    } else if (isInserting) {
      context.missing(_fromNodeNumMeta);
    }
    if (data.containsKey('hop_count')) {
      context.handle(_hopCountMeta,
          hopCount.isAcceptableOrUnknown(data['hop_count']!, _hopCountMeta));
    }
    if (data.containsKey('relay_node')) {
      context.handle(_relayNodeMeta,
          relayNode.isAcceptableOrUnknown(data['relay_node']!, _relayNodeMeta));
    }
    if (data.containsKey('rx_snr')) {
      context.handle(
          _rxSnrMeta, rxSnr.isAcceptableOrUnknown(data['rx_snr']!, _rxSnrMeta));
    }
    if (data.containsKey('rx_rssi')) {
      context.handle(_rxRssiMeta,
          rxRssi.isAcceptableOrUnknown(data['rx_rssi']!, _rxRssiMeta));
    }
    if (data.containsKey('from_tx_power_dbm')) {
      context.handle(
          _fromTxPowerDbmMeta,
          fromTxPowerDbm.isAcceptableOrUnknown(
              data['from_tx_power_dbm']!, _fromTxPowerDbmMeta));
    }
    if (data.containsKey('from_role')) {
      context.handle(_fromRoleMeta,
          fromRole.isAcceptableOrUnknown(data['from_role']!, _fromRoleMeta));
    }
    if (data.containsKey('processing_ms')) {
      context.handle(
          _processingMsMeta,
          processingMs.isAcceptableOrUnknown(
              data['processing_ms']!, _processingMsMeta));
    }
    if (data.containsKey('answered')) {
      context.handle(_answeredMeta,
          answered.isAcceptableOrUnknown(data['answered']!, _answeredMeta));
    } else if (isInserting) {
      context.missing(_answeredMeta);
    }
    if (data.containsKey('error')) {
      context.handle(
          _errorMeta, error.isAcceptableOrUnknown(data['error']!, _errorMeta));
    }
    if (data.containsKey('pong_packet_id')) {
      context.handle(
          _pongPacketIdMeta,
          pongPacketId.isAcceptableOrUnknown(
              data['pong_packet_id']!, _pongPacketIdMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BaseLogProbe map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BaseLogProbe(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      logId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}log_id'])!,
      timestamp: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}timestamp'])!,
      runId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}run_id'])!,
      seq: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}seq'])!,
      fromNodeNum: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}from_node_num'])!,
      hopCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hop_count']),
      relayNode: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}relay_node']),
      rxSnr: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}rx_snr']),
      rxRssi: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}rx_rssi']),
      fromTxPowerDbm: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}from_tx_power_dbm']),
      fromRole: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}from_role']),
      processingMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}processing_ms']),
      answered: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}answered'])!,
      error: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}error']),
      pongPacketId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}pong_packet_id']),
    );
  }

  @override
  $BaseLogProbesTable createAlias(String alias) {
    return $BaseLogProbesTable(attachedDatabase, alias);
  }
}

class BaseLogProbe extends DataClass implements Insertable<BaseLogProbe> {
  final int id;
  final int logId;
  final DateTime timestamp;
  final int runId;
  final int seq;

  /// The walker's node.
  final int fromNodeNum;

  /// How the base heard the ping (the out leg).
  final int? hopCount;
  final int? relayNode;
  final double? rxSnr;
  final int? rxRssi;

  /// The walker's TX power and role code, as its ping said.
  final int? fromTxPowerDbm;
  final int? fromRole;

  /// Receive → pong handed to the radio.
  final int? processingMs;
  final bool answered;

  /// Why no pong went out, or the node refused it.
  final String? error;
  final int? pongPacketId;
  const BaseLogProbe(
      {required this.id,
      required this.logId,
      required this.timestamp,
      required this.runId,
      required this.seq,
      required this.fromNodeNum,
      this.hopCount,
      this.relayNode,
      this.rxSnr,
      this.rxRssi,
      this.fromTxPowerDbm,
      this.fromRole,
      this.processingMs,
      required this.answered,
      this.error,
      this.pongPacketId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['log_id'] = Variable<int>(logId);
    map['timestamp'] = Variable<DateTime>(timestamp);
    map['run_id'] = Variable<int>(runId);
    map['seq'] = Variable<int>(seq);
    map['from_node_num'] = Variable<int>(fromNodeNum);
    if (!nullToAbsent || hopCount != null) {
      map['hop_count'] = Variable<int>(hopCount);
    }
    if (!nullToAbsent || relayNode != null) {
      map['relay_node'] = Variable<int>(relayNode);
    }
    if (!nullToAbsent || rxSnr != null) {
      map['rx_snr'] = Variable<double>(rxSnr);
    }
    if (!nullToAbsent || rxRssi != null) {
      map['rx_rssi'] = Variable<int>(rxRssi);
    }
    if (!nullToAbsent || fromTxPowerDbm != null) {
      map['from_tx_power_dbm'] = Variable<int>(fromTxPowerDbm);
    }
    if (!nullToAbsent || fromRole != null) {
      map['from_role'] = Variable<int>(fromRole);
    }
    if (!nullToAbsent || processingMs != null) {
      map['processing_ms'] = Variable<int>(processingMs);
    }
    map['answered'] = Variable<bool>(answered);
    if (!nullToAbsent || error != null) {
      map['error'] = Variable<String>(error);
    }
    if (!nullToAbsent || pongPacketId != null) {
      map['pong_packet_id'] = Variable<int>(pongPacketId);
    }
    return map;
  }

  BaseLogProbesCompanion toCompanion(bool nullToAbsent) {
    return BaseLogProbesCompanion(
      id: Value(id),
      logId: Value(logId),
      timestamp: Value(timestamp),
      runId: Value(runId),
      seq: Value(seq),
      fromNodeNum: Value(fromNodeNum),
      hopCount: hopCount == null && nullToAbsent
          ? const Value.absent()
          : Value(hopCount),
      relayNode: relayNode == null && nullToAbsent
          ? const Value.absent()
          : Value(relayNode),
      rxSnr:
          rxSnr == null && nullToAbsent ? const Value.absent() : Value(rxSnr),
      rxRssi:
          rxRssi == null && nullToAbsent ? const Value.absent() : Value(rxRssi),
      fromTxPowerDbm: fromTxPowerDbm == null && nullToAbsent
          ? const Value.absent()
          : Value(fromTxPowerDbm),
      fromRole: fromRole == null && nullToAbsent
          ? const Value.absent()
          : Value(fromRole),
      processingMs: processingMs == null && nullToAbsent
          ? const Value.absent()
          : Value(processingMs),
      answered: Value(answered),
      error:
          error == null && nullToAbsent ? const Value.absent() : Value(error),
      pongPacketId: pongPacketId == null && nullToAbsent
          ? const Value.absent()
          : Value(pongPacketId),
    );
  }

  factory BaseLogProbe.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BaseLogProbe(
      id: serializer.fromJson<int>(json['id']),
      logId: serializer.fromJson<int>(json['logId']),
      timestamp: serializer.fromJson<DateTime>(json['timestamp']),
      runId: serializer.fromJson<int>(json['runId']),
      seq: serializer.fromJson<int>(json['seq']),
      fromNodeNum: serializer.fromJson<int>(json['fromNodeNum']),
      hopCount: serializer.fromJson<int?>(json['hopCount']),
      relayNode: serializer.fromJson<int?>(json['relayNode']),
      rxSnr: serializer.fromJson<double?>(json['rxSnr']),
      rxRssi: serializer.fromJson<int?>(json['rxRssi']),
      fromTxPowerDbm: serializer.fromJson<int?>(json['fromTxPowerDbm']),
      fromRole: serializer.fromJson<int?>(json['fromRole']),
      processingMs: serializer.fromJson<int?>(json['processingMs']),
      answered: serializer.fromJson<bool>(json['answered']),
      error: serializer.fromJson<String?>(json['error']),
      pongPacketId: serializer.fromJson<int?>(json['pongPacketId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'logId': serializer.toJson<int>(logId),
      'timestamp': serializer.toJson<DateTime>(timestamp),
      'runId': serializer.toJson<int>(runId),
      'seq': serializer.toJson<int>(seq),
      'fromNodeNum': serializer.toJson<int>(fromNodeNum),
      'hopCount': serializer.toJson<int?>(hopCount),
      'relayNode': serializer.toJson<int?>(relayNode),
      'rxSnr': serializer.toJson<double?>(rxSnr),
      'rxRssi': serializer.toJson<int?>(rxRssi),
      'fromTxPowerDbm': serializer.toJson<int?>(fromTxPowerDbm),
      'fromRole': serializer.toJson<int?>(fromRole),
      'processingMs': serializer.toJson<int?>(processingMs),
      'answered': serializer.toJson<bool>(answered),
      'error': serializer.toJson<String?>(error),
      'pongPacketId': serializer.toJson<int?>(pongPacketId),
    };
  }

  BaseLogProbe copyWith(
          {int? id,
          int? logId,
          DateTime? timestamp,
          int? runId,
          int? seq,
          int? fromNodeNum,
          Value<int?> hopCount = const Value.absent(),
          Value<int?> relayNode = const Value.absent(),
          Value<double?> rxSnr = const Value.absent(),
          Value<int?> rxRssi = const Value.absent(),
          Value<int?> fromTxPowerDbm = const Value.absent(),
          Value<int?> fromRole = const Value.absent(),
          Value<int?> processingMs = const Value.absent(),
          bool? answered,
          Value<String?> error = const Value.absent(),
          Value<int?> pongPacketId = const Value.absent()}) =>
      BaseLogProbe(
        id: id ?? this.id,
        logId: logId ?? this.logId,
        timestamp: timestamp ?? this.timestamp,
        runId: runId ?? this.runId,
        seq: seq ?? this.seq,
        fromNodeNum: fromNodeNum ?? this.fromNodeNum,
        hopCount: hopCount.present ? hopCount.value : this.hopCount,
        relayNode: relayNode.present ? relayNode.value : this.relayNode,
        rxSnr: rxSnr.present ? rxSnr.value : this.rxSnr,
        rxRssi: rxRssi.present ? rxRssi.value : this.rxRssi,
        fromTxPowerDbm:
            fromTxPowerDbm.present ? fromTxPowerDbm.value : this.fromTxPowerDbm,
        fromRole: fromRole.present ? fromRole.value : this.fromRole,
        processingMs:
            processingMs.present ? processingMs.value : this.processingMs,
        answered: answered ?? this.answered,
        error: error.present ? error.value : this.error,
        pongPacketId:
            pongPacketId.present ? pongPacketId.value : this.pongPacketId,
      );
  BaseLogProbe copyWithCompanion(BaseLogProbesCompanion data) {
    return BaseLogProbe(
      id: data.id.present ? data.id.value : this.id,
      logId: data.logId.present ? data.logId.value : this.logId,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      runId: data.runId.present ? data.runId.value : this.runId,
      seq: data.seq.present ? data.seq.value : this.seq,
      fromNodeNum:
          data.fromNodeNum.present ? data.fromNodeNum.value : this.fromNodeNum,
      hopCount: data.hopCount.present ? data.hopCount.value : this.hopCount,
      relayNode: data.relayNode.present ? data.relayNode.value : this.relayNode,
      rxSnr: data.rxSnr.present ? data.rxSnr.value : this.rxSnr,
      rxRssi: data.rxRssi.present ? data.rxRssi.value : this.rxRssi,
      fromTxPowerDbm: data.fromTxPowerDbm.present
          ? data.fromTxPowerDbm.value
          : this.fromTxPowerDbm,
      fromRole: data.fromRole.present ? data.fromRole.value : this.fromRole,
      processingMs: data.processingMs.present
          ? data.processingMs.value
          : this.processingMs,
      answered: data.answered.present ? data.answered.value : this.answered,
      error: data.error.present ? data.error.value : this.error,
      pongPacketId: data.pongPacketId.present
          ? data.pongPacketId.value
          : this.pongPacketId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BaseLogProbe(')
          ..write('id: $id, ')
          ..write('logId: $logId, ')
          ..write('timestamp: $timestamp, ')
          ..write('runId: $runId, ')
          ..write('seq: $seq, ')
          ..write('fromNodeNum: $fromNodeNum, ')
          ..write('hopCount: $hopCount, ')
          ..write('relayNode: $relayNode, ')
          ..write('rxSnr: $rxSnr, ')
          ..write('rxRssi: $rxRssi, ')
          ..write('fromTxPowerDbm: $fromTxPowerDbm, ')
          ..write('fromRole: $fromRole, ')
          ..write('processingMs: $processingMs, ')
          ..write('answered: $answered, ')
          ..write('error: $error, ')
          ..write('pongPacketId: $pongPacketId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      logId,
      timestamp,
      runId,
      seq,
      fromNodeNum,
      hopCount,
      relayNode,
      rxSnr,
      rxRssi,
      fromTxPowerDbm,
      fromRole,
      processingMs,
      answered,
      error,
      pongPacketId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BaseLogProbe &&
          other.id == this.id &&
          other.logId == this.logId &&
          other.timestamp == this.timestamp &&
          other.runId == this.runId &&
          other.seq == this.seq &&
          other.fromNodeNum == this.fromNodeNum &&
          other.hopCount == this.hopCount &&
          other.relayNode == this.relayNode &&
          other.rxSnr == this.rxSnr &&
          other.rxRssi == this.rxRssi &&
          other.fromTxPowerDbm == this.fromTxPowerDbm &&
          other.fromRole == this.fromRole &&
          other.processingMs == this.processingMs &&
          other.answered == this.answered &&
          other.error == this.error &&
          other.pongPacketId == this.pongPacketId);
}

class BaseLogProbesCompanion extends UpdateCompanion<BaseLogProbe> {
  final Value<int> id;
  final Value<int> logId;
  final Value<DateTime> timestamp;
  final Value<int> runId;
  final Value<int> seq;
  final Value<int> fromNodeNum;
  final Value<int?> hopCount;
  final Value<int?> relayNode;
  final Value<double?> rxSnr;
  final Value<int?> rxRssi;
  final Value<int?> fromTxPowerDbm;
  final Value<int?> fromRole;
  final Value<int?> processingMs;
  final Value<bool> answered;
  final Value<String?> error;
  final Value<int?> pongPacketId;
  const BaseLogProbesCompanion({
    this.id = const Value.absent(),
    this.logId = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.runId = const Value.absent(),
    this.seq = const Value.absent(),
    this.fromNodeNum = const Value.absent(),
    this.hopCount = const Value.absent(),
    this.relayNode = const Value.absent(),
    this.rxSnr = const Value.absent(),
    this.rxRssi = const Value.absent(),
    this.fromTxPowerDbm = const Value.absent(),
    this.fromRole = const Value.absent(),
    this.processingMs = const Value.absent(),
    this.answered = const Value.absent(),
    this.error = const Value.absent(),
    this.pongPacketId = const Value.absent(),
  });
  BaseLogProbesCompanion.insert({
    this.id = const Value.absent(),
    required int logId,
    required DateTime timestamp,
    required int runId,
    required int seq,
    required int fromNodeNum,
    this.hopCount = const Value.absent(),
    this.relayNode = const Value.absent(),
    this.rxSnr = const Value.absent(),
    this.rxRssi = const Value.absent(),
    this.fromTxPowerDbm = const Value.absent(),
    this.fromRole = const Value.absent(),
    this.processingMs = const Value.absent(),
    required bool answered,
    this.error = const Value.absent(),
    this.pongPacketId = const Value.absent(),
  })  : logId = Value(logId),
        timestamp = Value(timestamp),
        runId = Value(runId),
        seq = Value(seq),
        fromNodeNum = Value(fromNodeNum),
        answered = Value(answered);
  static Insertable<BaseLogProbe> custom({
    Expression<int>? id,
    Expression<int>? logId,
    Expression<DateTime>? timestamp,
    Expression<int>? runId,
    Expression<int>? seq,
    Expression<int>? fromNodeNum,
    Expression<int>? hopCount,
    Expression<int>? relayNode,
    Expression<double>? rxSnr,
    Expression<int>? rxRssi,
    Expression<int>? fromTxPowerDbm,
    Expression<int>? fromRole,
    Expression<int>? processingMs,
    Expression<bool>? answered,
    Expression<String>? error,
    Expression<int>? pongPacketId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (logId != null) 'log_id': logId,
      if (timestamp != null) 'timestamp': timestamp,
      if (runId != null) 'run_id': runId,
      if (seq != null) 'seq': seq,
      if (fromNodeNum != null) 'from_node_num': fromNodeNum,
      if (hopCount != null) 'hop_count': hopCount,
      if (relayNode != null) 'relay_node': relayNode,
      if (rxSnr != null) 'rx_snr': rxSnr,
      if (rxRssi != null) 'rx_rssi': rxRssi,
      if (fromTxPowerDbm != null) 'from_tx_power_dbm': fromTxPowerDbm,
      if (fromRole != null) 'from_role': fromRole,
      if (processingMs != null) 'processing_ms': processingMs,
      if (answered != null) 'answered': answered,
      if (error != null) 'error': error,
      if (pongPacketId != null) 'pong_packet_id': pongPacketId,
    });
  }

  BaseLogProbesCompanion copyWith(
      {Value<int>? id,
      Value<int>? logId,
      Value<DateTime>? timestamp,
      Value<int>? runId,
      Value<int>? seq,
      Value<int>? fromNodeNum,
      Value<int?>? hopCount,
      Value<int?>? relayNode,
      Value<double?>? rxSnr,
      Value<int?>? rxRssi,
      Value<int?>? fromTxPowerDbm,
      Value<int?>? fromRole,
      Value<int?>? processingMs,
      Value<bool>? answered,
      Value<String?>? error,
      Value<int?>? pongPacketId}) {
    return BaseLogProbesCompanion(
      id: id ?? this.id,
      logId: logId ?? this.logId,
      timestamp: timestamp ?? this.timestamp,
      runId: runId ?? this.runId,
      seq: seq ?? this.seq,
      fromNodeNum: fromNodeNum ?? this.fromNodeNum,
      hopCount: hopCount ?? this.hopCount,
      relayNode: relayNode ?? this.relayNode,
      rxSnr: rxSnr ?? this.rxSnr,
      rxRssi: rxRssi ?? this.rxRssi,
      fromTxPowerDbm: fromTxPowerDbm ?? this.fromTxPowerDbm,
      fromRole: fromRole ?? this.fromRole,
      processingMs: processingMs ?? this.processingMs,
      answered: answered ?? this.answered,
      error: error ?? this.error,
      pongPacketId: pongPacketId ?? this.pongPacketId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (logId.present) {
      map['log_id'] = Variable<int>(logId.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<DateTime>(timestamp.value);
    }
    if (runId.present) {
      map['run_id'] = Variable<int>(runId.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (fromNodeNum.present) {
      map['from_node_num'] = Variable<int>(fromNodeNum.value);
    }
    if (hopCount.present) {
      map['hop_count'] = Variable<int>(hopCount.value);
    }
    if (relayNode.present) {
      map['relay_node'] = Variable<int>(relayNode.value);
    }
    if (rxSnr.present) {
      map['rx_snr'] = Variable<double>(rxSnr.value);
    }
    if (rxRssi.present) {
      map['rx_rssi'] = Variable<int>(rxRssi.value);
    }
    if (fromTxPowerDbm.present) {
      map['from_tx_power_dbm'] = Variable<int>(fromTxPowerDbm.value);
    }
    if (fromRole.present) {
      map['from_role'] = Variable<int>(fromRole.value);
    }
    if (processingMs.present) {
      map['processing_ms'] = Variable<int>(processingMs.value);
    }
    if (answered.present) {
      map['answered'] = Variable<bool>(answered.value);
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    if (pongPacketId.present) {
      map['pong_packet_id'] = Variable<int>(pongPacketId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BaseLogProbesCompanion(')
          ..write('id: $id, ')
          ..write('logId: $logId, ')
          ..write('timestamp: $timestamp, ')
          ..write('runId: $runId, ')
          ..write('seq: $seq, ')
          ..write('fromNodeNum: $fromNodeNum, ')
          ..write('hopCount: $hopCount, ')
          ..write('relayNode: $relayNode, ')
          ..write('rxSnr: $rxSnr, ')
          ..write('rxRssi: $rxRssi, ')
          ..write('fromTxPowerDbm: $fromTxPowerDbm, ')
          ..write('fromRole: $fromRole, ')
          ..write('processingMs: $processingMs, ')
          ..write('answered: $answered, ')
          ..write('error: $error, ')
          ..write('pongPacketId: $pongPacketId')
          ..write(')'))
        .toString();
  }
}

class $BaseLogCountersTable extends BaseLogCounters
    with TableInfo<$BaseLogCountersTable, BaseLogCounter> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BaseLogCountersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _logIdMeta = const VerificationMeta('logId');
  @override
  late final GeneratedColumn<int> logId = GeneratedColumn<int>(
      'log_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES base_logs (id)'));
  static const VerificationMeta _timestampMeta =
      const VerificationMeta('timestamp');
  @override
  late final GeneratedColumn<DateTime> timestamp = GeneratedColumn<DateTime>(
      'timestamp', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _uptimeSMeta =
      const VerificationMeta('uptimeS');
  @override
  late final GeneratedColumn<int> uptimeS = GeneratedColumn<int>(
      'uptime_s', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _channelUtilPctMeta =
      const VerificationMeta('channelUtilPct');
  @override
  late final GeneratedColumn<double> channelUtilPct = GeneratedColumn<double>(
      'channel_util_pct', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _airUtilTxPctMeta =
      const VerificationMeta('airUtilTxPct');
  @override
  late final GeneratedColumn<double> airUtilTxPct = GeneratedColumn<double>(
      'air_util_tx_pct', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _packetsTxMeta =
      const VerificationMeta('packetsTx');
  @override
  late final GeneratedColumn<int> packetsTx = GeneratedColumn<int>(
      'packets_tx', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _packetsRxMeta =
      const VerificationMeta('packetsRx');
  @override
  late final GeneratedColumn<int> packetsRx = GeneratedColumn<int>(
      'packets_rx', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _packetsRxBadMeta =
      const VerificationMeta('packetsRxBad');
  @override
  late final GeneratedColumn<int> packetsRxBad = GeneratedColumn<int>(
      'packets_rx_bad', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _rxDupeMeta = const VerificationMeta('rxDupe');
  @override
  late final GeneratedColumn<int> rxDupe = GeneratedColumn<int>(
      'rx_dupe', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _txRelayMeta =
      const VerificationMeta('txRelay');
  @override
  late final GeneratedColumn<int> txRelay = GeneratedColumn<int>(
      'tx_relay', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _txRelayCanceledMeta =
      const VerificationMeta('txRelayCanceled');
  @override
  late final GeneratedColumn<int> txRelayCanceled = GeneratedColumn<int>(
      'tx_relay_canceled', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _txDroppedMeta =
      const VerificationMeta('txDropped');
  @override
  late final GeneratedColumn<int> txDropped = GeneratedColumn<int>(
      'tx_dropped', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _onlineNodesMeta =
      const VerificationMeta('onlineNodes');
  @override
  late final GeneratedColumn<int> onlineNodes = GeneratedColumn<int>(
      'online_nodes', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _totalNodesMeta =
      const VerificationMeta('totalNodes');
  @override
  late final GeneratedColumn<int> totalNodes = GeneratedColumn<int>(
      'total_nodes', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _noiseFloorDbmMeta =
      const VerificationMeta('noiseFloorDbm');
  @override
  late final GeneratedColumn<int> noiseFloorDbm = GeneratedColumn<int>(
      'noise_floor_dbm', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        logId,
        timestamp,
        uptimeS,
        channelUtilPct,
        airUtilTxPct,
        packetsTx,
        packetsRx,
        packetsRxBad,
        rxDupe,
        txRelay,
        txRelayCanceled,
        txDropped,
        onlineNodes,
        totalNodes,
        noiseFloorDbm
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'base_log_counters';
  @override
  VerificationContext validateIntegrity(Insertable<BaseLogCounter> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('log_id')) {
      context.handle(
          _logIdMeta, logId.isAcceptableOrUnknown(data['log_id']!, _logIdMeta));
    } else if (isInserting) {
      context.missing(_logIdMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(_timestampMeta,
          timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta));
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('uptime_s')) {
      context.handle(_uptimeSMeta,
          uptimeS.isAcceptableOrUnknown(data['uptime_s']!, _uptimeSMeta));
    }
    if (data.containsKey('channel_util_pct')) {
      context.handle(
          _channelUtilPctMeta,
          channelUtilPct.isAcceptableOrUnknown(
              data['channel_util_pct']!, _channelUtilPctMeta));
    }
    if (data.containsKey('air_util_tx_pct')) {
      context.handle(
          _airUtilTxPctMeta,
          airUtilTxPct.isAcceptableOrUnknown(
              data['air_util_tx_pct']!, _airUtilTxPctMeta));
    }
    if (data.containsKey('packets_tx')) {
      context.handle(_packetsTxMeta,
          packetsTx.isAcceptableOrUnknown(data['packets_tx']!, _packetsTxMeta));
    }
    if (data.containsKey('packets_rx')) {
      context.handle(_packetsRxMeta,
          packetsRx.isAcceptableOrUnknown(data['packets_rx']!, _packetsRxMeta));
    }
    if (data.containsKey('packets_rx_bad')) {
      context.handle(
          _packetsRxBadMeta,
          packetsRxBad.isAcceptableOrUnknown(
              data['packets_rx_bad']!, _packetsRxBadMeta));
    }
    if (data.containsKey('rx_dupe')) {
      context.handle(_rxDupeMeta,
          rxDupe.isAcceptableOrUnknown(data['rx_dupe']!, _rxDupeMeta));
    }
    if (data.containsKey('tx_relay')) {
      context.handle(_txRelayMeta,
          txRelay.isAcceptableOrUnknown(data['tx_relay']!, _txRelayMeta));
    }
    if (data.containsKey('tx_relay_canceled')) {
      context.handle(
          _txRelayCanceledMeta,
          txRelayCanceled.isAcceptableOrUnknown(
              data['tx_relay_canceled']!, _txRelayCanceledMeta));
    }
    if (data.containsKey('tx_dropped')) {
      context.handle(_txDroppedMeta,
          txDropped.isAcceptableOrUnknown(data['tx_dropped']!, _txDroppedMeta));
    }
    if (data.containsKey('online_nodes')) {
      context.handle(
          _onlineNodesMeta,
          onlineNodes.isAcceptableOrUnknown(
              data['online_nodes']!, _onlineNodesMeta));
    }
    if (data.containsKey('total_nodes')) {
      context.handle(
          _totalNodesMeta,
          totalNodes.isAcceptableOrUnknown(
              data['total_nodes']!, _totalNodesMeta));
    }
    if (data.containsKey('noise_floor_dbm')) {
      context.handle(
          _noiseFloorDbmMeta,
          noiseFloorDbm.isAcceptableOrUnknown(
              data['noise_floor_dbm']!, _noiseFloorDbmMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BaseLogCounter map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BaseLogCounter(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      logId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}log_id'])!,
      timestamp: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}timestamp'])!,
      uptimeS: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}uptime_s']),
      channelUtilPct: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}channel_util_pct']),
      airUtilTxPct: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}air_util_tx_pct']),
      packetsTx: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}packets_tx']),
      packetsRx: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}packets_rx']),
      packetsRxBad: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}packets_rx_bad']),
      rxDupe: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}rx_dupe']),
      txRelay: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}tx_relay']),
      txRelayCanceled: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}tx_relay_canceled']),
      txDropped: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}tx_dropped']),
      onlineNodes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}online_nodes']),
      totalNodes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}total_nodes']),
      noiseFloorDbm: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}noise_floor_dbm']),
    );
  }

  @override
  $BaseLogCountersTable createAlias(String alias) {
    return $BaseLogCountersTable(attachedDatabase, alias);
  }
}

class BaseLogCounter extends DataClass implements Insertable<BaseLogCounter> {
  final int id;
  final int logId;
  final DateTime timestamp;
  final int? uptimeS;
  final double? channelUtilPct;
  final double? airUtilTxPct;
  final int? packetsTx;
  final int? packetsRx;
  final int? packetsRxBad;
  final int? rxDupe;
  final int? txRelay;
  final int? txRelayCanceled;
  final int? txDropped;
  final int? onlineNodes;
  final int? totalNodes;
  final int? noiseFloorDbm;
  const BaseLogCounter(
      {required this.id,
      required this.logId,
      required this.timestamp,
      this.uptimeS,
      this.channelUtilPct,
      this.airUtilTxPct,
      this.packetsTx,
      this.packetsRx,
      this.packetsRxBad,
      this.rxDupe,
      this.txRelay,
      this.txRelayCanceled,
      this.txDropped,
      this.onlineNodes,
      this.totalNodes,
      this.noiseFloorDbm});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['log_id'] = Variable<int>(logId);
    map['timestamp'] = Variable<DateTime>(timestamp);
    if (!nullToAbsent || uptimeS != null) {
      map['uptime_s'] = Variable<int>(uptimeS);
    }
    if (!nullToAbsent || channelUtilPct != null) {
      map['channel_util_pct'] = Variable<double>(channelUtilPct);
    }
    if (!nullToAbsent || airUtilTxPct != null) {
      map['air_util_tx_pct'] = Variable<double>(airUtilTxPct);
    }
    if (!nullToAbsent || packetsTx != null) {
      map['packets_tx'] = Variable<int>(packetsTx);
    }
    if (!nullToAbsent || packetsRx != null) {
      map['packets_rx'] = Variable<int>(packetsRx);
    }
    if (!nullToAbsent || packetsRxBad != null) {
      map['packets_rx_bad'] = Variable<int>(packetsRxBad);
    }
    if (!nullToAbsent || rxDupe != null) {
      map['rx_dupe'] = Variable<int>(rxDupe);
    }
    if (!nullToAbsent || txRelay != null) {
      map['tx_relay'] = Variable<int>(txRelay);
    }
    if (!nullToAbsent || txRelayCanceled != null) {
      map['tx_relay_canceled'] = Variable<int>(txRelayCanceled);
    }
    if (!nullToAbsent || txDropped != null) {
      map['tx_dropped'] = Variable<int>(txDropped);
    }
    if (!nullToAbsent || onlineNodes != null) {
      map['online_nodes'] = Variable<int>(onlineNodes);
    }
    if (!nullToAbsent || totalNodes != null) {
      map['total_nodes'] = Variable<int>(totalNodes);
    }
    if (!nullToAbsent || noiseFloorDbm != null) {
      map['noise_floor_dbm'] = Variable<int>(noiseFloorDbm);
    }
    return map;
  }

  BaseLogCountersCompanion toCompanion(bool nullToAbsent) {
    return BaseLogCountersCompanion(
      id: Value(id),
      logId: Value(logId),
      timestamp: Value(timestamp),
      uptimeS: uptimeS == null && nullToAbsent
          ? const Value.absent()
          : Value(uptimeS),
      channelUtilPct: channelUtilPct == null && nullToAbsent
          ? const Value.absent()
          : Value(channelUtilPct),
      airUtilTxPct: airUtilTxPct == null && nullToAbsent
          ? const Value.absent()
          : Value(airUtilTxPct),
      packetsTx: packetsTx == null && nullToAbsent
          ? const Value.absent()
          : Value(packetsTx),
      packetsRx: packetsRx == null && nullToAbsent
          ? const Value.absent()
          : Value(packetsRx),
      packetsRxBad: packetsRxBad == null && nullToAbsent
          ? const Value.absent()
          : Value(packetsRxBad),
      rxDupe:
          rxDupe == null && nullToAbsent ? const Value.absent() : Value(rxDupe),
      txRelay: txRelay == null && nullToAbsent
          ? const Value.absent()
          : Value(txRelay),
      txRelayCanceled: txRelayCanceled == null && nullToAbsent
          ? const Value.absent()
          : Value(txRelayCanceled),
      txDropped: txDropped == null && nullToAbsent
          ? const Value.absent()
          : Value(txDropped),
      onlineNodes: onlineNodes == null && nullToAbsent
          ? const Value.absent()
          : Value(onlineNodes),
      totalNodes: totalNodes == null && nullToAbsent
          ? const Value.absent()
          : Value(totalNodes),
      noiseFloorDbm: noiseFloorDbm == null && nullToAbsent
          ? const Value.absent()
          : Value(noiseFloorDbm),
    );
  }

  factory BaseLogCounter.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BaseLogCounter(
      id: serializer.fromJson<int>(json['id']),
      logId: serializer.fromJson<int>(json['logId']),
      timestamp: serializer.fromJson<DateTime>(json['timestamp']),
      uptimeS: serializer.fromJson<int?>(json['uptimeS']),
      channelUtilPct: serializer.fromJson<double?>(json['channelUtilPct']),
      airUtilTxPct: serializer.fromJson<double?>(json['airUtilTxPct']),
      packetsTx: serializer.fromJson<int?>(json['packetsTx']),
      packetsRx: serializer.fromJson<int?>(json['packetsRx']),
      packetsRxBad: serializer.fromJson<int?>(json['packetsRxBad']),
      rxDupe: serializer.fromJson<int?>(json['rxDupe']),
      txRelay: serializer.fromJson<int?>(json['txRelay']),
      txRelayCanceled: serializer.fromJson<int?>(json['txRelayCanceled']),
      txDropped: serializer.fromJson<int?>(json['txDropped']),
      onlineNodes: serializer.fromJson<int?>(json['onlineNodes']),
      totalNodes: serializer.fromJson<int?>(json['totalNodes']),
      noiseFloorDbm: serializer.fromJson<int?>(json['noiseFloorDbm']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'logId': serializer.toJson<int>(logId),
      'timestamp': serializer.toJson<DateTime>(timestamp),
      'uptimeS': serializer.toJson<int?>(uptimeS),
      'channelUtilPct': serializer.toJson<double?>(channelUtilPct),
      'airUtilTxPct': serializer.toJson<double?>(airUtilTxPct),
      'packetsTx': serializer.toJson<int?>(packetsTx),
      'packetsRx': serializer.toJson<int?>(packetsRx),
      'packetsRxBad': serializer.toJson<int?>(packetsRxBad),
      'rxDupe': serializer.toJson<int?>(rxDupe),
      'txRelay': serializer.toJson<int?>(txRelay),
      'txRelayCanceled': serializer.toJson<int?>(txRelayCanceled),
      'txDropped': serializer.toJson<int?>(txDropped),
      'onlineNodes': serializer.toJson<int?>(onlineNodes),
      'totalNodes': serializer.toJson<int?>(totalNodes),
      'noiseFloorDbm': serializer.toJson<int?>(noiseFloorDbm),
    };
  }

  BaseLogCounter copyWith(
          {int? id,
          int? logId,
          DateTime? timestamp,
          Value<int?> uptimeS = const Value.absent(),
          Value<double?> channelUtilPct = const Value.absent(),
          Value<double?> airUtilTxPct = const Value.absent(),
          Value<int?> packetsTx = const Value.absent(),
          Value<int?> packetsRx = const Value.absent(),
          Value<int?> packetsRxBad = const Value.absent(),
          Value<int?> rxDupe = const Value.absent(),
          Value<int?> txRelay = const Value.absent(),
          Value<int?> txRelayCanceled = const Value.absent(),
          Value<int?> txDropped = const Value.absent(),
          Value<int?> onlineNodes = const Value.absent(),
          Value<int?> totalNodes = const Value.absent(),
          Value<int?> noiseFloorDbm = const Value.absent()}) =>
      BaseLogCounter(
        id: id ?? this.id,
        logId: logId ?? this.logId,
        timestamp: timestamp ?? this.timestamp,
        uptimeS: uptimeS.present ? uptimeS.value : this.uptimeS,
        channelUtilPct:
            channelUtilPct.present ? channelUtilPct.value : this.channelUtilPct,
        airUtilTxPct:
            airUtilTxPct.present ? airUtilTxPct.value : this.airUtilTxPct,
        packetsTx: packetsTx.present ? packetsTx.value : this.packetsTx,
        packetsRx: packetsRx.present ? packetsRx.value : this.packetsRx,
        packetsRxBad:
            packetsRxBad.present ? packetsRxBad.value : this.packetsRxBad,
        rxDupe: rxDupe.present ? rxDupe.value : this.rxDupe,
        txRelay: txRelay.present ? txRelay.value : this.txRelay,
        txRelayCanceled: txRelayCanceled.present
            ? txRelayCanceled.value
            : this.txRelayCanceled,
        txDropped: txDropped.present ? txDropped.value : this.txDropped,
        onlineNodes: onlineNodes.present ? onlineNodes.value : this.onlineNodes,
        totalNodes: totalNodes.present ? totalNodes.value : this.totalNodes,
        noiseFloorDbm:
            noiseFloorDbm.present ? noiseFloorDbm.value : this.noiseFloorDbm,
      );
  BaseLogCounter copyWithCompanion(BaseLogCountersCompanion data) {
    return BaseLogCounter(
      id: data.id.present ? data.id.value : this.id,
      logId: data.logId.present ? data.logId.value : this.logId,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      uptimeS: data.uptimeS.present ? data.uptimeS.value : this.uptimeS,
      channelUtilPct: data.channelUtilPct.present
          ? data.channelUtilPct.value
          : this.channelUtilPct,
      airUtilTxPct: data.airUtilTxPct.present
          ? data.airUtilTxPct.value
          : this.airUtilTxPct,
      packetsTx: data.packetsTx.present ? data.packetsTx.value : this.packetsTx,
      packetsRx: data.packetsRx.present ? data.packetsRx.value : this.packetsRx,
      packetsRxBad: data.packetsRxBad.present
          ? data.packetsRxBad.value
          : this.packetsRxBad,
      rxDupe: data.rxDupe.present ? data.rxDupe.value : this.rxDupe,
      txRelay: data.txRelay.present ? data.txRelay.value : this.txRelay,
      txRelayCanceled: data.txRelayCanceled.present
          ? data.txRelayCanceled.value
          : this.txRelayCanceled,
      txDropped: data.txDropped.present ? data.txDropped.value : this.txDropped,
      onlineNodes:
          data.onlineNodes.present ? data.onlineNodes.value : this.onlineNodes,
      totalNodes:
          data.totalNodes.present ? data.totalNodes.value : this.totalNodes,
      noiseFloorDbm: data.noiseFloorDbm.present
          ? data.noiseFloorDbm.value
          : this.noiseFloorDbm,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BaseLogCounter(')
          ..write('id: $id, ')
          ..write('logId: $logId, ')
          ..write('timestamp: $timestamp, ')
          ..write('uptimeS: $uptimeS, ')
          ..write('channelUtilPct: $channelUtilPct, ')
          ..write('airUtilTxPct: $airUtilTxPct, ')
          ..write('packetsTx: $packetsTx, ')
          ..write('packetsRx: $packetsRx, ')
          ..write('packetsRxBad: $packetsRxBad, ')
          ..write('rxDupe: $rxDupe, ')
          ..write('txRelay: $txRelay, ')
          ..write('txRelayCanceled: $txRelayCanceled, ')
          ..write('txDropped: $txDropped, ')
          ..write('onlineNodes: $onlineNodes, ')
          ..write('totalNodes: $totalNodes, ')
          ..write('noiseFloorDbm: $noiseFloorDbm')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      logId,
      timestamp,
      uptimeS,
      channelUtilPct,
      airUtilTxPct,
      packetsTx,
      packetsRx,
      packetsRxBad,
      rxDupe,
      txRelay,
      txRelayCanceled,
      txDropped,
      onlineNodes,
      totalNodes,
      noiseFloorDbm);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BaseLogCounter &&
          other.id == this.id &&
          other.logId == this.logId &&
          other.timestamp == this.timestamp &&
          other.uptimeS == this.uptimeS &&
          other.channelUtilPct == this.channelUtilPct &&
          other.airUtilTxPct == this.airUtilTxPct &&
          other.packetsTx == this.packetsTx &&
          other.packetsRx == this.packetsRx &&
          other.packetsRxBad == this.packetsRxBad &&
          other.rxDupe == this.rxDupe &&
          other.txRelay == this.txRelay &&
          other.txRelayCanceled == this.txRelayCanceled &&
          other.txDropped == this.txDropped &&
          other.onlineNodes == this.onlineNodes &&
          other.totalNodes == this.totalNodes &&
          other.noiseFloorDbm == this.noiseFloorDbm);
}

class BaseLogCountersCompanion extends UpdateCompanion<BaseLogCounter> {
  final Value<int> id;
  final Value<int> logId;
  final Value<DateTime> timestamp;
  final Value<int?> uptimeS;
  final Value<double?> channelUtilPct;
  final Value<double?> airUtilTxPct;
  final Value<int?> packetsTx;
  final Value<int?> packetsRx;
  final Value<int?> packetsRxBad;
  final Value<int?> rxDupe;
  final Value<int?> txRelay;
  final Value<int?> txRelayCanceled;
  final Value<int?> txDropped;
  final Value<int?> onlineNodes;
  final Value<int?> totalNodes;
  final Value<int?> noiseFloorDbm;
  const BaseLogCountersCompanion({
    this.id = const Value.absent(),
    this.logId = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.uptimeS = const Value.absent(),
    this.channelUtilPct = const Value.absent(),
    this.airUtilTxPct = const Value.absent(),
    this.packetsTx = const Value.absent(),
    this.packetsRx = const Value.absent(),
    this.packetsRxBad = const Value.absent(),
    this.rxDupe = const Value.absent(),
    this.txRelay = const Value.absent(),
    this.txRelayCanceled = const Value.absent(),
    this.txDropped = const Value.absent(),
    this.onlineNodes = const Value.absent(),
    this.totalNodes = const Value.absent(),
    this.noiseFloorDbm = const Value.absent(),
  });
  BaseLogCountersCompanion.insert({
    this.id = const Value.absent(),
    required int logId,
    required DateTime timestamp,
    this.uptimeS = const Value.absent(),
    this.channelUtilPct = const Value.absent(),
    this.airUtilTxPct = const Value.absent(),
    this.packetsTx = const Value.absent(),
    this.packetsRx = const Value.absent(),
    this.packetsRxBad = const Value.absent(),
    this.rxDupe = const Value.absent(),
    this.txRelay = const Value.absent(),
    this.txRelayCanceled = const Value.absent(),
    this.txDropped = const Value.absent(),
    this.onlineNodes = const Value.absent(),
    this.totalNodes = const Value.absent(),
    this.noiseFloorDbm = const Value.absent(),
  })  : logId = Value(logId),
        timestamp = Value(timestamp);
  static Insertable<BaseLogCounter> custom({
    Expression<int>? id,
    Expression<int>? logId,
    Expression<DateTime>? timestamp,
    Expression<int>? uptimeS,
    Expression<double>? channelUtilPct,
    Expression<double>? airUtilTxPct,
    Expression<int>? packetsTx,
    Expression<int>? packetsRx,
    Expression<int>? packetsRxBad,
    Expression<int>? rxDupe,
    Expression<int>? txRelay,
    Expression<int>? txRelayCanceled,
    Expression<int>? txDropped,
    Expression<int>? onlineNodes,
    Expression<int>? totalNodes,
    Expression<int>? noiseFloorDbm,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (logId != null) 'log_id': logId,
      if (timestamp != null) 'timestamp': timestamp,
      if (uptimeS != null) 'uptime_s': uptimeS,
      if (channelUtilPct != null) 'channel_util_pct': channelUtilPct,
      if (airUtilTxPct != null) 'air_util_tx_pct': airUtilTxPct,
      if (packetsTx != null) 'packets_tx': packetsTx,
      if (packetsRx != null) 'packets_rx': packetsRx,
      if (packetsRxBad != null) 'packets_rx_bad': packetsRxBad,
      if (rxDupe != null) 'rx_dupe': rxDupe,
      if (txRelay != null) 'tx_relay': txRelay,
      if (txRelayCanceled != null) 'tx_relay_canceled': txRelayCanceled,
      if (txDropped != null) 'tx_dropped': txDropped,
      if (onlineNodes != null) 'online_nodes': onlineNodes,
      if (totalNodes != null) 'total_nodes': totalNodes,
      if (noiseFloorDbm != null) 'noise_floor_dbm': noiseFloorDbm,
    });
  }

  BaseLogCountersCompanion copyWith(
      {Value<int>? id,
      Value<int>? logId,
      Value<DateTime>? timestamp,
      Value<int?>? uptimeS,
      Value<double?>? channelUtilPct,
      Value<double?>? airUtilTxPct,
      Value<int?>? packetsTx,
      Value<int?>? packetsRx,
      Value<int?>? packetsRxBad,
      Value<int?>? rxDupe,
      Value<int?>? txRelay,
      Value<int?>? txRelayCanceled,
      Value<int?>? txDropped,
      Value<int?>? onlineNodes,
      Value<int?>? totalNodes,
      Value<int?>? noiseFloorDbm}) {
    return BaseLogCountersCompanion(
      id: id ?? this.id,
      logId: logId ?? this.logId,
      timestamp: timestamp ?? this.timestamp,
      uptimeS: uptimeS ?? this.uptimeS,
      channelUtilPct: channelUtilPct ?? this.channelUtilPct,
      airUtilTxPct: airUtilTxPct ?? this.airUtilTxPct,
      packetsTx: packetsTx ?? this.packetsTx,
      packetsRx: packetsRx ?? this.packetsRx,
      packetsRxBad: packetsRxBad ?? this.packetsRxBad,
      rxDupe: rxDupe ?? this.rxDupe,
      txRelay: txRelay ?? this.txRelay,
      txRelayCanceled: txRelayCanceled ?? this.txRelayCanceled,
      txDropped: txDropped ?? this.txDropped,
      onlineNodes: onlineNodes ?? this.onlineNodes,
      totalNodes: totalNodes ?? this.totalNodes,
      noiseFloorDbm: noiseFloorDbm ?? this.noiseFloorDbm,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (logId.present) {
      map['log_id'] = Variable<int>(logId.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<DateTime>(timestamp.value);
    }
    if (uptimeS.present) {
      map['uptime_s'] = Variable<int>(uptimeS.value);
    }
    if (channelUtilPct.present) {
      map['channel_util_pct'] = Variable<double>(channelUtilPct.value);
    }
    if (airUtilTxPct.present) {
      map['air_util_tx_pct'] = Variable<double>(airUtilTxPct.value);
    }
    if (packetsTx.present) {
      map['packets_tx'] = Variable<int>(packetsTx.value);
    }
    if (packetsRx.present) {
      map['packets_rx'] = Variable<int>(packetsRx.value);
    }
    if (packetsRxBad.present) {
      map['packets_rx_bad'] = Variable<int>(packetsRxBad.value);
    }
    if (rxDupe.present) {
      map['rx_dupe'] = Variable<int>(rxDupe.value);
    }
    if (txRelay.present) {
      map['tx_relay'] = Variable<int>(txRelay.value);
    }
    if (txRelayCanceled.present) {
      map['tx_relay_canceled'] = Variable<int>(txRelayCanceled.value);
    }
    if (txDropped.present) {
      map['tx_dropped'] = Variable<int>(txDropped.value);
    }
    if (onlineNodes.present) {
      map['online_nodes'] = Variable<int>(onlineNodes.value);
    }
    if (totalNodes.present) {
      map['total_nodes'] = Variable<int>(totalNodes.value);
    }
    if (noiseFloorDbm.present) {
      map['noise_floor_dbm'] = Variable<int>(noiseFloorDbm.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BaseLogCountersCompanion(')
          ..write('id: $id, ')
          ..write('logId: $logId, ')
          ..write('timestamp: $timestamp, ')
          ..write('uptimeS: $uptimeS, ')
          ..write('channelUtilPct: $channelUtilPct, ')
          ..write('airUtilTxPct: $airUtilTxPct, ')
          ..write('packetsTx: $packetsTx, ')
          ..write('packetsRx: $packetsRx, ')
          ..write('packetsRxBad: $packetsRxBad, ')
          ..write('rxDupe: $rxDupe, ')
          ..write('txRelay: $txRelay, ')
          ..write('txRelayCanceled: $txRelayCanceled, ')
          ..write('txDropped: $txDropped, ')
          ..write('onlineNodes: $onlineNodes, ')
          ..write('totalNodes: $totalNodes, ')
          ..write('noiseFloorDbm: $noiseFloorDbm')
          ..write(')'))
        .toString();
  }
}

class $BaseLogMinutesTable extends BaseLogMinutes
    with TableInfo<$BaseLogMinutesTable, BaseLogMinute> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BaseLogMinutesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _logIdMeta = const VerificationMeta('logId');
  @override
  late final GeneratedColumn<int> logId = GeneratedColumn<int>(
      'log_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES base_logs (id)'));
  static const VerificationMeta _minuteStartMeta =
      const VerificationMeta('minuteStart');
  @override
  late final GeneratedColumn<DateTime> minuteStart = GeneratedColumn<DateTime>(
      'minute_start', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _packetsMeta =
      const VerificationMeta('packets');
  @override
  late final GeneratedColumn<int> packets = GeneratedColumn<int>(
      'packets', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _typesJsonMeta =
      const VerificationMeta('typesJson');
  @override
  late final GeneratedColumn<String> typesJson = GeneratedColumn<String>(
      'types_json', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('{}'));
  static const VerificationMeta _distinctSendersMeta =
      const VerificationMeta('distinctSenders');
  @override
  late final GeneratedColumn<int> distinctSenders = GeneratedColumn<int>(
      'distinct_senders', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _strangersMeta =
      const VerificationMeta('strangers');
  @override
  late final GeneratedColumn<int> strangers = GeneratedColumn<int>(
      'strangers', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _hops0Meta = const VerificationMeta('hops0');
  @override
  late final GeneratedColumn<int> hops0 = GeneratedColumn<int>(
      'hops0', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _hops1Meta = const VerificationMeta('hops1');
  @override
  late final GeneratedColumn<int> hops1 = GeneratedColumn<int>(
      'hops1', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _hops2Meta = const VerificationMeta('hops2');
  @override
  late final GeneratedColumn<int> hops2 = GeneratedColumn<int>(
      'hops2', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _hops3Meta = const VerificationMeta('hops3');
  @override
  late final GeneratedColumn<int> hops3 = GeneratedColumn<int>(
      'hops3', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _hops4PlusMeta =
      const VerificationMeta('hops4Plus');
  @override
  late final GeneratedColumn<int> hops4Plus = GeneratedColumn<int>(
      'hops4_plus', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _hopsUnknownMeta =
      const VerificationMeta('hopsUnknown');
  @override
  late final GeneratedColumn<int> hopsUnknown = GeneratedColumn<int>(
      'hops_unknown', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _relayedPctMeta =
      const VerificationMeta('relayedPct');
  @override
  late final GeneratedColumn<double> relayedPct = GeneratedColumn<double>(
      'relayed_pct', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _rxSnrMedianMeta =
      const VerificationMeta('rxSnrMedian');
  @override
  late final GeneratedColumn<double> rxSnrMedian = GeneratedColumn<double>(
      'rx_snr_median', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _rxSnrP10Meta =
      const VerificationMeta('rxSnrP10');
  @override
  late final GeneratedColumn<double> rxSnrP10 = GeneratedColumn<double>(
      'rx_snr_p10', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _channelUtilPctMeta =
      const VerificationMeta('channelUtilPct');
  @override
  late final GeneratedColumn<double> channelUtilPct = GeneratedColumn<double>(
      'channel_util_pct', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _airUtilTxPctMeta =
      const VerificationMeta('airUtilTxPct');
  @override
  late final GeneratedColumn<double> airUtilTxPct = GeneratedColumn<double>(
      'air_util_tx_pct', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _countersSpanSMeta =
      const VerificationMeta('countersSpanS');
  @override
  late final GeneratedColumn<int> countersSpanS = GeneratedColumn<int>(
      'counters_span_s', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _packetsRxDeltaMeta =
      const VerificationMeta('packetsRxDelta');
  @override
  late final GeneratedColumn<int> packetsRxDelta = GeneratedColumn<int>(
      'packets_rx_delta', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _packetsRxBadDeltaMeta =
      const VerificationMeta('packetsRxBadDelta');
  @override
  late final GeneratedColumn<int> packetsRxBadDelta = GeneratedColumn<int>(
      'packets_rx_bad_delta', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _rxDupeDeltaMeta =
      const VerificationMeta('rxDupeDelta');
  @override
  late final GeneratedColumn<int> rxDupeDelta = GeneratedColumn<int>(
      'rx_dupe_delta', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _txRelayDeltaMeta =
      const VerificationMeta('txRelayDelta');
  @override
  late final GeneratedColumn<int> txRelayDelta = GeneratedColumn<int>(
      'tx_relay_delta', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _txRelayCanceledDeltaMeta =
      const VerificationMeta('txRelayCanceledDelta');
  @override
  late final GeneratedColumn<int> txRelayCanceledDelta = GeneratedColumn<int>(
      'tx_relay_canceled_delta', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _packetsTxDeltaMeta =
      const VerificationMeta('packetsTxDelta');
  @override
  late final GeneratedColumn<int> packetsTxDelta = GeneratedColumn<int>(
      'packets_tx_delta', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _txDroppedDeltaMeta =
      const VerificationMeta('txDroppedDelta');
  @override
  late final GeneratedColumn<int> txDroppedDelta = GeneratedColumn<int>(
      'tx_dropped_delta', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _onlineNodesMeta =
      const VerificationMeta('onlineNodes');
  @override
  late final GeneratedColumn<int> onlineNodes = GeneratedColumn<int>(
      'online_nodes', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _noiseFloorDbmMeta =
      const VerificationMeta('noiseFloorDbm');
  @override
  late final GeneratedColumn<int> noiseFloorDbm = GeneratedColumn<int>(
      'noise_floor_dbm', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        logId,
        minuteStart,
        packets,
        typesJson,
        distinctSenders,
        strangers,
        hops0,
        hops1,
        hops2,
        hops3,
        hops4Plus,
        hopsUnknown,
        relayedPct,
        rxSnrMedian,
        rxSnrP10,
        channelUtilPct,
        airUtilTxPct,
        countersSpanS,
        packetsRxDelta,
        packetsRxBadDelta,
        rxDupeDelta,
        txRelayDelta,
        txRelayCanceledDelta,
        packetsTxDelta,
        txDroppedDelta,
        onlineNodes,
        noiseFloorDbm
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'base_log_minutes';
  @override
  VerificationContext validateIntegrity(Insertable<BaseLogMinute> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('log_id')) {
      context.handle(
          _logIdMeta, logId.isAcceptableOrUnknown(data['log_id']!, _logIdMeta));
    } else if (isInserting) {
      context.missing(_logIdMeta);
    }
    if (data.containsKey('minute_start')) {
      context.handle(
          _minuteStartMeta,
          minuteStart.isAcceptableOrUnknown(
              data['minute_start']!, _minuteStartMeta));
    } else if (isInserting) {
      context.missing(_minuteStartMeta);
    }
    if (data.containsKey('packets')) {
      context.handle(_packetsMeta,
          packets.isAcceptableOrUnknown(data['packets']!, _packetsMeta));
    } else if (isInserting) {
      context.missing(_packetsMeta);
    }
    if (data.containsKey('types_json')) {
      context.handle(_typesJsonMeta,
          typesJson.isAcceptableOrUnknown(data['types_json']!, _typesJsonMeta));
    }
    if (data.containsKey('distinct_senders')) {
      context.handle(
          _distinctSendersMeta,
          distinctSenders.isAcceptableOrUnknown(
              data['distinct_senders']!, _distinctSendersMeta));
    } else if (isInserting) {
      context.missing(_distinctSendersMeta);
    }
    if (data.containsKey('strangers')) {
      context.handle(_strangersMeta,
          strangers.isAcceptableOrUnknown(data['strangers']!, _strangersMeta));
    } else if (isInserting) {
      context.missing(_strangersMeta);
    }
    if (data.containsKey('hops0')) {
      context.handle(
          _hops0Meta, hops0.isAcceptableOrUnknown(data['hops0']!, _hops0Meta));
    } else if (isInserting) {
      context.missing(_hops0Meta);
    }
    if (data.containsKey('hops1')) {
      context.handle(
          _hops1Meta, hops1.isAcceptableOrUnknown(data['hops1']!, _hops1Meta));
    } else if (isInserting) {
      context.missing(_hops1Meta);
    }
    if (data.containsKey('hops2')) {
      context.handle(
          _hops2Meta, hops2.isAcceptableOrUnknown(data['hops2']!, _hops2Meta));
    } else if (isInserting) {
      context.missing(_hops2Meta);
    }
    if (data.containsKey('hops3')) {
      context.handle(
          _hops3Meta, hops3.isAcceptableOrUnknown(data['hops3']!, _hops3Meta));
    } else if (isInserting) {
      context.missing(_hops3Meta);
    }
    if (data.containsKey('hops4_plus')) {
      context.handle(_hops4PlusMeta,
          hops4Plus.isAcceptableOrUnknown(data['hops4_plus']!, _hops4PlusMeta));
    } else if (isInserting) {
      context.missing(_hops4PlusMeta);
    }
    if (data.containsKey('hops_unknown')) {
      context.handle(
          _hopsUnknownMeta,
          hopsUnknown.isAcceptableOrUnknown(
              data['hops_unknown']!, _hopsUnknownMeta));
    } else if (isInserting) {
      context.missing(_hopsUnknownMeta);
    }
    if (data.containsKey('relayed_pct')) {
      context.handle(
          _relayedPctMeta,
          relayedPct.isAcceptableOrUnknown(
              data['relayed_pct']!, _relayedPctMeta));
    }
    if (data.containsKey('rx_snr_median')) {
      context.handle(
          _rxSnrMedianMeta,
          rxSnrMedian.isAcceptableOrUnknown(
              data['rx_snr_median']!, _rxSnrMedianMeta));
    }
    if (data.containsKey('rx_snr_p10')) {
      context.handle(_rxSnrP10Meta,
          rxSnrP10.isAcceptableOrUnknown(data['rx_snr_p10']!, _rxSnrP10Meta));
    }
    if (data.containsKey('channel_util_pct')) {
      context.handle(
          _channelUtilPctMeta,
          channelUtilPct.isAcceptableOrUnknown(
              data['channel_util_pct']!, _channelUtilPctMeta));
    }
    if (data.containsKey('air_util_tx_pct')) {
      context.handle(
          _airUtilTxPctMeta,
          airUtilTxPct.isAcceptableOrUnknown(
              data['air_util_tx_pct']!, _airUtilTxPctMeta));
    }
    if (data.containsKey('counters_span_s')) {
      context.handle(
          _countersSpanSMeta,
          countersSpanS.isAcceptableOrUnknown(
              data['counters_span_s']!, _countersSpanSMeta));
    }
    if (data.containsKey('packets_rx_delta')) {
      context.handle(
          _packetsRxDeltaMeta,
          packetsRxDelta.isAcceptableOrUnknown(
              data['packets_rx_delta']!, _packetsRxDeltaMeta));
    }
    if (data.containsKey('packets_rx_bad_delta')) {
      context.handle(
          _packetsRxBadDeltaMeta,
          packetsRxBadDelta.isAcceptableOrUnknown(
              data['packets_rx_bad_delta']!, _packetsRxBadDeltaMeta));
    }
    if (data.containsKey('rx_dupe_delta')) {
      context.handle(
          _rxDupeDeltaMeta,
          rxDupeDelta.isAcceptableOrUnknown(
              data['rx_dupe_delta']!, _rxDupeDeltaMeta));
    }
    if (data.containsKey('tx_relay_delta')) {
      context.handle(
          _txRelayDeltaMeta,
          txRelayDelta.isAcceptableOrUnknown(
              data['tx_relay_delta']!, _txRelayDeltaMeta));
    }
    if (data.containsKey('tx_relay_canceled_delta')) {
      context.handle(
          _txRelayCanceledDeltaMeta,
          txRelayCanceledDelta.isAcceptableOrUnknown(
              data['tx_relay_canceled_delta']!, _txRelayCanceledDeltaMeta));
    }
    if (data.containsKey('packets_tx_delta')) {
      context.handle(
          _packetsTxDeltaMeta,
          packetsTxDelta.isAcceptableOrUnknown(
              data['packets_tx_delta']!, _packetsTxDeltaMeta));
    }
    if (data.containsKey('tx_dropped_delta')) {
      context.handle(
          _txDroppedDeltaMeta,
          txDroppedDelta.isAcceptableOrUnknown(
              data['tx_dropped_delta']!, _txDroppedDeltaMeta));
    }
    if (data.containsKey('online_nodes')) {
      context.handle(
          _onlineNodesMeta,
          onlineNodes.isAcceptableOrUnknown(
              data['online_nodes']!, _onlineNodesMeta));
    }
    if (data.containsKey('noise_floor_dbm')) {
      context.handle(
          _noiseFloorDbmMeta,
          noiseFloorDbm.isAcceptableOrUnknown(
              data['noise_floor_dbm']!, _noiseFloorDbmMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BaseLogMinute map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BaseLogMinute(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      logId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}log_id'])!,
      minuteStart: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}minute_start'])!,
      packets: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}packets'])!,
      typesJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}types_json'])!,
      distinctSenders: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}distinct_senders'])!,
      strangers: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}strangers'])!,
      hops0: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hops0'])!,
      hops1: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hops1'])!,
      hops2: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hops2'])!,
      hops3: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hops3'])!,
      hops4Plus: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hops4_plus'])!,
      hopsUnknown: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}hops_unknown'])!,
      relayedPct: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}relayed_pct']),
      rxSnrMedian: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}rx_snr_median']),
      rxSnrP10: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}rx_snr_p10']),
      channelUtilPct: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}channel_util_pct']),
      airUtilTxPct: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}air_util_tx_pct']),
      countersSpanS: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}counters_span_s']),
      packetsRxDelta: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}packets_rx_delta']),
      packetsRxBadDelta: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}packets_rx_bad_delta']),
      rxDupeDelta: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}rx_dupe_delta']),
      txRelayDelta: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}tx_relay_delta']),
      txRelayCanceledDelta: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}tx_relay_canceled_delta']),
      packetsTxDelta: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}packets_tx_delta']),
      txDroppedDelta: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}tx_dropped_delta']),
      onlineNodes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}online_nodes']),
      noiseFloorDbm: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}noise_floor_dbm']),
    );
  }

  @override
  $BaseLogMinutesTable createAlias(String alias) {
    return $BaseLogMinutesTable(attachedDatabase, alias);
  }
}

class BaseLogMinute extends DataClass implements Insertable<BaseLogMinute> {
  final int id;
  final int logId;
  final DateTime minuteStart;
  final int packets;

  /// `{"position": 3, …}` by packet type.
  final String typesJson;
  final int distinctSenders;
  final int strangers;
  final int hops0;
  final int hops1;
  final int hops2;
  final int hops3;
  final int hops4Plus;
  final int hopsUnknown;
  final double? relayedPct;
  final double? rxSnrMedian;
  final double? rxSnrP10;
  final double? channelUtilPct;
  final double? airUtilTxPct;

  /// Counter changes since the previous sample (null: no new sample this
  /// minute, or the node restarted).
  final int? countersSpanS;
  final int? packetsRxDelta;
  final int? packetsRxBadDelta;
  final int? rxDupeDelta;
  final int? txRelayDelta;
  final int? txRelayCanceledDelta;
  final int? packetsTxDelta;
  final int? txDroppedDelta;
  final int? onlineNodes;
  final int? noiseFloorDbm;
  const BaseLogMinute(
      {required this.id,
      required this.logId,
      required this.minuteStart,
      required this.packets,
      required this.typesJson,
      required this.distinctSenders,
      required this.strangers,
      required this.hops0,
      required this.hops1,
      required this.hops2,
      required this.hops3,
      required this.hops4Plus,
      required this.hopsUnknown,
      this.relayedPct,
      this.rxSnrMedian,
      this.rxSnrP10,
      this.channelUtilPct,
      this.airUtilTxPct,
      this.countersSpanS,
      this.packetsRxDelta,
      this.packetsRxBadDelta,
      this.rxDupeDelta,
      this.txRelayDelta,
      this.txRelayCanceledDelta,
      this.packetsTxDelta,
      this.txDroppedDelta,
      this.onlineNodes,
      this.noiseFloorDbm});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['log_id'] = Variable<int>(logId);
    map['minute_start'] = Variable<DateTime>(minuteStart);
    map['packets'] = Variable<int>(packets);
    map['types_json'] = Variable<String>(typesJson);
    map['distinct_senders'] = Variable<int>(distinctSenders);
    map['strangers'] = Variable<int>(strangers);
    map['hops0'] = Variable<int>(hops0);
    map['hops1'] = Variable<int>(hops1);
    map['hops2'] = Variable<int>(hops2);
    map['hops3'] = Variable<int>(hops3);
    map['hops4_plus'] = Variable<int>(hops4Plus);
    map['hops_unknown'] = Variable<int>(hopsUnknown);
    if (!nullToAbsent || relayedPct != null) {
      map['relayed_pct'] = Variable<double>(relayedPct);
    }
    if (!nullToAbsent || rxSnrMedian != null) {
      map['rx_snr_median'] = Variable<double>(rxSnrMedian);
    }
    if (!nullToAbsent || rxSnrP10 != null) {
      map['rx_snr_p10'] = Variable<double>(rxSnrP10);
    }
    if (!nullToAbsent || channelUtilPct != null) {
      map['channel_util_pct'] = Variable<double>(channelUtilPct);
    }
    if (!nullToAbsent || airUtilTxPct != null) {
      map['air_util_tx_pct'] = Variable<double>(airUtilTxPct);
    }
    if (!nullToAbsent || countersSpanS != null) {
      map['counters_span_s'] = Variable<int>(countersSpanS);
    }
    if (!nullToAbsent || packetsRxDelta != null) {
      map['packets_rx_delta'] = Variable<int>(packetsRxDelta);
    }
    if (!nullToAbsent || packetsRxBadDelta != null) {
      map['packets_rx_bad_delta'] = Variable<int>(packetsRxBadDelta);
    }
    if (!nullToAbsent || rxDupeDelta != null) {
      map['rx_dupe_delta'] = Variable<int>(rxDupeDelta);
    }
    if (!nullToAbsent || txRelayDelta != null) {
      map['tx_relay_delta'] = Variable<int>(txRelayDelta);
    }
    if (!nullToAbsent || txRelayCanceledDelta != null) {
      map['tx_relay_canceled_delta'] = Variable<int>(txRelayCanceledDelta);
    }
    if (!nullToAbsent || packetsTxDelta != null) {
      map['packets_tx_delta'] = Variable<int>(packetsTxDelta);
    }
    if (!nullToAbsent || txDroppedDelta != null) {
      map['tx_dropped_delta'] = Variable<int>(txDroppedDelta);
    }
    if (!nullToAbsent || onlineNodes != null) {
      map['online_nodes'] = Variable<int>(onlineNodes);
    }
    if (!nullToAbsent || noiseFloorDbm != null) {
      map['noise_floor_dbm'] = Variable<int>(noiseFloorDbm);
    }
    return map;
  }

  BaseLogMinutesCompanion toCompanion(bool nullToAbsent) {
    return BaseLogMinutesCompanion(
      id: Value(id),
      logId: Value(logId),
      minuteStart: Value(minuteStart),
      packets: Value(packets),
      typesJson: Value(typesJson),
      distinctSenders: Value(distinctSenders),
      strangers: Value(strangers),
      hops0: Value(hops0),
      hops1: Value(hops1),
      hops2: Value(hops2),
      hops3: Value(hops3),
      hops4Plus: Value(hops4Plus),
      hopsUnknown: Value(hopsUnknown),
      relayedPct: relayedPct == null && nullToAbsent
          ? const Value.absent()
          : Value(relayedPct),
      rxSnrMedian: rxSnrMedian == null && nullToAbsent
          ? const Value.absent()
          : Value(rxSnrMedian),
      rxSnrP10: rxSnrP10 == null && nullToAbsent
          ? const Value.absent()
          : Value(rxSnrP10),
      channelUtilPct: channelUtilPct == null && nullToAbsent
          ? const Value.absent()
          : Value(channelUtilPct),
      airUtilTxPct: airUtilTxPct == null && nullToAbsent
          ? const Value.absent()
          : Value(airUtilTxPct),
      countersSpanS: countersSpanS == null && nullToAbsent
          ? const Value.absent()
          : Value(countersSpanS),
      packetsRxDelta: packetsRxDelta == null && nullToAbsent
          ? const Value.absent()
          : Value(packetsRxDelta),
      packetsRxBadDelta: packetsRxBadDelta == null && nullToAbsent
          ? const Value.absent()
          : Value(packetsRxBadDelta),
      rxDupeDelta: rxDupeDelta == null && nullToAbsent
          ? const Value.absent()
          : Value(rxDupeDelta),
      txRelayDelta: txRelayDelta == null && nullToAbsent
          ? const Value.absent()
          : Value(txRelayDelta),
      txRelayCanceledDelta: txRelayCanceledDelta == null && nullToAbsent
          ? const Value.absent()
          : Value(txRelayCanceledDelta),
      packetsTxDelta: packetsTxDelta == null && nullToAbsent
          ? const Value.absent()
          : Value(packetsTxDelta),
      txDroppedDelta: txDroppedDelta == null && nullToAbsent
          ? const Value.absent()
          : Value(txDroppedDelta),
      onlineNodes: onlineNodes == null && nullToAbsent
          ? const Value.absent()
          : Value(onlineNodes),
      noiseFloorDbm: noiseFloorDbm == null && nullToAbsent
          ? const Value.absent()
          : Value(noiseFloorDbm),
    );
  }

  factory BaseLogMinute.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BaseLogMinute(
      id: serializer.fromJson<int>(json['id']),
      logId: serializer.fromJson<int>(json['logId']),
      minuteStart: serializer.fromJson<DateTime>(json['minuteStart']),
      packets: serializer.fromJson<int>(json['packets']),
      typesJson: serializer.fromJson<String>(json['typesJson']),
      distinctSenders: serializer.fromJson<int>(json['distinctSenders']),
      strangers: serializer.fromJson<int>(json['strangers']),
      hops0: serializer.fromJson<int>(json['hops0']),
      hops1: serializer.fromJson<int>(json['hops1']),
      hops2: serializer.fromJson<int>(json['hops2']),
      hops3: serializer.fromJson<int>(json['hops3']),
      hops4Plus: serializer.fromJson<int>(json['hops4Plus']),
      hopsUnknown: serializer.fromJson<int>(json['hopsUnknown']),
      relayedPct: serializer.fromJson<double?>(json['relayedPct']),
      rxSnrMedian: serializer.fromJson<double?>(json['rxSnrMedian']),
      rxSnrP10: serializer.fromJson<double?>(json['rxSnrP10']),
      channelUtilPct: serializer.fromJson<double?>(json['channelUtilPct']),
      airUtilTxPct: serializer.fromJson<double?>(json['airUtilTxPct']),
      countersSpanS: serializer.fromJson<int?>(json['countersSpanS']),
      packetsRxDelta: serializer.fromJson<int?>(json['packetsRxDelta']),
      packetsRxBadDelta: serializer.fromJson<int?>(json['packetsRxBadDelta']),
      rxDupeDelta: serializer.fromJson<int?>(json['rxDupeDelta']),
      txRelayDelta: serializer.fromJson<int?>(json['txRelayDelta']),
      txRelayCanceledDelta:
          serializer.fromJson<int?>(json['txRelayCanceledDelta']),
      packetsTxDelta: serializer.fromJson<int?>(json['packetsTxDelta']),
      txDroppedDelta: serializer.fromJson<int?>(json['txDroppedDelta']),
      onlineNodes: serializer.fromJson<int?>(json['onlineNodes']),
      noiseFloorDbm: serializer.fromJson<int?>(json['noiseFloorDbm']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'logId': serializer.toJson<int>(logId),
      'minuteStart': serializer.toJson<DateTime>(minuteStart),
      'packets': serializer.toJson<int>(packets),
      'typesJson': serializer.toJson<String>(typesJson),
      'distinctSenders': serializer.toJson<int>(distinctSenders),
      'strangers': serializer.toJson<int>(strangers),
      'hops0': serializer.toJson<int>(hops0),
      'hops1': serializer.toJson<int>(hops1),
      'hops2': serializer.toJson<int>(hops2),
      'hops3': serializer.toJson<int>(hops3),
      'hops4Plus': serializer.toJson<int>(hops4Plus),
      'hopsUnknown': serializer.toJson<int>(hopsUnknown),
      'relayedPct': serializer.toJson<double?>(relayedPct),
      'rxSnrMedian': serializer.toJson<double?>(rxSnrMedian),
      'rxSnrP10': serializer.toJson<double?>(rxSnrP10),
      'channelUtilPct': serializer.toJson<double?>(channelUtilPct),
      'airUtilTxPct': serializer.toJson<double?>(airUtilTxPct),
      'countersSpanS': serializer.toJson<int?>(countersSpanS),
      'packetsRxDelta': serializer.toJson<int?>(packetsRxDelta),
      'packetsRxBadDelta': serializer.toJson<int?>(packetsRxBadDelta),
      'rxDupeDelta': serializer.toJson<int?>(rxDupeDelta),
      'txRelayDelta': serializer.toJson<int?>(txRelayDelta),
      'txRelayCanceledDelta': serializer.toJson<int?>(txRelayCanceledDelta),
      'packetsTxDelta': serializer.toJson<int?>(packetsTxDelta),
      'txDroppedDelta': serializer.toJson<int?>(txDroppedDelta),
      'onlineNodes': serializer.toJson<int?>(onlineNodes),
      'noiseFloorDbm': serializer.toJson<int?>(noiseFloorDbm),
    };
  }

  BaseLogMinute copyWith(
          {int? id,
          int? logId,
          DateTime? minuteStart,
          int? packets,
          String? typesJson,
          int? distinctSenders,
          int? strangers,
          int? hops0,
          int? hops1,
          int? hops2,
          int? hops3,
          int? hops4Plus,
          int? hopsUnknown,
          Value<double?> relayedPct = const Value.absent(),
          Value<double?> rxSnrMedian = const Value.absent(),
          Value<double?> rxSnrP10 = const Value.absent(),
          Value<double?> channelUtilPct = const Value.absent(),
          Value<double?> airUtilTxPct = const Value.absent(),
          Value<int?> countersSpanS = const Value.absent(),
          Value<int?> packetsRxDelta = const Value.absent(),
          Value<int?> packetsRxBadDelta = const Value.absent(),
          Value<int?> rxDupeDelta = const Value.absent(),
          Value<int?> txRelayDelta = const Value.absent(),
          Value<int?> txRelayCanceledDelta = const Value.absent(),
          Value<int?> packetsTxDelta = const Value.absent(),
          Value<int?> txDroppedDelta = const Value.absent(),
          Value<int?> onlineNodes = const Value.absent(),
          Value<int?> noiseFloorDbm = const Value.absent()}) =>
      BaseLogMinute(
        id: id ?? this.id,
        logId: logId ?? this.logId,
        minuteStart: minuteStart ?? this.minuteStart,
        packets: packets ?? this.packets,
        typesJson: typesJson ?? this.typesJson,
        distinctSenders: distinctSenders ?? this.distinctSenders,
        strangers: strangers ?? this.strangers,
        hops0: hops0 ?? this.hops0,
        hops1: hops1 ?? this.hops1,
        hops2: hops2 ?? this.hops2,
        hops3: hops3 ?? this.hops3,
        hops4Plus: hops4Plus ?? this.hops4Plus,
        hopsUnknown: hopsUnknown ?? this.hopsUnknown,
        relayedPct: relayedPct.present ? relayedPct.value : this.relayedPct,
        rxSnrMedian: rxSnrMedian.present ? rxSnrMedian.value : this.rxSnrMedian,
        rxSnrP10: rxSnrP10.present ? rxSnrP10.value : this.rxSnrP10,
        channelUtilPct:
            channelUtilPct.present ? channelUtilPct.value : this.channelUtilPct,
        airUtilTxPct:
            airUtilTxPct.present ? airUtilTxPct.value : this.airUtilTxPct,
        countersSpanS:
            countersSpanS.present ? countersSpanS.value : this.countersSpanS,
        packetsRxDelta:
            packetsRxDelta.present ? packetsRxDelta.value : this.packetsRxDelta,
        packetsRxBadDelta: packetsRxBadDelta.present
            ? packetsRxBadDelta.value
            : this.packetsRxBadDelta,
        rxDupeDelta: rxDupeDelta.present ? rxDupeDelta.value : this.rxDupeDelta,
        txRelayDelta:
            txRelayDelta.present ? txRelayDelta.value : this.txRelayDelta,
        txRelayCanceledDelta: txRelayCanceledDelta.present
            ? txRelayCanceledDelta.value
            : this.txRelayCanceledDelta,
        packetsTxDelta:
            packetsTxDelta.present ? packetsTxDelta.value : this.packetsTxDelta,
        txDroppedDelta:
            txDroppedDelta.present ? txDroppedDelta.value : this.txDroppedDelta,
        onlineNodes: onlineNodes.present ? onlineNodes.value : this.onlineNodes,
        noiseFloorDbm:
            noiseFloorDbm.present ? noiseFloorDbm.value : this.noiseFloorDbm,
      );
  BaseLogMinute copyWithCompanion(BaseLogMinutesCompanion data) {
    return BaseLogMinute(
      id: data.id.present ? data.id.value : this.id,
      logId: data.logId.present ? data.logId.value : this.logId,
      minuteStart:
          data.minuteStart.present ? data.minuteStart.value : this.minuteStart,
      packets: data.packets.present ? data.packets.value : this.packets,
      typesJson: data.typesJson.present ? data.typesJson.value : this.typesJson,
      distinctSenders: data.distinctSenders.present
          ? data.distinctSenders.value
          : this.distinctSenders,
      strangers: data.strangers.present ? data.strangers.value : this.strangers,
      hops0: data.hops0.present ? data.hops0.value : this.hops0,
      hops1: data.hops1.present ? data.hops1.value : this.hops1,
      hops2: data.hops2.present ? data.hops2.value : this.hops2,
      hops3: data.hops3.present ? data.hops3.value : this.hops3,
      hops4Plus: data.hops4Plus.present ? data.hops4Plus.value : this.hops4Plus,
      hopsUnknown:
          data.hopsUnknown.present ? data.hopsUnknown.value : this.hopsUnknown,
      relayedPct:
          data.relayedPct.present ? data.relayedPct.value : this.relayedPct,
      rxSnrMedian:
          data.rxSnrMedian.present ? data.rxSnrMedian.value : this.rxSnrMedian,
      rxSnrP10: data.rxSnrP10.present ? data.rxSnrP10.value : this.rxSnrP10,
      channelUtilPct: data.channelUtilPct.present
          ? data.channelUtilPct.value
          : this.channelUtilPct,
      airUtilTxPct: data.airUtilTxPct.present
          ? data.airUtilTxPct.value
          : this.airUtilTxPct,
      countersSpanS: data.countersSpanS.present
          ? data.countersSpanS.value
          : this.countersSpanS,
      packetsRxDelta: data.packetsRxDelta.present
          ? data.packetsRxDelta.value
          : this.packetsRxDelta,
      packetsRxBadDelta: data.packetsRxBadDelta.present
          ? data.packetsRxBadDelta.value
          : this.packetsRxBadDelta,
      rxDupeDelta:
          data.rxDupeDelta.present ? data.rxDupeDelta.value : this.rxDupeDelta,
      txRelayDelta: data.txRelayDelta.present
          ? data.txRelayDelta.value
          : this.txRelayDelta,
      txRelayCanceledDelta: data.txRelayCanceledDelta.present
          ? data.txRelayCanceledDelta.value
          : this.txRelayCanceledDelta,
      packetsTxDelta: data.packetsTxDelta.present
          ? data.packetsTxDelta.value
          : this.packetsTxDelta,
      txDroppedDelta: data.txDroppedDelta.present
          ? data.txDroppedDelta.value
          : this.txDroppedDelta,
      onlineNodes:
          data.onlineNodes.present ? data.onlineNodes.value : this.onlineNodes,
      noiseFloorDbm: data.noiseFloorDbm.present
          ? data.noiseFloorDbm.value
          : this.noiseFloorDbm,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BaseLogMinute(')
          ..write('id: $id, ')
          ..write('logId: $logId, ')
          ..write('minuteStart: $minuteStart, ')
          ..write('packets: $packets, ')
          ..write('typesJson: $typesJson, ')
          ..write('distinctSenders: $distinctSenders, ')
          ..write('strangers: $strangers, ')
          ..write('hops0: $hops0, ')
          ..write('hops1: $hops1, ')
          ..write('hops2: $hops2, ')
          ..write('hops3: $hops3, ')
          ..write('hops4Plus: $hops4Plus, ')
          ..write('hopsUnknown: $hopsUnknown, ')
          ..write('relayedPct: $relayedPct, ')
          ..write('rxSnrMedian: $rxSnrMedian, ')
          ..write('rxSnrP10: $rxSnrP10, ')
          ..write('channelUtilPct: $channelUtilPct, ')
          ..write('airUtilTxPct: $airUtilTxPct, ')
          ..write('countersSpanS: $countersSpanS, ')
          ..write('packetsRxDelta: $packetsRxDelta, ')
          ..write('packetsRxBadDelta: $packetsRxBadDelta, ')
          ..write('rxDupeDelta: $rxDupeDelta, ')
          ..write('txRelayDelta: $txRelayDelta, ')
          ..write('txRelayCanceledDelta: $txRelayCanceledDelta, ')
          ..write('packetsTxDelta: $packetsTxDelta, ')
          ..write('txDroppedDelta: $txDroppedDelta, ')
          ..write('onlineNodes: $onlineNodes, ')
          ..write('noiseFloorDbm: $noiseFloorDbm')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        logId,
        minuteStart,
        packets,
        typesJson,
        distinctSenders,
        strangers,
        hops0,
        hops1,
        hops2,
        hops3,
        hops4Plus,
        hopsUnknown,
        relayedPct,
        rxSnrMedian,
        rxSnrP10,
        channelUtilPct,
        airUtilTxPct,
        countersSpanS,
        packetsRxDelta,
        packetsRxBadDelta,
        rxDupeDelta,
        txRelayDelta,
        txRelayCanceledDelta,
        packetsTxDelta,
        txDroppedDelta,
        onlineNodes,
        noiseFloorDbm
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BaseLogMinute &&
          other.id == this.id &&
          other.logId == this.logId &&
          other.minuteStart == this.minuteStart &&
          other.packets == this.packets &&
          other.typesJson == this.typesJson &&
          other.distinctSenders == this.distinctSenders &&
          other.strangers == this.strangers &&
          other.hops0 == this.hops0 &&
          other.hops1 == this.hops1 &&
          other.hops2 == this.hops2 &&
          other.hops3 == this.hops3 &&
          other.hops4Plus == this.hops4Plus &&
          other.hopsUnknown == this.hopsUnknown &&
          other.relayedPct == this.relayedPct &&
          other.rxSnrMedian == this.rxSnrMedian &&
          other.rxSnrP10 == this.rxSnrP10 &&
          other.channelUtilPct == this.channelUtilPct &&
          other.airUtilTxPct == this.airUtilTxPct &&
          other.countersSpanS == this.countersSpanS &&
          other.packetsRxDelta == this.packetsRxDelta &&
          other.packetsRxBadDelta == this.packetsRxBadDelta &&
          other.rxDupeDelta == this.rxDupeDelta &&
          other.txRelayDelta == this.txRelayDelta &&
          other.txRelayCanceledDelta == this.txRelayCanceledDelta &&
          other.packetsTxDelta == this.packetsTxDelta &&
          other.txDroppedDelta == this.txDroppedDelta &&
          other.onlineNodes == this.onlineNodes &&
          other.noiseFloorDbm == this.noiseFloorDbm);
}

class BaseLogMinutesCompanion extends UpdateCompanion<BaseLogMinute> {
  final Value<int> id;
  final Value<int> logId;
  final Value<DateTime> minuteStart;
  final Value<int> packets;
  final Value<String> typesJson;
  final Value<int> distinctSenders;
  final Value<int> strangers;
  final Value<int> hops0;
  final Value<int> hops1;
  final Value<int> hops2;
  final Value<int> hops3;
  final Value<int> hops4Plus;
  final Value<int> hopsUnknown;
  final Value<double?> relayedPct;
  final Value<double?> rxSnrMedian;
  final Value<double?> rxSnrP10;
  final Value<double?> channelUtilPct;
  final Value<double?> airUtilTxPct;
  final Value<int?> countersSpanS;
  final Value<int?> packetsRxDelta;
  final Value<int?> packetsRxBadDelta;
  final Value<int?> rxDupeDelta;
  final Value<int?> txRelayDelta;
  final Value<int?> txRelayCanceledDelta;
  final Value<int?> packetsTxDelta;
  final Value<int?> txDroppedDelta;
  final Value<int?> onlineNodes;
  final Value<int?> noiseFloorDbm;
  const BaseLogMinutesCompanion({
    this.id = const Value.absent(),
    this.logId = const Value.absent(),
    this.minuteStart = const Value.absent(),
    this.packets = const Value.absent(),
    this.typesJson = const Value.absent(),
    this.distinctSenders = const Value.absent(),
    this.strangers = const Value.absent(),
    this.hops0 = const Value.absent(),
    this.hops1 = const Value.absent(),
    this.hops2 = const Value.absent(),
    this.hops3 = const Value.absent(),
    this.hops4Plus = const Value.absent(),
    this.hopsUnknown = const Value.absent(),
    this.relayedPct = const Value.absent(),
    this.rxSnrMedian = const Value.absent(),
    this.rxSnrP10 = const Value.absent(),
    this.channelUtilPct = const Value.absent(),
    this.airUtilTxPct = const Value.absent(),
    this.countersSpanS = const Value.absent(),
    this.packetsRxDelta = const Value.absent(),
    this.packetsRxBadDelta = const Value.absent(),
    this.rxDupeDelta = const Value.absent(),
    this.txRelayDelta = const Value.absent(),
    this.txRelayCanceledDelta = const Value.absent(),
    this.packetsTxDelta = const Value.absent(),
    this.txDroppedDelta = const Value.absent(),
    this.onlineNodes = const Value.absent(),
    this.noiseFloorDbm = const Value.absent(),
  });
  BaseLogMinutesCompanion.insert({
    this.id = const Value.absent(),
    required int logId,
    required DateTime minuteStart,
    required int packets,
    this.typesJson = const Value.absent(),
    required int distinctSenders,
    required int strangers,
    required int hops0,
    required int hops1,
    required int hops2,
    required int hops3,
    required int hops4Plus,
    required int hopsUnknown,
    this.relayedPct = const Value.absent(),
    this.rxSnrMedian = const Value.absent(),
    this.rxSnrP10 = const Value.absent(),
    this.channelUtilPct = const Value.absent(),
    this.airUtilTxPct = const Value.absent(),
    this.countersSpanS = const Value.absent(),
    this.packetsRxDelta = const Value.absent(),
    this.packetsRxBadDelta = const Value.absent(),
    this.rxDupeDelta = const Value.absent(),
    this.txRelayDelta = const Value.absent(),
    this.txRelayCanceledDelta = const Value.absent(),
    this.packetsTxDelta = const Value.absent(),
    this.txDroppedDelta = const Value.absent(),
    this.onlineNodes = const Value.absent(),
    this.noiseFloorDbm = const Value.absent(),
  })  : logId = Value(logId),
        minuteStart = Value(minuteStart),
        packets = Value(packets),
        distinctSenders = Value(distinctSenders),
        strangers = Value(strangers),
        hops0 = Value(hops0),
        hops1 = Value(hops1),
        hops2 = Value(hops2),
        hops3 = Value(hops3),
        hops4Plus = Value(hops4Plus),
        hopsUnknown = Value(hopsUnknown);
  static Insertable<BaseLogMinute> custom({
    Expression<int>? id,
    Expression<int>? logId,
    Expression<DateTime>? minuteStart,
    Expression<int>? packets,
    Expression<String>? typesJson,
    Expression<int>? distinctSenders,
    Expression<int>? strangers,
    Expression<int>? hops0,
    Expression<int>? hops1,
    Expression<int>? hops2,
    Expression<int>? hops3,
    Expression<int>? hops4Plus,
    Expression<int>? hopsUnknown,
    Expression<double>? relayedPct,
    Expression<double>? rxSnrMedian,
    Expression<double>? rxSnrP10,
    Expression<double>? channelUtilPct,
    Expression<double>? airUtilTxPct,
    Expression<int>? countersSpanS,
    Expression<int>? packetsRxDelta,
    Expression<int>? packetsRxBadDelta,
    Expression<int>? rxDupeDelta,
    Expression<int>? txRelayDelta,
    Expression<int>? txRelayCanceledDelta,
    Expression<int>? packetsTxDelta,
    Expression<int>? txDroppedDelta,
    Expression<int>? onlineNodes,
    Expression<int>? noiseFloorDbm,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (logId != null) 'log_id': logId,
      if (minuteStart != null) 'minute_start': minuteStart,
      if (packets != null) 'packets': packets,
      if (typesJson != null) 'types_json': typesJson,
      if (distinctSenders != null) 'distinct_senders': distinctSenders,
      if (strangers != null) 'strangers': strangers,
      if (hops0 != null) 'hops0': hops0,
      if (hops1 != null) 'hops1': hops1,
      if (hops2 != null) 'hops2': hops2,
      if (hops3 != null) 'hops3': hops3,
      if (hops4Plus != null) 'hops4_plus': hops4Plus,
      if (hopsUnknown != null) 'hops_unknown': hopsUnknown,
      if (relayedPct != null) 'relayed_pct': relayedPct,
      if (rxSnrMedian != null) 'rx_snr_median': rxSnrMedian,
      if (rxSnrP10 != null) 'rx_snr_p10': rxSnrP10,
      if (channelUtilPct != null) 'channel_util_pct': channelUtilPct,
      if (airUtilTxPct != null) 'air_util_tx_pct': airUtilTxPct,
      if (countersSpanS != null) 'counters_span_s': countersSpanS,
      if (packetsRxDelta != null) 'packets_rx_delta': packetsRxDelta,
      if (packetsRxBadDelta != null) 'packets_rx_bad_delta': packetsRxBadDelta,
      if (rxDupeDelta != null) 'rx_dupe_delta': rxDupeDelta,
      if (txRelayDelta != null) 'tx_relay_delta': txRelayDelta,
      if (txRelayCanceledDelta != null)
        'tx_relay_canceled_delta': txRelayCanceledDelta,
      if (packetsTxDelta != null) 'packets_tx_delta': packetsTxDelta,
      if (txDroppedDelta != null) 'tx_dropped_delta': txDroppedDelta,
      if (onlineNodes != null) 'online_nodes': onlineNodes,
      if (noiseFloorDbm != null) 'noise_floor_dbm': noiseFloorDbm,
    });
  }

  BaseLogMinutesCompanion copyWith(
      {Value<int>? id,
      Value<int>? logId,
      Value<DateTime>? minuteStart,
      Value<int>? packets,
      Value<String>? typesJson,
      Value<int>? distinctSenders,
      Value<int>? strangers,
      Value<int>? hops0,
      Value<int>? hops1,
      Value<int>? hops2,
      Value<int>? hops3,
      Value<int>? hops4Plus,
      Value<int>? hopsUnknown,
      Value<double?>? relayedPct,
      Value<double?>? rxSnrMedian,
      Value<double?>? rxSnrP10,
      Value<double?>? channelUtilPct,
      Value<double?>? airUtilTxPct,
      Value<int?>? countersSpanS,
      Value<int?>? packetsRxDelta,
      Value<int?>? packetsRxBadDelta,
      Value<int?>? rxDupeDelta,
      Value<int?>? txRelayDelta,
      Value<int?>? txRelayCanceledDelta,
      Value<int?>? packetsTxDelta,
      Value<int?>? txDroppedDelta,
      Value<int?>? onlineNodes,
      Value<int?>? noiseFloorDbm}) {
    return BaseLogMinutesCompanion(
      id: id ?? this.id,
      logId: logId ?? this.logId,
      minuteStart: minuteStart ?? this.minuteStart,
      packets: packets ?? this.packets,
      typesJson: typesJson ?? this.typesJson,
      distinctSenders: distinctSenders ?? this.distinctSenders,
      strangers: strangers ?? this.strangers,
      hops0: hops0 ?? this.hops0,
      hops1: hops1 ?? this.hops1,
      hops2: hops2 ?? this.hops2,
      hops3: hops3 ?? this.hops3,
      hops4Plus: hops4Plus ?? this.hops4Plus,
      hopsUnknown: hopsUnknown ?? this.hopsUnknown,
      relayedPct: relayedPct ?? this.relayedPct,
      rxSnrMedian: rxSnrMedian ?? this.rxSnrMedian,
      rxSnrP10: rxSnrP10 ?? this.rxSnrP10,
      channelUtilPct: channelUtilPct ?? this.channelUtilPct,
      airUtilTxPct: airUtilTxPct ?? this.airUtilTxPct,
      countersSpanS: countersSpanS ?? this.countersSpanS,
      packetsRxDelta: packetsRxDelta ?? this.packetsRxDelta,
      packetsRxBadDelta: packetsRxBadDelta ?? this.packetsRxBadDelta,
      rxDupeDelta: rxDupeDelta ?? this.rxDupeDelta,
      txRelayDelta: txRelayDelta ?? this.txRelayDelta,
      txRelayCanceledDelta: txRelayCanceledDelta ?? this.txRelayCanceledDelta,
      packetsTxDelta: packetsTxDelta ?? this.packetsTxDelta,
      txDroppedDelta: txDroppedDelta ?? this.txDroppedDelta,
      onlineNodes: onlineNodes ?? this.onlineNodes,
      noiseFloorDbm: noiseFloorDbm ?? this.noiseFloorDbm,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (logId.present) {
      map['log_id'] = Variable<int>(logId.value);
    }
    if (minuteStart.present) {
      map['minute_start'] = Variable<DateTime>(minuteStart.value);
    }
    if (packets.present) {
      map['packets'] = Variable<int>(packets.value);
    }
    if (typesJson.present) {
      map['types_json'] = Variable<String>(typesJson.value);
    }
    if (distinctSenders.present) {
      map['distinct_senders'] = Variable<int>(distinctSenders.value);
    }
    if (strangers.present) {
      map['strangers'] = Variable<int>(strangers.value);
    }
    if (hops0.present) {
      map['hops0'] = Variable<int>(hops0.value);
    }
    if (hops1.present) {
      map['hops1'] = Variable<int>(hops1.value);
    }
    if (hops2.present) {
      map['hops2'] = Variable<int>(hops2.value);
    }
    if (hops3.present) {
      map['hops3'] = Variable<int>(hops3.value);
    }
    if (hops4Plus.present) {
      map['hops4_plus'] = Variable<int>(hops4Plus.value);
    }
    if (hopsUnknown.present) {
      map['hops_unknown'] = Variable<int>(hopsUnknown.value);
    }
    if (relayedPct.present) {
      map['relayed_pct'] = Variable<double>(relayedPct.value);
    }
    if (rxSnrMedian.present) {
      map['rx_snr_median'] = Variable<double>(rxSnrMedian.value);
    }
    if (rxSnrP10.present) {
      map['rx_snr_p10'] = Variable<double>(rxSnrP10.value);
    }
    if (channelUtilPct.present) {
      map['channel_util_pct'] = Variable<double>(channelUtilPct.value);
    }
    if (airUtilTxPct.present) {
      map['air_util_tx_pct'] = Variable<double>(airUtilTxPct.value);
    }
    if (countersSpanS.present) {
      map['counters_span_s'] = Variable<int>(countersSpanS.value);
    }
    if (packetsRxDelta.present) {
      map['packets_rx_delta'] = Variable<int>(packetsRxDelta.value);
    }
    if (packetsRxBadDelta.present) {
      map['packets_rx_bad_delta'] = Variable<int>(packetsRxBadDelta.value);
    }
    if (rxDupeDelta.present) {
      map['rx_dupe_delta'] = Variable<int>(rxDupeDelta.value);
    }
    if (txRelayDelta.present) {
      map['tx_relay_delta'] = Variable<int>(txRelayDelta.value);
    }
    if (txRelayCanceledDelta.present) {
      map['tx_relay_canceled_delta'] =
          Variable<int>(txRelayCanceledDelta.value);
    }
    if (packetsTxDelta.present) {
      map['packets_tx_delta'] = Variable<int>(packetsTxDelta.value);
    }
    if (txDroppedDelta.present) {
      map['tx_dropped_delta'] = Variable<int>(txDroppedDelta.value);
    }
    if (onlineNodes.present) {
      map['online_nodes'] = Variable<int>(onlineNodes.value);
    }
    if (noiseFloorDbm.present) {
      map['noise_floor_dbm'] = Variable<int>(noiseFloorDbm.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BaseLogMinutesCompanion(')
          ..write('id: $id, ')
          ..write('logId: $logId, ')
          ..write('minuteStart: $minuteStart, ')
          ..write('packets: $packets, ')
          ..write('typesJson: $typesJson, ')
          ..write('distinctSenders: $distinctSenders, ')
          ..write('strangers: $strangers, ')
          ..write('hops0: $hops0, ')
          ..write('hops1: $hops1, ')
          ..write('hops2: $hops2, ')
          ..write('hops3: $hops3, ')
          ..write('hops4Plus: $hops4Plus, ')
          ..write('hopsUnknown: $hopsUnknown, ')
          ..write('relayedPct: $relayedPct, ')
          ..write('rxSnrMedian: $rxSnrMedian, ')
          ..write('rxSnrP10: $rxSnrP10, ')
          ..write('channelUtilPct: $channelUtilPct, ')
          ..write('airUtilTxPct: $airUtilTxPct, ')
          ..write('countersSpanS: $countersSpanS, ')
          ..write('packetsRxDelta: $packetsRxDelta, ')
          ..write('packetsRxBadDelta: $packetsRxBadDelta, ')
          ..write('rxDupeDelta: $rxDupeDelta, ')
          ..write('txRelayDelta: $txRelayDelta, ')
          ..write('txRelayCanceledDelta: $txRelayCanceledDelta, ')
          ..write('packetsTxDelta: $packetsTxDelta, ')
          ..write('txDroppedDelta: $txDroppedDelta, ')
          ..write('onlineNodes: $onlineNodes, ')
          ..write('noiseFloorDbm: $noiseFloorDbm')
          ..write(')'))
        .toString();
  }
}

class $TrackPointsTable extends TrackPoints
    with TableInfo<$TrackPointsTable, TrackPoint> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrackPointsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _sessionIdMeta =
      const VerificationMeta('sessionId');
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
      'session_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES sessions (id)'));
  static const VerificationMeta _timestampMeta =
      const VerificationMeta('timestamp');
  @override
  late final GeneratedColumn<DateTime> timestamp = GeneratedColumn<DateTime>(
      'timestamp', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
      'lat', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _lonMeta = const VerificationMeta('lon');
  @override
  late final GeneratedColumn<double> lon = GeneratedColumn<double>(
      'lon', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _accuracyMMeta =
      const VerificationMeta('accuracyM');
  @override
  late final GeneratedColumn<double> accuracyM = GeneratedColumn<double>(
      'accuracy_m', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [id, sessionId, timestamp, lat, lon, accuracyM];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'track_points';
  @override
  VerificationContext validateIntegrity(Insertable<TrackPoint> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(_sessionIdMeta,
          sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta));
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(_timestampMeta,
          timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta));
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('lat')) {
      context.handle(
          _latMeta, lat.isAcceptableOrUnknown(data['lat']!, _latMeta));
    } else if (isInserting) {
      context.missing(_latMeta);
    }
    if (data.containsKey('lon')) {
      context.handle(
          _lonMeta, lon.isAcceptableOrUnknown(data['lon']!, _lonMeta));
    } else if (isInserting) {
      context.missing(_lonMeta);
    }
    if (data.containsKey('accuracy_m')) {
      context.handle(_accuracyMMeta,
          accuracyM.isAcceptableOrUnknown(data['accuracy_m']!, _accuracyMMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TrackPoint map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrackPoint(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sessionId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}session_id'])!,
      timestamp: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}timestamp'])!,
      lat: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}lat'])!,
      lon: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}lon'])!,
      accuracyM: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}accuracy_m']),
    );
  }

  @override
  $TrackPointsTable createAlias(String alias) {
    return $TrackPointsTable(attachedDatabase, alias);
  }
}

class TrackPoint extends DataClass implements Insertable<TrackPoint> {
  final int id;
  final int sessionId;
  final DateTime timestamp;
  final double lat;
  final double lon;

  /// Horizontal accuracy (m) the phone reported; null when unknown.
  final double? accuracyM;
  const TrackPoint(
      {required this.id,
      required this.sessionId,
      required this.timestamp,
      required this.lat,
      required this.lon,
      this.accuracyM});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_id'] = Variable<int>(sessionId);
    map['timestamp'] = Variable<DateTime>(timestamp);
    map['lat'] = Variable<double>(lat);
    map['lon'] = Variable<double>(lon);
    if (!nullToAbsent || accuracyM != null) {
      map['accuracy_m'] = Variable<double>(accuracyM);
    }
    return map;
  }

  TrackPointsCompanion toCompanion(bool nullToAbsent) {
    return TrackPointsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      timestamp: Value(timestamp),
      lat: Value(lat),
      lon: Value(lon),
      accuracyM: accuracyM == null && nullToAbsent
          ? const Value.absent()
          : Value(accuracyM),
    );
  }

  factory TrackPoint.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrackPoint(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      timestamp: serializer.fromJson<DateTime>(json['timestamp']),
      lat: serializer.fromJson<double>(json['lat']),
      lon: serializer.fromJson<double>(json['lon']),
      accuracyM: serializer.fromJson<double?>(json['accuracyM']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<int>(sessionId),
      'timestamp': serializer.toJson<DateTime>(timestamp),
      'lat': serializer.toJson<double>(lat),
      'lon': serializer.toJson<double>(lon),
      'accuracyM': serializer.toJson<double?>(accuracyM),
    };
  }

  TrackPoint copyWith(
          {int? id,
          int? sessionId,
          DateTime? timestamp,
          double? lat,
          double? lon,
          Value<double?> accuracyM = const Value.absent()}) =>
      TrackPoint(
        id: id ?? this.id,
        sessionId: sessionId ?? this.sessionId,
        timestamp: timestamp ?? this.timestamp,
        lat: lat ?? this.lat,
        lon: lon ?? this.lon,
        accuracyM: accuracyM.present ? accuracyM.value : this.accuracyM,
      );
  TrackPoint copyWithCompanion(TrackPointsCompanion data) {
    return TrackPoint(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      lat: data.lat.present ? data.lat.value : this.lat,
      lon: data.lon.present ? data.lon.value : this.lon,
      accuracyM: data.accuracyM.present ? data.accuracyM.value : this.accuracyM,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrackPoint(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('timestamp: $timestamp, ')
          ..write('lat: $lat, ')
          ..write('lon: $lon, ')
          ..write('accuracyM: $accuracyM')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, sessionId, timestamp, lat, lon, accuracyM);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrackPoint &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.timestamp == this.timestamp &&
          other.lat == this.lat &&
          other.lon == this.lon &&
          other.accuracyM == this.accuracyM);
}

class TrackPointsCompanion extends UpdateCompanion<TrackPoint> {
  final Value<int> id;
  final Value<int> sessionId;
  final Value<DateTime> timestamp;
  final Value<double> lat;
  final Value<double> lon;
  final Value<double?> accuracyM;
  const TrackPointsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.lat = const Value.absent(),
    this.lon = const Value.absent(),
    this.accuracyM = const Value.absent(),
  });
  TrackPointsCompanion.insert({
    this.id = const Value.absent(),
    required int sessionId,
    required DateTime timestamp,
    required double lat,
    required double lon,
    this.accuracyM = const Value.absent(),
  })  : sessionId = Value(sessionId),
        timestamp = Value(timestamp),
        lat = Value(lat),
        lon = Value(lon);
  static Insertable<TrackPoint> custom({
    Expression<int>? id,
    Expression<int>? sessionId,
    Expression<DateTime>? timestamp,
    Expression<double>? lat,
    Expression<double>? lon,
    Expression<double>? accuracyM,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (timestamp != null) 'timestamp': timestamp,
      if (lat != null) 'lat': lat,
      if (lon != null) 'lon': lon,
      if (accuracyM != null) 'accuracy_m': accuracyM,
    });
  }

  TrackPointsCompanion copyWith(
      {Value<int>? id,
      Value<int>? sessionId,
      Value<DateTime>? timestamp,
      Value<double>? lat,
      Value<double>? lon,
      Value<double?>? accuracyM}) {
    return TrackPointsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      timestamp: timestamp ?? this.timestamp,
      lat: lat ?? this.lat,
      lon: lon ?? this.lon,
      accuracyM: accuracyM ?? this.accuracyM,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<DateTime>(timestamp.value);
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (lon.present) {
      map['lon'] = Variable<double>(lon.value);
    }
    if (accuracyM.present) {
      map['accuracy_m'] = Variable<double>(accuracyM.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrackPointsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('timestamp: $timestamp, ')
          ..write('lat: $lat, ')
          ..write('lon: $lon, ')
          ..write('accuracyM: $accuracyM')
          ..write(')'))
        .toString();
  }
}

class $SessionLinkGapsTable extends SessionLinkGaps
    with TableInfo<$SessionLinkGapsTable, SessionLinkGap> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionLinkGapsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _sessionIdMeta =
      const VerificationMeta('sessionId');
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
      'session_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES sessions (id)'));
  static const VerificationMeta _startMeta = const VerificationMeta('start');
  @override
  late final GeneratedColumn<DateTime> start = GeneratedColumn<DateTime>(
      'start', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _endMeta = const VerificationMeta('end');
  @override
  late final GeneratedColumn<DateTime> end = GeneratedColumn<DateTime>(
      'end', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [id, sessionId, start, end];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_link_gaps';
  @override
  VerificationContext validateIntegrity(Insertable<SessionLinkGap> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(_sessionIdMeta,
          sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta));
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('start')) {
      context.handle(
          _startMeta, start.isAcceptableOrUnknown(data['start']!, _startMeta));
    } else if (isInserting) {
      context.missing(_startMeta);
    }
    if (data.containsKey('end')) {
      context.handle(
          _endMeta, end.isAcceptableOrUnknown(data['end']!, _endMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SessionLinkGap map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionLinkGap(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sessionId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}session_id'])!,
      start: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}start'])!,
      end: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}end']),
    );
  }

  @override
  $SessionLinkGapsTable createAlias(String alias) {
    return $SessionLinkGapsTable(attachedDatabase, alias);
  }
}

class SessionLinkGap extends DataClass implements Insertable<SessionLinkGap> {
  final int id;
  final int sessionId;
  final DateTime start;
  final DateTime? end;
  const SessionLinkGap(
      {required this.id,
      required this.sessionId,
      required this.start,
      this.end});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_id'] = Variable<int>(sessionId);
    map['start'] = Variable<DateTime>(start);
    if (!nullToAbsent || end != null) {
      map['end'] = Variable<DateTime>(end);
    }
    return map;
  }

  SessionLinkGapsCompanion toCompanion(bool nullToAbsent) {
    return SessionLinkGapsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      start: Value(start),
      end: end == null && nullToAbsent ? const Value.absent() : Value(end),
    );
  }

  factory SessionLinkGap.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionLinkGap(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      start: serializer.fromJson<DateTime>(json['start']),
      end: serializer.fromJson<DateTime?>(json['end']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<int>(sessionId),
      'start': serializer.toJson<DateTime>(start),
      'end': serializer.toJson<DateTime?>(end),
    };
  }

  SessionLinkGap copyWith(
          {int? id,
          int? sessionId,
          DateTime? start,
          Value<DateTime?> end = const Value.absent()}) =>
      SessionLinkGap(
        id: id ?? this.id,
        sessionId: sessionId ?? this.sessionId,
        start: start ?? this.start,
        end: end.present ? end.value : this.end,
      );
  SessionLinkGap copyWithCompanion(SessionLinkGapsCompanion data) {
    return SessionLinkGap(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      start: data.start.present ? data.start.value : this.start,
      end: data.end.present ? data.end.value : this.end,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionLinkGap(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('start: $start, ')
          ..write('end: $end')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, sessionId, start, end);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionLinkGap &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.start == this.start &&
          other.end == this.end);
}

class SessionLinkGapsCompanion extends UpdateCompanion<SessionLinkGap> {
  final Value<int> id;
  final Value<int> sessionId;
  final Value<DateTime> start;
  final Value<DateTime?> end;
  const SessionLinkGapsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.start = const Value.absent(),
    this.end = const Value.absent(),
  });
  SessionLinkGapsCompanion.insert({
    this.id = const Value.absent(),
    required int sessionId,
    required DateTime start,
    this.end = const Value.absent(),
  })  : sessionId = Value(sessionId),
        start = Value(start);
  static Insertable<SessionLinkGap> custom({
    Expression<int>? id,
    Expression<int>? sessionId,
    Expression<DateTime>? start,
    Expression<DateTime>? end,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (start != null) 'start': start,
      if (end != null) 'end': end,
    });
  }

  SessionLinkGapsCompanion copyWith(
      {Value<int>? id,
      Value<int>? sessionId,
      Value<DateTime>? start,
      Value<DateTime?>? end}) {
    return SessionLinkGapsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      start: start ?? this.start,
      end: end ?? this.end,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (start.present) {
      map['start'] = Variable<DateTime>(start.value);
    }
    if (end.present) {
      map['end'] = Variable<DateTime>(end.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionLinkGapsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('start: $start, ')
          ..write('end: $end')
          ..write(')'))
        .toString();
  }
}

class $NodeReadingsTable extends NodeReadings
    with TableInfo<$NodeReadingsTable, NodeReadingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NodeReadingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _sessionIdMeta =
      const VerificationMeta('sessionId');
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
      'session_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES sessions (id)'));
  static const VerificationMeta _nodeNumMeta =
      const VerificationMeta('nodeNum');
  @override
  late final GeneratedColumn<int> nodeNum = GeneratedColumn<int>(
      'node_num', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _timestampMeta =
      const VerificationMeta('timestamp');
  @override
  late final GeneratedColumn<DateTime> timestamp = GeneratedColumn<DateTime>(
      'timestamp', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _batteryPctMeta =
      const VerificationMeta('batteryPct');
  @override
  late final GeneratedColumn<int> batteryPct = GeneratedColumn<int>(
      'battery_pct', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _voltageMeta =
      const VerificationMeta('voltage');
  @override
  late final GeneratedColumn<double> voltage = GeneratedColumn<double>(
      'voltage', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _channelUtilPctMeta =
      const VerificationMeta('channelUtilPct');
  @override
  late final GeneratedColumn<double> channelUtilPct = GeneratedColumn<double>(
      'channel_util_pct', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _airUtilTxPctMeta =
      const VerificationMeta('airUtilTxPct');
  @override
  late final GeneratedColumn<double> airUtilTxPct = GeneratedColumn<double>(
      'air_util_tx_pct', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _uptimeSecMeta =
      const VerificationMeta('uptimeSec');
  @override
  late final GeneratedColumn<int> uptimeSec = GeneratedColumn<int>(
      'uptime_sec', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _temperatureCMeta =
      const VerificationMeta('temperatureC');
  @override
  late final GeneratedColumn<double> temperatureC = GeneratedColumn<double>(
      'temperature_c', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _humidityPctMeta =
      const VerificationMeta('humidityPct');
  @override
  late final GeneratedColumn<double> humidityPct = GeneratedColumn<double>(
      'humidity_pct', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _pressureHpaMeta =
      const VerificationMeta('pressureHpa');
  @override
  late final GeneratedColumn<double> pressureHpa = GeneratedColumn<double>(
      'pressure_hpa', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _altitudeMMeta =
      const VerificationMeta('altitudeM');
  @override
  late final GeneratedColumn<int> altitudeM = GeneratedColumn<int>(
      'altitude_m', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _satellitesMeta =
      const VerificationMeta('satellites');
  @override
  late final GeneratedColumn<int> satellites = GeneratedColumn<int>(
      'satellites', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
      'role', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        sessionId,
        nodeNum,
        timestamp,
        batteryPct,
        voltage,
        channelUtilPct,
        airUtilTxPct,
        uptimeSec,
        temperatureC,
        humidityPct,
        pressureHpa,
        altitudeM,
        satellites,
        role
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'node_readings';
  @override
  VerificationContext validateIntegrity(Insertable<NodeReadingRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(_sessionIdMeta,
          sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta));
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('node_num')) {
      context.handle(_nodeNumMeta,
          nodeNum.isAcceptableOrUnknown(data['node_num']!, _nodeNumMeta));
    } else if (isInserting) {
      context.missing(_nodeNumMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(_timestampMeta,
          timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta));
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('battery_pct')) {
      context.handle(
          _batteryPctMeta,
          batteryPct.isAcceptableOrUnknown(
              data['battery_pct']!, _batteryPctMeta));
    }
    if (data.containsKey('voltage')) {
      context.handle(_voltageMeta,
          voltage.isAcceptableOrUnknown(data['voltage']!, _voltageMeta));
    }
    if (data.containsKey('channel_util_pct')) {
      context.handle(
          _channelUtilPctMeta,
          channelUtilPct.isAcceptableOrUnknown(
              data['channel_util_pct']!, _channelUtilPctMeta));
    }
    if (data.containsKey('air_util_tx_pct')) {
      context.handle(
          _airUtilTxPctMeta,
          airUtilTxPct.isAcceptableOrUnknown(
              data['air_util_tx_pct']!, _airUtilTxPctMeta));
    }
    if (data.containsKey('uptime_sec')) {
      context.handle(_uptimeSecMeta,
          uptimeSec.isAcceptableOrUnknown(data['uptime_sec']!, _uptimeSecMeta));
    }
    if (data.containsKey('temperature_c')) {
      context.handle(
          _temperatureCMeta,
          temperatureC.isAcceptableOrUnknown(
              data['temperature_c']!, _temperatureCMeta));
    }
    if (data.containsKey('humidity_pct')) {
      context.handle(
          _humidityPctMeta,
          humidityPct.isAcceptableOrUnknown(
              data['humidity_pct']!, _humidityPctMeta));
    }
    if (data.containsKey('pressure_hpa')) {
      context.handle(
          _pressureHpaMeta,
          pressureHpa.isAcceptableOrUnknown(
              data['pressure_hpa']!, _pressureHpaMeta));
    }
    if (data.containsKey('altitude_m')) {
      context.handle(_altitudeMMeta,
          altitudeM.isAcceptableOrUnknown(data['altitude_m']!, _altitudeMMeta));
    }
    if (data.containsKey('satellites')) {
      context.handle(
          _satellitesMeta,
          satellites.isAcceptableOrUnknown(
              data['satellites']!, _satellitesMeta));
    }
    if (data.containsKey('role')) {
      context.handle(
          _roleMeta, role.isAcceptableOrUnknown(data['role']!, _roleMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NodeReadingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NodeReadingRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sessionId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}session_id'])!,
      nodeNum: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}node_num'])!,
      timestamp: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}timestamp'])!,
      batteryPct: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}battery_pct']),
      voltage: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}voltage']),
      channelUtilPct: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}channel_util_pct']),
      airUtilTxPct: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}air_util_tx_pct']),
      uptimeSec: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}uptime_sec']),
      temperatureC: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}temperature_c']),
      humidityPct: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}humidity_pct']),
      pressureHpa: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}pressure_hpa']),
      altitudeM: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}altitude_m']),
      satellites: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}satellites']),
      role: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}role']),
    );
  }

  @override
  $NodeReadingsTable createAlias(String alias) {
    return $NodeReadingsTable(attachedDatabase, alias);
  }
}

class NodeReadingRow extends DataClass implements Insertable<NodeReadingRow> {
  final int id;
  final int sessionId;
  final int nodeNum;
  final DateTime timestamp;
  final int? batteryPct;
  final double? voltage;
  final double? channelUtilPct;
  final double? airUtilTxPct;
  final int? uptimeSec;
  final double? temperatureC;
  final double? humidityPct;
  final double? pressureHpa;
  final int? altitudeM;
  final int? satellites;
  final String? role;
  const NodeReadingRow(
      {required this.id,
      required this.sessionId,
      required this.nodeNum,
      required this.timestamp,
      this.batteryPct,
      this.voltage,
      this.channelUtilPct,
      this.airUtilTxPct,
      this.uptimeSec,
      this.temperatureC,
      this.humidityPct,
      this.pressureHpa,
      this.altitudeM,
      this.satellites,
      this.role});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_id'] = Variable<int>(sessionId);
    map['node_num'] = Variable<int>(nodeNum);
    map['timestamp'] = Variable<DateTime>(timestamp);
    if (!nullToAbsent || batteryPct != null) {
      map['battery_pct'] = Variable<int>(batteryPct);
    }
    if (!nullToAbsent || voltage != null) {
      map['voltage'] = Variable<double>(voltage);
    }
    if (!nullToAbsent || channelUtilPct != null) {
      map['channel_util_pct'] = Variable<double>(channelUtilPct);
    }
    if (!nullToAbsent || airUtilTxPct != null) {
      map['air_util_tx_pct'] = Variable<double>(airUtilTxPct);
    }
    if (!nullToAbsent || uptimeSec != null) {
      map['uptime_sec'] = Variable<int>(uptimeSec);
    }
    if (!nullToAbsent || temperatureC != null) {
      map['temperature_c'] = Variable<double>(temperatureC);
    }
    if (!nullToAbsent || humidityPct != null) {
      map['humidity_pct'] = Variable<double>(humidityPct);
    }
    if (!nullToAbsent || pressureHpa != null) {
      map['pressure_hpa'] = Variable<double>(pressureHpa);
    }
    if (!nullToAbsent || altitudeM != null) {
      map['altitude_m'] = Variable<int>(altitudeM);
    }
    if (!nullToAbsent || satellites != null) {
      map['satellites'] = Variable<int>(satellites);
    }
    if (!nullToAbsent || role != null) {
      map['role'] = Variable<String>(role);
    }
    return map;
  }

  NodeReadingsCompanion toCompanion(bool nullToAbsent) {
    return NodeReadingsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      nodeNum: Value(nodeNum),
      timestamp: Value(timestamp),
      batteryPct: batteryPct == null && nullToAbsent
          ? const Value.absent()
          : Value(batteryPct),
      voltage: voltage == null && nullToAbsent
          ? const Value.absent()
          : Value(voltage),
      channelUtilPct: channelUtilPct == null && nullToAbsent
          ? const Value.absent()
          : Value(channelUtilPct),
      airUtilTxPct: airUtilTxPct == null && nullToAbsent
          ? const Value.absent()
          : Value(airUtilTxPct),
      uptimeSec: uptimeSec == null && nullToAbsent
          ? const Value.absent()
          : Value(uptimeSec),
      temperatureC: temperatureC == null && nullToAbsent
          ? const Value.absent()
          : Value(temperatureC),
      humidityPct: humidityPct == null && nullToAbsent
          ? const Value.absent()
          : Value(humidityPct),
      pressureHpa: pressureHpa == null && nullToAbsent
          ? const Value.absent()
          : Value(pressureHpa),
      altitudeM: altitudeM == null && nullToAbsent
          ? const Value.absent()
          : Value(altitudeM),
      satellites: satellites == null && nullToAbsent
          ? const Value.absent()
          : Value(satellites),
      role: role == null && nullToAbsent ? const Value.absent() : Value(role),
    );
  }

  factory NodeReadingRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NodeReadingRow(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      nodeNum: serializer.fromJson<int>(json['nodeNum']),
      timestamp: serializer.fromJson<DateTime>(json['timestamp']),
      batteryPct: serializer.fromJson<int?>(json['batteryPct']),
      voltage: serializer.fromJson<double?>(json['voltage']),
      channelUtilPct: serializer.fromJson<double?>(json['channelUtilPct']),
      airUtilTxPct: serializer.fromJson<double?>(json['airUtilTxPct']),
      uptimeSec: serializer.fromJson<int?>(json['uptimeSec']),
      temperatureC: serializer.fromJson<double?>(json['temperatureC']),
      humidityPct: serializer.fromJson<double?>(json['humidityPct']),
      pressureHpa: serializer.fromJson<double?>(json['pressureHpa']),
      altitudeM: serializer.fromJson<int?>(json['altitudeM']),
      satellites: serializer.fromJson<int?>(json['satellites']),
      role: serializer.fromJson<String?>(json['role']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<int>(sessionId),
      'nodeNum': serializer.toJson<int>(nodeNum),
      'timestamp': serializer.toJson<DateTime>(timestamp),
      'batteryPct': serializer.toJson<int?>(batteryPct),
      'voltage': serializer.toJson<double?>(voltage),
      'channelUtilPct': serializer.toJson<double?>(channelUtilPct),
      'airUtilTxPct': serializer.toJson<double?>(airUtilTxPct),
      'uptimeSec': serializer.toJson<int?>(uptimeSec),
      'temperatureC': serializer.toJson<double?>(temperatureC),
      'humidityPct': serializer.toJson<double?>(humidityPct),
      'pressureHpa': serializer.toJson<double?>(pressureHpa),
      'altitudeM': serializer.toJson<int?>(altitudeM),
      'satellites': serializer.toJson<int?>(satellites),
      'role': serializer.toJson<String?>(role),
    };
  }

  NodeReadingRow copyWith(
          {int? id,
          int? sessionId,
          int? nodeNum,
          DateTime? timestamp,
          Value<int?> batteryPct = const Value.absent(),
          Value<double?> voltage = const Value.absent(),
          Value<double?> channelUtilPct = const Value.absent(),
          Value<double?> airUtilTxPct = const Value.absent(),
          Value<int?> uptimeSec = const Value.absent(),
          Value<double?> temperatureC = const Value.absent(),
          Value<double?> humidityPct = const Value.absent(),
          Value<double?> pressureHpa = const Value.absent(),
          Value<int?> altitudeM = const Value.absent(),
          Value<int?> satellites = const Value.absent(),
          Value<String?> role = const Value.absent()}) =>
      NodeReadingRow(
        id: id ?? this.id,
        sessionId: sessionId ?? this.sessionId,
        nodeNum: nodeNum ?? this.nodeNum,
        timestamp: timestamp ?? this.timestamp,
        batteryPct: batteryPct.present ? batteryPct.value : this.batteryPct,
        voltage: voltage.present ? voltage.value : this.voltage,
        channelUtilPct:
            channelUtilPct.present ? channelUtilPct.value : this.channelUtilPct,
        airUtilTxPct:
            airUtilTxPct.present ? airUtilTxPct.value : this.airUtilTxPct,
        uptimeSec: uptimeSec.present ? uptimeSec.value : this.uptimeSec,
        temperatureC:
            temperatureC.present ? temperatureC.value : this.temperatureC,
        humidityPct: humidityPct.present ? humidityPct.value : this.humidityPct,
        pressureHpa: pressureHpa.present ? pressureHpa.value : this.pressureHpa,
        altitudeM: altitudeM.present ? altitudeM.value : this.altitudeM,
        satellites: satellites.present ? satellites.value : this.satellites,
        role: role.present ? role.value : this.role,
      );
  NodeReadingRow copyWithCompanion(NodeReadingsCompanion data) {
    return NodeReadingRow(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      nodeNum: data.nodeNum.present ? data.nodeNum.value : this.nodeNum,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      batteryPct:
          data.batteryPct.present ? data.batteryPct.value : this.batteryPct,
      voltage: data.voltage.present ? data.voltage.value : this.voltage,
      channelUtilPct: data.channelUtilPct.present
          ? data.channelUtilPct.value
          : this.channelUtilPct,
      airUtilTxPct: data.airUtilTxPct.present
          ? data.airUtilTxPct.value
          : this.airUtilTxPct,
      uptimeSec: data.uptimeSec.present ? data.uptimeSec.value : this.uptimeSec,
      temperatureC: data.temperatureC.present
          ? data.temperatureC.value
          : this.temperatureC,
      humidityPct:
          data.humidityPct.present ? data.humidityPct.value : this.humidityPct,
      pressureHpa:
          data.pressureHpa.present ? data.pressureHpa.value : this.pressureHpa,
      altitudeM: data.altitudeM.present ? data.altitudeM.value : this.altitudeM,
      satellites:
          data.satellites.present ? data.satellites.value : this.satellites,
      role: data.role.present ? data.role.value : this.role,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NodeReadingRow(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('nodeNum: $nodeNum, ')
          ..write('timestamp: $timestamp, ')
          ..write('batteryPct: $batteryPct, ')
          ..write('voltage: $voltage, ')
          ..write('channelUtilPct: $channelUtilPct, ')
          ..write('airUtilTxPct: $airUtilTxPct, ')
          ..write('uptimeSec: $uptimeSec, ')
          ..write('temperatureC: $temperatureC, ')
          ..write('humidityPct: $humidityPct, ')
          ..write('pressureHpa: $pressureHpa, ')
          ..write('altitudeM: $altitudeM, ')
          ..write('satellites: $satellites, ')
          ..write('role: $role')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      sessionId,
      nodeNum,
      timestamp,
      batteryPct,
      voltage,
      channelUtilPct,
      airUtilTxPct,
      uptimeSec,
      temperatureC,
      humidityPct,
      pressureHpa,
      altitudeM,
      satellites,
      role);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NodeReadingRow &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.nodeNum == this.nodeNum &&
          other.timestamp == this.timestamp &&
          other.batteryPct == this.batteryPct &&
          other.voltage == this.voltage &&
          other.channelUtilPct == this.channelUtilPct &&
          other.airUtilTxPct == this.airUtilTxPct &&
          other.uptimeSec == this.uptimeSec &&
          other.temperatureC == this.temperatureC &&
          other.humidityPct == this.humidityPct &&
          other.pressureHpa == this.pressureHpa &&
          other.altitudeM == this.altitudeM &&
          other.satellites == this.satellites &&
          other.role == this.role);
}

class NodeReadingsCompanion extends UpdateCompanion<NodeReadingRow> {
  final Value<int> id;
  final Value<int> sessionId;
  final Value<int> nodeNum;
  final Value<DateTime> timestamp;
  final Value<int?> batteryPct;
  final Value<double?> voltage;
  final Value<double?> channelUtilPct;
  final Value<double?> airUtilTxPct;
  final Value<int?> uptimeSec;
  final Value<double?> temperatureC;
  final Value<double?> humidityPct;
  final Value<double?> pressureHpa;
  final Value<int?> altitudeM;
  final Value<int?> satellites;
  final Value<String?> role;
  const NodeReadingsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.nodeNum = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.batteryPct = const Value.absent(),
    this.voltage = const Value.absent(),
    this.channelUtilPct = const Value.absent(),
    this.airUtilTxPct = const Value.absent(),
    this.uptimeSec = const Value.absent(),
    this.temperatureC = const Value.absent(),
    this.humidityPct = const Value.absent(),
    this.pressureHpa = const Value.absent(),
    this.altitudeM = const Value.absent(),
    this.satellites = const Value.absent(),
    this.role = const Value.absent(),
  });
  NodeReadingsCompanion.insert({
    this.id = const Value.absent(),
    required int sessionId,
    required int nodeNum,
    required DateTime timestamp,
    this.batteryPct = const Value.absent(),
    this.voltage = const Value.absent(),
    this.channelUtilPct = const Value.absent(),
    this.airUtilTxPct = const Value.absent(),
    this.uptimeSec = const Value.absent(),
    this.temperatureC = const Value.absent(),
    this.humidityPct = const Value.absent(),
    this.pressureHpa = const Value.absent(),
    this.altitudeM = const Value.absent(),
    this.satellites = const Value.absent(),
    this.role = const Value.absent(),
  })  : sessionId = Value(sessionId),
        nodeNum = Value(nodeNum),
        timestamp = Value(timestamp);
  static Insertable<NodeReadingRow> custom({
    Expression<int>? id,
    Expression<int>? sessionId,
    Expression<int>? nodeNum,
    Expression<DateTime>? timestamp,
    Expression<int>? batteryPct,
    Expression<double>? voltage,
    Expression<double>? channelUtilPct,
    Expression<double>? airUtilTxPct,
    Expression<int>? uptimeSec,
    Expression<double>? temperatureC,
    Expression<double>? humidityPct,
    Expression<double>? pressureHpa,
    Expression<int>? altitudeM,
    Expression<int>? satellites,
    Expression<String>? role,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (nodeNum != null) 'node_num': nodeNum,
      if (timestamp != null) 'timestamp': timestamp,
      if (batteryPct != null) 'battery_pct': batteryPct,
      if (voltage != null) 'voltage': voltage,
      if (channelUtilPct != null) 'channel_util_pct': channelUtilPct,
      if (airUtilTxPct != null) 'air_util_tx_pct': airUtilTxPct,
      if (uptimeSec != null) 'uptime_sec': uptimeSec,
      if (temperatureC != null) 'temperature_c': temperatureC,
      if (humidityPct != null) 'humidity_pct': humidityPct,
      if (pressureHpa != null) 'pressure_hpa': pressureHpa,
      if (altitudeM != null) 'altitude_m': altitudeM,
      if (satellites != null) 'satellites': satellites,
      if (role != null) 'role': role,
    });
  }

  NodeReadingsCompanion copyWith(
      {Value<int>? id,
      Value<int>? sessionId,
      Value<int>? nodeNum,
      Value<DateTime>? timestamp,
      Value<int?>? batteryPct,
      Value<double?>? voltage,
      Value<double?>? channelUtilPct,
      Value<double?>? airUtilTxPct,
      Value<int?>? uptimeSec,
      Value<double?>? temperatureC,
      Value<double?>? humidityPct,
      Value<double?>? pressureHpa,
      Value<int?>? altitudeM,
      Value<int?>? satellites,
      Value<String?>? role}) {
    return NodeReadingsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      nodeNum: nodeNum ?? this.nodeNum,
      timestamp: timestamp ?? this.timestamp,
      batteryPct: batteryPct ?? this.batteryPct,
      voltage: voltage ?? this.voltage,
      channelUtilPct: channelUtilPct ?? this.channelUtilPct,
      airUtilTxPct: airUtilTxPct ?? this.airUtilTxPct,
      uptimeSec: uptimeSec ?? this.uptimeSec,
      temperatureC: temperatureC ?? this.temperatureC,
      humidityPct: humidityPct ?? this.humidityPct,
      pressureHpa: pressureHpa ?? this.pressureHpa,
      altitudeM: altitudeM ?? this.altitudeM,
      satellites: satellites ?? this.satellites,
      role: role ?? this.role,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (nodeNum.present) {
      map['node_num'] = Variable<int>(nodeNum.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<DateTime>(timestamp.value);
    }
    if (batteryPct.present) {
      map['battery_pct'] = Variable<int>(batteryPct.value);
    }
    if (voltage.present) {
      map['voltage'] = Variable<double>(voltage.value);
    }
    if (channelUtilPct.present) {
      map['channel_util_pct'] = Variable<double>(channelUtilPct.value);
    }
    if (airUtilTxPct.present) {
      map['air_util_tx_pct'] = Variable<double>(airUtilTxPct.value);
    }
    if (uptimeSec.present) {
      map['uptime_sec'] = Variable<int>(uptimeSec.value);
    }
    if (temperatureC.present) {
      map['temperature_c'] = Variable<double>(temperatureC.value);
    }
    if (humidityPct.present) {
      map['humidity_pct'] = Variable<double>(humidityPct.value);
    }
    if (pressureHpa.present) {
      map['pressure_hpa'] = Variable<double>(pressureHpa.value);
    }
    if (altitudeM.present) {
      map['altitude_m'] = Variable<int>(altitudeM.value);
    }
    if (satellites.present) {
      map['satellites'] = Variable<int>(satellites.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NodeReadingsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('nodeNum: $nodeNum, ')
          ..write('timestamp: $timestamp, ')
          ..write('batteryPct: $batteryPct, ')
          ..write('voltage: $voltage, ')
          ..write('channelUtilPct: $channelUtilPct, ')
          ..write('airUtilTxPct: $airUtilTxPct, ')
          ..write('uptimeSec: $uptimeSec, ')
          ..write('temperatureC: $temperatureC, ')
          ..write('humidityPct: $humidityPct, ')
          ..write('pressureHpa: $pressureHpa, ')
          ..write('altitudeM: $altitudeM, ')
          ..write('satellites: $satellites, ')
          ..write('role: $role')
          ..write(')'))
        .toString();
  }
}

class $NeighborReportsTable extends NeighborReports
    with TableInfo<$NeighborReportsTable, NeighborReportRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NeighborReportsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _sessionIdMeta =
      const VerificationMeta('sessionId');
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
      'session_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES sessions (id)'));
  static const VerificationMeta _timestampMeta =
      const VerificationMeta('timestamp');
  @override
  late final GeneratedColumn<DateTime> timestamp = GeneratedColumn<DateTime>(
      'timestamp', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _reporterNumMeta =
      const VerificationMeta('reporterNum');
  @override
  late final GeneratedColumn<int> reporterNum = GeneratedColumn<int>(
      'reporter_num', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _neighborNumMeta =
      const VerificationMeta('neighborNum');
  @override
  late final GeneratedColumn<int> neighborNum = GeneratedColumn<int>(
      'neighbor_num', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _snrMeta = const VerificationMeta('snr');
  @override
  late final GeneratedColumn<double> snr = GeneratedColumn<double>(
      'snr', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [id, sessionId, timestamp, reporterNum, neighborNum, snr];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'neighbor_reports';
  @override
  VerificationContext validateIntegrity(Insertable<NeighborReportRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(_sessionIdMeta,
          sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta));
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(_timestampMeta,
          timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta));
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('reporter_num')) {
      context.handle(
          _reporterNumMeta,
          reporterNum.isAcceptableOrUnknown(
              data['reporter_num']!, _reporterNumMeta));
    } else if (isInserting) {
      context.missing(_reporterNumMeta);
    }
    if (data.containsKey('neighbor_num')) {
      context.handle(
          _neighborNumMeta,
          neighborNum.isAcceptableOrUnknown(
              data['neighbor_num']!, _neighborNumMeta));
    } else if (isInserting) {
      context.missing(_neighborNumMeta);
    }
    if (data.containsKey('snr')) {
      context.handle(
          _snrMeta, snr.isAcceptableOrUnknown(data['snr']!, _snrMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NeighborReportRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NeighborReportRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sessionId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}session_id'])!,
      timestamp: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}timestamp'])!,
      reporterNum: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}reporter_num'])!,
      neighborNum: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}neighbor_num'])!,
      snr: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}snr']),
    );
  }

  @override
  $NeighborReportsTable createAlias(String alias) {
    return $NeighborReportsTable(attachedDatabase, alias);
  }
}

class NeighborReportRow extends DataClass
    implements Insertable<NeighborReportRow> {
  final int id;
  final int sessionId;
  final DateTime timestamp;
  final int reporterNum;
  final int neighborNum;
  final double? snr;
  const NeighborReportRow(
      {required this.id,
      required this.sessionId,
      required this.timestamp,
      required this.reporterNum,
      required this.neighborNum,
      this.snr});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_id'] = Variable<int>(sessionId);
    map['timestamp'] = Variable<DateTime>(timestamp);
    map['reporter_num'] = Variable<int>(reporterNum);
    map['neighbor_num'] = Variable<int>(neighborNum);
    if (!nullToAbsent || snr != null) {
      map['snr'] = Variable<double>(snr);
    }
    return map;
  }

  NeighborReportsCompanion toCompanion(bool nullToAbsent) {
    return NeighborReportsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      timestamp: Value(timestamp),
      reporterNum: Value(reporterNum),
      neighborNum: Value(neighborNum),
      snr: snr == null && nullToAbsent ? const Value.absent() : Value(snr),
    );
  }

  factory NeighborReportRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NeighborReportRow(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      timestamp: serializer.fromJson<DateTime>(json['timestamp']),
      reporterNum: serializer.fromJson<int>(json['reporterNum']),
      neighborNum: serializer.fromJson<int>(json['neighborNum']),
      snr: serializer.fromJson<double?>(json['snr']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<int>(sessionId),
      'timestamp': serializer.toJson<DateTime>(timestamp),
      'reporterNum': serializer.toJson<int>(reporterNum),
      'neighborNum': serializer.toJson<int>(neighborNum),
      'snr': serializer.toJson<double?>(snr),
    };
  }

  NeighborReportRow copyWith(
          {int? id,
          int? sessionId,
          DateTime? timestamp,
          int? reporterNum,
          int? neighborNum,
          Value<double?> snr = const Value.absent()}) =>
      NeighborReportRow(
        id: id ?? this.id,
        sessionId: sessionId ?? this.sessionId,
        timestamp: timestamp ?? this.timestamp,
        reporterNum: reporterNum ?? this.reporterNum,
        neighborNum: neighborNum ?? this.neighborNum,
        snr: snr.present ? snr.value : this.snr,
      );
  NeighborReportRow copyWithCompanion(NeighborReportsCompanion data) {
    return NeighborReportRow(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      reporterNum:
          data.reporterNum.present ? data.reporterNum.value : this.reporterNum,
      neighborNum:
          data.neighborNum.present ? data.neighborNum.value : this.neighborNum,
      snr: data.snr.present ? data.snr.value : this.snr,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NeighborReportRow(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('timestamp: $timestamp, ')
          ..write('reporterNum: $reporterNum, ')
          ..write('neighborNum: $neighborNum, ')
          ..write('snr: $snr')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, sessionId, timestamp, reporterNum, neighborNum, snr);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NeighborReportRow &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.timestamp == this.timestamp &&
          other.reporterNum == this.reporterNum &&
          other.neighborNum == this.neighborNum &&
          other.snr == this.snr);
}

class NeighborReportsCompanion extends UpdateCompanion<NeighborReportRow> {
  final Value<int> id;
  final Value<int> sessionId;
  final Value<DateTime> timestamp;
  final Value<int> reporterNum;
  final Value<int> neighborNum;
  final Value<double?> snr;
  const NeighborReportsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.reporterNum = const Value.absent(),
    this.neighborNum = const Value.absent(),
    this.snr = const Value.absent(),
  });
  NeighborReportsCompanion.insert({
    this.id = const Value.absent(),
    required int sessionId,
    required DateTime timestamp,
    required int reporterNum,
    required int neighborNum,
    this.snr = const Value.absent(),
  })  : sessionId = Value(sessionId),
        timestamp = Value(timestamp),
        reporterNum = Value(reporterNum),
        neighborNum = Value(neighborNum);
  static Insertable<NeighborReportRow> custom({
    Expression<int>? id,
    Expression<int>? sessionId,
    Expression<DateTime>? timestamp,
    Expression<int>? reporterNum,
    Expression<int>? neighborNum,
    Expression<double>? snr,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (timestamp != null) 'timestamp': timestamp,
      if (reporterNum != null) 'reporter_num': reporterNum,
      if (neighborNum != null) 'neighbor_num': neighborNum,
      if (snr != null) 'snr': snr,
    });
  }

  NeighborReportsCompanion copyWith(
      {Value<int>? id,
      Value<int>? sessionId,
      Value<DateTime>? timestamp,
      Value<int>? reporterNum,
      Value<int>? neighborNum,
      Value<double?>? snr}) {
    return NeighborReportsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      timestamp: timestamp ?? this.timestamp,
      reporterNum: reporterNum ?? this.reporterNum,
      neighborNum: neighborNum ?? this.neighborNum,
      snr: snr ?? this.snr,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<DateTime>(timestamp.value);
    }
    if (reporterNum.present) {
      map['reporter_num'] = Variable<int>(reporterNum.value);
    }
    if (neighborNum.present) {
      map['neighbor_num'] = Variable<int>(neighborNum.value);
    }
    if (snr.present) {
      map['snr'] = Variable<double>(snr.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NeighborReportsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('timestamp: $timestamp, ')
          ..write('reporterNum: $reporterNum, ')
          ..write('neighborNum: $neighborNum, ')
          ..write('snr: $snr')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $NodesTable nodes = $NodesTable(this);
  late final $CoverageMapsTable coverageMaps = $CoverageMapsTable(this);
  late final $SessionsTable sessions = $SessionsTable(this);
  late final $PacketEventsTable packetEvents = $PacketEventsTable(this);
  late final $PingCorrelationsTable pingCorrelations =
      $PingCorrelationsTable(this);
  late final $RigProfilesTable rigProfiles = $RigProfilesTable(this);
  late final $TestPlansTable testPlans = $TestPlansTable(this);
  late final $TestStepsTable testSteps = $TestStepsTable(this);
  late final $SessionRelaysTable sessionRelays = $SessionRelaysTable(this);
  late final $BaseLogsTable baseLogs = $BaseLogsTable(this);
  late final $BaseLogPacketsTable baseLogPackets = $BaseLogPacketsTable(this);
  late final $BaseLogProbesTable baseLogProbes = $BaseLogProbesTable(this);
  late final $BaseLogCountersTable baseLogCounters =
      $BaseLogCountersTable(this);
  late final $BaseLogMinutesTable baseLogMinutes = $BaseLogMinutesTable(this);
  late final $TrackPointsTable trackPoints = $TrackPointsTable(this);
  late final $SessionLinkGapsTable sessionLinkGaps =
      $SessionLinkGapsTable(this);
  late final $NodeReadingsTable nodeReadings = $NodeReadingsTable(this);
  late final $NeighborReportsTable neighborReports =
      $NeighborReportsTable(this);
  late final Index idxBaseLogPacketsLogTime = Index(
      'idx_base_log_packets_log_time',
      'CREATE INDEX idx_base_log_packets_log_time ON base_log_packets (log_id, timestamp)');
  late final Index idxBaseLogPacketsFromId = Index(
      'idx_base_log_packets_from_id',
      'CREATE INDEX idx_base_log_packets_from_id ON base_log_packets (from_node_num, mesh_packet_id)');
  late final Index idxBaseLogProbesRunSeq = Index('idx_base_log_probes_run_seq',
      'CREATE INDEX idx_base_log_probes_run_seq ON base_log_probes (run_id, seq)');
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        nodes,
        coverageMaps,
        sessions,
        packetEvents,
        pingCorrelations,
        rigProfiles,
        testPlans,
        testSteps,
        sessionRelays,
        baseLogs,
        baseLogPackets,
        baseLogProbes,
        baseLogCounters,
        baseLogMinutes,
        trackPoints,
        sessionLinkGaps,
        nodeReadings,
        neighborReports,
        idxBaseLogPacketsLogTime,
        idxBaseLogPacketsFromId,
        idxBaseLogProbesRunSeq
      ];
}

typedef $$NodesTableCreateCompanionBuilder = NodesCompanion Function({
  Value<int> id,
  required int nodeId,
  Value<String> longName,
  Value<String> shortName,
  Value<String?> userLabel,
  Value<String> hwModel,
  required DateTime firstSeenAt,
  required DateTime lastHeardAt,
  Value<double?> lastLat,
  Value<double?> lastLon,
});
typedef $$NodesTableUpdateCompanionBuilder = NodesCompanion Function({
  Value<int> id,
  Value<int> nodeId,
  Value<String> longName,
  Value<String> shortName,
  Value<String?> userLabel,
  Value<String> hwModel,
  Value<DateTime> firstSeenAt,
  Value<DateTime> lastHeardAt,
  Value<double?> lastLat,
  Value<double?> lastLon,
});

final class $$NodesTableReferences
    extends BaseReferences<_$AppDatabase, $NodesTable, Node> {
  $$NodesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$CoverageMapsTable, List<CoverageMap>>
      _coverageMapsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
          db.coverageMaps,
          aliasName:
              $_aliasNameGenerator(db.nodes.id, db.coverageMaps.baseNodeId));

  $$CoverageMapsTableProcessedTableManager get coverageMapsRefs {
    final manager = $$CoverageMapsTableTableManager($_db, $_db.coverageMaps)
        .filter((f) => f.baseNodeId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_coverageMapsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$PacketEventsTable, List<PacketEvent>>
      _packetEventsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
          db.packetEvents,
          aliasName:
              $_aliasNameGenerator(db.nodes.id, db.packetEvents.sourceNodeId));

  $$PacketEventsTableProcessedTableManager get packetEventsRefs {
    final manager = $$PacketEventsTableTableManager($_db, $_db.packetEvents)
        .filter((f) => f.sourceNodeId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_packetEventsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$NodesTableFilterComposer extends Composer<_$AppDatabase, $NodesTable> {
  $$NodesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get longName => $composableBuilder(
      column: $table.longName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get shortName => $composableBuilder(
      column: $table.shortName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get userLabel => $composableBuilder(
      column: $table.userLabel, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get hwModel => $composableBuilder(
      column: $table.hwModel, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get firstSeenAt => $composableBuilder(
      column: $table.firstSeenAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get lastHeardAt => $composableBuilder(
      column: $table.lastHeardAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get lastLat => $composableBuilder(
      column: $table.lastLat, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get lastLon => $composableBuilder(
      column: $table.lastLon, builder: (column) => ColumnFilters(column));

  Expression<bool> coverageMapsRefs(
      Expression<bool> Function($$CoverageMapsTableFilterComposer f) f) {
    final $$CoverageMapsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.coverageMaps,
        getReferencedColumn: (t) => t.baseNodeId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CoverageMapsTableFilterComposer(
              $db: $db,
              $table: $db.coverageMaps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> packetEventsRefs(
      Expression<bool> Function($$PacketEventsTableFilterComposer f) f) {
    final $$PacketEventsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.packetEvents,
        getReferencedColumn: (t) => t.sourceNodeId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PacketEventsTableFilterComposer(
              $db: $db,
              $table: $db.packetEvents,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$NodesTableOrderingComposer
    extends Composer<_$AppDatabase, $NodesTable> {
  $$NodesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get nodeId => $composableBuilder(
      column: $table.nodeId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get longName => $composableBuilder(
      column: $table.longName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get shortName => $composableBuilder(
      column: $table.shortName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get userLabel => $composableBuilder(
      column: $table.userLabel, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get hwModel => $composableBuilder(
      column: $table.hwModel, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get firstSeenAt => $composableBuilder(
      column: $table.firstSeenAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get lastHeardAt => $composableBuilder(
      column: $table.lastHeardAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get lastLat => $composableBuilder(
      column: $table.lastLat, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get lastLon => $composableBuilder(
      column: $table.lastLon, builder: (column) => ColumnOrderings(column));
}

class $$NodesTableAnnotationComposer
    extends Composer<_$AppDatabase, $NodesTable> {
  $$NodesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get nodeId =>
      $composableBuilder(column: $table.nodeId, builder: (column) => column);

  GeneratedColumn<String> get longName =>
      $composableBuilder(column: $table.longName, builder: (column) => column);

  GeneratedColumn<String> get shortName =>
      $composableBuilder(column: $table.shortName, builder: (column) => column);

  GeneratedColumn<String> get userLabel =>
      $composableBuilder(column: $table.userLabel, builder: (column) => column);

  GeneratedColumn<String> get hwModel =>
      $composableBuilder(column: $table.hwModel, builder: (column) => column);

  GeneratedColumn<DateTime> get firstSeenAt => $composableBuilder(
      column: $table.firstSeenAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastHeardAt => $composableBuilder(
      column: $table.lastHeardAt, builder: (column) => column);

  GeneratedColumn<double> get lastLat =>
      $composableBuilder(column: $table.lastLat, builder: (column) => column);

  GeneratedColumn<double> get lastLon =>
      $composableBuilder(column: $table.lastLon, builder: (column) => column);

  Expression<T> coverageMapsRefs<T extends Object>(
      Expression<T> Function($$CoverageMapsTableAnnotationComposer a) f) {
    final $$CoverageMapsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.coverageMaps,
        getReferencedColumn: (t) => t.baseNodeId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CoverageMapsTableAnnotationComposer(
              $db: $db,
              $table: $db.coverageMaps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> packetEventsRefs<T extends Object>(
      Expression<T> Function($$PacketEventsTableAnnotationComposer a) f) {
    final $$PacketEventsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.packetEvents,
        getReferencedColumn: (t) => t.sourceNodeId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PacketEventsTableAnnotationComposer(
              $db: $db,
              $table: $db.packetEvents,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$NodesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $NodesTable,
    Node,
    $$NodesTableFilterComposer,
    $$NodesTableOrderingComposer,
    $$NodesTableAnnotationComposer,
    $$NodesTableCreateCompanionBuilder,
    $$NodesTableUpdateCompanionBuilder,
    (Node, $$NodesTableReferences),
    Node,
    PrefetchHooks Function({bool coverageMapsRefs, bool packetEventsRefs})> {
  $$NodesTableTableManager(_$AppDatabase db, $NodesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NodesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NodesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NodesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> nodeId = const Value.absent(),
            Value<String> longName = const Value.absent(),
            Value<String> shortName = const Value.absent(),
            Value<String?> userLabel = const Value.absent(),
            Value<String> hwModel = const Value.absent(),
            Value<DateTime> firstSeenAt = const Value.absent(),
            Value<DateTime> lastHeardAt = const Value.absent(),
            Value<double?> lastLat = const Value.absent(),
            Value<double?> lastLon = const Value.absent(),
          }) =>
              NodesCompanion(
            id: id,
            nodeId: nodeId,
            longName: longName,
            shortName: shortName,
            userLabel: userLabel,
            hwModel: hwModel,
            firstSeenAt: firstSeenAt,
            lastHeardAt: lastHeardAt,
            lastLat: lastLat,
            lastLon: lastLon,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int nodeId,
            Value<String> longName = const Value.absent(),
            Value<String> shortName = const Value.absent(),
            Value<String?> userLabel = const Value.absent(),
            Value<String> hwModel = const Value.absent(),
            required DateTime firstSeenAt,
            required DateTime lastHeardAt,
            Value<double?> lastLat = const Value.absent(),
            Value<double?> lastLon = const Value.absent(),
          }) =>
              NodesCompanion.insert(
            id: id,
            nodeId: nodeId,
            longName: longName,
            shortName: shortName,
            userLabel: userLabel,
            hwModel: hwModel,
            firstSeenAt: firstSeenAt,
            lastHeardAt: lastHeardAt,
            lastLat: lastLat,
            lastLon: lastLon,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$NodesTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: (
              {coverageMapsRefs = false, packetEventsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (coverageMapsRefs) db.coverageMaps,
                if (packetEventsRefs) db.packetEvents
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (coverageMapsRefs)
                    await $_getPrefetchedData<Node, $NodesTable, CoverageMap>(
                        currentTable: table,
                        referencedTable:
                            $$NodesTableReferences._coverageMapsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$NodesTableReferences(db, table, p0)
                                .coverageMapsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.baseNodeId == item.id),
                        typedResults: items),
                  if (packetEventsRefs)
                    await $_getPrefetchedData<Node, $NodesTable, PacketEvent>(
                        currentTable: table,
                        referencedTable:
                            $$NodesTableReferences._packetEventsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$NodesTableReferences(db, table, p0)
                                .packetEventsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sourceNodeId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$NodesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $NodesTable,
    Node,
    $$NodesTableFilterComposer,
    $$NodesTableOrderingComposer,
    $$NodesTableAnnotationComposer,
    $$NodesTableCreateCompanionBuilder,
    $$NodesTableUpdateCompanionBuilder,
    (Node, $$NodesTableReferences),
    Node,
    PrefetchHooks Function({bool coverageMapsRefs, bool packetEventsRefs})>;
typedef $$CoverageMapsTableCreateCompanionBuilder = CoverageMapsCompanion
    Function({
  Value<int> id,
  required String name,
  Value<int?> baseNodeId,
  Value<double?> baseLat,
  Value<double?> baseLon,
  required DateTime createdAt,
  Value<String> description,
  Value<String> colorMetric,
  Value<String> signalDirection,
  Value<String> kind,
});
typedef $$CoverageMapsTableUpdateCompanionBuilder = CoverageMapsCompanion
    Function({
  Value<int> id,
  Value<String> name,
  Value<int?> baseNodeId,
  Value<double?> baseLat,
  Value<double?> baseLon,
  Value<DateTime> createdAt,
  Value<String> description,
  Value<String> colorMetric,
  Value<String> signalDirection,
  Value<String> kind,
});

final class $$CoverageMapsTableReferences
    extends BaseReferences<_$AppDatabase, $CoverageMapsTable, CoverageMap> {
  $$CoverageMapsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NodesTable _baseNodeIdTable(_$AppDatabase db) => db.nodes.createAlias(
      $_aliasNameGenerator(db.coverageMaps.baseNodeId, db.nodes.id));

  $$NodesTableProcessedTableManager? get baseNodeId {
    final $_column = $_itemColumn<int>('base_node_id');
    if ($_column == null) return null;
    final manager = $$NodesTableTableManager($_db, $_db.nodes)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_baseNodeIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$SessionsTable, List<Session>> _sessionsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.sessions,
          aliasName: $_aliasNameGenerator(
              db.coverageMaps.id, db.sessions.coverageMapId));

  $$SessionsTableProcessedTableManager get sessionsRefs {
    final manager = $$SessionsTableTableManager($_db, $_db.sessions)
        .filter((f) => f.coverageMapId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_sessionsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$TestPlansTable, List<TestPlan>>
      _testPlansRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.testPlans,
              aliasName: $_aliasNameGenerator(
                  db.coverageMaps.id, db.testPlans.coverageMapId));

  $$TestPlansTableProcessedTableManager get testPlansRefs {
    final manager = $$TestPlansTableTableManager($_db, $_db.testPlans)
        .filter((f) => f.coverageMapId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_testPlansRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$CoverageMapsTableFilterComposer
    extends Composer<_$AppDatabase, $CoverageMapsTable> {
  $$CoverageMapsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get baseLat => $composableBuilder(
      column: $table.baseLat, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get baseLon => $composableBuilder(
      column: $table.baseLon, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get colorMetric => $composableBuilder(
      column: $table.colorMetric, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get signalDirection => $composableBuilder(
      column: $table.signalDirection,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  $$NodesTableFilterComposer get baseNodeId {
    final $$NodesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.baseNodeId,
        referencedTable: $db.nodes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodesTableFilterComposer(
              $db: $db,
              $table: $db.nodes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> sessionsRefs(
      Expression<bool> Function($$SessionsTableFilterComposer f) f) {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.coverageMapId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableFilterComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> testPlansRefs(
      Expression<bool> Function($$TestPlansTableFilterComposer f) f) {
    final $$TestPlansTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.testPlans,
        getReferencedColumn: (t) => t.coverageMapId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TestPlansTableFilterComposer(
              $db: $db,
              $table: $db.testPlans,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$CoverageMapsTableOrderingComposer
    extends Composer<_$AppDatabase, $CoverageMapsTable> {
  $$CoverageMapsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get baseLat => $composableBuilder(
      column: $table.baseLat, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get baseLon => $composableBuilder(
      column: $table.baseLon, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get colorMetric => $composableBuilder(
      column: $table.colorMetric, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get signalDirection => $composableBuilder(
      column: $table.signalDirection,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  $$NodesTableOrderingComposer get baseNodeId {
    final $$NodesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.baseNodeId,
        referencedTable: $db.nodes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodesTableOrderingComposer(
              $db: $db,
              $table: $db.nodes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$CoverageMapsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CoverageMapsTable> {
  $$CoverageMapsTableAnnotationComposer({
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

  GeneratedColumn<double> get baseLat =>
      $composableBuilder(column: $table.baseLat, builder: (column) => column);

  GeneratedColumn<double> get baseLon =>
      $composableBuilder(column: $table.baseLon, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => column);

  GeneratedColumn<String> get colorMetric => $composableBuilder(
      column: $table.colorMetric, builder: (column) => column);

  GeneratedColumn<String> get signalDirection => $composableBuilder(
      column: $table.signalDirection, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  $$NodesTableAnnotationComposer get baseNodeId {
    final $$NodesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.baseNodeId,
        referencedTable: $db.nodes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodesTableAnnotationComposer(
              $db: $db,
              $table: $db.nodes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> sessionsRefs<T extends Object>(
      Expression<T> Function($$SessionsTableAnnotationComposer a) f) {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.coverageMapId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableAnnotationComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> testPlansRefs<T extends Object>(
      Expression<T> Function($$TestPlansTableAnnotationComposer a) f) {
    final $$TestPlansTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.testPlans,
        getReferencedColumn: (t) => t.coverageMapId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TestPlansTableAnnotationComposer(
              $db: $db,
              $table: $db.testPlans,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$CoverageMapsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CoverageMapsTable,
    CoverageMap,
    $$CoverageMapsTableFilterComposer,
    $$CoverageMapsTableOrderingComposer,
    $$CoverageMapsTableAnnotationComposer,
    $$CoverageMapsTableCreateCompanionBuilder,
    $$CoverageMapsTableUpdateCompanionBuilder,
    (CoverageMap, $$CoverageMapsTableReferences),
    CoverageMap,
    PrefetchHooks Function(
        {bool baseNodeId, bool sessionsRefs, bool testPlansRefs})> {
  $$CoverageMapsTableTableManager(_$AppDatabase db, $CoverageMapsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CoverageMapsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CoverageMapsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CoverageMapsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<int?> baseNodeId = const Value.absent(),
            Value<double?> baseLat = const Value.absent(),
            Value<double?> baseLon = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<String> description = const Value.absent(),
            Value<String> colorMetric = const Value.absent(),
            Value<String> signalDirection = const Value.absent(),
            Value<String> kind = const Value.absent(),
          }) =>
              CoverageMapsCompanion(
            id: id,
            name: name,
            baseNodeId: baseNodeId,
            baseLat: baseLat,
            baseLon: baseLon,
            createdAt: createdAt,
            description: description,
            colorMetric: colorMetric,
            signalDirection: signalDirection,
            kind: kind,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String name,
            Value<int?> baseNodeId = const Value.absent(),
            Value<double?> baseLat = const Value.absent(),
            Value<double?> baseLon = const Value.absent(),
            required DateTime createdAt,
            Value<String> description = const Value.absent(),
            Value<String> colorMetric = const Value.absent(),
            Value<String> signalDirection = const Value.absent(),
            Value<String> kind = const Value.absent(),
          }) =>
              CoverageMapsCompanion.insert(
            id: id,
            name: name,
            baseNodeId: baseNodeId,
            baseLat: baseLat,
            baseLon: baseLon,
            createdAt: createdAt,
            description: description,
            colorMetric: colorMetric,
            signalDirection: signalDirection,
            kind: kind,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$CoverageMapsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {baseNodeId = false,
              sessionsRefs = false,
              testPlansRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (sessionsRefs) db.sessions,
                if (testPlansRefs) db.testPlans
              ],
              addJoins: <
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
                      dynamic>>(state) {
                if (baseNodeId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.baseNodeId,
                    referencedTable:
                        $$CoverageMapsTableReferences._baseNodeIdTable(db),
                    referencedColumn:
                        $$CoverageMapsTableReferences._baseNodeIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (sessionsRefs)
                    await $_getPrefetchedData<CoverageMap, $CoverageMapsTable,
                            Session>(
                        currentTable: table,
                        referencedTable: $$CoverageMapsTableReferences
                            ._sessionsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$CoverageMapsTableReferences(db, table, p0)
                                .sessionsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.coverageMapId == item.id),
                        typedResults: items),
                  if (testPlansRefs)
                    await $_getPrefetchedData<CoverageMap, $CoverageMapsTable,
                            TestPlan>(
                        currentTable: table,
                        referencedTable: $$CoverageMapsTableReferences
                            ._testPlansRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$CoverageMapsTableReferences(db, table, p0)
                                .testPlansRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.coverageMapId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$CoverageMapsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CoverageMapsTable,
    CoverageMap,
    $$CoverageMapsTableFilterComposer,
    $$CoverageMapsTableOrderingComposer,
    $$CoverageMapsTableAnnotationComposer,
    $$CoverageMapsTableCreateCompanionBuilder,
    $$CoverageMapsTableUpdateCompanionBuilder,
    (CoverageMap, $$CoverageMapsTableReferences),
    CoverageMap,
    PrefetchHooks Function(
        {bool baseNodeId, bool sessionsRefs, bool testPlansRefs})>;
typedef $$SessionsTableCreateCompanionBuilder = SessionsCompanion Function({
  Value<int> id,
  required int coverageMapId,
  Value<String> name,
  required DateTime startedAt,
  Value<DateTime?> endedAt,
  Value<bool> isActive,
  Value<int?> remoteNodeId,
  Value<int?> baseNodeId,
  Value<String> hwAntenna,
  Value<String> hwNodeModel,
  Value<String> hwNotes,
  Value<String> loraPreset,
  Value<String> protocol,
  Value<int> pingIntervalSec,
  Value<double> packetAirtimeMs,
  Value<int?> mobileRigId,
  Value<int?> baseRigId,
  Value<String?> mobileRigJson,
  Value<String?> baseRigJson,
  Value<double?> radioAirUtilTx,
  Value<double?> radioChannelUtil,
  Value<String> beaconKind,
  Value<int> beaconIntervalSec,
  Value<String?> region,
  Value<int?> frequencySlot,
  Value<int?> txPowerDbm,
  Value<int?> hopLimit,
  Value<double?> frequencyMhz,
  Value<int?> baseTxPowerDbm,
  Value<int?> testStepId,
  Value<int?> runId,
  Value<String?> probeKind,
  Value<int?> lostWindowSec,
  Value<bool> rangeTestActive,
  Value<int> packetCount,
  Value<String> mode,
  Value<bool> recordedWithPro,
  Value<String?> uuid,
  Value<String?> channelName,
});
typedef $$SessionsTableUpdateCompanionBuilder = SessionsCompanion Function({
  Value<int> id,
  Value<int> coverageMapId,
  Value<String> name,
  Value<DateTime> startedAt,
  Value<DateTime?> endedAt,
  Value<bool> isActive,
  Value<int?> remoteNodeId,
  Value<int?> baseNodeId,
  Value<String> hwAntenna,
  Value<String> hwNodeModel,
  Value<String> hwNotes,
  Value<String> loraPreset,
  Value<String> protocol,
  Value<int> pingIntervalSec,
  Value<double> packetAirtimeMs,
  Value<int?> mobileRigId,
  Value<int?> baseRigId,
  Value<String?> mobileRigJson,
  Value<String?> baseRigJson,
  Value<double?> radioAirUtilTx,
  Value<double?> radioChannelUtil,
  Value<String> beaconKind,
  Value<int> beaconIntervalSec,
  Value<String?> region,
  Value<int?> frequencySlot,
  Value<int?> txPowerDbm,
  Value<int?> hopLimit,
  Value<double?> frequencyMhz,
  Value<int?> baseTxPowerDbm,
  Value<int?> testStepId,
  Value<int?> runId,
  Value<String?> probeKind,
  Value<int?> lostWindowSec,
  Value<bool> rangeTestActive,
  Value<int> packetCount,
  Value<String> mode,
  Value<bool> recordedWithPro,
  Value<String?> uuid,
  Value<String?> channelName,
});

final class $$SessionsTableReferences
    extends BaseReferences<_$AppDatabase, $SessionsTable, Session> {
  $$SessionsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $CoverageMapsTable _coverageMapIdTable(_$AppDatabase db) =>
      db.coverageMaps.createAlias(
          $_aliasNameGenerator(db.sessions.coverageMapId, db.coverageMaps.id));

  $$CoverageMapsTableProcessedTableManager get coverageMapId {
    final $_column = $_itemColumn<int>('coverage_map_id')!;

    final manager = $$CoverageMapsTableTableManager($_db, $_db.coverageMaps)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_coverageMapIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $NodesTable _remoteNodeIdTable(_$AppDatabase db) => db.nodes
      .createAlias($_aliasNameGenerator(db.sessions.remoteNodeId, db.nodes.id));

  $$NodesTableProcessedTableManager? get remoteNodeId {
    final $_column = $_itemColumn<int>('remote_node_id');
    if ($_column == null) return null;
    final manager = $$NodesTableTableManager($_db, $_db.nodes)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_remoteNodeIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $NodesTable _baseNodeIdTable(_$AppDatabase db) => db.nodes
      .createAlias($_aliasNameGenerator(db.sessions.baseNodeId, db.nodes.id));

  $$NodesTableProcessedTableManager? get baseNodeId {
    final $_column = $_itemColumn<int>('base_node_id');
    if ($_column == null) return null;
    final manager = $$NodesTableTableManager($_db, $_db.nodes)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_baseNodeIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$PacketEventsTable, List<PacketEvent>>
      _packetEventsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
          db.packetEvents,
          aliasName:
              $_aliasNameGenerator(db.sessions.id, db.packetEvents.sessionId));

  $$PacketEventsTableProcessedTableManager get packetEventsRefs {
    final manager = $$PacketEventsTableTableManager($_db, $_db.packetEvents)
        .filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_packetEventsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$TestStepsTable, List<TestStep>>
      _testStepsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.testSteps,
              aliasName:
                  $_aliasNameGenerator(db.sessions.id, db.testSteps.sessionId));

  $$TestStepsTableProcessedTableManager get testStepsRefs {
    final manager = $$TestStepsTableTableManager($_db, $_db.testSteps)
        .filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_testStepsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$SessionRelaysTable, List<SessionRelay>>
      _sessionRelaysRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.sessionRelays,
              aliasName: $_aliasNameGenerator(
                  db.sessions.id, db.sessionRelays.sessionId));

  $$SessionRelaysTableProcessedTableManager get sessionRelaysRefs {
    final manager = $$SessionRelaysTableTableManager($_db, $_db.sessionRelays)
        .filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_sessionRelaysRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$TrackPointsTable, List<TrackPoint>>
      _trackPointsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
          db.trackPoints,
          aliasName:
              $_aliasNameGenerator(db.sessions.id, db.trackPoints.sessionId));

  $$TrackPointsTableProcessedTableManager get trackPointsRefs {
    final manager = $$TrackPointsTableTableManager($_db, $_db.trackPoints)
        .filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_trackPointsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$SessionLinkGapsTable, List<SessionLinkGap>>
      _sessionLinkGapsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.sessionLinkGaps,
              aliasName: $_aliasNameGenerator(
                  db.sessions.id, db.sessionLinkGaps.sessionId));

  $$SessionLinkGapsTableProcessedTableManager get sessionLinkGapsRefs {
    final manager =
        $$SessionLinkGapsTableTableManager($_db, $_db.sessionLinkGaps)
            .filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_sessionLinkGapsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$NodeReadingsTable, List<NodeReadingRow>>
      _nodeReadingsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
          db.nodeReadings,
          aliasName:
              $_aliasNameGenerator(db.sessions.id, db.nodeReadings.sessionId));

  $$NodeReadingsTableProcessedTableManager get nodeReadingsRefs {
    final manager = $$NodeReadingsTableTableManager($_db, $_db.nodeReadings)
        .filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_nodeReadingsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$NeighborReportsTable, List<NeighborReportRow>>
      _neighborReportsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.neighborReports,
              aliasName: $_aliasNameGenerator(
                  db.sessions.id, db.neighborReports.sessionId));

  $$NeighborReportsTableProcessedTableManager get neighborReportsRefs {
    final manager =
        $$NeighborReportsTableTableManager($_db, $_db.neighborReports)
            .filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_neighborReportsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$SessionsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
      column: $table.endedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isActive => $composableBuilder(
      column: $table.isActive, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get hwAntenna => $composableBuilder(
      column: $table.hwAntenna, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get hwNodeModel => $composableBuilder(
      column: $table.hwNodeModel, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get hwNotes => $composableBuilder(
      column: $table.hwNotes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get loraPreset => $composableBuilder(
      column: $table.loraPreset, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get protocol => $composableBuilder(
      column: $table.protocol, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get pingIntervalSec => $composableBuilder(
      column: $table.pingIntervalSec,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get packetAirtimeMs => $composableBuilder(
      column: $table.packetAirtimeMs,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get mobileRigId => $composableBuilder(
      column: $table.mobileRigId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get baseRigId => $composableBuilder(
      column: $table.baseRigId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mobileRigJson => $composableBuilder(
      column: $table.mobileRigJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get baseRigJson => $composableBuilder(
      column: $table.baseRigJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get radioAirUtilTx => $composableBuilder(
      column: $table.radioAirUtilTx,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get radioChannelUtil => $composableBuilder(
      column: $table.radioChannelUtil,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get beaconKind => $composableBuilder(
      column: $table.beaconKind, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get beaconIntervalSec => $composableBuilder(
      column: $table.beaconIntervalSec,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get region => $composableBuilder(
      column: $table.region, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get frequencySlot => $composableBuilder(
      column: $table.frequencySlot, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get txPowerDbm => $composableBuilder(
      column: $table.txPowerDbm, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hopLimit => $composableBuilder(
      column: $table.hopLimit, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get frequencyMhz => $composableBuilder(
      column: $table.frequencyMhz, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get baseTxPowerDbm => $composableBuilder(
      column: $table.baseTxPowerDbm,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get testStepId => $composableBuilder(
      column: $table.testStepId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get runId => $composableBuilder(
      column: $table.runId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get probeKind => $composableBuilder(
      column: $table.probeKind, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get lostWindowSec => $composableBuilder(
      column: $table.lostWindowSec, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get rangeTestActive => $composableBuilder(
      column: $table.rangeTestActive,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get packetCount => $composableBuilder(
      column: $table.packetCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mode => $composableBuilder(
      column: $table.mode, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get recordedWithPro => $composableBuilder(
      column: $table.recordedWithPro,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get uuid => $composableBuilder(
      column: $table.uuid, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get channelName => $composableBuilder(
      column: $table.channelName, builder: (column) => ColumnFilters(column));

  $$CoverageMapsTableFilterComposer get coverageMapId {
    final $$CoverageMapsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.coverageMapId,
        referencedTable: $db.coverageMaps,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CoverageMapsTableFilterComposer(
              $db: $db,
              $table: $db.coverageMaps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$NodesTableFilterComposer get remoteNodeId {
    final $$NodesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.remoteNodeId,
        referencedTable: $db.nodes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodesTableFilterComposer(
              $db: $db,
              $table: $db.nodes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$NodesTableFilterComposer get baseNodeId {
    final $$NodesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.baseNodeId,
        referencedTable: $db.nodes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodesTableFilterComposer(
              $db: $db,
              $table: $db.nodes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> packetEventsRefs(
      Expression<bool> Function($$PacketEventsTableFilterComposer f) f) {
    final $$PacketEventsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.packetEvents,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PacketEventsTableFilterComposer(
              $db: $db,
              $table: $db.packetEvents,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> testStepsRefs(
      Expression<bool> Function($$TestStepsTableFilterComposer f) f) {
    final $$TestStepsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.testSteps,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TestStepsTableFilterComposer(
              $db: $db,
              $table: $db.testSteps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> sessionRelaysRefs(
      Expression<bool> Function($$SessionRelaysTableFilterComposer f) f) {
    final $$SessionRelaysTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.sessionRelays,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionRelaysTableFilterComposer(
              $db: $db,
              $table: $db.sessionRelays,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> trackPointsRefs(
      Expression<bool> Function($$TrackPointsTableFilterComposer f) f) {
    final $$TrackPointsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.trackPoints,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TrackPointsTableFilterComposer(
              $db: $db,
              $table: $db.trackPoints,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> sessionLinkGapsRefs(
      Expression<bool> Function($$SessionLinkGapsTableFilterComposer f) f) {
    final $$SessionLinkGapsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.sessionLinkGaps,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionLinkGapsTableFilterComposer(
              $db: $db,
              $table: $db.sessionLinkGaps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> nodeReadingsRefs(
      Expression<bool> Function($$NodeReadingsTableFilterComposer f) f) {
    final $$NodeReadingsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.nodeReadings,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodeReadingsTableFilterComposer(
              $db: $db,
              $table: $db.nodeReadings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> neighborReportsRefs(
      Expression<bool> Function($$NeighborReportsTableFilterComposer f) f) {
    final $$NeighborReportsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.neighborReports,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NeighborReportsTableFilterComposer(
              $db: $db,
              $table: $db.neighborReports,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$SessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
      column: $table.endedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isActive => $composableBuilder(
      column: $table.isActive, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get hwAntenna => $composableBuilder(
      column: $table.hwAntenna, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get hwNodeModel => $composableBuilder(
      column: $table.hwNodeModel, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get hwNotes => $composableBuilder(
      column: $table.hwNotes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get loraPreset => $composableBuilder(
      column: $table.loraPreset, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get protocol => $composableBuilder(
      column: $table.protocol, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get pingIntervalSec => $composableBuilder(
      column: $table.pingIntervalSec,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get packetAirtimeMs => $composableBuilder(
      column: $table.packetAirtimeMs,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get mobileRigId => $composableBuilder(
      column: $table.mobileRigId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get baseRigId => $composableBuilder(
      column: $table.baseRigId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mobileRigJson => $composableBuilder(
      column: $table.mobileRigJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get baseRigJson => $composableBuilder(
      column: $table.baseRigJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get radioAirUtilTx => $composableBuilder(
      column: $table.radioAirUtilTx,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get radioChannelUtil => $composableBuilder(
      column: $table.radioChannelUtil,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get beaconKind => $composableBuilder(
      column: $table.beaconKind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get beaconIntervalSec => $composableBuilder(
      column: $table.beaconIntervalSec,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get region => $composableBuilder(
      column: $table.region, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get frequencySlot => $composableBuilder(
      column: $table.frequencySlot,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get txPowerDbm => $composableBuilder(
      column: $table.txPowerDbm, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hopLimit => $composableBuilder(
      column: $table.hopLimit, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get frequencyMhz => $composableBuilder(
      column: $table.frequencyMhz,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get baseTxPowerDbm => $composableBuilder(
      column: $table.baseTxPowerDbm,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get testStepId => $composableBuilder(
      column: $table.testStepId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get runId => $composableBuilder(
      column: $table.runId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get probeKind => $composableBuilder(
      column: $table.probeKind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get lostWindowSec => $composableBuilder(
      column: $table.lostWindowSec,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get rangeTestActive => $composableBuilder(
      column: $table.rangeTestActive,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get packetCount => $composableBuilder(
      column: $table.packetCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mode => $composableBuilder(
      column: $table.mode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get recordedWithPro => $composableBuilder(
      column: $table.recordedWithPro,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get uuid => $composableBuilder(
      column: $table.uuid, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get channelName => $composableBuilder(
      column: $table.channelName, builder: (column) => ColumnOrderings(column));

  $$CoverageMapsTableOrderingComposer get coverageMapId {
    final $$CoverageMapsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.coverageMapId,
        referencedTable: $db.coverageMaps,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CoverageMapsTableOrderingComposer(
              $db: $db,
              $table: $db.coverageMaps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$NodesTableOrderingComposer get remoteNodeId {
    final $$NodesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.remoteNodeId,
        referencedTable: $db.nodes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodesTableOrderingComposer(
              $db: $db,
              $table: $db.nodes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$NodesTableOrderingComposer get baseNodeId {
    final $$NodesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.baseNodeId,
        referencedTable: $db.nodes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodesTableOrderingComposer(
              $db: $db,
              $table: $db.nodes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableAnnotationComposer({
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

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<bool> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);

  GeneratedColumn<String> get hwAntenna =>
      $composableBuilder(column: $table.hwAntenna, builder: (column) => column);

  GeneratedColumn<String> get hwNodeModel => $composableBuilder(
      column: $table.hwNodeModel, builder: (column) => column);

  GeneratedColumn<String> get hwNotes =>
      $composableBuilder(column: $table.hwNotes, builder: (column) => column);

  GeneratedColumn<String> get loraPreset => $composableBuilder(
      column: $table.loraPreset, builder: (column) => column);

  GeneratedColumn<String> get protocol =>
      $composableBuilder(column: $table.protocol, builder: (column) => column);

  GeneratedColumn<int> get pingIntervalSec => $composableBuilder(
      column: $table.pingIntervalSec, builder: (column) => column);

  GeneratedColumn<double> get packetAirtimeMs => $composableBuilder(
      column: $table.packetAirtimeMs, builder: (column) => column);

  GeneratedColumn<int> get mobileRigId => $composableBuilder(
      column: $table.mobileRigId, builder: (column) => column);

  GeneratedColumn<int> get baseRigId =>
      $composableBuilder(column: $table.baseRigId, builder: (column) => column);

  GeneratedColumn<String> get mobileRigJson => $composableBuilder(
      column: $table.mobileRigJson, builder: (column) => column);

  GeneratedColumn<String> get baseRigJson => $composableBuilder(
      column: $table.baseRigJson, builder: (column) => column);

  GeneratedColumn<double> get radioAirUtilTx => $composableBuilder(
      column: $table.radioAirUtilTx, builder: (column) => column);

  GeneratedColumn<double> get radioChannelUtil => $composableBuilder(
      column: $table.radioChannelUtil, builder: (column) => column);

  GeneratedColumn<String> get beaconKind => $composableBuilder(
      column: $table.beaconKind, builder: (column) => column);

  GeneratedColumn<int> get beaconIntervalSec => $composableBuilder(
      column: $table.beaconIntervalSec, builder: (column) => column);

  GeneratedColumn<String> get region =>
      $composableBuilder(column: $table.region, builder: (column) => column);

  GeneratedColumn<int> get frequencySlot => $composableBuilder(
      column: $table.frequencySlot, builder: (column) => column);

  GeneratedColumn<int> get txPowerDbm => $composableBuilder(
      column: $table.txPowerDbm, builder: (column) => column);

  GeneratedColumn<int> get hopLimit =>
      $composableBuilder(column: $table.hopLimit, builder: (column) => column);

  GeneratedColumn<double> get frequencyMhz => $composableBuilder(
      column: $table.frequencyMhz, builder: (column) => column);

  GeneratedColumn<int> get baseTxPowerDbm => $composableBuilder(
      column: $table.baseTxPowerDbm, builder: (column) => column);

  GeneratedColumn<int> get testStepId => $composableBuilder(
      column: $table.testStepId, builder: (column) => column);

  GeneratedColumn<int> get runId =>
      $composableBuilder(column: $table.runId, builder: (column) => column);

  GeneratedColumn<String> get probeKind =>
      $composableBuilder(column: $table.probeKind, builder: (column) => column);

  GeneratedColumn<int> get lostWindowSec => $composableBuilder(
      column: $table.lostWindowSec, builder: (column) => column);

  GeneratedColumn<bool> get rangeTestActive => $composableBuilder(
      column: $table.rangeTestActive, builder: (column) => column);

  GeneratedColumn<int> get packetCount => $composableBuilder(
      column: $table.packetCount, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<bool> get recordedWithPro => $composableBuilder(
      column: $table.recordedWithPro, builder: (column) => column);

  GeneratedColumn<String> get uuid =>
      $composableBuilder(column: $table.uuid, builder: (column) => column);

  GeneratedColumn<String> get channelName => $composableBuilder(
      column: $table.channelName, builder: (column) => column);

  $$CoverageMapsTableAnnotationComposer get coverageMapId {
    final $$CoverageMapsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.coverageMapId,
        referencedTable: $db.coverageMaps,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CoverageMapsTableAnnotationComposer(
              $db: $db,
              $table: $db.coverageMaps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$NodesTableAnnotationComposer get remoteNodeId {
    final $$NodesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.remoteNodeId,
        referencedTable: $db.nodes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodesTableAnnotationComposer(
              $db: $db,
              $table: $db.nodes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$NodesTableAnnotationComposer get baseNodeId {
    final $$NodesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.baseNodeId,
        referencedTable: $db.nodes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodesTableAnnotationComposer(
              $db: $db,
              $table: $db.nodes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> packetEventsRefs<T extends Object>(
      Expression<T> Function($$PacketEventsTableAnnotationComposer a) f) {
    final $$PacketEventsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.packetEvents,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PacketEventsTableAnnotationComposer(
              $db: $db,
              $table: $db.packetEvents,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> testStepsRefs<T extends Object>(
      Expression<T> Function($$TestStepsTableAnnotationComposer a) f) {
    final $$TestStepsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.testSteps,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TestStepsTableAnnotationComposer(
              $db: $db,
              $table: $db.testSteps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> sessionRelaysRefs<T extends Object>(
      Expression<T> Function($$SessionRelaysTableAnnotationComposer a) f) {
    final $$SessionRelaysTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.sessionRelays,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionRelaysTableAnnotationComposer(
              $db: $db,
              $table: $db.sessionRelays,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> trackPointsRefs<T extends Object>(
      Expression<T> Function($$TrackPointsTableAnnotationComposer a) f) {
    final $$TrackPointsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.trackPoints,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TrackPointsTableAnnotationComposer(
              $db: $db,
              $table: $db.trackPoints,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> sessionLinkGapsRefs<T extends Object>(
      Expression<T> Function($$SessionLinkGapsTableAnnotationComposer a) f) {
    final $$SessionLinkGapsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.sessionLinkGaps,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionLinkGapsTableAnnotationComposer(
              $db: $db,
              $table: $db.sessionLinkGaps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> nodeReadingsRefs<T extends Object>(
      Expression<T> Function($$NodeReadingsTableAnnotationComposer a) f) {
    final $$NodeReadingsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.nodeReadings,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodeReadingsTableAnnotationComposer(
              $db: $db,
              $table: $db.nodeReadings,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> neighborReportsRefs<T extends Object>(
      Expression<T> Function($$NeighborReportsTableAnnotationComposer a) f) {
    final $$NeighborReportsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.neighborReports,
        getReferencedColumn: (t) => t.sessionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NeighborReportsTableAnnotationComposer(
              $db: $db,
              $table: $db.neighborReports,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$SessionsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SessionsTable,
    Session,
    $$SessionsTableFilterComposer,
    $$SessionsTableOrderingComposer,
    $$SessionsTableAnnotationComposer,
    $$SessionsTableCreateCompanionBuilder,
    $$SessionsTableUpdateCompanionBuilder,
    (Session, $$SessionsTableReferences),
    Session,
    PrefetchHooks Function(
        {bool coverageMapId,
        bool remoteNodeId,
        bool baseNodeId,
        bool packetEventsRefs,
        bool testStepsRefs,
        bool sessionRelaysRefs,
        bool trackPointsRefs,
        bool sessionLinkGapsRefs,
        bool nodeReadingsRefs,
        bool neighborReportsRefs})> {
  $$SessionsTableTableManager(_$AppDatabase db, $SessionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> coverageMapId = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<DateTime> startedAt = const Value.absent(),
            Value<DateTime?> endedAt = const Value.absent(),
            Value<bool> isActive = const Value.absent(),
            Value<int?> remoteNodeId = const Value.absent(),
            Value<int?> baseNodeId = const Value.absent(),
            Value<String> hwAntenna = const Value.absent(),
            Value<String> hwNodeModel = const Value.absent(),
            Value<String> hwNotes = const Value.absent(),
            Value<String> loraPreset = const Value.absent(),
            Value<String> protocol = const Value.absent(),
            Value<int> pingIntervalSec = const Value.absent(),
            Value<double> packetAirtimeMs = const Value.absent(),
            Value<int?> mobileRigId = const Value.absent(),
            Value<int?> baseRigId = const Value.absent(),
            Value<String?> mobileRigJson = const Value.absent(),
            Value<String?> baseRigJson = const Value.absent(),
            Value<double?> radioAirUtilTx = const Value.absent(),
            Value<double?> radioChannelUtil = const Value.absent(),
            Value<String> beaconKind = const Value.absent(),
            Value<int> beaconIntervalSec = const Value.absent(),
            Value<String?> region = const Value.absent(),
            Value<int?> frequencySlot = const Value.absent(),
            Value<int?> txPowerDbm = const Value.absent(),
            Value<int?> hopLimit = const Value.absent(),
            Value<double?> frequencyMhz = const Value.absent(),
            Value<int?> baseTxPowerDbm = const Value.absent(),
            Value<int?> testStepId = const Value.absent(),
            Value<int?> runId = const Value.absent(),
            Value<String?> probeKind = const Value.absent(),
            Value<int?> lostWindowSec = const Value.absent(),
            Value<bool> rangeTestActive = const Value.absent(),
            Value<int> packetCount = const Value.absent(),
            Value<String> mode = const Value.absent(),
            Value<bool> recordedWithPro = const Value.absent(),
            Value<String?> uuid = const Value.absent(),
            Value<String?> channelName = const Value.absent(),
          }) =>
              SessionsCompanion(
            id: id,
            coverageMapId: coverageMapId,
            name: name,
            startedAt: startedAt,
            endedAt: endedAt,
            isActive: isActive,
            remoteNodeId: remoteNodeId,
            baseNodeId: baseNodeId,
            hwAntenna: hwAntenna,
            hwNodeModel: hwNodeModel,
            hwNotes: hwNotes,
            loraPreset: loraPreset,
            protocol: protocol,
            pingIntervalSec: pingIntervalSec,
            packetAirtimeMs: packetAirtimeMs,
            mobileRigId: mobileRigId,
            baseRigId: baseRigId,
            mobileRigJson: mobileRigJson,
            baseRigJson: baseRigJson,
            radioAirUtilTx: radioAirUtilTx,
            radioChannelUtil: radioChannelUtil,
            beaconKind: beaconKind,
            beaconIntervalSec: beaconIntervalSec,
            region: region,
            frequencySlot: frequencySlot,
            txPowerDbm: txPowerDbm,
            hopLimit: hopLimit,
            frequencyMhz: frequencyMhz,
            baseTxPowerDbm: baseTxPowerDbm,
            testStepId: testStepId,
            runId: runId,
            probeKind: probeKind,
            lostWindowSec: lostWindowSec,
            rangeTestActive: rangeTestActive,
            packetCount: packetCount,
            mode: mode,
            recordedWithPro: recordedWithPro,
            uuid: uuid,
            channelName: channelName,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int coverageMapId,
            Value<String> name = const Value.absent(),
            required DateTime startedAt,
            Value<DateTime?> endedAt = const Value.absent(),
            Value<bool> isActive = const Value.absent(),
            Value<int?> remoteNodeId = const Value.absent(),
            Value<int?> baseNodeId = const Value.absent(),
            Value<String> hwAntenna = const Value.absent(),
            Value<String> hwNodeModel = const Value.absent(),
            Value<String> hwNotes = const Value.absent(),
            Value<String> loraPreset = const Value.absent(),
            Value<String> protocol = const Value.absent(),
            Value<int> pingIntervalSec = const Value.absent(),
            Value<double> packetAirtimeMs = const Value.absent(),
            Value<int?> mobileRigId = const Value.absent(),
            Value<int?> baseRigId = const Value.absent(),
            Value<String?> mobileRigJson = const Value.absent(),
            Value<String?> baseRigJson = const Value.absent(),
            Value<double?> radioAirUtilTx = const Value.absent(),
            Value<double?> radioChannelUtil = const Value.absent(),
            Value<String> beaconKind = const Value.absent(),
            Value<int> beaconIntervalSec = const Value.absent(),
            Value<String?> region = const Value.absent(),
            Value<int?> frequencySlot = const Value.absent(),
            Value<int?> txPowerDbm = const Value.absent(),
            Value<int?> hopLimit = const Value.absent(),
            Value<double?> frequencyMhz = const Value.absent(),
            Value<int?> baseTxPowerDbm = const Value.absent(),
            Value<int?> testStepId = const Value.absent(),
            Value<int?> runId = const Value.absent(),
            Value<String?> probeKind = const Value.absent(),
            Value<int?> lostWindowSec = const Value.absent(),
            Value<bool> rangeTestActive = const Value.absent(),
            Value<int> packetCount = const Value.absent(),
            Value<String> mode = const Value.absent(),
            Value<bool> recordedWithPro = const Value.absent(),
            Value<String?> uuid = const Value.absent(),
            Value<String?> channelName = const Value.absent(),
          }) =>
              SessionsCompanion.insert(
            id: id,
            coverageMapId: coverageMapId,
            name: name,
            startedAt: startedAt,
            endedAt: endedAt,
            isActive: isActive,
            remoteNodeId: remoteNodeId,
            baseNodeId: baseNodeId,
            hwAntenna: hwAntenna,
            hwNodeModel: hwNodeModel,
            hwNotes: hwNotes,
            loraPreset: loraPreset,
            protocol: protocol,
            pingIntervalSec: pingIntervalSec,
            packetAirtimeMs: packetAirtimeMs,
            mobileRigId: mobileRigId,
            baseRigId: baseRigId,
            mobileRigJson: mobileRigJson,
            baseRigJson: baseRigJson,
            radioAirUtilTx: radioAirUtilTx,
            radioChannelUtil: radioChannelUtil,
            beaconKind: beaconKind,
            beaconIntervalSec: beaconIntervalSec,
            region: region,
            frequencySlot: frequencySlot,
            txPowerDbm: txPowerDbm,
            hopLimit: hopLimit,
            frequencyMhz: frequencyMhz,
            baseTxPowerDbm: baseTxPowerDbm,
            testStepId: testStepId,
            runId: runId,
            probeKind: probeKind,
            lostWindowSec: lostWindowSec,
            rangeTestActive: rangeTestActive,
            packetCount: packetCount,
            mode: mode,
            recordedWithPro: recordedWithPro,
            uuid: uuid,
            channelName: channelName,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$SessionsTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: (
              {coverageMapId = false,
              remoteNodeId = false,
              baseNodeId = false,
              packetEventsRefs = false,
              testStepsRefs = false,
              sessionRelaysRefs = false,
              trackPointsRefs = false,
              sessionLinkGapsRefs = false,
              nodeReadingsRefs = false,
              neighborReportsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (packetEventsRefs) db.packetEvents,
                if (testStepsRefs) db.testSteps,
                if (sessionRelaysRefs) db.sessionRelays,
                if (trackPointsRefs) db.trackPoints,
                if (sessionLinkGapsRefs) db.sessionLinkGaps,
                if (nodeReadingsRefs) db.nodeReadings,
                if (neighborReportsRefs) db.neighborReports
              ],
              addJoins: <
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
                      dynamic>>(state) {
                if (coverageMapId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.coverageMapId,
                    referencedTable:
                        $$SessionsTableReferences._coverageMapIdTable(db),
                    referencedColumn:
                        $$SessionsTableReferences._coverageMapIdTable(db).id,
                  ) as T;
                }
                if (remoteNodeId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.remoteNodeId,
                    referencedTable:
                        $$SessionsTableReferences._remoteNodeIdTable(db),
                    referencedColumn:
                        $$SessionsTableReferences._remoteNodeIdTable(db).id,
                  ) as T;
                }
                if (baseNodeId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.baseNodeId,
                    referencedTable:
                        $$SessionsTableReferences._baseNodeIdTable(db),
                    referencedColumn:
                        $$SessionsTableReferences._baseNodeIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (packetEventsRefs)
                    await $_getPrefetchedData<Session, $SessionsTable,
                            PacketEvent>(
                        currentTable: table,
                        referencedTable: $$SessionsTableReferences
                            ._packetEventsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$SessionsTableReferences(db, table, p0)
                                .packetEventsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sessionId == item.id),
                        typedResults: items),
                  if (testStepsRefs)
                    await $_getPrefetchedData<Session, $SessionsTable,
                            TestStep>(
                        currentTable: table,
                        referencedTable:
                            $$SessionsTableReferences._testStepsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$SessionsTableReferences(db, table, p0)
                                .testStepsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sessionId == item.id),
                        typedResults: items),
                  if (sessionRelaysRefs)
                    await $_getPrefetchedData<Session, $SessionsTable,
                            SessionRelay>(
                        currentTable: table,
                        referencedTable: $$SessionsTableReferences
                            ._sessionRelaysRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$SessionsTableReferences(db, table, p0)
                                .sessionRelaysRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sessionId == item.id),
                        typedResults: items),
                  if (trackPointsRefs)
                    await $_getPrefetchedData<Session, $SessionsTable,
                            TrackPoint>(
                        currentTable: table,
                        referencedTable:
                            $$SessionsTableReferences._trackPointsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$SessionsTableReferences(db, table, p0)
                                .trackPointsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sessionId == item.id),
                        typedResults: items),
                  if (sessionLinkGapsRefs)
                    await $_getPrefetchedData<Session, $SessionsTable,
                            SessionLinkGap>(
                        currentTable: table,
                        referencedTable: $$SessionsTableReferences
                            ._sessionLinkGapsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$SessionsTableReferences(db, table, p0)
                                .sessionLinkGapsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sessionId == item.id),
                        typedResults: items),
                  if (nodeReadingsRefs)
                    await $_getPrefetchedData<Session, $SessionsTable,
                            NodeReadingRow>(
                        currentTable: table,
                        referencedTable: $$SessionsTableReferences
                            ._nodeReadingsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$SessionsTableReferences(db, table, p0)
                                .nodeReadingsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sessionId == item.id),
                        typedResults: items),
                  if (neighborReportsRefs)
                    await $_getPrefetchedData<Session, $SessionsTable,
                            NeighborReportRow>(
                        currentTable: table,
                        referencedTable: $$SessionsTableReferences
                            ._neighborReportsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$SessionsTableReferences(db, table, p0)
                                .neighborReportsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.sessionId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$SessionsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SessionsTable,
    Session,
    $$SessionsTableFilterComposer,
    $$SessionsTableOrderingComposer,
    $$SessionsTableAnnotationComposer,
    $$SessionsTableCreateCompanionBuilder,
    $$SessionsTableUpdateCompanionBuilder,
    (Session, $$SessionsTableReferences),
    Session,
    PrefetchHooks Function(
        {bool coverageMapId,
        bool remoteNodeId,
        bool baseNodeId,
        bool packetEventsRefs,
        bool testStepsRefs,
        bool sessionRelaysRefs,
        bool trackPointsRefs,
        bool sessionLinkGapsRefs,
        bool nodeReadingsRefs,
        bool neighborReportsRefs})>;
typedef $$PacketEventsTableCreateCompanionBuilder = PacketEventsCompanion
    Function({
  Value<int> id,
  required int sessionId,
  required DateTime timestamp,
  required String direction,
  required int sourceNodeId,
  Value<double?> rxSnr,
  Value<int?> rxRssi,
  Value<int> hopCount,
  Value<double?> rxLat,
  Value<double?> rxLon,
  Value<double?> rxAlt,
  Value<double?> gpsAccuracy,
  required String packetType,
  Value<int?> meshPacketId,
  Value<int> channelIndex,
  Value<bool> viaMqtt,
  Value<int?> seq,
  Value<String> sourceKind,
  Value<double?> baseChannelUtil,
  Value<double?> uplinkSnr,
  Value<int?> fromNodeNum,
  Value<int?> toNodeNum,
  Value<int?> hopStart,
  Value<int?> hopLimit,
  Value<int?> relayNode,
  Value<int?> uplinkRssi,
  Value<int?> uplinkHopCount,
  Value<int?> uplinkRelay,
  Value<DateTime?> baseRxAt,
  Value<int?> outLegMs,
  Value<int?> backLegMs,
  Value<int?> baseProcessingMs,
  Value<int?> baseTxPowerDbm,
  Value<String?> baseDeviceRole,
  Value<double?> relayRxSnr,
  Value<int?> relayRxRssi,
  Value<String?> routeOut,
  Value<String?> routeBack,
  Value<String?> snrOutHops,
  Value<String?> snrBackHops,
  Value<String?> traceError,
  Value<DateTime?> radioRxTime,
});
typedef $$PacketEventsTableUpdateCompanionBuilder = PacketEventsCompanion
    Function({
  Value<int> id,
  Value<int> sessionId,
  Value<DateTime> timestamp,
  Value<String> direction,
  Value<int> sourceNodeId,
  Value<double?> rxSnr,
  Value<int?> rxRssi,
  Value<int> hopCount,
  Value<double?> rxLat,
  Value<double?> rxLon,
  Value<double?> rxAlt,
  Value<double?> gpsAccuracy,
  Value<String> packetType,
  Value<int?> meshPacketId,
  Value<int> channelIndex,
  Value<bool> viaMqtt,
  Value<int?> seq,
  Value<String> sourceKind,
  Value<double?> baseChannelUtil,
  Value<double?> uplinkSnr,
  Value<int?> fromNodeNum,
  Value<int?> toNodeNum,
  Value<int?> hopStart,
  Value<int?> hopLimit,
  Value<int?> relayNode,
  Value<int?> uplinkRssi,
  Value<int?> uplinkHopCount,
  Value<int?> uplinkRelay,
  Value<DateTime?> baseRxAt,
  Value<int?> outLegMs,
  Value<int?> backLegMs,
  Value<int?> baseProcessingMs,
  Value<int?> baseTxPowerDbm,
  Value<String?> baseDeviceRole,
  Value<double?> relayRxSnr,
  Value<int?> relayRxRssi,
  Value<String?> routeOut,
  Value<String?> routeBack,
  Value<String?> snrOutHops,
  Value<String?> snrBackHops,
  Value<String?> traceError,
  Value<DateTime?> radioRxTime,
});

final class $$PacketEventsTableReferences
    extends BaseReferences<_$AppDatabase, $PacketEventsTable, PacketEvent> {
  $$PacketEventsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SessionsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessions.createAlias(
          $_aliasNameGenerator(db.packetEvents.sessionId, db.sessions.id));

  $$SessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$SessionsTableTableManager($_db, $_db.sessions)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $NodesTable _sourceNodeIdTable(_$AppDatabase db) =>
      db.nodes.createAlias(
          $_aliasNameGenerator(db.packetEvents.sourceNodeId, db.nodes.id));

  $$NodesTableProcessedTableManager get sourceNodeId {
    final $_column = $_itemColumn<int>('source_node_id')!;

    final manager = $$NodesTableTableManager($_db, $_db.nodes)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sourceNodeIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$PingCorrelationsTable, List<PingCorrelation>>
      _pingCorrelationsTxTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.pingCorrelations,
              aliasName: $_aliasNameGenerator(
                  db.packetEvents.id, db.pingCorrelations.txEventId));

  $$PingCorrelationsTableProcessedTableManager get pingCorrelationsTx {
    final manager =
        $$PingCorrelationsTableTableManager($_db, $_db.pingCorrelations)
            .filter((f) => f.txEventId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_pingCorrelationsTxTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$PingCorrelationsTable, List<PingCorrelation>>
      _pingCorrelationsAckTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.pingCorrelations,
              aliasName: $_aliasNameGenerator(
                  db.packetEvents.id, db.pingCorrelations.ackEventId));

  $$PingCorrelationsTableProcessedTableManager get pingCorrelationsAck {
    final manager =
        $$PingCorrelationsTableTableManager($_db, $_db.pingCorrelations)
            .filter((f) => f.ackEventId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_pingCorrelationsAckTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$PacketEventsTableFilterComposer
    extends Composer<_$AppDatabase, $PacketEventsTable> {
  $$PacketEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get direction => $composableBuilder(
      column: $table.direction, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get rxSnr => $composableBuilder(
      column: $table.rxSnr, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rxRssi => $composableBuilder(
      column: $table.rxRssi, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hopCount => $composableBuilder(
      column: $table.hopCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get rxLat => $composableBuilder(
      column: $table.rxLat, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get rxLon => $composableBuilder(
      column: $table.rxLon, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get rxAlt => $composableBuilder(
      column: $table.rxAlt, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get gpsAccuracy => $composableBuilder(
      column: $table.gpsAccuracy, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get packetType => $composableBuilder(
      column: $table.packetType, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get meshPacketId => $composableBuilder(
      column: $table.meshPacketId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get channelIndex => $composableBuilder(
      column: $table.channelIndex, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get viaMqtt => $composableBuilder(
      column: $table.viaMqtt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get seq => $composableBuilder(
      column: $table.seq, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sourceKind => $composableBuilder(
      column: $table.sourceKind, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get baseChannelUtil => $composableBuilder(
      column: $table.baseChannelUtil,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get uplinkSnr => $composableBuilder(
      column: $table.uplinkSnr, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get fromNodeNum => $composableBuilder(
      column: $table.fromNodeNum, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get toNodeNum => $composableBuilder(
      column: $table.toNodeNum, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hopStart => $composableBuilder(
      column: $table.hopStart, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hopLimit => $composableBuilder(
      column: $table.hopLimit, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get relayNode => $composableBuilder(
      column: $table.relayNode, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get uplinkRssi => $composableBuilder(
      column: $table.uplinkRssi, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get uplinkHopCount => $composableBuilder(
      column: $table.uplinkHopCount,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get uplinkRelay => $composableBuilder(
      column: $table.uplinkRelay, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get baseRxAt => $composableBuilder(
      column: $table.baseRxAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get outLegMs => $composableBuilder(
      column: $table.outLegMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get backLegMs => $composableBuilder(
      column: $table.backLegMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get baseProcessingMs => $composableBuilder(
      column: $table.baseProcessingMs,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get baseTxPowerDbm => $composableBuilder(
      column: $table.baseTxPowerDbm,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get baseDeviceRole => $composableBuilder(
      column: $table.baseDeviceRole,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get relayRxSnr => $composableBuilder(
      column: $table.relayRxSnr, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get relayRxRssi => $composableBuilder(
      column: $table.relayRxRssi, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get routeOut => $composableBuilder(
      column: $table.routeOut, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get routeBack => $composableBuilder(
      column: $table.routeBack, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get snrOutHops => $composableBuilder(
      column: $table.snrOutHops, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get snrBackHops => $composableBuilder(
      column: $table.snrBackHops, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get traceError => $composableBuilder(
      column: $table.traceError, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get radioRxTime => $composableBuilder(
      column: $table.radioRxTime, builder: (column) => ColumnFilters(column));

  $$SessionsTableFilterComposer get sessionId {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableFilterComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$NodesTableFilterComposer get sourceNodeId {
    final $$NodesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceNodeId,
        referencedTable: $db.nodes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodesTableFilterComposer(
              $db: $db,
              $table: $db.nodes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> pingCorrelationsTx(
      Expression<bool> Function($$PingCorrelationsTableFilterComposer f) f) {
    final $$PingCorrelationsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.pingCorrelations,
        getReferencedColumn: (t) => t.txEventId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PingCorrelationsTableFilterComposer(
              $db: $db,
              $table: $db.pingCorrelations,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> pingCorrelationsAck(
      Expression<bool> Function($$PingCorrelationsTableFilterComposer f) f) {
    final $$PingCorrelationsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.pingCorrelations,
        getReferencedColumn: (t) => t.ackEventId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PingCorrelationsTableFilterComposer(
              $db: $db,
              $table: $db.pingCorrelations,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$PacketEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $PacketEventsTable> {
  $$PacketEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get direction => $composableBuilder(
      column: $table.direction, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get rxSnr => $composableBuilder(
      column: $table.rxSnr, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rxRssi => $composableBuilder(
      column: $table.rxRssi, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hopCount => $composableBuilder(
      column: $table.hopCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get rxLat => $composableBuilder(
      column: $table.rxLat, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get rxLon => $composableBuilder(
      column: $table.rxLon, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get rxAlt => $composableBuilder(
      column: $table.rxAlt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get gpsAccuracy => $composableBuilder(
      column: $table.gpsAccuracy, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get packetType => $composableBuilder(
      column: $table.packetType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get meshPacketId => $composableBuilder(
      column: $table.meshPacketId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get channelIndex => $composableBuilder(
      column: $table.channelIndex,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get viaMqtt => $composableBuilder(
      column: $table.viaMqtt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get seq => $composableBuilder(
      column: $table.seq, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sourceKind => $composableBuilder(
      column: $table.sourceKind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get baseChannelUtil => $composableBuilder(
      column: $table.baseChannelUtil,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get uplinkSnr => $composableBuilder(
      column: $table.uplinkSnr, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get fromNodeNum => $composableBuilder(
      column: $table.fromNodeNum, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get toNodeNum => $composableBuilder(
      column: $table.toNodeNum, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hopStart => $composableBuilder(
      column: $table.hopStart, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hopLimit => $composableBuilder(
      column: $table.hopLimit, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get relayNode => $composableBuilder(
      column: $table.relayNode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get uplinkRssi => $composableBuilder(
      column: $table.uplinkRssi, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get uplinkHopCount => $composableBuilder(
      column: $table.uplinkHopCount,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get uplinkRelay => $composableBuilder(
      column: $table.uplinkRelay, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get baseRxAt => $composableBuilder(
      column: $table.baseRxAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get outLegMs => $composableBuilder(
      column: $table.outLegMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get backLegMs => $composableBuilder(
      column: $table.backLegMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get baseProcessingMs => $composableBuilder(
      column: $table.baseProcessingMs,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get baseTxPowerDbm => $composableBuilder(
      column: $table.baseTxPowerDbm,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get baseDeviceRole => $composableBuilder(
      column: $table.baseDeviceRole,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get relayRxSnr => $composableBuilder(
      column: $table.relayRxSnr, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get relayRxRssi => $composableBuilder(
      column: $table.relayRxRssi, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get routeOut => $composableBuilder(
      column: $table.routeOut, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get routeBack => $composableBuilder(
      column: $table.routeBack, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get snrOutHops => $composableBuilder(
      column: $table.snrOutHops, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get snrBackHops => $composableBuilder(
      column: $table.snrBackHops, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get traceError => $composableBuilder(
      column: $table.traceError, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get radioRxTime => $composableBuilder(
      column: $table.radioRxTime, builder: (column) => ColumnOrderings(column));

  $$SessionsTableOrderingComposer get sessionId {
    final $$SessionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableOrderingComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$NodesTableOrderingComposer get sourceNodeId {
    final $$NodesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceNodeId,
        referencedTable: $db.nodes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodesTableOrderingComposer(
              $db: $db,
              $table: $db.nodes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$PacketEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PacketEventsTable> {
  $$PacketEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<double> get rxSnr =>
      $composableBuilder(column: $table.rxSnr, builder: (column) => column);

  GeneratedColumn<int> get rxRssi =>
      $composableBuilder(column: $table.rxRssi, builder: (column) => column);

  GeneratedColumn<int> get hopCount =>
      $composableBuilder(column: $table.hopCount, builder: (column) => column);

  GeneratedColumn<double> get rxLat =>
      $composableBuilder(column: $table.rxLat, builder: (column) => column);

  GeneratedColumn<double> get rxLon =>
      $composableBuilder(column: $table.rxLon, builder: (column) => column);

  GeneratedColumn<double> get rxAlt =>
      $composableBuilder(column: $table.rxAlt, builder: (column) => column);

  GeneratedColumn<double> get gpsAccuracy => $composableBuilder(
      column: $table.gpsAccuracy, builder: (column) => column);

  GeneratedColumn<String> get packetType => $composableBuilder(
      column: $table.packetType, builder: (column) => column);

  GeneratedColumn<int> get meshPacketId => $composableBuilder(
      column: $table.meshPacketId, builder: (column) => column);

  GeneratedColumn<int> get channelIndex => $composableBuilder(
      column: $table.channelIndex, builder: (column) => column);

  GeneratedColumn<bool> get viaMqtt =>
      $composableBuilder(column: $table.viaMqtt, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get sourceKind => $composableBuilder(
      column: $table.sourceKind, builder: (column) => column);

  GeneratedColumn<double> get baseChannelUtil => $composableBuilder(
      column: $table.baseChannelUtil, builder: (column) => column);

  GeneratedColumn<double> get uplinkSnr =>
      $composableBuilder(column: $table.uplinkSnr, builder: (column) => column);

  GeneratedColumn<int> get fromNodeNum => $composableBuilder(
      column: $table.fromNodeNum, builder: (column) => column);

  GeneratedColumn<int> get toNodeNum =>
      $composableBuilder(column: $table.toNodeNum, builder: (column) => column);

  GeneratedColumn<int> get hopStart =>
      $composableBuilder(column: $table.hopStart, builder: (column) => column);

  GeneratedColumn<int> get hopLimit =>
      $composableBuilder(column: $table.hopLimit, builder: (column) => column);

  GeneratedColumn<int> get relayNode =>
      $composableBuilder(column: $table.relayNode, builder: (column) => column);

  GeneratedColumn<int> get uplinkRssi => $composableBuilder(
      column: $table.uplinkRssi, builder: (column) => column);

  GeneratedColumn<int> get uplinkHopCount => $composableBuilder(
      column: $table.uplinkHopCount, builder: (column) => column);

  GeneratedColumn<int> get uplinkRelay => $composableBuilder(
      column: $table.uplinkRelay, builder: (column) => column);

  GeneratedColumn<DateTime> get baseRxAt =>
      $composableBuilder(column: $table.baseRxAt, builder: (column) => column);

  GeneratedColumn<int> get outLegMs =>
      $composableBuilder(column: $table.outLegMs, builder: (column) => column);

  GeneratedColumn<int> get backLegMs =>
      $composableBuilder(column: $table.backLegMs, builder: (column) => column);

  GeneratedColumn<int> get baseProcessingMs => $composableBuilder(
      column: $table.baseProcessingMs, builder: (column) => column);

  GeneratedColumn<int> get baseTxPowerDbm => $composableBuilder(
      column: $table.baseTxPowerDbm, builder: (column) => column);

  GeneratedColumn<String> get baseDeviceRole => $composableBuilder(
      column: $table.baseDeviceRole, builder: (column) => column);

  GeneratedColumn<double> get relayRxSnr => $composableBuilder(
      column: $table.relayRxSnr, builder: (column) => column);

  GeneratedColumn<int> get relayRxRssi => $composableBuilder(
      column: $table.relayRxRssi, builder: (column) => column);

  GeneratedColumn<String> get routeOut =>
      $composableBuilder(column: $table.routeOut, builder: (column) => column);

  GeneratedColumn<String> get routeBack =>
      $composableBuilder(column: $table.routeBack, builder: (column) => column);

  GeneratedColumn<String> get snrOutHops => $composableBuilder(
      column: $table.snrOutHops, builder: (column) => column);

  GeneratedColumn<String> get snrBackHops => $composableBuilder(
      column: $table.snrBackHops, builder: (column) => column);

  GeneratedColumn<String> get traceError => $composableBuilder(
      column: $table.traceError, builder: (column) => column);

  GeneratedColumn<DateTime> get radioRxTime => $composableBuilder(
      column: $table.radioRxTime, builder: (column) => column);

  $$SessionsTableAnnotationComposer get sessionId {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableAnnotationComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$NodesTableAnnotationComposer get sourceNodeId {
    final $$NodesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sourceNodeId,
        referencedTable: $db.nodes,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$NodesTableAnnotationComposer(
              $db: $db,
              $table: $db.nodes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> pingCorrelationsTx<T extends Object>(
      Expression<T> Function($$PingCorrelationsTableAnnotationComposer a) f) {
    final $$PingCorrelationsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.pingCorrelations,
        getReferencedColumn: (t) => t.txEventId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PingCorrelationsTableAnnotationComposer(
              $db: $db,
              $table: $db.pingCorrelations,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> pingCorrelationsAck<T extends Object>(
      Expression<T> Function($$PingCorrelationsTableAnnotationComposer a) f) {
    final $$PingCorrelationsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.pingCorrelations,
        getReferencedColumn: (t) => t.ackEventId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PingCorrelationsTableAnnotationComposer(
              $db: $db,
              $table: $db.pingCorrelations,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$PacketEventsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PacketEventsTable,
    PacketEvent,
    $$PacketEventsTableFilterComposer,
    $$PacketEventsTableOrderingComposer,
    $$PacketEventsTableAnnotationComposer,
    $$PacketEventsTableCreateCompanionBuilder,
    $$PacketEventsTableUpdateCompanionBuilder,
    (PacketEvent, $$PacketEventsTableReferences),
    PacketEvent,
    PrefetchHooks Function(
        {bool sessionId,
        bool sourceNodeId,
        bool pingCorrelationsTx,
        bool pingCorrelationsAck})> {
  $$PacketEventsTableTableManager(_$AppDatabase db, $PacketEventsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PacketEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PacketEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PacketEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> sessionId = const Value.absent(),
            Value<DateTime> timestamp = const Value.absent(),
            Value<String> direction = const Value.absent(),
            Value<int> sourceNodeId = const Value.absent(),
            Value<double?> rxSnr = const Value.absent(),
            Value<int?> rxRssi = const Value.absent(),
            Value<int> hopCount = const Value.absent(),
            Value<double?> rxLat = const Value.absent(),
            Value<double?> rxLon = const Value.absent(),
            Value<double?> rxAlt = const Value.absent(),
            Value<double?> gpsAccuracy = const Value.absent(),
            Value<String> packetType = const Value.absent(),
            Value<int?> meshPacketId = const Value.absent(),
            Value<int> channelIndex = const Value.absent(),
            Value<bool> viaMqtt = const Value.absent(),
            Value<int?> seq = const Value.absent(),
            Value<String> sourceKind = const Value.absent(),
            Value<double?> baseChannelUtil = const Value.absent(),
            Value<double?> uplinkSnr = const Value.absent(),
            Value<int?> fromNodeNum = const Value.absent(),
            Value<int?> toNodeNum = const Value.absent(),
            Value<int?> hopStart = const Value.absent(),
            Value<int?> hopLimit = const Value.absent(),
            Value<int?> relayNode = const Value.absent(),
            Value<int?> uplinkRssi = const Value.absent(),
            Value<int?> uplinkHopCount = const Value.absent(),
            Value<int?> uplinkRelay = const Value.absent(),
            Value<DateTime?> baseRxAt = const Value.absent(),
            Value<int?> outLegMs = const Value.absent(),
            Value<int?> backLegMs = const Value.absent(),
            Value<int?> baseProcessingMs = const Value.absent(),
            Value<int?> baseTxPowerDbm = const Value.absent(),
            Value<String?> baseDeviceRole = const Value.absent(),
            Value<double?> relayRxSnr = const Value.absent(),
            Value<int?> relayRxRssi = const Value.absent(),
            Value<String?> routeOut = const Value.absent(),
            Value<String?> routeBack = const Value.absent(),
            Value<String?> snrOutHops = const Value.absent(),
            Value<String?> snrBackHops = const Value.absent(),
            Value<String?> traceError = const Value.absent(),
            Value<DateTime?> radioRxTime = const Value.absent(),
          }) =>
              PacketEventsCompanion(
            id: id,
            sessionId: sessionId,
            timestamp: timestamp,
            direction: direction,
            sourceNodeId: sourceNodeId,
            rxSnr: rxSnr,
            rxRssi: rxRssi,
            hopCount: hopCount,
            rxLat: rxLat,
            rxLon: rxLon,
            rxAlt: rxAlt,
            gpsAccuracy: gpsAccuracy,
            packetType: packetType,
            meshPacketId: meshPacketId,
            channelIndex: channelIndex,
            viaMqtt: viaMqtt,
            seq: seq,
            sourceKind: sourceKind,
            baseChannelUtil: baseChannelUtil,
            uplinkSnr: uplinkSnr,
            fromNodeNum: fromNodeNum,
            toNodeNum: toNodeNum,
            hopStart: hopStart,
            hopLimit: hopLimit,
            relayNode: relayNode,
            uplinkRssi: uplinkRssi,
            uplinkHopCount: uplinkHopCount,
            uplinkRelay: uplinkRelay,
            baseRxAt: baseRxAt,
            outLegMs: outLegMs,
            backLegMs: backLegMs,
            baseProcessingMs: baseProcessingMs,
            baseTxPowerDbm: baseTxPowerDbm,
            baseDeviceRole: baseDeviceRole,
            relayRxSnr: relayRxSnr,
            relayRxRssi: relayRxRssi,
            routeOut: routeOut,
            routeBack: routeBack,
            snrOutHops: snrOutHops,
            snrBackHops: snrBackHops,
            traceError: traceError,
            radioRxTime: radioRxTime,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int sessionId,
            required DateTime timestamp,
            required String direction,
            required int sourceNodeId,
            Value<double?> rxSnr = const Value.absent(),
            Value<int?> rxRssi = const Value.absent(),
            Value<int> hopCount = const Value.absent(),
            Value<double?> rxLat = const Value.absent(),
            Value<double?> rxLon = const Value.absent(),
            Value<double?> rxAlt = const Value.absent(),
            Value<double?> gpsAccuracy = const Value.absent(),
            required String packetType,
            Value<int?> meshPacketId = const Value.absent(),
            Value<int> channelIndex = const Value.absent(),
            Value<bool> viaMqtt = const Value.absent(),
            Value<int?> seq = const Value.absent(),
            Value<String> sourceKind = const Value.absent(),
            Value<double?> baseChannelUtil = const Value.absent(),
            Value<double?> uplinkSnr = const Value.absent(),
            Value<int?> fromNodeNum = const Value.absent(),
            Value<int?> toNodeNum = const Value.absent(),
            Value<int?> hopStart = const Value.absent(),
            Value<int?> hopLimit = const Value.absent(),
            Value<int?> relayNode = const Value.absent(),
            Value<int?> uplinkRssi = const Value.absent(),
            Value<int?> uplinkHopCount = const Value.absent(),
            Value<int?> uplinkRelay = const Value.absent(),
            Value<DateTime?> baseRxAt = const Value.absent(),
            Value<int?> outLegMs = const Value.absent(),
            Value<int?> backLegMs = const Value.absent(),
            Value<int?> baseProcessingMs = const Value.absent(),
            Value<int?> baseTxPowerDbm = const Value.absent(),
            Value<String?> baseDeviceRole = const Value.absent(),
            Value<double?> relayRxSnr = const Value.absent(),
            Value<int?> relayRxRssi = const Value.absent(),
            Value<String?> routeOut = const Value.absent(),
            Value<String?> routeBack = const Value.absent(),
            Value<String?> snrOutHops = const Value.absent(),
            Value<String?> snrBackHops = const Value.absent(),
            Value<String?> traceError = const Value.absent(),
            Value<DateTime?> radioRxTime = const Value.absent(),
          }) =>
              PacketEventsCompanion.insert(
            id: id,
            sessionId: sessionId,
            timestamp: timestamp,
            direction: direction,
            sourceNodeId: sourceNodeId,
            rxSnr: rxSnr,
            rxRssi: rxRssi,
            hopCount: hopCount,
            rxLat: rxLat,
            rxLon: rxLon,
            rxAlt: rxAlt,
            gpsAccuracy: gpsAccuracy,
            packetType: packetType,
            meshPacketId: meshPacketId,
            channelIndex: channelIndex,
            viaMqtt: viaMqtt,
            seq: seq,
            sourceKind: sourceKind,
            baseChannelUtil: baseChannelUtil,
            uplinkSnr: uplinkSnr,
            fromNodeNum: fromNodeNum,
            toNodeNum: toNodeNum,
            hopStart: hopStart,
            hopLimit: hopLimit,
            relayNode: relayNode,
            uplinkRssi: uplinkRssi,
            uplinkHopCount: uplinkHopCount,
            uplinkRelay: uplinkRelay,
            baseRxAt: baseRxAt,
            outLegMs: outLegMs,
            backLegMs: backLegMs,
            baseProcessingMs: baseProcessingMs,
            baseTxPowerDbm: baseTxPowerDbm,
            baseDeviceRole: baseDeviceRole,
            relayRxSnr: relayRxSnr,
            relayRxRssi: relayRxRssi,
            routeOut: routeOut,
            routeBack: routeBack,
            snrOutHops: snrOutHops,
            snrBackHops: snrBackHops,
            traceError: traceError,
            radioRxTime: radioRxTime,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$PacketEventsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {sessionId = false,
              sourceNodeId = false,
              pingCorrelationsTx = false,
              pingCorrelationsAck = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (pingCorrelationsTx) db.pingCorrelations,
                if (pingCorrelationsAck) db.pingCorrelations
              ],
              addJoins: <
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
                      dynamic>>(state) {
                if (sessionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sessionId,
                    referencedTable:
                        $$PacketEventsTableReferences._sessionIdTable(db),
                    referencedColumn:
                        $$PacketEventsTableReferences._sessionIdTable(db).id,
                  ) as T;
                }
                if (sourceNodeId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sourceNodeId,
                    referencedTable:
                        $$PacketEventsTableReferences._sourceNodeIdTable(db),
                    referencedColumn:
                        $$PacketEventsTableReferences._sourceNodeIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (pingCorrelationsTx)
                    await $_getPrefetchedData<PacketEvent, $PacketEventsTable,
                            PingCorrelation>(
                        currentTable: table,
                        referencedTable: $$PacketEventsTableReferences
                            ._pingCorrelationsTxTable(db),
                        managerFromTypedResult: (p0) =>
                            $$PacketEventsTableReferences(db, table, p0)
                                .pingCorrelationsTx,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.txEventId == item.id),
                        typedResults: items),
                  if (pingCorrelationsAck)
                    await $_getPrefetchedData<PacketEvent, $PacketEventsTable,
                            PingCorrelation>(
                        currentTable: table,
                        referencedTable: $$PacketEventsTableReferences
                            ._pingCorrelationsAckTable(db),
                        managerFromTypedResult: (p0) =>
                            $$PacketEventsTableReferences(db, table, p0)
                                .pingCorrelationsAck,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.ackEventId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$PacketEventsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PacketEventsTable,
    PacketEvent,
    $$PacketEventsTableFilterComposer,
    $$PacketEventsTableOrderingComposer,
    $$PacketEventsTableAnnotationComposer,
    $$PacketEventsTableCreateCompanionBuilder,
    $$PacketEventsTableUpdateCompanionBuilder,
    (PacketEvent, $$PacketEventsTableReferences),
    PacketEvent,
    PrefetchHooks Function(
        {bool sessionId,
        bool sourceNodeId,
        bool pingCorrelationsTx,
        bool pingCorrelationsAck})>;
typedef $$PingCorrelationsTableCreateCompanionBuilder
    = PingCorrelationsCompanion Function({
  Value<int> id,
  required int txEventId,
  Value<int?> ackEventId,
  Value<int?> roundTripMs,
  Value<String> ackStatus,
});
typedef $$PingCorrelationsTableUpdateCompanionBuilder
    = PingCorrelationsCompanion Function({
  Value<int> id,
  Value<int> txEventId,
  Value<int?> ackEventId,
  Value<int?> roundTripMs,
  Value<String> ackStatus,
});

final class $$PingCorrelationsTableReferences extends BaseReferences<
    _$AppDatabase, $PingCorrelationsTable, PingCorrelation> {
  $$PingCorrelationsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $PacketEventsTable _txEventIdTable(_$AppDatabase db) =>
      db.packetEvents.createAlias($_aliasNameGenerator(
          db.pingCorrelations.txEventId, db.packetEvents.id));

  $$PacketEventsTableProcessedTableManager get txEventId {
    final $_column = $_itemColumn<int>('tx_event_id')!;

    final manager = $$PacketEventsTableTableManager($_db, $_db.packetEvents)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_txEventIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $PacketEventsTable _ackEventIdTable(_$AppDatabase db) =>
      db.packetEvents.createAlias($_aliasNameGenerator(
          db.pingCorrelations.ackEventId, db.packetEvents.id));

  $$PacketEventsTableProcessedTableManager? get ackEventId {
    final $_column = $_itemColumn<int>('ack_event_id');
    if ($_column == null) return null;
    final manager = $$PacketEventsTableTableManager($_db, $_db.packetEvents)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_ackEventIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$PingCorrelationsTableFilterComposer
    extends Composer<_$AppDatabase, $PingCorrelationsTable> {
  $$PingCorrelationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get roundTripMs => $composableBuilder(
      column: $table.roundTripMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get ackStatus => $composableBuilder(
      column: $table.ackStatus, builder: (column) => ColumnFilters(column));

  $$PacketEventsTableFilterComposer get txEventId {
    final $$PacketEventsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.txEventId,
        referencedTable: $db.packetEvents,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PacketEventsTableFilterComposer(
              $db: $db,
              $table: $db.packetEvents,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$PacketEventsTableFilterComposer get ackEventId {
    final $$PacketEventsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.ackEventId,
        referencedTable: $db.packetEvents,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PacketEventsTableFilterComposer(
              $db: $db,
              $table: $db.packetEvents,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$PingCorrelationsTableOrderingComposer
    extends Composer<_$AppDatabase, $PingCorrelationsTable> {
  $$PingCorrelationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get roundTripMs => $composableBuilder(
      column: $table.roundTripMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get ackStatus => $composableBuilder(
      column: $table.ackStatus, builder: (column) => ColumnOrderings(column));

  $$PacketEventsTableOrderingComposer get txEventId {
    final $$PacketEventsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.txEventId,
        referencedTable: $db.packetEvents,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PacketEventsTableOrderingComposer(
              $db: $db,
              $table: $db.packetEvents,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$PacketEventsTableOrderingComposer get ackEventId {
    final $$PacketEventsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.ackEventId,
        referencedTable: $db.packetEvents,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PacketEventsTableOrderingComposer(
              $db: $db,
              $table: $db.packetEvents,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$PingCorrelationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PingCorrelationsTable> {
  $$PingCorrelationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get roundTripMs => $composableBuilder(
      column: $table.roundTripMs, builder: (column) => column);

  GeneratedColumn<String> get ackStatus =>
      $composableBuilder(column: $table.ackStatus, builder: (column) => column);

  $$PacketEventsTableAnnotationComposer get txEventId {
    final $$PacketEventsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.txEventId,
        referencedTable: $db.packetEvents,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PacketEventsTableAnnotationComposer(
              $db: $db,
              $table: $db.packetEvents,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$PacketEventsTableAnnotationComposer get ackEventId {
    final $$PacketEventsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.ackEventId,
        referencedTable: $db.packetEvents,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PacketEventsTableAnnotationComposer(
              $db: $db,
              $table: $db.packetEvents,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$PingCorrelationsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PingCorrelationsTable,
    PingCorrelation,
    $$PingCorrelationsTableFilterComposer,
    $$PingCorrelationsTableOrderingComposer,
    $$PingCorrelationsTableAnnotationComposer,
    $$PingCorrelationsTableCreateCompanionBuilder,
    $$PingCorrelationsTableUpdateCompanionBuilder,
    (PingCorrelation, $$PingCorrelationsTableReferences),
    PingCorrelation,
    PrefetchHooks Function({bool txEventId, bool ackEventId})> {
  $$PingCorrelationsTableTableManager(
      _$AppDatabase db, $PingCorrelationsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PingCorrelationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PingCorrelationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PingCorrelationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> txEventId = const Value.absent(),
            Value<int?> ackEventId = const Value.absent(),
            Value<int?> roundTripMs = const Value.absent(),
            Value<String> ackStatus = const Value.absent(),
          }) =>
              PingCorrelationsCompanion(
            id: id,
            txEventId: txEventId,
            ackEventId: ackEventId,
            roundTripMs: roundTripMs,
            ackStatus: ackStatus,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int txEventId,
            Value<int?> ackEventId = const Value.absent(),
            Value<int?> roundTripMs = const Value.absent(),
            Value<String> ackStatus = const Value.absent(),
          }) =>
              PingCorrelationsCompanion.insert(
            id: id,
            txEventId: txEventId,
            ackEventId: ackEventId,
            roundTripMs: roundTripMs,
            ackStatus: ackStatus,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$PingCorrelationsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({txEventId = false, ackEventId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (txEventId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.txEventId,
                    referencedTable:
                        $$PingCorrelationsTableReferences._txEventIdTable(db),
                    referencedColumn: $$PingCorrelationsTableReferences
                        ._txEventIdTable(db)
                        .id,
                  ) as T;
                }
                if (ackEventId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.ackEventId,
                    referencedTable:
                        $$PingCorrelationsTableReferences._ackEventIdTable(db),
                    referencedColumn: $$PingCorrelationsTableReferences
                        ._ackEventIdTable(db)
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
        ));
}

typedef $$PingCorrelationsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PingCorrelationsTable,
    PingCorrelation,
    $$PingCorrelationsTableFilterComposer,
    $$PingCorrelationsTableOrderingComposer,
    $$PingCorrelationsTableAnnotationComposer,
    $$PingCorrelationsTableCreateCompanionBuilder,
    $$PingCorrelationsTableUpdateCompanionBuilder,
    (PingCorrelation, $$PingCorrelationsTableReferences),
    PingCorrelation,
    PrefetchHooks Function({bool txEventId, bool ackEventId})>;
typedef $$RigProfilesTableCreateCompanionBuilder = RigProfilesCompanion
    Function({
  Value<int> id,
  required String name,
  Value<String> role,
  Value<String> radioModel,
  Value<String> antennaName,
  Value<double> antennaGainDbi,
  Value<String> cableType,
  Value<double> cableLengthM,
  Value<int> connectorCount,
  Value<double> connectorLossDb,
  Value<String> notes,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<bool> archived,
});
typedef $$RigProfilesTableUpdateCompanionBuilder = RigProfilesCompanion
    Function({
  Value<int> id,
  Value<String> name,
  Value<String> role,
  Value<String> radioModel,
  Value<String> antennaName,
  Value<double> antennaGainDbi,
  Value<String> cableType,
  Value<double> cableLengthM,
  Value<int> connectorCount,
  Value<double> connectorLossDb,
  Value<String> notes,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<bool> archived,
});

class $$RigProfilesTableFilterComposer
    extends Composer<_$AppDatabase, $RigProfilesTable> {
  $$RigProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get role => $composableBuilder(
      column: $table.role, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get radioModel => $composableBuilder(
      column: $table.radioModel, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get antennaName => $composableBuilder(
      column: $table.antennaName, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get antennaGainDbi => $composableBuilder(
      column: $table.antennaGainDbi,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get cableType => $composableBuilder(
      column: $table.cableType, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get cableLengthM => $composableBuilder(
      column: $table.cableLengthM, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get connectorCount => $composableBuilder(
      column: $table.connectorCount,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get connectorLossDb => $composableBuilder(
      column: $table.connectorLossDb,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get archived => $composableBuilder(
      column: $table.archived, builder: (column) => ColumnFilters(column));
}

class $$RigProfilesTableOrderingComposer
    extends Composer<_$AppDatabase, $RigProfilesTable> {
  $$RigProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get role => $composableBuilder(
      column: $table.role, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get radioModel => $composableBuilder(
      column: $table.radioModel, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get antennaName => $composableBuilder(
      column: $table.antennaName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get antennaGainDbi => $composableBuilder(
      column: $table.antennaGainDbi,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get cableType => $composableBuilder(
      column: $table.cableType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get cableLengthM => $composableBuilder(
      column: $table.cableLengthM,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get connectorCount => $composableBuilder(
      column: $table.connectorCount,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get connectorLossDb => $composableBuilder(
      column: $table.connectorLossDb,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get archived => $composableBuilder(
      column: $table.archived, builder: (column) => ColumnOrderings(column));
}

class $$RigProfilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RigProfilesTable> {
  $$RigProfilesTableAnnotationComposer({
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

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<String> get radioModel => $composableBuilder(
      column: $table.radioModel, builder: (column) => column);

  GeneratedColumn<String> get antennaName => $composableBuilder(
      column: $table.antennaName, builder: (column) => column);

  GeneratedColumn<double> get antennaGainDbi => $composableBuilder(
      column: $table.antennaGainDbi, builder: (column) => column);

  GeneratedColumn<String> get cableType =>
      $composableBuilder(column: $table.cableType, builder: (column) => column);

  GeneratedColumn<double> get cableLengthM => $composableBuilder(
      column: $table.cableLengthM, builder: (column) => column);

  GeneratedColumn<int> get connectorCount => $composableBuilder(
      column: $table.connectorCount, builder: (column) => column);

  GeneratedColumn<double> get connectorLossDb => $composableBuilder(
      column: $table.connectorLossDb, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);
}

class $$RigProfilesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $RigProfilesTable,
    RigProfile,
    $$RigProfilesTableFilterComposer,
    $$RigProfilesTableOrderingComposer,
    $$RigProfilesTableAnnotationComposer,
    $$RigProfilesTableCreateCompanionBuilder,
    $$RigProfilesTableUpdateCompanionBuilder,
    (RigProfile, BaseReferences<_$AppDatabase, $RigProfilesTable, RigProfile>),
    RigProfile,
    PrefetchHooks Function()> {
  $$RigProfilesTableTableManager(_$AppDatabase db, $RigProfilesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RigProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RigProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RigProfilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> role = const Value.absent(),
            Value<String> radioModel = const Value.absent(),
            Value<String> antennaName = const Value.absent(),
            Value<double> antennaGainDbi = const Value.absent(),
            Value<String> cableType = const Value.absent(),
            Value<double> cableLengthM = const Value.absent(),
            Value<int> connectorCount = const Value.absent(),
            Value<double> connectorLossDb = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<bool> archived = const Value.absent(),
          }) =>
              RigProfilesCompanion(
            id: id,
            name: name,
            role: role,
            radioModel: radioModel,
            antennaName: antennaName,
            antennaGainDbi: antennaGainDbi,
            cableType: cableType,
            cableLengthM: cableLengthM,
            connectorCount: connectorCount,
            connectorLossDb: connectorLossDb,
            notes: notes,
            createdAt: createdAt,
            updatedAt: updatedAt,
            archived: archived,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String name,
            Value<String> role = const Value.absent(),
            Value<String> radioModel = const Value.absent(),
            Value<String> antennaName = const Value.absent(),
            Value<double> antennaGainDbi = const Value.absent(),
            Value<String> cableType = const Value.absent(),
            Value<double> cableLengthM = const Value.absent(),
            Value<int> connectorCount = const Value.absent(),
            Value<double> connectorLossDb = const Value.absent(),
            Value<String> notes = const Value.absent(),
            required DateTime createdAt,
            required DateTime updatedAt,
            Value<bool> archived = const Value.absent(),
          }) =>
              RigProfilesCompanion.insert(
            id: id,
            name: name,
            role: role,
            radioModel: radioModel,
            antennaName: antennaName,
            antennaGainDbi: antennaGainDbi,
            cableType: cableType,
            cableLengthM: cableLengthM,
            connectorCount: connectorCount,
            connectorLossDb: connectorLossDb,
            notes: notes,
            createdAt: createdAt,
            updatedAt: updatedAt,
            archived: archived,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$RigProfilesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $RigProfilesTable,
    RigProfile,
    $$RigProfilesTableFilterComposer,
    $$RigProfilesTableOrderingComposer,
    $$RigProfilesTableAnnotationComposer,
    $$RigProfilesTableCreateCompanionBuilder,
    $$RigProfilesTableUpdateCompanionBuilder,
    (RigProfile, BaseReferences<_$AppDatabase, $RigProfilesTable, RigProfile>),
    RigProfile,
    PrefetchHooks Function()>;
typedef $$TestPlansTableCreateCompanionBuilder = TestPlansCompanion Function({
  Value<int> id,
  required int coverageMapId,
  required String title,
  required String template,
  required String intentJson,
  Value<String> status,
  Value<int> currentStep,
  Value<bool> remoteChanges,
  required DateTime createdAt,
  Value<DateTime?> finishedAt,
  Value<String?> resultJson,
  Value<String?> aiResultJson,
});
typedef $$TestPlansTableUpdateCompanionBuilder = TestPlansCompanion Function({
  Value<int> id,
  Value<int> coverageMapId,
  Value<String> title,
  Value<String> template,
  Value<String> intentJson,
  Value<String> status,
  Value<int> currentStep,
  Value<bool> remoteChanges,
  Value<DateTime> createdAt,
  Value<DateTime?> finishedAt,
  Value<String?> resultJson,
  Value<String?> aiResultJson,
});

final class $$TestPlansTableReferences
    extends BaseReferences<_$AppDatabase, $TestPlansTable, TestPlan> {
  $$TestPlansTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $CoverageMapsTable _coverageMapIdTable(_$AppDatabase db) =>
      db.coverageMaps.createAlias(
          $_aliasNameGenerator(db.testPlans.coverageMapId, db.coverageMaps.id));

  $$CoverageMapsTableProcessedTableManager get coverageMapId {
    final $_column = $_itemColumn<int>('coverage_map_id')!;

    final manager = $$CoverageMapsTableTableManager($_db, $_db.coverageMaps)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_coverageMapIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$TestStepsTable, List<TestStep>>
      _testStepsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.testSteps,
              aliasName:
                  $_aliasNameGenerator(db.testPlans.id, db.testSteps.planId));

  $$TestStepsTableProcessedTableManager get testStepsRefs {
    final manager = $$TestStepsTableTableManager($_db, $_db.testSteps)
        .filter((f) => f.planId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_testStepsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$TestPlansTableFilterComposer
    extends Composer<_$AppDatabase, $TestPlansTable> {
  $$TestPlansTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get template => $composableBuilder(
      column: $table.template, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get intentJson => $composableBuilder(
      column: $table.intentJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get currentStep => $composableBuilder(
      column: $table.currentStep, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get remoteChanges => $composableBuilder(
      column: $table.remoteChanges, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get finishedAt => $composableBuilder(
      column: $table.finishedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get resultJson => $composableBuilder(
      column: $table.resultJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get aiResultJson => $composableBuilder(
      column: $table.aiResultJson, builder: (column) => ColumnFilters(column));

  $$CoverageMapsTableFilterComposer get coverageMapId {
    final $$CoverageMapsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.coverageMapId,
        referencedTable: $db.coverageMaps,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CoverageMapsTableFilterComposer(
              $db: $db,
              $table: $db.coverageMaps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> testStepsRefs(
      Expression<bool> Function($$TestStepsTableFilterComposer f) f) {
    final $$TestStepsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.testSteps,
        getReferencedColumn: (t) => t.planId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TestStepsTableFilterComposer(
              $db: $db,
              $table: $db.testSteps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$TestPlansTableOrderingComposer
    extends Composer<_$AppDatabase, $TestPlansTable> {
  $$TestPlansTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get template => $composableBuilder(
      column: $table.template, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get intentJson => $composableBuilder(
      column: $table.intentJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get currentStep => $composableBuilder(
      column: $table.currentStep, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get remoteChanges => $composableBuilder(
      column: $table.remoteChanges,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get finishedAt => $composableBuilder(
      column: $table.finishedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get resultJson => $composableBuilder(
      column: $table.resultJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get aiResultJson => $composableBuilder(
      column: $table.aiResultJson,
      builder: (column) => ColumnOrderings(column));

  $$CoverageMapsTableOrderingComposer get coverageMapId {
    final $$CoverageMapsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.coverageMapId,
        referencedTable: $db.coverageMaps,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CoverageMapsTableOrderingComposer(
              $db: $db,
              $table: $db.coverageMaps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TestPlansTableAnnotationComposer
    extends Composer<_$AppDatabase, $TestPlansTable> {
  $$TestPlansTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get template =>
      $composableBuilder(column: $table.template, builder: (column) => column);

  GeneratedColumn<String> get intentJson => $composableBuilder(
      column: $table.intentJson, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get currentStep => $composableBuilder(
      column: $table.currentStep, builder: (column) => column);

  GeneratedColumn<bool> get remoteChanges => $composableBuilder(
      column: $table.remoteChanges, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get finishedAt => $composableBuilder(
      column: $table.finishedAt, builder: (column) => column);

  GeneratedColumn<String> get resultJson => $composableBuilder(
      column: $table.resultJson, builder: (column) => column);

  GeneratedColumn<String> get aiResultJson => $composableBuilder(
      column: $table.aiResultJson, builder: (column) => column);

  $$CoverageMapsTableAnnotationComposer get coverageMapId {
    final $$CoverageMapsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.coverageMapId,
        referencedTable: $db.coverageMaps,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CoverageMapsTableAnnotationComposer(
              $db: $db,
              $table: $db.coverageMaps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> testStepsRefs<T extends Object>(
      Expression<T> Function($$TestStepsTableAnnotationComposer a) f) {
    final $$TestStepsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.testSteps,
        getReferencedColumn: (t) => t.planId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TestStepsTableAnnotationComposer(
              $db: $db,
              $table: $db.testSteps,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$TestPlansTableTableManager extends RootTableManager<
    _$AppDatabase,
    $TestPlansTable,
    TestPlan,
    $$TestPlansTableFilterComposer,
    $$TestPlansTableOrderingComposer,
    $$TestPlansTableAnnotationComposer,
    $$TestPlansTableCreateCompanionBuilder,
    $$TestPlansTableUpdateCompanionBuilder,
    (TestPlan, $$TestPlansTableReferences),
    TestPlan,
    PrefetchHooks Function({bool coverageMapId, bool testStepsRefs})> {
  $$TestPlansTableTableManager(_$AppDatabase db, $TestPlansTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TestPlansTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TestPlansTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TestPlansTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> coverageMapId = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String> template = const Value.absent(),
            Value<String> intentJson = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<int> currentStep = const Value.absent(),
            Value<bool> remoteChanges = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime?> finishedAt = const Value.absent(),
            Value<String?> resultJson = const Value.absent(),
            Value<String?> aiResultJson = const Value.absent(),
          }) =>
              TestPlansCompanion(
            id: id,
            coverageMapId: coverageMapId,
            title: title,
            template: template,
            intentJson: intentJson,
            status: status,
            currentStep: currentStep,
            remoteChanges: remoteChanges,
            createdAt: createdAt,
            finishedAt: finishedAt,
            resultJson: resultJson,
            aiResultJson: aiResultJson,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int coverageMapId,
            required String title,
            required String template,
            required String intentJson,
            Value<String> status = const Value.absent(),
            Value<int> currentStep = const Value.absent(),
            Value<bool> remoteChanges = const Value.absent(),
            required DateTime createdAt,
            Value<DateTime?> finishedAt = const Value.absent(),
            Value<String?> resultJson = const Value.absent(),
            Value<String?> aiResultJson = const Value.absent(),
          }) =>
              TestPlansCompanion.insert(
            id: id,
            coverageMapId: coverageMapId,
            title: title,
            template: template,
            intentJson: intentJson,
            status: status,
            currentStep: currentStep,
            remoteChanges: remoteChanges,
            createdAt: createdAt,
            finishedAt: finishedAt,
            resultJson: resultJson,
            aiResultJson: aiResultJson,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$TestPlansTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {coverageMapId = false, testStepsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (testStepsRefs) db.testSteps],
              addJoins: <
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
                      dynamic>>(state) {
                if (coverageMapId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.coverageMapId,
                    referencedTable:
                        $$TestPlansTableReferences._coverageMapIdTable(db),
                    referencedColumn:
                        $$TestPlansTableReferences._coverageMapIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (testStepsRefs)
                    await $_getPrefetchedData<TestPlan, $TestPlansTable,
                            TestStep>(
                        currentTable: table,
                        referencedTable:
                            $$TestPlansTableReferences._testStepsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$TestPlansTableReferences(db, table, p0)
                                .testStepsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.planId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$TestPlansTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $TestPlansTable,
    TestPlan,
    $$TestPlansTableFilterComposer,
    $$TestPlansTableOrderingComposer,
    $$TestPlansTableAnnotationComposer,
    $$TestPlansTableCreateCompanionBuilder,
    $$TestPlansTableUpdateCompanionBuilder,
    (TestPlan, $$TestPlansTableReferences),
    TestPlan,
    PrefetchHooks Function({bool coverageMapId, bool testStepsRefs})>;
typedef $$TestStepsTableCreateCompanionBuilder = TestStepsCompanion Function({
  Value<int> id,
  required int planId,
  required int ordinal,
  required String kind,
  Value<int?> variant,
  required String title,
  required String instruction,
  Value<String> summary,
  Value<String> paramsJson,
  Value<String> status,
  Value<int?> sessionId,
  Value<DateTime?> startedAt,
  Value<DateTime?> endedAt,
  Value<String> note,
});
typedef $$TestStepsTableUpdateCompanionBuilder = TestStepsCompanion Function({
  Value<int> id,
  Value<int> planId,
  Value<int> ordinal,
  Value<String> kind,
  Value<int?> variant,
  Value<String> title,
  Value<String> instruction,
  Value<String> summary,
  Value<String> paramsJson,
  Value<String> status,
  Value<int?> sessionId,
  Value<DateTime?> startedAt,
  Value<DateTime?> endedAt,
  Value<String> note,
});

final class $$TestStepsTableReferences
    extends BaseReferences<_$AppDatabase, $TestStepsTable, TestStep> {
  $$TestStepsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $TestPlansTable _planIdTable(_$AppDatabase db) => db.testPlans
      .createAlias($_aliasNameGenerator(db.testSteps.planId, db.testPlans.id));

  $$TestPlansTableProcessedTableManager get planId {
    final $_column = $_itemColumn<int>('plan_id')!;

    final manager = $$TestPlansTableTableManager($_db, $_db.testPlans)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_planIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $SessionsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessions.createAlias(
          $_aliasNameGenerator(db.testSteps.sessionId, db.sessions.id));

  $$SessionsTableProcessedTableManager? get sessionId {
    final $_column = $_itemColumn<int>('session_id');
    if ($_column == null) return null;
    final manager = $$SessionsTableTableManager($_db, $_db.sessions)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$TestStepsTableFilterComposer
    extends Composer<_$AppDatabase, $TestStepsTable> {
  $$TestStepsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get ordinal => $composableBuilder(
      column: $table.ordinal, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get variant => $composableBuilder(
      column: $table.variant, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get instruction => $composableBuilder(
      column: $table.instruction, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get summary => $composableBuilder(
      column: $table.summary, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get paramsJson => $composableBuilder(
      column: $table.paramsJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
      column: $table.endedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnFilters(column));

  $$TestPlansTableFilterComposer get planId {
    final $$TestPlansTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.planId,
        referencedTable: $db.testPlans,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TestPlansTableFilterComposer(
              $db: $db,
              $table: $db.testPlans,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$SessionsTableFilterComposer get sessionId {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableFilterComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TestStepsTableOrderingComposer
    extends Composer<_$AppDatabase, $TestStepsTable> {
  $$TestStepsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get ordinal => $composableBuilder(
      column: $table.ordinal, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get variant => $composableBuilder(
      column: $table.variant, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get instruction => $composableBuilder(
      column: $table.instruction, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get summary => $composableBuilder(
      column: $table.summary, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get paramsJson => $composableBuilder(
      column: $table.paramsJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
      column: $table.endedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnOrderings(column));

  $$TestPlansTableOrderingComposer get planId {
    final $$TestPlansTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.planId,
        referencedTable: $db.testPlans,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TestPlansTableOrderingComposer(
              $db: $db,
              $table: $db.testPlans,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$SessionsTableOrderingComposer get sessionId {
    final $$SessionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableOrderingComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TestStepsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TestStepsTable> {
  $$TestStepsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get ordinal =>
      $composableBuilder(column: $table.ordinal, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get variant =>
      $composableBuilder(column: $table.variant, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get instruction => $composableBuilder(
      column: $table.instruction, builder: (column) => column);

  GeneratedColumn<String> get summary =>
      $composableBuilder(column: $table.summary, builder: (column) => column);

  GeneratedColumn<String> get paramsJson => $composableBuilder(
      column: $table.paramsJson, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  $$TestPlansTableAnnotationComposer get planId {
    final $$TestPlansTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.planId,
        referencedTable: $db.testPlans,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TestPlansTableAnnotationComposer(
              $db: $db,
              $table: $db.testPlans,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$SessionsTableAnnotationComposer get sessionId {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableAnnotationComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TestStepsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $TestStepsTable,
    TestStep,
    $$TestStepsTableFilterComposer,
    $$TestStepsTableOrderingComposer,
    $$TestStepsTableAnnotationComposer,
    $$TestStepsTableCreateCompanionBuilder,
    $$TestStepsTableUpdateCompanionBuilder,
    (TestStep, $$TestStepsTableReferences),
    TestStep,
    PrefetchHooks Function({bool planId, bool sessionId})> {
  $$TestStepsTableTableManager(_$AppDatabase db, $TestStepsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TestStepsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TestStepsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TestStepsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> planId = const Value.absent(),
            Value<int> ordinal = const Value.absent(),
            Value<String> kind = const Value.absent(),
            Value<int?> variant = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String> instruction = const Value.absent(),
            Value<String> summary = const Value.absent(),
            Value<String> paramsJson = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<int?> sessionId = const Value.absent(),
            Value<DateTime?> startedAt = const Value.absent(),
            Value<DateTime?> endedAt = const Value.absent(),
            Value<String> note = const Value.absent(),
          }) =>
              TestStepsCompanion(
            id: id,
            planId: planId,
            ordinal: ordinal,
            kind: kind,
            variant: variant,
            title: title,
            instruction: instruction,
            summary: summary,
            paramsJson: paramsJson,
            status: status,
            sessionId: sessionId,
            startedAt: startedAt,
            endedAt: endedAt,
            note: note,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int planId,
            required int ordinal,
            required String kind,
            Value<int?> variant = const Value.absent(),
            required String title,
            required String instruction,
            Value<String> summary = const Value.absent(),
            Value<String> paramsJson = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<int?> sessionId = const Value.absent(),
            Value<DateTime?> startedAt = const Value.absent(),
            Value<DateTime?> endedAt = const Value.absent(),
            Value<String> note = const Value.absent(),
          }) =>
              TestStepsCompanion.insert(
            id: id,
            planId: planId,
            ordinal: ordinal,
            kind: kind,
            variant: variant,
            title: title,
            instruction: instruction,
            summary: summary,
            paramsJson: paramsJson,
            status: status,
            sessionId: sessionId,
            startedAt: startedAt,
            endedAt: endedAt,
            note: note,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$TestStepsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({planId = false, sessionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (planId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.planId,
                    referencedTable:
                        $$TestStepsTableReferences._planIdTable(db),
                    referencedColumn:
                        $$TestStepsTableReferences._planIdTable(db).id,
                  ) as T;
                }
                if (sessionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sessionId,
                    referencedTable:
                        $$TestStepsTableReferences._sessionIdTable(db),
                    referencedColumn:
                        $$TestStepsTableReferences._sessionIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$TestStepsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $TestStepsTable,
    TestStep,
    $$TestStepsTableFilterComposer,
    $$TestStepsTableOrderingComposer,
    $$TestStepsTableAnnotationComposer,
    $$TestStepsTableCreateCompanionBuilder,
    $$TestStepsTableUpdateCompanionBuilder,
    (TestStep, $$TestStepsTableReferences),
    TestStep,
    PrefetchHooks Function({bool planId, bool sessionId})>;
typedef $$SessionRelaysTableCreateCompanionBuilder = SessionRelaysCompanion
    Function({
  Value<int> id,
  required int sessionId,
  required int nodeNum,
  Value<String> name,
  Value<double?> lat,
  Value<double?> lon,
  Value<String?> positionSource,
  Value<DateTime?> positionAt,
  Value<DateTime?> firstHeardAt,
});
typedef $$SessionRelaysTableUpdateCompanionBuilder = SessionRelaysCompanion
    Function({
  Value<int> id,
  Value<int> sessionId,
  Value<int> nodeNum,
  Value<String> name,
  Value<double?> lat,
  Value<double?> lon,
  Value<String?> positionSource,
  Value<DateTime?> positionAt,
  Value<DateTime?> firstHeardAt,
});

final class $$SessionRelaysTableReferences
    extends BaseReferences<_$AppDatabase, $SessionRelaysTable, SessionRelay> {
  $$SessionRelaysTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $SessionsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessions.createAlias(
          $_aliasNameGenerator(db.sessionRelays.sessionId, db.sessions.id));

  $$SessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$SessionsTableTableManager($_db, $_db.sessions)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$SessionRelaysTableFilterComposer
    extends Composer<_$AppDatabase, $SessionRelaysTable> {
  $$SessionRelaysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get nodeNum => $composableBuilder(
      column: $table.nodeNum, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get lat => $composableBuilder(
      column: $table.lat, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get lon => $composableBuilder(
      column: $table.lon, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get positionSource => $composableBuilder(
      column: $table.positionSource,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get positionAt => $composableBuilder(
      column: $table.positionAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get firstHeardAt => $composableBuilder(
      column: $table.firstHeardAt, builder: (column) => ColumnFilters(column));

  $$SessionsTableFilterComposer get sessionId {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableFilterComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SessionRelaysTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionRelaysTable> {
  $$SessionRelaysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get nodeNum => $composableBuilder(
      column: $table.nodeNum, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get lat => $composableBuilder(
      column: $table.lat, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get lon => $composableBuilder(
      column: $table.lon, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get positionSource => $composableBuilder(
      column: $table.positionSource,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get positionAt => $composableBuilder(
      column: $table.positionAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get firstHeardAt => $composableBuilder(
      column: $table.firstHeardAt,
      builder: (column) => ColumnOrderings(column));

  $$SessionsTableOrderingComposer get sessionId {
    final $$SessionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableOrderingComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SessionRelaysTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionRelaysTable> {
  $$SessionRelaysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get nodeNum =>
      $composableBuilder(column: $table.nodeNum, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<double> get lon =>
      $composableBuilder(column: $table.lon, builder: (column) => column);

  GeneratedColumn<String> get positionSource => $composableBuilder(
      column: $table.positionSource, builder: (column) => column);

  GeneratedColumn<DateTime> get positionAt => $composableBuilder(
      column: $table.positionAt, builder: (column) => column);

  GeneratedColumn<DateTime> get firstHeardAt => $composableBuilder(
      column: $table.firstHeardAt, builder: (column) => column);

  $$SessionsTableAnnotationComposer get sessionId {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableAnnotationComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SessionRelaysTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SessionRelaysTable,
    SessionRelay,
    $$SessionRelaysTableFilterComposer,
    $$SessionRelaysTableOrderingComposer,
    $$SessionRelaysTableAnnotationComposer,
    $$SessionRelaysTableCreateCompanionBuilder,
    $$SessionRelaysTableUpdateCompanionBuilder,
    (SessionRelay, $$SessionRelaysTableReferences),
    SessionRelay,
    PrefetchHooks Function({bool sessionId})> {
  $$SessionRelaysTableTableManager(_$AppDatabase db, $SessionRelaysTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionRelaysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionRelaysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionRelaysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> sessionId = const Value.absent(),
            Value<int> nodeNum = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<double?> lat = const Value.absent(),
            Value<double?> lon = const Value.absent(),
            Value<String?> positionSource = const Value.absent(),
            Value<DateTime?> positionAt = const Value.absent(),
            Value<DateTime?> firstHeardAt = const Value.absent(),
          }) =>
              SessionRelaysCompanion(
            id: id,
            sessionId: sessionId,
            nodeNum: nodeNum,
            name: name,
            lat: lat,
            lon: lon,
            positionSource: positionSource,
            positionAt: positionAt,
            firstHeardAt: firstHeardAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int sessionId,
            required int nodeNum,
            Value<String> name = const Value.absent(),
            Value<double?> lat = const Value.absent(),
            Value<double?> lon = const Value.absent(),
            Value<String?> positionSource = const Value.absent(),
            Value<DateTime?> positionAt = const Value.absent(),
            Value<DateTime?> firstHeardAt = const Value.absent(),
          }) =>
              SessionRelaysCompanion.insert(
            id: id,
            sessionId: sessionId,
            nodeNum: nodeNum,
            name: name,
            lat: lat,
            lon: lon,
            positionSource: positionSource,
            positionAt: positionAt,
            firstHeardAt: firstHeardAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$SessionRelaysTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({sessionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (sessionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sessionId,
                    referencedTable:
                        $$SessionRelaysTableReferences._sessionIdTable(db),
                    referencedColumn:
                        $$SessionRelaysTableReferences._sessionIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$SessionRelaysTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SessionRelaysTable,
    SessionRelay,
    $$SessionRelaysTableFilterComposer,
    $$SessionRelaysTableOrderingComposer,
    $$SessionRelaysTableAnnotationComposer,
    $$SessionRelaysTableCreateCompanionBuilder,
    $$SessionRelaysTableUpdateCompanionBuilder,
    (SessionRelay, $$SessionRelaysTableReferences),
    SessionRelay,
    PrefetchHooks Function({bool sessionId})>;
typedef $$BaseLogsTableCreateCompanionBuilder = BaseLogsCompanion Function({
  Value<int> id,
  required String uuid,
  required DateTime startedAt,
  Value<DateTime?> endedAt,
  Value<String?> stopReason,
  Value<int?> nodeNum,
  Value<String?> nodeName,
  Value<String?> protocol,
  Value<String?> loraPreset,
  Value<String?> region,
  Value<double?> frequencyMhz,
  Value<int?> txPowerDbm,
  Value<String?> deviceRole,
  Value<int?> hopLimit,
  Value<String?> firmware,
  Value<String?> hwModel,
  Value<double?> baseLat,
  Value<double?> baseLon,
  Value<String?> basePosSource,
  Value<double?> baseAccuracyM,
  required String installId,
  Value<String?> appVersion,
  Value<bool> imported,
  Value<DateTime?> importedAt,
});
typedef $$BaseLogsTableUpdateCompanionBuilder = BaseLogsCompanion Function({
  Value<int> id,
  Value<String> uuid,
  Value<DateTime> startedAt,
  Value<DateTime?> endedAt,
  Value<String?> stopReason,
  Value<int?> nodeNum,
  Value<String?> nodeName,
  Value<String?> protocol,
  Value<String?> loraPreset,
  Value<String?> region,
  Value<double?> frequencyMhz,
  Value<int?> txPowerDbm,
  Value<String?> deviceRole,
  Value<int?> hopLimit,
  Value<String?> firmware,
  Value<String?> hwModel,
  Value<double?> baseLat,
  Value<double?> baseLon,
  Value<String?> basePosSource,
  Value<double?> baseAccuracyM,
  Value<String> installId,
  Value<String?> appVersion,
  Value<bool> imported,
  Value<DateTime?> importedAt,
});

final class $$BaseLogsTableReferences
    extends BaseReferences<_$AppDatabase, $BaseLogsTable, BaseLog> {
  $$BaseLogsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$BaseLogPacketsTable, List<BaseLogPacket>>
      _baseLogPacketsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.baseLogPackets,
              aliasName: $_aliasNameGenerator(
                  db.baseLogs.id, db.baseLogPackets.logId));

  $$BaseLogPacketsTableProcessedTableManager get baseLogPacketsRefs {
    final manager = $$BaseLogPacketsTableTableManager($_db, $_db.baseLogPackets)
        .filter((f) => f.logId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_baseLogPacketsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$BaseLogProbesTable, List<BaseLogProbe>>
      _baseLogProbesRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.baseLogProbes,
              aliasName:
                  $_aliasNameGenerator(db.baseLogs.id, db.baseLogProbes.logId));

  $$BaseLogProbesTableProcessedTableManager get baseLogProbesRefs {
    final manager = $$BaseLogProbesTableTableManager($_db, $_db.baseLogProbes)
        .filter((f) => f.logId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_baseLogProbesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$BaseLogCountersTable, List<BaseLogCounter>>
      _baseLogCountersRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.baseLogCounters,
              aliasName: $_aliasNameGenerator(
                  db.baseLogs.id, db.baseLogCounters.logId));

  $$BaseLogCountersTableProcessedTableManager get baseLogCountersRefs {
    final manager =
        $$BaseLogCountersTableTableManager($_db, $_db.baseLogCounters)
            .filter((f) => f.logId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_baseLogCountersRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$BaseLogMinutesTable, List<BaseLogMinute>>
      _baseLogMinutesRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.baseLogMinutes,
              aliasName: $_aliasNameGenerator(
                  db.baseLogs.id, db.baseLogMinutes.logId));

  $$BaseLogMinutesTableProcessedTableManager get baseLogMinutesRefs {
    final manager = $$BaseLogMinutesTableTableManager($_db, $_db.baseLogMinutes)
        .filter((f) => f.logId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_baseLogMinutesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$BaseLogsTableFilterComposer
    extends Composer<_$AppDatabase, $BaseLogsTable> {
  $$BaseLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get uuid => $composableBuilder(
      column: $table.uuid, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
      column: $table.endedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get stopReason => $composableBuilder(
      column: $table.stopReason, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get nodeNum => $composableBuilder(
      column: $table.nodeNum, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get nodeName => $composableBuilder(
      column: $table.nodeName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get protocol => $composableBuilder(
      column: $table.protocol, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get loraPreset => $composableBuilder(
      column: $table.loraPreset, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get region => $composableBuilder(
      column: $table.region, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get frequencyMhz => $composableBuilder(
      column: $table.frequencyMhz, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get txPowerDbm => $composableBuilder(
      column: $table.txPowerDbm, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deviceRole => $composableBuilder(
      column: $table.deviceRole, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hopLimit => $composableBuilder(
      column: $table.hopLimit, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get firmware => $composableBuilder(
      column: $table.firmware, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get hwModel => $composableBuilder(
      column: $table.hwModel, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get baseLat => $composableBuilder(
      column: $table.baseLat, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get baseLon => $composableBuilder(
      column: $table.baseLon, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get basePosSource => $composableBuilder(
      column: $table.basePosSource, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get baseAccuracyM => $composableBuilder(
      column: $table.baseAccuracyM, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get installId => $composableBuilder(
      column: $table.installId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get appVersion => $composableBuilder(
      column: $table.appVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get imported => $composableBuilder(
      column: $table.imported, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get importedAt => $composableBuilder(
      column: $table.importedAt, builder: (column) => ColumnFilters(column));

  Expression<bool> baseLogPacketsRefs(
      Expression<bool> Function($$BaseLogPacketsTableFilterComposer f) f) {
    final $$BaseLogPacketsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.baseLogPackets,
        getReferencedColumn: (t) => t.logId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogPacketsTableFilterComposer(
              $db: $db,
              $table: $db.baseLogPackets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> baseLogProbesRefs(
      Expression<bool> Function($$BaseLogProbesTableFilterComposer f) f) {
    final $$BaseLogProbesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.baseLogProbes,
        getReferencedColumn: (t) => t.logId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogProbesTableFilterComposer(
              $db: $db,
              $table: $db.baseLogProbes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> baseLogCountersRefs(
      Expression<bool> Function($$BaseLogCountersTableFilterComposer f) f) {
    final $$BaseLogCountersTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.baseLogCounters,
        getReferencedColumn: (t) => t.logId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogCountersTableFilterComposer(
              $db: $db,
              $table: $db.baseLogCounters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> baseLogMinutesRefs(
      Expression<bool> Function($$BaseLogMinutesTableFilterComposer f) f) {
    final $$BaseLogMinutesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.baseLogMinutes,
        getReferencedColumn: (t) => t.logId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogMinutesTableFilterComposer(
              $db: $db,
              $table: $db.baseLogMinutes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$BaseLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $BaseLogsTable> {
  $$BaseLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get uuid => $composableBuilder(
      column: $table.uuid, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
      column: $table.endedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get stopReason => $composableBuilder(
      column: $table.stopReason, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get nodeNum => $composableBuilder(
      column: $table.nodeNum, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get nodeName => $composableBuilder(
      column: $table.nodeName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get protocol => $composableBuilder(
      column: $table.protocol, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get loraPreset => $composableBuilder(
      column: $table.loraPreset, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get region => $composableBuilder(
      column: $table.region, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get frequencyMhz => $composableBuilder(
      column: $table.frequencyMhz,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get txPowerDbm => $composableBuilder(
      column: $table.txPowerDbm, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deviceRole => $composableBuilder(
      column: $table.deviceRole, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hopLimit => $composableBuilder(
      column: $table.hopLimit, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get firmware => $composableBuilder(
      column: $table.firmware, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get hwModel => $composableBuilder(
      column: $table.hwModel, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get baseLat => $composableBuilder(
      column: $table.baseLat, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get baseLon => $composableBuilder(
      column: $table.baseLon, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get basePosSource => $composableBuilder(
      column: $table.basePosSource,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get baseAccuracyM => $composableBuilder(
      column: $table.baseAccuracyM,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get installId => $composableBuilder(
      column: $table.installId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get appVersion => $composableBuilder(
      column: $table.appVersion, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get imported => $composableBuilder(
      column: $table.imported, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get importedAt => $composableBuilder(
      column: $table.importedAt, builder: (column) => ColumnOrderings(column));
}

class $$BaseLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BaseLogsTable> {
  $$BaseLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get uuid =>
      $composableBuilder(column: $table.uuid, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<String> get stopReason => $composableBuilder(
      column: $table.stopReason, builder: (column) => column);

  GeneratedColumn<int> get nodeNum =>
      $composableBuilder(column: $table.nodeNum, builder: (column) => column);

  GeneratedColumn<String> get nodeName =>
      $composableBuilder(column: $table.nodeName, builder: (column) => column);

  GeneratedColumn<String> get protocol =>
      $composableBuilder(column: $table.protocol, builder: (column) => column);

  GeneratedColumn<String> get loraPreset => $composableBuilder(
      column: $table.loraPreset, builder: (column) => column);

  GeneratedColumn<String> get region =>
      $composableBuilder(column: $table.region, builder: (column) => column);

  GeneratedColumn<double> get frequencyMhz => $composableBuilder(
      column: $table.frequencyMhz, builder: (column) => column);

  GeneratedColumn<int> get txPowerDbm => $composableBuilder(
      column: $table.txPowerDbm, builder: (column) => column);

  GeneratedColumn<String> get deviceRole => $composableBuilder(
      column: $table.deviceRole, builder: (column) => column);

  GeneratedColumn<int> get hopLimit =>
      $composableBuilder(column: $table.hopLimit, builder: (column) => column);

  GeneratedColumn<String> get firmware =>
      $composableBuilder(column: $table.firmware, builder: (column) => column);

  GeneratedColumn<String> get hwModel =>
      $composableBuilder(column: $table.hwModel, builder: (column) => column);

  GeneratedColumn<double> get baseLat =>
      $composableBuilder(column: $table.baseLat, builder: (column) => column);

  GeneratedColumn<double> get baseLon =>
      $composableBuilder(column: $table.baseLon, builder: (column) => column);

  GeneratedColumn<String> get basePosSource => $composableBuilder(
      column: $table.basePosSource, builder: (column) => column);

  GeneratedColumn<double> get baseAccuracyM => $composableBuilder(
      column: $table.baseAccuracyM, builder: (column) => column);

  GeneratedColumn<String> get installId =>
      $composableBuilder(column: $table.installId, builder: (column) => column);

  GeneratedColumn<String> get appVersion => $composableBuilder(
      column: $table.appVersion, builder: (column) => column);

  GeneratedColumn<bool> get imported =>
      $composableBuilder(column: $table.imported, builder: (column) => column);

  GeneratedColumn<DateTime> get importedAt => $composableBuilder(
      column: $table.importedAt, builder: (column) => column);

  Expression<T> baseLogPacketsRefs<T extends Object>(
      Expression<T> Function($$BaseLogPacketsTableAnnotationComposer a) f) {
    final $$BaseLogPacketsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.baseLogPackets,
        getReferencedColumn: (t) => t.logId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogPacketsTableAnnotationComposer(
              $db: $db,
              $table: $db.baseLogPackets,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> baseLogProbesRefs<T extends Object>(
      Expression<T> Function($$BaseLogProbesTableAnnotationComposer a) f) {
    final $$BaseLogProbesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.baseLogProbes,
        getReferencedColumn: (t) => t.logId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogProbesTableAnnotationComposer(
              $db: $db,
              $table: $db.baseLogProbes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> baseLogCountersRefs<T extends Object>(
      Expression<T> Function($$BaseLogCountersTableAnnotationComposer a) f) {
    final $$BaseLogCountersTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.baseLogCounters,
        getReferencedColumn: (t) => t.logId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogCountersTableAnnotationComposer(
              $db: $db,
              $table: $db.baseLogCounters,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> baseLogMinutesRefs<T extends Object>(
      Expression<T> Function($$BaseLogMinutesTableAnnotationComposer a) f) {
    final $$BaseLogMinutesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.baseLogMinutes,
        getReferencedColumn: (t) => t.logId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogMinutesTableAnnotationComposer(
              $db: $db,
              $table: $db.baseLogMinutes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$BaseLogsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $BaseLogsTable,
    BaseLog,
    $$BaseLogsTableFilterComposer,
    $$BaseLogsTableOrderingComposer,
    $$BaseLogsTableAnnotationComposer,
    $$BaseLogsTableCreateCompanionBuilder,
    $$BaseLogsTableUpdateCompanionBuilder,
    (BaseLog, $$BaseLogsTableReferences),
    BaseLog,
    PrefetchHooks Function(
        {bool baseLogPacketsRefs,
        bool baseLogProbesRefs,
        bool baseLogCountersRefs,
        bool baseLogMinutesRefs})> {
  $$BaseLogsTableTableManager(_$AppDatabase db, $BaseLogsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BaseLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BaseLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BaseLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> uuid = const Value.absent(),
            Value<DateTime> startedAt = const Value.absent(),
            Value<DateTime?> endedAt = const Value.absent(),
            Value<String?> stopReason = const Value.absent(),
            Value<int?> nodeNum = const Value.absent(),
            Value<String?> nodeName = const Value.absent(),
            Value<String?> protocol = const Value.absent(),
            Value<String?> loraPreset = const Value.absent(),
            Value<String?> region = const Value.absent(),
            Value<double?> frequencyMhz = const Value.absent(),
            Value<int?> txPowerDbm = const Value.absent(),
            Value<String?> deviceRole = const Value.absent(),
            Value<int?> hopLimit = const Value.absent(),
            Value<String?> firmware = const Value.absent(),
            Value<String?> hwModel = const Value.absent(),
            Value<double?> baseLat = const Value.absent(),
            Value<double?> baseLon = const Value.absent(),
            Value<String?> basePosSource = const Value.absent(),
            Value<double?> baseAccuracyM = const Value.absent(),
            Value<String> installId = const Value.absent(),
            Value<String?> appVersion = const Value.absent(),
            Value<bool> imported = const Value.absent(),
            Value<DateTime?> importedAt = const Value.absent(),
          }) =>
              BaseLogsCompanion(
            id: id,
            uuid: uuid,
            startedAt: startedAt,
            endedAt: endedAt,
            stopReason: stopReason,
            nodeNum: nodeNum,
            nodeName: nodeName,
            protocol: protocol,
            loraPreset: loraPreset,
            region: region,
            frequencyMhz: frequencyMhz,
            txPowerDbm: txPowerDbm,
            deviceRole: deviceRole,
            hopLimit: hopLimit,
            firmware: firmware,
            hwModel: hwModel,
            baseLat: baseLat,
            baseLon: baseLon,
            basePosSource: basePosSource,
            baseAccuracyM: baseAccuracyM,
            installId: installId,
            appVersion: appVersion,
            imported: imported,
            importedAt: importedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String uuid,
            required DateTime startedAt,
            Value<DateTime?> endedAt = const Value.absent(),
            Value<String?> stopReason = const Value.absent(),
            Value<int?> nodeNum = const Value.absent(),
            Value<String?> nodeName = const Value.absent(),
            Value<String?> protocol = const Value.absent(),
            Value<String?> loraPreset = const Value.absent(),
            Value<String?> region = const Value.absent(),
            Value<double?> frequencyMhz = const Value.absent(),
            Value<int?> txPowerDbm = const Value.absent(),
            Value<String?> deviceRole = const Value.absent(),
            Value<int?> hopLimit = const Value.absent(),
            Value<String?> firmware = const Value.absent(),
            Value<String?> hwModel = const Value.absent(),
            Value<double?> baseLat = const Value.absent(),
            Value<double?> baseLon = const Value.absent(),
            Value<String?> basePosSource = const Value.absent(),
            Value<double?> baseAccuracyM = const Value.absent(),
            required String installId,
            Value<String?> appVersion = const Value.absent(),
            Value<bool> imported = const Value.absent(),
            Value<DateTime?> importedAt = const Value.absent(),
          }) =>
              BaseLogsCompanion.insert(
            id: id,
            uuid: uuid,
            startedAt: startedAt,
            endedAt: endedAt,
            stopReason: stopReason,
            nodeNum: nodeNum,
            nodeName: nodeName,
            protocol: protocol,
            loraPreset: loraPreset,
            region: region,
            frequencyMhz: frequencyMhz,
            txPowerDbm: txPowerDbm,
            deviceRole: deviceRole,
            hopLimit: hopLimit,
            firmware: firmware,
            hwModel: hwModel,
            baseLat: baseLat,
            baseLon: baseLon,
            basePosSource: basePosSource,
            baseAccuracyM: baseAccuracyM,
            installId: installId,
            appVersion: appVersion,
            imported: imported,
            importedAt: importedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$BaseLogsTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: (
              {baseLogPacketsRefs = false,
              baseLogProbesRefs = false,
              baseLogCountersRefs = false,
              baseLogMinutesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (baseLogPacketsRefs) db.baseLogPackets,
                if (baseLogProbesRefs) db.baseLogProbes,
                if (baseLogCountersRefs) db.baseLogCounters,
                if (baseLogMinutesRefs) db.baseLogMinutes
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (baseLogPacketsRefs)
                    await $_getPrefetchedData<BaseLog, $BaseLogsTable,
                            BaseLogPacket>(
                        currentTable: table,
                        referencedTable: $$BaseLogsTableReferences
                            ._baseLogPacketsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$BaseLogsTableReferences(db, table, p0)
                                .baseLogPacketsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.logId == item.id),
                        typedResults: items),
                  if (baseLogProbesRefs)
                    await $_getPrefetchedData<BaseLog, $BaseLogsTable,
                            BaseLogProbe>(
                        currentTable: table,
                        referencedTable: $$BaseLogsTableReferences
                            ._baseLogProbesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$BaseLogsTableReferences(db, table, p0)
                                .baseLogProbesRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.logId == item.id),
                        typedResults: items),
                  if (baseLogCountersRefs)
                    await $_getPrefetchedData<BaseLog, $BaseLogsTable,
                            BaseLogCounter>(
                        currentTable: table,
                        referencedTable: $$BaseLogsTableReferences
                            ._baseLogCountersRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$BaseLogsTableReferences(db, table, p0)
                                .baseLogCountersRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.logId == item.id),
                        typedResults: items),
                  if (baseLogMinutesRefs)
                    await $_getPrefetchedData<BaseLog, $BaseLogsTable,
                            BaseLogMinute>(
                        currentTable: table,
                        referencedTable: $$BaseLogsTableReferences
                            ._baseLogMinutesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$BaseLogsTableReferences(db, table, p0)
                                .baseLogMinutesRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.logId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$BaseLogsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $BaseLogsTable,
    BaseLog,
    $$BaseLogsTableFilterComposer,
    $$BaseLogsTableOrderingComposer,
    $$BaseLogsTableAnnotationComposer,
    $$BaseLogsTableCreateCompanionBuilder,
    $$BaseLogsTableUpdateCompanionBuilder,
    (BaseLog, $$BaseLogsTableReferences),
    BaseLog,
    PrefetchHooks Function(
        {bool baseLogPacketsRefs,
        bool baseLogProbesRefs,
        bool baseLogCountersRefs,
        bool baseLogMinutesRefs})>;
typedef $$BaseLogPacketsTableCreateCompanionBuilder = BaseLogPacketsCompanion
    Function({
  Value<int> id,
  required int logId,
  required DateTime timestamp,
  required int fromNodeNum,
  Value<int?> toNodeNum,
  required String packetType,
  Value<int?> channelIndex,
  Value<int?> hopCount,
  Value<int?> hopStart,
  Value<int?> hopLimit,
  Value<int?> relayNode,
  Value<double?> rxSnr,
  Value<int?> rxRssi,
  Value<int?> payloadBytes,
  Value<int?> meshPacketId,
  Value<bool?> wantAck,
  Value<bool?> viaMqtt,
  Value<bool?> stranger,
});
typedef $$BaseLogPacketsTableUpdateCompanionBuilder = BaseLogPacketsCompanion
    Function({
  Value<int> id,
  Value<int> logId,
  Value<DateTime> timestamp,
  Value<int> fromNodeNum,
  Value<int?> toNodeNum,
  Value<String> packetType,
  Value<int?> channelIndex,
  Value<int?> hopCount,
  Value<int?> hopStart,
  Value<int?> hopLimit,
  Value<int?> relayNode,
  Value<double?> rxSnr,
  Value<int?> rxRssi,
  Value<int?> payloadBytes,
  Value<int?> meshPacketId,
  Value<bool?> wantAck,
  Value<bool?> viaMqtt,
  Value<bool?> stranger,
});

final class $$BaseLogPacketsTableReferences
    extends BaseReferences<_$AppDatabase, $BaseLogPacketsTable, BaseLogPacket> {
  $$BaseLogPacketsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $BaseLogsTable _logIdTable(_$AppDatabase db) =>
      db.baseLogs.createAlias(
          $_aliasNameGenerator(db.baseLogPackets.logId, db.baseLogs.id));

  $$BaseLogsTableProcessedTableManager get logId {
    final $_column = $_itemColumn<int>('log_id')!;

    final manager = $$BaseLogsTableTableManager($_db, $_db.baseLogs)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_logIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$BaseLogPacketsTableFilterComposer
    extends Composer<_$AppDatabase, $BaseLogPacketsTable> {
  $$BaseLogPacketsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get fromNodeNum => $composableBuilder(
      column: $table.fromNodeNum, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get toNodeNum => $composableBuilder(
      column: $table.toNodeNum, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get packetType => $composableBuilder(
      column: $table.packetType, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get channelIndex => $composableBuilder(
      column: $table.channelIndex, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hopCount => $composableBuilder(
      column: $table.hopCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hopStart => $composableBuilder(
      column: $table.hopStart, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hopLimit => $composableBuilder(
      column: $table.hopLimit, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get relayNode => $composableBuilder(
      column: $table.relayNode, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get rxSnr => $composableBuilder(
      column: $table.rxSnr, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rxRssi => $composableBuilder(
      column: $table.rxRssi, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get payloadBytes => $composableBuilder(
      column: $table.payloadBytes, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get meshPacketId => $composableBuilder(
      column: $table.meshPacketId, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get wantAck => $composableBuilder(
      column: $table.wantAck, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get viaMqtt => $composableBuilder(
      column: $table.viaMqtt, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get stranger => $composableBuilder(
      column: $table.stranger, builder: (column) => ColumnFilters(column));

  $$BaseLogsTableFilterComposer get logId {
    final $$BaseLogsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.logId,
        referencedTable: $db.baseLogs,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogsTableFilterComposer(
              $db: $db,
              $table: $db.baseLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BaseLogPacketsTableOrderingComposer
    extends Composer<_$AppDatabase, $BaseLogPacketsTable> {
  $$BaseLogPacketsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get fromNodeNum => $composableBuilder(
      column: $table.fromNodeNum, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get toNodeNum => $composableBuilder(
      column: $table.toNodeNum, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get packetType => $composableBuilder(
      column: $table.packetType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get channelIndex => $composableBuilder(
      column: $table.channelIndex,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hopCount => $composableBuilder(
      column: $table.hopCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hopStart => $composableBuilder(
      column: $table.hopStart, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hopLimit => $composableBuilder(
      column: $table.hopLimit, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get relayNode => $composableBuilder(
      column: $table.relayNode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get rxSnr => $composableBuilder(
      column: $table.rxSnr, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rxRssi => $composableBuilder(
      column: $table.rxRssi, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get payloadBytes => $composableBuilder(
      column: $table.payloadBytes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get meshPacketId => $composableBuilder(
      column: $table.meshPacketId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get wantAck => $composableBuilder(
      column: $table.wantAck, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get viaMqtt => $composableBuilder(
      column: $table.viaMqtt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get stranger => $composableBuilder(
      column: $table.stranger, builder: (column) => ColumnOrderings(column));

  $$BaseLogsTableOrderingComposer get logId {
    final $$BaseLogsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.logId,
        referencedTable: $db.baseLogs,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogsTableOrderingComposer(
              $db: $db,
              $table: $db.baseLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BaseLogPacketsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BaseLogPacketsTable> {
  $$BaseLogPacketsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<int> get fromNodeNum => $composableBuilder(
      column: $table.fromNodeNum, builder: (column) => column);

  GeneratedColumn<int> get toNodeNum =>
      $composableBuilder(column: $table.toNodeNum, builder: (column) => column);

  GeneratedColumn<String> get packetType => $composableBuilder(
      column: $table.packetType, builder: (column) => column);

  GeneratedColumn<int> get channelIndex => $composableBuilder(
      column: $table.channelIndex, builder: (column) => column);

  GeneratedColumn<int> get hopCount =>
      $composableBuilder(column: $table.hopCount, builder: (column) => column);

  GeneratedColumn<int> get hopStart =>
      $composableBuilder(column: $table.hopStart, builder: (column) => column);

  GeneratedColumn<int> get hopLimit =>
      $composableBuilder(column: $table.hopLimit, builder: (column) => column);

  GeneratedColumn<int> get relayNode =>
      $composableBuilder(column: $table.relayNode, builder: (column) => column);

  GeneratedColumn<double> get rxSnr =>
      $composableBuilder(column: $table.rxSnr, builder: (column) => column);

  GeneratedColumn<int> get rxRssi =>
      $composableBuilder(column: $table.rxRssi, builder: (column) => column);

  GeneratedColumn<int> get payloadBytes => $composableBuilder(
      column: $table.payloadBytes, builder: (column) => column);

  GeneratedColumn<int> get meshPacketId => $composableBuilder(
      column: $table.meshPacketId, builder: (column) => column);

  GeneratedColumn<bool> get wantAck =>
      $composableBuilder(column: $table.wantAck, builder: (column) => column);

  GeneratedColumn<bool> get viaMqtt =>
      $composableBuilder(column: $table.viaMqtt, builder: (column) => column);

  GeneratedColumn<bool> get stranger =>
      $composableBuilder(column: $table.stranger, builder: (column) => column);

  $$BaseLogsTableAnnotationComposer get logId {
    final $$BaseLogsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.logId,
        referencedTable: $db.baseLogs,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogsTableAnnotationComposer(
              $db: $db,
              $table: $db.baseLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BaseLogPacketsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $BaseLogPacketsTable,
    BaseLogPacket,
    $$BaseLogPacketsTableFilterComposer,
    $$BaseLogPacketsTableOrderingComposer,
    $$BaseLogPacketsTableAnnotationComposer,
    $$BaseLogPacketsTableCreateCompanionBuilder,
    $$BaseLogPacketsTableUpdateCompanionBuilder,
    (BaseLogPacket, $$BaseLogPacketsTableReferences),
    BaseLogPacket,
    PrefetchHooks Function({bool logId})> {
  $$BaseLogPacketsTableTableManager(
      _$AppDatabase db, $BaseLogPacketsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BaseLogPacketsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BaseLogPacketsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BaseLogPacketsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> logId = const Value.absent(),
            Value<DateTime> timestamp = const Value.absent(),
            Value<int> fromNodeNum = const Value.absent(),
            Value<int?> toNodeNum = const Value.absent(),
            Value<String> packetType = const Value.absent(),
            Value<int?> channelIndex = const Value.absent(),
            Value<int?> hopCount = const Value.absent(),
            Value<int?> hopStart = const Value.absent(),
            Value<int?> hopLimit = const Value.absent(),
            Value<int?> relayNode = const Value.absent(),
            Value<double?> rxSnr = const Value.absent(),
            Value<int?> rxRssi = const Value.absent(),
            Value<int?> payloadBytes = const Value.absent(),
            Value<int?> meshPacketId = const Value.absent(),
            Value<bool?> wantAck = const Value.absent(),
            Value<bool?> viaMqtt = const Value.absent(),
            Value<bool?> stranger = const Value.absent(),
          }) =>
              BaseLogPacketsCompanion(
            id: id,
            logId: logId,
            timestamp: timestamp,
            fromNodeNum: fromNodeNum,
            toNodeNum: toNodeNum,
            packetType: packetType,
            channelIndex: channelIndex,
            hopCount: hopCount,
            hopStart: hopStart,
            hopLimit: hopLimit,
            relayNode: relayNode,
            rxSnr: rxSnr,
            rxRssi: rxRssi,
            payloadBytes: payloadBytes,
            meshPacketId: meshPacketId,
            wantAck: wantAck,
            viaMqtt: viaMqtt,
            stranger: stranger,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int logId,
            required DateTime timestamp,
            required int fromNodeNum,
            Value<int?> toNodeNum = const Value.absent(),
            required String packetType,
            Value<int?> channelIndex = const Value.absent(),
            Value<int?> hopCount = const Value.absent(),
            Value<int?> hopStart = const Value.absent(),
            Value<int?> hopLimit = const Value.absent(),
            Value<int?> relayNode = const Value.absent(),
            Value<double?> rxSnr = const Value.absent(),
            Value<int?> rxRssi = const Value.absent(),
            Value<int?> payloadBytes = const Value.absent(),
            Value<int?> meshPacketId = const Value.absent(),
            Value<bool?> wantAck = const Value.absent(),
            Value<bool?> viaMqtt = const Value.absent(),
            Value<bool?> stranger = const Value.absent(),
          }) =>
              BaseLogPacketsCompanion.insert(
            id: id,
            logId: logId,
            timestamp: timestamp,
            fromNodeNum: fromNodeNum,
            toNodeNum: toNodeNum,
            packetType: packetType,
            channelIndex: channelIndex,
            hopCount: hopCount,
            hopStart: hopStart,
            hopLimit: hopLimit,
            relayNode: relayNode,
            rxSnr: rxSnr,
            rxRssi: rxRssi,
            payloadBytes: payloadBytes,
            meshPacketId: meshPacketId,
            wantAck: wantAck,
            viaMqtt: viaMqtt,
            stranger: stranger,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$BaseLogPacketsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({logId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (logId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.logId,
                    referencedTable:
                        $$BaseLogPacketsTableReferences._logIdTable(db),
                    referencedColumn:
                        $$BaseLogPacketsTableReferences._logIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$BaseLogPacketsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $BaseLogPacketsTable,
    BaseLogPacket,
    $$BaseLogPacketsTableFilterComposer,
    $$BaseLogPacketsTableOrderingComposer,
    $$BaseLogPacketsTableAnnotationComposer,
    $$BaseLogPacketsTableCreateCompanionBuilder,
    $$BaseLogPacketsTableUpdateCompanionBuilder,
    (BaseLogPacket, $$BaseLogPacketsTableReferences),
    BaseLogPacket,
    PrefetchHooks Function({bool logId})>;
typedef $$BaseLogProbesTableCreateCompanionBuilder = BaseLogProbesCompanion
    Function({
  Value<int> id,
  required int logId,
  required DateTime timestamp,
  required int runId,
  required int seq,
  required int fromNodeNum,
  Value<int?> hopCount,
  Value<int?> relayNode,
  Value<double?> rxSnr,
  Value<int?> rxRssi,
  Value<int?> fromTxPowerDbm,
  Value<int?> fromRole,
  Value<int?> processingMs,
  required bool answered,
  Value<String?> error,
  Value<int?> pongPacketId,
});
typedef $$BaseLogProbesTableUpdateCompanionBuilder = BaseLogProbesCompanion
    Function({
  Value<int> id,
  Value<int> logId,
  Value<DateTime> timestamp,
  Value<int> runId,
  Value<int> seq,
  Value<int> fromNodeNum,
  Value<int?> hopCount,
  Value<int?> relayNode,
  Value<double?> rxSnr,
  Value<int?> rxRssi,
  Value<int?> fromTxPowerDbm,
  Value<int?> fromRole,
  Value<int?> processingMs,
  Value<bool> answered,
  Value<String?> error,
  Value<int?> pongPacketId,
});

final class $$BaseLogProbesTableReferences
    extends BaseReferences<_$AppDatabase, $BaseLogProbesTable, BaseLogProbe> {
  $$BaseLogProbesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $BaseLogsTable _logIdTable(_$AppDatabase db) =>
      db.baseLogs.createAlias(
          $_aliasNameGenerator(db.baseLogProbes.logId, db.baseLogs.id));

  $$BaseLogsTableProcessedTableManager get logId {
    final $_column = $_itemColumn<int>('log_id')!;

    final manager = $$BaseLogsTableTableManager($_db, $_db.baseLogs)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_logIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$BaseLogProbesTableFilterComposer
    extends Composer<_$AppDatabase, $BaseLogProbesTable> {
  $$BaseLogProbesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get runId => $composableBuilder(
      column: $table.runId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get seq => $composableBuilder(
      column: $table.seq, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get fromNodeNum => $composableBuilder(
      column: $table.fromNodeNum, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hopCount => $composableBuilder(
      column: $table.hopCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get relayNode => $composableBuilder(
      column: $table.relayNode, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get rxSnr => $composableBuilder(
      column: $table.rxSnr, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rxRssi => $composableBuilder(
      column: $table.rxRssi, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get fromTxPowerDbm => $composableBuilder(
      column: $table.fromTxPowerDbm,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get fromRole => $composableBuilder(
      column: $table.fromRole, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get processingMs => $composableBuilder(
      column: $table.processingMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get answered => $composableBuilder(
      column: $table.answered, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get error => $composableBuilder(
      column: $table.error, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get pongPacketId => $composableBuilder(
      column: $table.pongPacketId, builder: (column) => ColumnFilters(column));

  $$BaseLogsTableFilterComposer get logId {
    final $$BaseLogsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.logId,
        referencedTable: $db.baseLogs,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogsTableFilterComposer(
              $db: $db,
              $table: $db.baseLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BaseLogProbesTableOrderingComposer
    extends Composer<_$AppDatabase, $BaseLogProbesTable> {
  $$BaseLogProbesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get runId => $composableBuilder(
      column: $table.runId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get seq => $composableBuilder(
      column: $table.seq, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get fromNodeNum => $composableBuilder(
      column: $table.fromNodeNum, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hopCount => $composableBuilder(
      column: $table.hopCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get relayNode => $composableBuilder(
      column: $table.relayNode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get rxSnr => $composableBuilder(
      column: $table.rxSnr, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rxRssi => $composableBuilder(
      column: $table.rxRssi, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get fromTxPowerDbm => $composableBuilder(
      column: $table.fromTxPowerDbm,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get fromRole => $composableBuilder(
      column: $table.fromRole, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get processingMs => $composableBuilder(
      column: $table.processingMs,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get answered => $composableBuilder(
      column: $table.answered, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get error => $composableBuilder(
      column: $table.error, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get pongPacketId => $composableBuilder(
      column: $table.pongPacketId,
      builder: (column) => ColumnOrderings(column));

  $$BaseLogsTableOrderingComposer get logId {
    final $$BaseLogsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.logId,
        referencedTable: $db.baseLogs,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogsTableOrderingComposer(
              $db: $db,
              $table: $db.baseLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BaseLogProbesTableAnnotationComposer
    extends Composer<_$AppDatabase, $BaseLogProbesTable> {
  $$BaseLogProbesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<int> get runId =>
      $composableBuilder(column: $table.runId, builder: (column) => column);

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<int> get fromNodeNum => $composableBuilder(
      column: $table.fromNodeNum, builder: (column) => column);

  GeneratedColumn<int> get hopCount =>
      $composableBuilder(column: $table.hopCount, builder: (column) => column);

  GeneratedColumn<int> get relayNode =>
      $composableBuilder(column: $table.relayNode, builder: (column) => column);

  GeneratedColumn<double> get rxSnr =>
      $composableBuilder(column: $table.rxSnr, builder: (column) => column);

  GeneratedColumn<int> get rxRssi =>
      $composableBuilder(column: $table.rxRssi, builder: (column) => column);

  GeneratedColumn<int> get fromTxPowerDbm => $composableBuilder(
      column: $table.fromTxPowerDbm, builder: (column) => column);

  GeneratedColumn<int> get fromRole =>
      $composableBuilder(column: $table.fromRole, builder: (column) => column);

  GeneratedColumn<int> get processingMs => $composableBuilder(
      column: $table.processingMs, builder: (column) => column);

  GeneratedColumn<bool> get answered =>
      $composableBuilder(column: $table.answered, builder: (column) => column);

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);

  GeneratedColumn<int> get pongPacketId => $composableBuilder(
      column: $table.pongPacketId, builder: (column) => column);

  $$BaseLogsTableAnnotationComposer get logId {
    final $$BaseLogsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.logId,
        referencedTable: $db.baseLogs,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogsTableAnnotationComposer(
              $db: $db,
              $table: $db.baseLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BaseLogProbesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $BaseLogProbesTable,
    BaseLogProbe,
    $$BaseLogProbesTableFilterComposer,
    $$BaseLogProbesTableOrderingComposer,
    $$BaseLogProbesTableAnnotationComposer,
    $$BaseLogProbesTableCreateCompanionBuilder,
    $$BaseLogProbesTableUpdateCompanionBuilder,
    (BaseLogProbe, $$BaseLogProbesTableReferences),
    BaseLogProbe,
    PrefetchHooks Function({bool logId})> {
  $$BaseLogProbesTableTableManager(_$AppDatabase db, $BaseLogProbesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BaseLogProbesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BaseLogProbesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BaseLogProbesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> logId = const Value.absent(),
            Value<DateTime> timestamp = const Value.absent(),
            Value<int> runId = const Value.absent(),
            Value<int> seq = const Value.absent(),
            Value<int> fromNodeNum = const Value.absent(),
            Value<int?> hopCount = const Value.absent(),
            Value<int?> relayNode = const Value.absent(),
            Value<double?> rxSnr = const Value.absent(),
            Value<int?> rxRssi = const Value.absent(),
            Value<int?> fromTxPowerDbm = const Value.absent(),
            Value<int?> fromRole = const Value.absent(),
            Value<int?> processingMs = const Value.absent(),
            Value<bool> answered = const Value.absent(),
            Value<String?> error = const Value.absent(),
            Value<int?> pongPacketId = const Value.absent(),
          }) =>
              BaseLogProbesCompanion(
            id: id,
            logId: logId,
            timestamp: timestamp,
            runId: runId,
            seq: seq,
            fromNodeNum: fromNodeNum,
            hopCount: hopCount,
            relayNode: relayNode,
            rxSnr: rxSnr,
            rxRssi: rxRssi,
            fromTxPowerDbm: fromTxPowerDbm,
            fromRole: fromRole,
            processingMs: processingMs,
            answered: answered,
            error: error,
            pongPacketId: pongPacketId,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int logId,
            required DateTime timestamp,
            required int runId,
            required int seq,
            required int fromNodeNum,
            Value<int?> hopCount = const Value.absent(),
            Value<int?> relayNode = const Value.absent(),
            Value<double?> rxSnr = const Value.absent(),
            Value<int?> rxRssi = const Value.absent(),
            Value<int?> fromTxPowerDbm = const Value.absent(),
            Value<int?> fromRole = const Value.absent(),
            Value<int?> processingMs = const Value.absent(),
            required bool answered,
            Value<String?> error = const Value.absent(),
            Value<int?> pongPacketId = const Value.absent(),
          }) =>
              BaseLogProbesCompanion.insert(
            id: id,
            logId: logId,
            timestamp: timestamp,
            runId: runId,
            seq: seq,
            fromNodeNum: fromNodeNum,
            hopCount: hopCount,
            relayNode: relayNode,
            rxSnr: rxSnr,
            rxRssi: rxRssi,
            fromTxPowerDbm: fromTxPowerDbm,
            fromRole: fromRole,
            processingMs: processingMs,
            answered: answered,
            error: error,
            pongPacketId: pongPacketId,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$BaseLogProbesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({logId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (logId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.logId,
                    referencedTable:
                        $$BaseLogProbesTableReferences._logIdTable(db),
                    referencedColumn:
                        $$BaseLogProbesTableReferences._logIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$BaseLogProbesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $BaseLogProbesTable,
    BaseLogProbe,
    $$BaseLogProbesTableFilterComposer,
    $$BaseLogProbesTableOrderingComposer,
    $$BaseLogProbesTableAnnotationComposer,
    $$BaseLogProbesTableCreateCompanionBuilder,
    $$BaseLogProbesTableUpdateCompanionBuilder,
    (BaseLogProbe, $$BaseLogProbesTableReferences),
    BaseLogProbe,
    PrefetchHooks Function({bool logId})>;
typedef $$BaseLogCountersTableCreateCompanionBuilder = BaseLogCountersCompanion
    Function({
  Value<int> id,
  required int logId,
  required DateTime timestamp,
  Value<int?> uptimeS,
  Value<double?> channelUtilPct,
  Value<double?> airUtilTxPct,
  Value<int?> packetsTx,
  Value<int?> packetsRx,
  Value<int?> packetsRxBad,
  Value<int?> rxDupe,
  Value<int?> txRelay,
  Value<int?> txRelayCanceled,
  Value<int?> txDropped,
  Value<int?> onlineNodes,
  Value<int?> totalNodes,
  Value<int?> noiseFloorDbm,
});
typedef $$BaseLogCountersTableUpdateCompanionBuilder = BaseLogCountersCompanion
    Function({
  Value<int> id,
  Value<int> logId,
  Value<DateTime> timestamp,
  Value<int?> uptimeS,
  Value<double?> channelUtilPct,
  Value<double?> airUtilTxPct,
  Value<int?> packetsTx,
  Value<int?> packetsRx,
  Value<int?> packetsRxBad,
  Value<int?> rxDupe,
  Value<int?> txRelay,
  Value<int?> txRelayCanceled,
  Value<int?> txDropped,
  Value<int?> onlineNodes,
  Value<int?> totalNodes,
  Value<int?> noiseFloorDbm,
});

final class $$BaseLogCountersTableReferences extends BaseReferences<
    _$AppDatabase, $BaseLogCountersTable, BaseLogCounter> {
  $$BaseLogCountersTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $BaseLogsTable _logIdTable(_$AppDatabase db) =>
      db.baseLogs.createAlias(
          $_aliasNameGenerator(db.baseLogCounters.logId, db.baseLogs.id));

  $$BaseLogsTableProcessedTableManager get logId {
    final $_column = $_itemColumn<int>('log_id')!;

    final manager = $$BaseLogsTableTableManager($_db, $_db.baseLogs)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_logIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$BaseLogCountersTableFilterComposer
    extends Composer<_$AppDatabase, $BaseLogCountersTable> {
  $$BaseLogCountersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get uptimeS => $composableBuilder(
      column: $table.uptimeS, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get channelUtilPct => $composableBuilder(
      column: $table.channelUtilPct,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get airUtilTxPct => $composableBuilder(
      column: $table.airUtilTxPct, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get packetsTx => $composableBuilder(
      column: $table.packetsTx, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get packetsRx => $composableBuilder(
      column: $table.packetsRx, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get packetsRxBad => $composableBuilder(
      column: $table.packetsRxBad, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rxDupe => $composableBuilder(
      column: $table.rxDupe, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get txRelay => $composableBuilder(
      column: $table.txRelay, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get txRelayCanceled => $composableBuilder(
      column: $table.txRelayCanceled,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get txDropped => $composableBuilder(
      column: $table.txDropped, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get onlineNodes => $composableBuilder(
      column: $table.onlineNodes, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get totalNodes => $composableBuilder(
      column: $table.totalNodes, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get noiseFloorDbm => $composableBuilder(
      column: $table.noiseFloorDbm, builder: (column) => ColumnFilters(column));

  $$BaseLogsTableFilterComposer get logId {
    final $$BaseLogsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.logId,
        referencedTable: $db.baseLogs,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogsTableFilterComposer(
              $db: $db,
              $table: $db.baseLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BaseLogCountersTableOrderingComposer
    extends Composer<_$AppDatabase, $BaseLogCountersTable> {
  $$BaseLogCountersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get uptimeS => $composableBuilder(
      column: $table.uptimeS, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get channelUtilPct => $composableBuilder(
      column: $table.channelUtilPct,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get airUtilTxPct => $composableBuilder(
      column: $table.airUtilTxPct,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get packetsTx => $composableBuilder(
      column: $table.packetsTx, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get packetsRx => $composableBuilder(
      column: $table.packetsRx, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get packetsRxBad => $composableBuilder(
      column: $table.packetsRxBad,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rxDupe => $composableBuilder(
      column: $table.rxDupe, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get txRelay => $composableBuilder(
      column: $table.txRelay, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get txRelayCanceled => $composableBuilder(
      column: $table.txRelayCanceled,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get txDropped => $composableBuilder(
      column: $table.txDropped, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get onlineNodes => $composableBuilder(
      column: $table.onlineNodes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get totalNodes => $composableBuilder(
      column: $table.totalNodes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get noiseFloorDbm => $composableBuilder(
      column: $table.noiseFloorDbm,
      builder: (column) => ColumnOrderings(column));

  $$BaseLogsTableOrderingComposer get logId {
    final $$BaseLogsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.logId,
        referencedTable: $db.baseLogs,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogsTableOrderingComposer(
              $db: $db,
              $table: $db.baseLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BaseLogCountersTableAnnotationComposer
    extends Composer<_$AppDatabase, $BaseLogCountersTable> {
  $$BaseLogCountersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<int> get uptimeS =>
      $composableBuilder(column: $table.uptimeS, builder: (column) => column);

  GeneratedColumn<double> get channelUtilPct => $composableBuilder(
      column: $table.channelUtilPct, builder: (column) => column);

  GeneratedColumn<double> get airUtilTxPct => $composableBuilder(
      column: $table.airUtilTxPct, builder: (column) => column);

  GeneratedColumn<int> get packetsTx =>
      $composableBuilder(column: $table.packetsTx, builder: (column) => column);

  GeneratedColumn<int> get packetsRx =>
      $composableBuilder(column: $table.packetsRx, builder: (column) => column);

  GeneratedColumn<int> get packetsRxBad => $composableBuilder(
      column: $table.packetsRxBad, builder: (column) => column);

  GeneratedColumn<int> get rxDupe =>
      $composableBuilder(column: $table.rxDupe, builder: (column) => column);

  GeneratedColumn<int> get txRelay =>
      $composableBuilder(column: $table.txRelay, builder: (column) => column);

  GeneratedColumn<int> get txRelayCanceled => $composableBuilder(
      column: $table.txRelayCanceled, builder: (column) => column);

  GeneratedColumn<int> get txDropped =>
      $composableBuilder(column: $table.txDropped, builder: (column) => column);

  GeneratedColumn<int> get onlineNodes => $composableBuilder(
      column: $table.onlineNodes, builder: (column) => column);

  GeneratedColumn<int> get totalNodes => $composableBuilder(
      column: $table.totalNodes, builder: (column) => column);

  GeneratedColumn<int> get noiseFloorDbm => $composableBuilder(
      column: $table.noiseFloorDbm, builder: (column) => column);

  $$BaseLogsTableAnnotationComposer get logId {
    final $$BaseLogsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.logId,
        referencedTable: $db.baseLogs,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogsTableAnnotationComposer(
              $db: $db,
              $table: $db.baseLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BaseLogCountersTableTableManager extends RootTableManager<
    _$AppDatabase,
    $BaseLogCountersTable,
    BaseLogCounter,
    $$BaseLogCountersTableFilterComposer,
    $$BaseLogCountersTableOrderingComposer,
    $$BaseLogCountersTableAnnotationComposer,
    $$BaseLogCountersTableCreateCompanionBuilder,
    $$BaseLogCountersTableUpdateCompanionBuilder,
    (BaseLogCounter, $$BaseLogCountersTableReferences),
    BaseLogCounter,
    PrefetchHooks Function({bool logId})> {
  $$BaseLogCountersTableTableManager(
      _$AppDatabase db, $BaseLogCountersTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BaseLogCountersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BaseLogCountersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BaseLogCountersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> logId = const Value.absent(),
            Value<DateTime> timestamp = const Value.absent(),
            Value<int?> uptimeS = const Value.absent(),
            Value<double?> channelUtilPct = const Value.absent(),
            Value<double?> airUtilTxPct = const Value.absent(),
            Value<int?> packetsTx = const Value.absent(),
            Value<int?> packetsRx = const Value.absent(),
            Value<int?> packetsRxBad = const Value.absent(),
            Value<int?> rxDupe = const Value.absent(),
            Value<int?> txRelay = const Value.absent(),
            Value<int?> txRelayCanceled = const Value.absent(),
            Value<int?> txDropped = const Value.absent(),
            Value<int?> onlineNodes = const Value.absent(),
            Value<int?> totalNodes = const Value.absent(),
            Value<int?> noiseFloorDbm = const Value.absent(),
          }) =>
              BaseLogCountersCompanion(
            id: id,
            logId: logId,
            timestamp: timestamp,
            uptimeS: uptimeS,
            channelUtilPct: channelUtilPct,
            airUtilTxPct: airUtilTxPct,
            packetsTx: packetsTx,
            packetsRx: packetsRx,
            packetsRxBad: packetsRxBad,
            rxDupe: rxDupe,
            txRelay: txRelay,
            txRelayCanceled: txRelayCanceled,
            txDropped: txDropped,
            onlineNodes: onlineNodes,
            totalNodes: totalNodes,
            noiseFloorDbm: noiseFloorDbm,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int logId,
            required DateTime timestamp,
            Value<int?> uptimeS = const Value.absent(),
            Value<double?> channelUtilPct = const Value.absent(),
            Value<double?> airUtilTxPct = const Value.absent(),
            Value<int?> packetsTx = const Value.absent(),
            Value<int?> packetsRx = const Value.absent(),
            Value<int?> packetsRxBad = const Value.absent(),
            Value<int?> rxDupe = const Value.absent(),
            Value<int?> txRelay = const Value.absent(),
            Value<int?> txRelayCanceled = const Value.absent(),
            Value<int?> txDropped = const Value.absent(),
            Value<int?> onlineNodes = const Value.absent(),
            Value<int?> totalNodes = const Value.absent(),
            Value<int?> noiseFloorDbm = const Value.absent(),
          }) =>
              BaseLogCountersCompanion.insert(
            id: id,
            logId: logId,
            timestamp: timestamp,
            uptimeS: uptimeS,
            channelUtilPct: channelUtilPct,
            airUtilTxPct: airUtilTxPct,
            packetsTx: packetsTx,
            packetsRx: packetsRx,
            packetsRxBad: packetsRxBad,
            rxDupe: rxDupe,
            txRelay: txRelay,
            txRelayCanceled: txRelayCanceled,
            txDropped: txDropped,
            onlineNodes: onlineNodes,
            totalNodes: totalNodes,
            noiseFloorDbm: noiseFloorDbm,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$BaseLogCountersTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({logId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (logId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.logId,
                    referencedTable:
                        $$BaseLogCountersTableReferences._logIdTable(db),
                    referencedColumn:
                        $$BaseLogCountersTableReferences._logIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$BaseLogCountersTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $BaseLogCountersTable,
    BaseLogCounter,
    $$BaseLogCountersTableFilterComposer,
    $$BaseLogCountersTableOrderingComposer,
    $$BaseLogCountersTableAnnotationComposer,
    $$BaseLogCountersTableCreateCompanionBuilder,
    $$BaseLogCountersTableUpdateCompanionBuilder,
    (BaseLogCounter, $$BaseLogCountersTableReferences),
    BaseLogCounter,
    PrefetchHooks Function({bool logId})>;
typedef $$BaseLogMinutesTableCreateCompanionBuilder = BaseLogMinutesCompanion
    Function({
  Value<int> id,
  required int logId,
  required DateTime minuteStart,
  required int packets,
  Value<String> typesJson,
  required int distinctSenders,
  required int strangers,
  required int hops0,
  required int hops1,
  required int hops2,
  required int hops3,
  required int hops4Plus,
  required int hopsUnknown,
  Value<double?> relayedPct,
  Value<double?> rxSnrMedian,
  Value<double?> rxSnrP10,
  Value<double?> channelUtilPct,
  Value<double?> airUtilTxPct,
  Value<int?> countersSpanS,
  Value<int?> packetsRxDelta,
  Value<int?> packetsRxBadDelta,
  Value<int?> rxDupeDelta,
  Value<int?> txRelayDelta,
  Value<int?> txRelayCanceledDelta,
  Value<int?> packetsTxDelta,
  Value<int?> txDroppedDelta,
  Value<int?> onlineNodes,
  Value<int?> noiseFloorDbm,
});
typedef $$BaseLogMinutesTableUpdateCompanionBuilder = BaseLogMinutesCompanion
    Function({
  Value<int> id,
  Value<int> logId,
  Value<DateTime> minuteStart,
  Value<int> packets,
  Value<String> typesJson,
  Value<int> distinctSenders,
  Value<int> strangers,
  Value<int> hops0,
  Value<int> hops1,
  Value<int> hops2,
  Value<int> hops3,
  Value<int> hops4Plus,
  Value<int> hopsUnknown,
  Value<double?> relayedPct,
  Value<double?> rxSnrMedian,
  Value<double?> rxSnrP10,
  Value<double?> channelUtilPct,
  Value<double?> airUtilTxPct,
  Value<int?> countersSpanS,
  Value<int?> packetsRxDelta,
  Value<int?> packetsRxBadDelta,
  Value<int?> rxDupeDelta,
  Value<int?> txRelayDelta,
  Value<int?> txRelayCanceledDelta,
  Value<int?> packetsTxDelta,
  Value<int?> txDroppedDelta,
  Value<int?> onlineNodes,
  Value<int?> noiseFloorDbm,
});

final class $$BaseLogMinutesTableReferences
    extends BaseReferences<_$AppDatabase, $BaseLogMinutesTable, BaseLogMinute> {
  $$BaseLogMinutesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $BaseLogsTable _logIdTable(_$AppDatabase db) =>
      db.baseLogs.createAlias(
          $_aliasNameGenerator(db.baseLogMinutes.logId, db.baseLogs.id));

  $$BaseLogsTableProcessedTableManager get logId {
    final $_column = $_itemColumn<int>('log_id')!;

    final manager = $$BaseLogsTableTableManager($_db, $_db.baseLogs)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_logIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$BaseLogMinutesTableFilterComposer
    extends Composer<_$AppDatabase, $BaseLogMinutesTable> {
  $$BaseLogMinutesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get minuteStart => $composableBuilder(
      column: $table.minuteStart, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get packets => $composableBuilder(
      column: $table.packets, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get typesJson => $composableBuilder(
      column: $table.typesJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get distinctSenders => $composableBuilder(
      column: $table.distinctSenders,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get strangers => $composableBuilder(
      column: $table.strangers, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hops0 => $composableBuilder(
      column: $table.hops0, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hops1 => $composableBuilder(
      column: $table.hops1, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hops2 => $composableBuilder(
      column: $table.hops2, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hops3 => $composableBuilder(
      column: $table.hops3, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hops4Plus => $composableBuilder(
      column: $table.hops4Plus, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get hopsUnknown => $composableBuilder(
      column: $table.hopsUnknown, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get relayedPct => $composableBuilder(
      column: $table.relayedPct, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get rxSnrMedian => $composableBuilder(
      column: $table.rxSnrMedian, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get rxSnrP10 => $composableBuilder(
      column: $table.rxSnrP10, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get channelUtilPct => $composableBuilder(
      column: $table.channelUtilPct,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get airUtilTxPct => $composableBuilder(
      column: $table.airUtilTxPct, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get countersSpanS => $composableBuilder(
      column: $table.countersSpanS, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get packetsRxDelta => $composableBuilder(
      column: $table.packetsRxDelta,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get packetsRxBadDelta => $composableBuilder(
      column: $table.packetsRxBadDelta,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rxDupeDelta => $composableBuilder(
      column: $table.rxDupeDelta, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get txRelayDelta => $composableBuilder(
      column: $table.txRelayDelta, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get txRelayCanceledDelta => $composableBuilder(
      column: $table.txRelayCanceledDelta,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get packetsTxDelta => $composableBuilder(
      column: $table.packetsTxDelta,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get txDroppedDelta => $composableBuilder(
      column: $table.txDroppedDelta,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get onlineNodes => $composableBuilder(
      column: $table.onlineNodes, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get noiseFloorDbm => $composableBuilder(
      column: $table.noiseFloorDbm, builder: (column) => ColumnFilters(column));

  $$BaseLogsTableFilterComposer get logId {
    final $$BaseLogsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.logId,
        referencedTable: $db.baseLogs,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogsTableFilterComposer(
              $db: $db,
              $table: $db.baseLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BaseLogMinutesTableOrderingComposer
    extends Composer<_$AppDatabase, $BaseLogMinutesTable> {
  $$BaseLogMinutesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get minuteStart => $composableBuilder(
      column: $table.minuteStart, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get packets => $composableBuilder(
      column: $table.packets, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get typesJson => $composableBuilder(
      column: $table.typesJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get distinctSenders => $composableBuilder(
      column: $table.distinctSenders,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get strangers => $composableBuilder(
      column: $table.strangers, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hops0 => $composableBuilder(
      column: $table.hops0, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hops1 => $composableBuilder(
      column: $table.hops1, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hops2 => $composableBuilder(
      column: $table.hops2, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hops3 => $composableBuilder(
      column: $table.hops3, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hops4Plus => $composableBuilder(
      column: $table.hops4Plus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get hopsUnknown => $composableBuilder(
      column: $table.hopsUnknown, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get relayedPct => $composableBuilder(
      column: $table.relayedPct, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get rxSnrMedian => $composableBuilder(
      column: $table.rxSnrMedian, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get rxSnrP10 => $composableBuilder(
      column: $table.rxSnrP10, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get channelUtilPct => $composableBuilder(
      column: $table.channelUtilPct,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get airUtilTxPct => $composableBuilder(
      column: $table.airUtilTxPct,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get countersSpanS => $composableBuilder(
      column: $table.countersSpanS,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get packetsRxDelta => $composableBuilder(
      column: $table.packetsRxDelta,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get packetsRxBadDelta => $composableBuilder(
      column: $table.packetsRxBadDelta,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rxDupeDelta => $composableBuilder(
      column: $table.rxDupeDelta, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get txRelayDelta => $composableBuilder(
      column: $table.txRelayDelta,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get txRelayCanceledDelta => $composableBuilder(
      column: $table.txRelayCanceledDelta,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get packetsTxDelta => $composableBuilder(
      column: $table.packetsTxDelta,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get txDroppedDelta => $composableBuilder(
      column: $table.txDroppedDelta,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get onlineNodes => $composableBuilder(
      column: $table.onlineNodes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get noiseFloorDbm => $composableBuilder(
      column: $table.noiseFloorDbm,
      builder: (column) => ColumnOrderings(column));

  $$BaseLogsTableOrderingComposer get logId {
    final $$BaseLogsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.logId,
        referencedTable: $db.baseLogs,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogsTableOrderingComposer(
              $db: $db,
              $table: $db.baseLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BaseLogMinutesTableAnnotationComposer
    extends Composer<_$AppDatabase, $BaseLogMinutesTable> {
  $$BaseLogMinutesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get minuteStart => $composableBuilder(
      column: $table.minuteStart, builder: (column) => column);

  GeneratedColumn<int> get packets =>
      $composableBuilder(column: $table.packets, builder: (column) => column);

  GeneratedColumn<String> get typesJson =>
      $composableBuilder(column: $table.typesJson, builder: (column) => column);

  GeneratedColumn<int> get distinctSenders => $composableBuilder(
      column: $table.distinctSenders, builder: (column) => column);

  GeneratedColumn<int> get strangers =>
      $composableBuilder(column: $table.strangers, builder: (column) => column);

  GeneratedColumn<int> get hops0 =>
      $composableBuilder(column: $table.hops0, builder: (column) => column);

  GeneratedColumn<int> get hops1 =>
      $composableBuilder(column: $table.hops1, builder: (column) => column);

  GeneratedColumn<int> get hops2 =>
      $composableBuilder(column: $table.hops2, builder: (column) => column);

  GeneratedColumn<int> get hops3 =>
      $composableBuilder(column: $table.hops3, builder: (column) => column);

  GeneratedColumn<int> get hops4Plus =>
      $composableBuilder(column: $table.hops4Plus, builder: (column) => column);

  GeneratedColumn<int> get hopsUnknown => $composableBuilder(
      column: $table.hopsUnknown, builder: (column) => column);

  GeneratedColumn<double> get relayedPct => $composableBuilder(
      column: $table.relayedPct, builder: (column) => column);

  GeneratedColumn<double> get rxSnrMedian => $composableBuilder(
      column: $table.rxSnrMedian, builder: (column) => column);

  GeneratedColumn<double> get rxSnrP10 =>
      $composableBuilder(column: $table.rxSnrP10, builder: (column) => column);

  GeneratedColumn<double> get channelUtilPct => $composableBuilder(
      column: $table.channelUtilPct, builder: (column) => column);

  GeneratedColumn<double> get airUtilTxPct => $composableBuilder(
      column: $table.airUtilTxPct, builder: (column) => column);

  GeneratedColumn<int> get countersSpanS => $composableBuilder(
      column: $table.countersSpanS, builder: (column) => column);

  GeneratedColumn<int> get packetsRxDelta => $composableBuilder(
      column: $table.packetsRxDelta, builder: (column) => column);

  GeneratedColumn<int> get packetsRxBadDelta => $composableBuilder(
      column: $table.packetsRxBadDelta, builder: (column) => column);

  GeneratedColumn<int> get rxDupeDelta => $composableBuilder(
      column: $table.rxDupeDelta, builder: (column) => column);

  GeneratedColumn<int> get txRelayDelta => $composableBuilder(
      column: $table.txRelayDelta, builder: (column) => column);

  GeneratedColumn<int> get txRelayCanceledDelta => $composableBuilder(
      column: $table.txRelayCanceledDelta, builder: (column) => column);

  GeneratedColumn<int> get packetsTxDelta => $composableBuilder(
      column: $table.packetsTxDelta, builder: (column) => column);

  GeneratedColumn<int> get txDroppedDelta => $composableBuilder(
      column: $table.txDroppedDelta, builder: (column) => column);

  GeneratedColumn<int> get onlineNodes => $composableBuilder(
      column: $table.onlineNodes, builder: (column) => column);

  GeneratedColumn<int> get noiseFloorDbm => $composableBuilder(
      column: $table.noiseFloorDbm, builder: (column) => column);

  $$BaseLogsTableAnnotationComposer get logId {
    final $$BaseLogsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.logId,
        referencedTable: $db.baseLogs,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$BaseLogsTableAnnotationComposer(
              $db: $db,
              $table: $db.baseLogs,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$BaseLogMinutesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $BaseLogMinutesTable,
    BaseLogMinute,
    $$BaseLogMinutesTableFilterComposer,
    $$BaseLogMinutesTableOrderingComposer,
    $$BaseLogMinutesTableAnnotationComposer,
    $$BaseLogMinutesTableCreateCompanionBuilder,
    $$BaseLogMinutesTableUpdateCompanionBuilder,
    (BaseLogMinute, $$BaseLogMinutesTableReferences),
    BaseLogMinute,
    PrefetchHooks Function({bool logId})> {
  $$BaseLogMinutesTableTableManager(
      _$AppDatabase db, $BaseLogMinutesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BaseLogMinutesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BaseLogMinutesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BaseLogMinutesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> logId = const Value.absent(),
            Value<DateTime> minuteStart = const Value.absent(),
            Value<int> packets = const Value.absent(),
            Value<String> typesJson = const Value.absent(),
            Value<int> distinctSenders = const Value.absent(),
            Value<int> strangers = const Value.absent(),
            Value<int> hops0 = const Value.absent(),
            Value<int> hops1 = const Value.absent(),
            Value<int> hops2 = const Value.absent(),
            Value<int> hops3 = const Value.absent(),
            Value<int> hops4Plus = const Value.absent(),
            Value<int> hopsUnknown = const Value.absent(),
            Value<double?> relayedPct = const Value.absent(),
            Value<double?> rxSnrMedian = const Value.absent(),
            Value<double?> rxSnrP10 = const Value.absent(),
            Value<double?> channelUtilPct = const Value.absent(),
            Value<double?> airUtilTxPct = const Value.absent(),
            Value<int?> countersSpanS = const Value.absent(),
            Value<int?> packetsRxDelta = const Value.absent(),
            Value<int?> packetsRxBadDelta = const Value.absent(),
            Value<int?> rxDupeDelta = const Value.absent(),
            Value<int?> txRelayDelta = const Value.absent(),
            Value<int?> txRelayCanceledDelta = const Value.absent(),
            Value<int?> packetsTxDelta = const Value.absent(),
            Value<int?> txDroppedDelta = const Value.absent(),
            Value<int?> onlineNodes = const Value.absent(),
            Value<int?> noiseFloorDbm = const Value.absent(),
          }) =>
              BaseLogMinutesCompanion(
            id: id,
            logId: logId,
            minuteStart: minuteStart,
            packets: packets,
            typesJson: typesJson,
            distinctSenders: distinctSenders,
            strangers: strangers,
            hops0: hops0,
            hops1: hops1,
            hops2: hops2,
            hops3: hops3,
            hops4Plus: hops4Plus,
            hopsUnknown: hopsUnknown,
            relayedPct: relayedPct,
            rxSnrMedian: rxSnrMedian,
            rxSnrP10: rxSnrP10,
            channelUtilPct: channelUtilPct,
            airUtilTxPct: airUtilTxPct,
            countersSpanS: countersSpanS,
            packetsRxDelta: packetsRxDelta,
            packetsRxBadDelta: packetsRxBadDelta,
            rxDupeDelta: rxDupeDelta,
            txRelayDelta: txRelayDelta,
            txRelayCanceledDelta: txRelayCanceledDelta,
            packetsTxDelta: packetsTxDelta,
            txDroppedDelta: txDroppedDelta,
            onlineNodes: onlineNodes,
            noiseFloorDbm: noiseFloorDbm,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int logId,
            required DateTime minuteStart,
            required int packets,
            Value<String> typesJson = const Value.absent(),
            required int distinctSenders,
            required int strangers,
            required int hops0,
            required int hops1,
            required int hops2,
            required int hops3,
            required int hops4Plus,
            required int hopsUnknown,
            Value<double?> relayedPct = const Value.absent(),
            Value<double?> rxSnrMedian = const Value.absent(),
            Value<double?> rxSnrP10 = const Value.absent(),
            Value<double?> channelUtilPct = const Value.absent(),
            Value<double?> airUtilTxPct = const Value.absent(),
            Value<int?> countersSpanS = const Value.absent(),
            Value<int?> packetsRxDelta = const Value.absent(),
            Value<int?> packetsRxBadDelta = const Value.absent(),
            Value<int?> rxDupeDelta = const Value.absent(),
            Value<int?> txRelayDelta = const Value.absent(),
            Value<int?> txRelayCanceledDelta = const Value.absent(),
            Value<int?> packetsTxDelta = const Value.absent(),
            Value<int?> txDroppedDelta = const Value.absent(),
            Value<int?> onlineNodes = const Value.absent(),
            Value<int?> noiseFloorDbm = const Value.absent(),
          }) =>
              BaseLogMinutesCompanion.insert(
            id: id,
            logId: logId,
            minuteStart: minuteStart,
            packets: packets,
            typesJson: typesJson,
            distinctSenders: distinctSenders,
            strangers: strangers,
            hops0: hops0,
            hops1: hops1,
            hops2: hops2,
            hops3: hops3,
            hops4Plus: hops4Plus,
            hopsUnknown: hopsUnknown,
            relayedPct: relayedPct,
            rxSnrMedian: rxSnrMedian,
            rxSnrP10: rxSnrP10,
            channelUtilPct: channelUtilPct,
            airUtilTxPct: airUtilTxPct,
            countersSpanS: countersSpanS,
            packetsRxDelta: packetsRxDelta,
            packetsRxBadDelta: packetsRxBadDelta,
            rxDupeDelta: rxDupeDelta,
            txRelayDelta: txRelayDelta,
            txRelayCanceledDelta: txRelayCanceledDelta,
            packetsTxDelta: packetsTxDelta,
            txDroppedDelta: txDroppedDelta,
            onlineNodes: onlineNodes,
            noiseFloorDbm: noiseFloorDbm,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$BaseLogMinutesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({logId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (logId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.logId,
                    referencedTable:
                        $$BaseLogMinutesTableReferences._logIdTable(db),
                    referencedColumn:
                        $$BaseLogMinutesTableReferences._logIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$BaseLogMinutesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $BaseLogMinutesTable,
    BaseLogMinute,
    $$BaseLogMinutesTableFilterComposer,
    $$BaseLogMinutesTableOrderingComposer,
    $$BaseLogMinutesTableAnnotationComposer,
    $$BaseLogMinutesTableCreateCompanionBuilder,
    $$BaseLogMinutesTableUpdateCompanionBuilder,
    (BaseLogMinute, $$BaseLogMinutesTableReferences),
    BaseLogMinute,
    PrefetchHooks Function({bool logId})>;
typedef $$TrackPointsTableCreateCompanionBuilder = TrackPointsCompanion
    Function({
  Value<int> id,
  required int sessionId,
  required DateTime timestamp,
  required double lat,
  required double lon,
  Value<double?> accuracyM,
});
typedef $$TrackPointsTableUpdateCompanionBuilder = TrackPointsCompanion
    Function({
  Value<int> id,
  Value<int> sessionId,
  Value<DateTime> timestamp,
  Value<double> lat,
  Value<double> lon,
  Value<double?> accuracyM,
});

final class $$TrackPointsTableReferences
    extends BaseReferences<_$AppDatabase, $TrackPointsTable, TrackPoint> {
  $$TrackPointsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SessionsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessions.createAlias(
          $_aliasNameGenerator(db.trackPoints.sessionId, db.sessions.id));

  $$SessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$SessionsTableTableManager($_db, $_db.sessions)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$TrackPointsTableFilterComposer
    extends Composer<_$AppDatabase, $TrackPointsTable> {
  $$TrackPointsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get lat => $composableBuilder(
      column: $table.lat, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get lon => $composableBuilder(
      column: $table.lon, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get accuracyM => $composableBuilder(
      column: $table.accuracyM, builder: (column) => ColumnFilters(column));

  $$SessionsTableFilterComposer get sessionId {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableFilterComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TrackPointsTableOrderingComposer
    extends Composer<_$AppDatabase, $TrackPointsTable> {
  $$TrackPointsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get lat => $composableBuilder(
      column: $table.lat, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get lon => $composableBuilder(
      column: $table.lon, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get accuracyM => $composableBuilder(
      column: $table.accuracyM, builder: (column) => ColumnOrderings(column));

  $$SessionsTableOrderingComposer get sessionId {
    final $$SessionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableOrderingComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TrackPointsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TrackPointsTable> {
  $$TrackPointsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<double> get lon =>
      $composableBuilder(column: $table.lon, builder: (column) => column);

  GeneratedColumn<double> get accuracyM =>
      $composableBuilder(column: $table.accuracyM, builder: (column) => column);

  $$SessionsTableAnnotationComposer get sessionId {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableAnnotationComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TrackPointsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $TrackPointsTable,
    TrackPoint,
    $$TrackPointsTableFilterComposer,
    $$TrackPointsTableOrderingComposer,
    $$TrackPointsTableAnnotationComposer,
    $$TrackPointsTableCreateCompanionBuilder,
    $$TrackPointsTableUpdateCompanionBuilder,
    (TrackPoint, $$TrackPointsTableReferences),
    TrackPoint,
    PrefetchHooks Function({bool sessionId})> {
  $$TrackPointsTableTableManager(_$AppDatabase db, $TrackPointsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrackPointsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TrackPointsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TrackPointsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> sessionId = const Value.absent(),
            Value<DateTime> timestamp = const Value.absent(),
            Value<double> lat = const Value.absent(),
            Value<double> lon = const Value.absent(),
            Value<double?> accuracyM = const Value.absent(),
          }) =>
              TrackPointsCompanion(
            id: id,
            sessionId: sessionId,
            timestamp: timestamp,
            lat: lat,
            lon: lon,
            accuracyM: accuracyM,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int sessionId,
            required DateTime timestamp,
            required double lat,
            required double lon,
            Value<double?> accuracyM = const Value.absent(),
          }) =>
              TrackPointsCompanion.insert(
            id: id,
            sessionId: sessionId,
            timestamp: timestamp,
            lat: lat,
            lon: lon,
            accuracyM: accuracyM,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$TrackPointsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({sessionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (sessionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sessionId,
                    referencedTable:
                        $$TrackPointsTableReferences._sessionIdTable(db),
                    referencedColumn:
                        $$TrackPointsTableReferences._sessionIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$TrackPointsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $TrackPointsTable,
    TrackPoint,
    $$TrackPointsTableFilterComposer,
    $$TrackPointsTableOrderingComposer,
    $$TrackPointsTableAnnotationComposer,
    $$TrackPointsTableCreateCompanionBuilder,
    $$TrackPointsTableUpdateCompanionBuilder,
    (TrackPoint, $$TrackPointsTableReferences),
    TrackPoint,
    PrefetchHooks Function({bool sessionId})>;
typedef $$SessionLinkGapsTableCreateCompanionBuilder = SessionLinkGapsCompanion
    Function({
  Value<int> id,
  required int sessionId,
  required DateTime start,
  Value<DateTime?> end,
});
typedef $$SessionLinkGapsTableUpdateCompanionBuilder = SessionLinkGapsCompanion
    Function({
  Value<int> id,
  Value<int> sessionId,
  Value<DateTime> start,
  Value<DateTime?> end,
});

final class $$SessionLinkGapsTableReferences extends BaseReferences<
    _$AppDatabase, $SessionLinkGapsTable, SessionLinkGap> {
  $$SessionLinkGapsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $SessionsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessions.createAlias(
          $_aliasNameGenerator(db.sessionLinkGaps.sessionId, db.sessions.id));

  $$SessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$SessionsTableTableManager($_db, $_db.sessions)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$SessionLinkGapsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionLinkGapsTable> {
  $$SessionLinkGapsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get start => $composableBuilder(
      column: $table.start, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get end => $composableBuilder(
      column: $table.end, builder: (column) => ColumnFilters(column));

  $$SessionsTableFilterComposer get sessionId {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableFilterComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SessionLinkGapsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionLinkGapsTable> {
  $$SessionLinkGapsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get start => $composableBuilder(
      column: $table.start, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get end => $composableBuilder(
      column: $table.end, builder: (column) => ColumnOrderings(column));

  $$SessionsTableOrderingComposer get sessionId {
    final $$SessionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableOrderingComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SessionLinkGapsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionLinkGapsTable> {
  $$SessionLinkGapsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get start =>
      $composableBuilder(column: $table.start, builder: (column) => column);

  GeneratedColumn<DateTime> get end =>
      $composableBuilder(column: $table.end, builder: (column) => column);

  $$SessionsTableAnnotationComposer get sessionId {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableAnnotationComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SessionLinkGapsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SessionLinkGapsTable,
    SessionLinkGap,
    $$SessionLinkGapsTableFilterComposer,
    $$SessionLinkGapsTableOrderingComposer,
    $$SessionLinkGapsTableAnnotationComposer,
    $$SessionLinkGapsTableCreateCompanionBuilder,
    $$SessionLinkGapsTableUpdateCompanionBuilder,
    (SessionLinkGap, $$SessionLinkGapsTableReferences),
    SessionLinkGap,
    PrefetchHooks Function({bool sessionId})> {
  $$SessionLinkGapsTableTableManager(
      _$AppDatabase db, $SessionLinkGapsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionLinkGapsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionLinkGapsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionLinkGapsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> sessionId = const Value.absent(),
            Value<DateTime> start = const Value.absent(),
            Value<DateTime?> end = const Value.absent(),
          }) =>
              SessionLinkGapsCompanion(
            id: id,
            sessionId: sessionId,
            start: start,
            end: end,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int sessionId,
            required DateTime start,
            Value<DateTime?> end = const Value.absent(),
          }) =>
              SessionLinkGapsCompanion.insert(
            id: id,
            sessionId: sessionId,
            start: start,
            end: end,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$SessionLinkGapsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({sessionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (sessionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sessionId,
                    referencedTable:
                        $$SessionLinkGapsTableReferences._sessionIdTable(db),
                    referencedColumn:
                        $$SessionLinkGapsTableReferences._sessionIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$SessionLinkGapsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SessionLinkGapsTable,
    SessionLinkGap,
    $$SessionLinkGapsTableFilterComposer,
    $$SessionLinkGapsTableOrderingComposer,
    $$SessionLinkGapsTableAnnotationComposer,
    $$SessionLinkGapsTableCreateCompanionBuilder,
    $$SessionLinkGapsTableUpdateCompanionBuilder,
    (SessionLinkGap, $$SessionLinkGapsTableReferences),
    SessionLinkGap,
    PrefetchHooks Function({bool sessionId})>;
typedef $$NodeReadingsTableCreateCompanionBuilder = NodeReadingsCompanion
    Function({
  Value<int> id,
  required int sessionId,
  required int nodeNum,
  required DateTime timestamp,
  Value<int?> batteryPct,
  Value<double?> voltage,
  Value<double?> channelUtilPct,
  Value<double?> airUtilTxPct,
  Value<int?> uptimeSec,
  Value<double?> temperatureC,
  Value<double?> humidityPct,
  Value<double?> pressureHpa,
  Value<int?> altitudeM,
  Value<int?> satellites,
  Value<String?> role,
});
typedef $$NodeReadingsTableUpdateCompanionBuilder = NodeReadingsCompanion
    Function({
  Value<int> id,
  Value<int> sessionId,
  Value<int> nodeNum,
  Value<DateTime> timestamp,
  Value<int?> batteryPct,
  Value<double?> voltage,
  Value<double?> channelUtilPct,
  Value<double?> airUtilTxPct,
  Value<int?> uptimeSec,
  Value<double?> temperatureC,
  Value<double?> humidityPct,
  Value<double?> pressureHpa,
  Value<int?> altitudeM,
  Value<int?> satellites,
  Value<String?> role,
});

final class $$NodeReadingsTableReferences
    extends BaseReferences<_$AppDatabase, $NodeReadingsTable, NodeReadingRow> {
  $$NodeReadingsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SessionsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessions.createAlias(
          $_aliasNameGenerator(db.nodeReadings.sessionId, db.sessions.id));

  $$SessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$SessionsTableTableManager($_db, $_db.sessions)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$NodeReadingsTableFilterComposer
    extends Composer<_$AppDatabase, $NodeReadingsTable> {
  $$NodeReadingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get nodeNum => $composableBuilder(
      column: $table.nodeNum, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get batteryPct => $composableBuilder(
      column: $table.batteryPct, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get voltage => $composableBuilder(
      column: $table.voltage, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get channelUtilPct => $composableBuilder(
      column: $table.channelUtilPct,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get airUtilTxPct => $composableBuilder(
      column: $table.airUtilTxPct, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get uptimeSec => $composableBuilder(
      column: $table.uptimeSec, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get temperatureC => $composableBuilder(
      column: $table.temperatureC, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get humidityPct => $composableBuilder(
      column: $table.humidityPct, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get pressureHpa => $composableBuilder(
      column: $table.pressureHpa, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get altitudeM => $composableBuilder(
      column: $table.altitudeM, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get satellites => $composableBuilder(
      column: $table.satellites, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get role => $composableBuilder(
      column: $table.role, builder: (column) => ColumnFilters(column));

  $$SessionsTableFilterComposer get sessionId {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableFilterComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$NodeReadingsTableOrderingComposer
    extends Composer<_$AppDatabase, $NodeReadingsTable> {
  $$NodeReadingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get nodeNum => $composableBuilder(
      column: $table.nodeNum, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get batteryPct => $composableBuilder(
      column: $table.batteryPct, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get voltage => $composableBuilder(
      column: $table.voltage, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get channelUtilPct => $composableBuilder(
      column: $table.channelUtilPct,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get airUtilTxPct => $composableBuilder(
      column: $table.airUtilTxPct,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get uptimeSec => $composableBuilder(
      column: $table.uptimeSec, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get temperatureC => $composableBuilder(
      column: $table.temperatureC,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get humidityPct => $composableBuilder(
      column: $table.humidityPct, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get pressureHpa => $composableBuilder(
      column: $table.pressureHpa, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get altitudeM => $composableBuilder(
      column: $table.altitudeM, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get satellites => $composableBuilder(
      column: $table.satellites, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get role => $composableBuilder(
      column: $table.role, builder: (column) => ColumnOrderings(column));

  $$SessionsTableOrderingComposer get sessionId {
    final $$SessionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableOrderingComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$NodeReadingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $NodeReadingsTable> {
  $$NodeReadingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get nodeNum =>
      $composableBuilder(column: $table.nodeNum, builder: (column) => column);

  GeneratedColumn<DateTime> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<int> get batteryPct => $composableBuilder(
      column: $table.batteryPct, builder: (column) => column);

  GeneratedColumn<double> get voltage =>
      $composableBuilder(column: $table.voltage, builder: (column) => column);

  GeneratedColumn<double> get channelUtilPct => $composableBuilder(
      column: $table.channelUtilPct, builder: (column) => column);

  GeneratedColumn<double> get airUtilTxPct => $composableBuilder(
      column: $table.airUtilTxPct, builder: (column) => column);

  GeneratedColumn<int> get uptimeSec =>
      $composableBuilder(column: $table.uptimeSec, builder: (column) => column);

  GeneratedColumn<double> get temperatureC => $composableBuilder(
      column: $table.temperatureC, builder: (column) => column);

  GeneratedColumn<double> get humidityPct => $composableBuilder(
      column: $table.humidityPct, builder: (column) => column);

  GeneratedColumn<double> get pressureHpa => $composableBuilder(
      column: $table.pressureHpa, builder: (column) => column);

  GeneratedColumn<int> get altitudeM =>
      $composableBuilder(column: $table.altitudeM, builder: (column) => column);

  GeneratedColumn<int> get satellites => $composableBuilder(
      column: $table.satellites, builder: (column) => column);

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  $$SessionsTableAnnotationComposer get sessionId {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableAnnotationComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$NodeReadingsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $NodeReadingsTable,
    NodeReadingRow,
    $$NodeReadingsTableFilterComposer,
    $$NodeReadingsTableOrderingComposer,
    $$NodeReadingsTableAnnotationComposer,
    $$NodeReadingsTableCreateCompanionBuilder,
    $$NodeReadingsTableUpdateCompanionBuilder,
    (NodeReadingRow, $$NodeReadingsTableReferences),
    NodeReadingRow,
    PrefetchHooks Function({bool sessionId})> {
  $$NodeReadingsTableTableManager(_$AppDatabase db, $NodeReadingsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NodeReadingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NodeReadingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NodeReadingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> sessionId = const Value.absent(),
            Value<int> nodeNum = const Value.absent(),
            Value<DateTime> timestamp = const Value.absent(),
            Value<int?> batteryPct = const Value.absent(),
            Value<double?> voltage = const Value.absent(),
            Value<double?> channelUtilPct = const Value.absent(),
            Value<double?> airUtilTxPct = const Value.absent(),
            Value<int?> uptimeSec = const Value.absent(),
            Value<double?> temperatureC = const Value.absent(),
            Value<double?> humidityPct = const Value.absent(),
            Value<double?> pressureHpa = const Value.absent(),
            Value<int?> altitudeM = const Value.absent(),
            Value<int?> satellites = const Value.absent(),
            Value<String?> role = const Value.absent(),
          }) =>
              NodeReadingsCompanion(
            id: id,
            sessionId: sessionId,
            nodeNum: nodeNum,
            timestamp: timestamp,
            batteryPct: batteryPct,
            voltage: voltage,
            channelUtilPct: channelUtilPct,
            airUtilTxPct: airUtilTxPct,
            uptimeSec: uptimeSec,
            temperatureC: temperatureC,
            humidityPct: humidityPct,
            pressureHpa: pressureHpa,
            altitudeM: altitudeM,
            satellites: satellites,
            role: role,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int sessionId,
            required int nodeNum,
            required DateTime timestamp,
            Value<int?> batteryPct = const Value.absent(),
            Value<double?> voltage = const Value.absent(),
            Value<double?> channelUtilPct = const Value.absent(),
            Value<double?> airUtilTxPct = const Value.absent(),
            Value<int?> uptimeSec = const Value.absent(),
            Value<double?> temperatureC = const Value.absent(),
            Value<double?> humidityPct = const Value.absent(),
            Value<double?> pressureHpa = const Value.absent(),
            Value<int?> altitudeM = const Value.absent(),
            Value<int?> satellites = const Value.absent(),
            Value<String?> role = const Value.absent(),
          }) =>
              NodeReadingsCompanion.insert(
            id: id,
            sessionId: sessionId,
            nodeNum: nodeNum,
            timestamp: timestamp,
            batteryPct: batteryPct,
            voltage: voltage,
            channelUtilPct: channelUtilPct,
            airUtilTxPct: airUtilTxPct,
            uptimeSec: uptimeSec,
            temperatureC: temperatureC,
            humidityPct: humidityPct,
            pressureHpa: pressureHpa,
            altitudeM: altitudeM,
            satellites: satellites,
            role: role,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$NodeReadingsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({sessionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (sessionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sessionId,
                    referencedTable:
                        $$NodeReadingsTableReferences._sessionIdTable(db),
                    referencedColumn:
                        $$NodeReadingsTableReferences._sessionIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$NodeReadingsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $NodeReadingsTable,
    NodeReadingRow,
    $$NodeReadingsTableFilterComposer,
    $$NodeReadingsTableOrderingComposer,
    $$NodeReadingsTableAnnotationComposer,
    $$NodeReadingsTableCreateCompanionBuilder,
    $$NodeReadingsTableUpdateCompanionBuilder,
    (NodeReadingRow, $$NodeReadingsTableReferences),
    NodeReadingRow,
    PrefetchHooks Function({bool sessionId})>;
typedef $$NeighborReportsTableCreateCompanionBuilder = NeighborReportsCompanion
    Function({
  Value<int> id,
  required int sessionId,
  required DateTime timestamp,
  required int reporterNum,
  required int neighborNum,
  Value<double?> snr,
});
typedef $$NeighborReportsTableUpdateCompanionBuilder = NeighborReportsCompanion
    Function({
  Value<int> id,
  Value<int> sessionId,
  Value<DateTime> timestamp,
  Value<int> reporterNum,
  Value<int> neighborNum,
  Value<double?> snr,
});

final class $$NeighborReportsTableReferences extends BaseReferences<
    _$AppDatabase, $NeighborReportsTable, NeighborReportRow> {
  $$NeighborReportsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $SessionsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessions.createAlias(
          $_aliasNameGenerator(db.neighborReports.sessionId, db.sessions.id));

  $$SessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$SessionsTableTableManager($_db, $_db.sessions)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$NeighborReportsTableFilterComposer
    extends Composer<_$AppDatabase, $NeighborReportsTable> {
  $$NeighborReportsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get reporterNum => $composableBuilder(
      column: $table.reporterNum, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get neighborNum => $composableBuilder(
      column: $table.neighborNum, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get snr => $composableBuilder(
      column: $table.snr, builder: (column) => ColumnFilters(column));

  $$SessionsTableFilterComposer get sessionId {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableFilterComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$NeighborReportsTableOrderingComposer
    extends Composer<_$AppDatabase, $NeighborReportsTable> {
  $$NeighborReportsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get reporterNum => $composableBuilder(
      column: $table.reporterNum, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get neighborNum => $composableBuilder(
      column: $table.neighborNum, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get snr => $composableBuilder(
      column: $table.snr, builder: (column) => ColumnOrderings(column));

  $$SessionsTableOrderingComposer get sessionId {
    final $$SessionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableOrderingComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$NeighborReportsTableAnnotationComposer
    extends Composer<_$AppDatabase, $NeighborReportsTable> {
  $$NeighborReportsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<int> get reporterNum => $composableBuilder(
      column: $table.reporterNum, builder: (column) => column);

  GeneratedColumn<int> get neighborNum => $composableBuilder(
      column: $table.neighborNum, builder: (column) => column);

  GeneratedColumn<double> get snr =>
      $composableBuilder(column: $table.snr, builder: (column) => column);

  $$SessionsTableAnnotationComposer get sessionId {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.sessionId,
        referencedTable: $db.sessions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SessionsTableAnnotationComposer(
              $db: $db,
              $table: $db.sessions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$NeighborReportsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $NeighborReportsTable,
    NeighborReportRow,
    $$NeighborReportsTableFilterComposer,
    $$NeighborReportsTableOrderingComposer,
    $$NeighborReportsTableAnnotationComposer,
    $$NeighborReportsTableCreateCompanionBuilder,
    $$NeighborReportsTableUpdateCompanionBuilder,
    (NeighborReportRow, $$NeighborReportsTableReferences),
    NeighborReportRow,
    PrefetchHooks Function({bool sessionId})> {
  $$NeighborReportsTableTableManager(
      _$AppDatabase db, $NeighborReportsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NeighborReportsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NeighborReportsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NeighborReportsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> sessionId = const Value.absent(),
            Value<DateTime> timestamp = const Value.absent(),
            Value<int> reporterNum = const Value.absent(),
            Value<int> neighborNum = const Value.absent(),
            Value<double?> snr = const Value.absent(),
          }) =>
              NeighborReportsCompanion(
            id: id,
            sessionId: sessionId,
            timestamp: timestamp,
            reporterNum: reporterNum,
            neighborNum: neighborNum,
            snr: snr,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int sessionId,
            required DateTime timestamp,
            required int reporterNum,
            required int neighborNum,
            Value<double?> snr = const Value.absent(),
          }) =>
              NeighborReportsCompanion.insert(
            id: id,
            sessionId: sessionId,
            timestamp: timestamp,
            reporterNum: reporterNum,
            neighborNum: neighborNum,
            snr: snr,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$NeighborReportsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({sessionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (sessionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.sessionId,
                    referencedTable:
                        $$NeighborReportsTableReferences._sessionIdTable(db),
                    referencedColumn:
                        $$NeighborReportsTableReferences._sessionIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$NeighborReportsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $NeighborReportsTable,
    NeighborReportRow,
    $$NeighborReportsTableFilterComposer,
    $$NeighborReportsTableOrderingComposer,
    $$NeighborReportsTableAnnotationComposer,
    $$NeighborReportsTableCreateCompanionBuilder,
    $$NeighborReportsTableUpdateCompanionBuilder,
    (NeighborReportRow, $$NeighborReportsTableReferences),
    NeighborReportRow,
    PrefetchHooks Function({bool sessionId})>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$NodesTableTableManager get nodes =>
      $$NodesTableTableManager(_db, _db.nodes);
  $$CoverageMapsTableTableManager get coverageMaps =>
      $$CoverageMapsTableTableManager(_db, _db.coverageMaps);
  $$SessionsTableTableManager get sessions =>
      $$SessionsTableTableManager(_db, _db.sessions);
  $$PacketEventsTableTableManager get packetEvents =>
      $$PacketEventsTableTableManager(_db, _db.packetEvents);
  $$PingCorrelationsTableTableManager get pingCorrelations =>
      $$PingCorrelationsTableTableManager(_db, _db.pingCorrelations);
  $$RigProfilesTableTableManager get rigProfiles =>
      $$RigProfilesTableTableManager(_db, _db.rigProfiles);
  $$TestPlansTableTableManager get testPlans =>
      $$TestPlansTableTableManager(_db, _db.testPlans);
  $$TestStepsTableTableManager get testSteps =>
      $$TestStepsTableTableManager(_db, _db.testSteps);
  $$SessionRelaysTableTableManager get sessionRelays =>
      $$SessionRelaysTableTableManager(_db, _db.sessionRelays);
  $$BaseLogsTableTableManager get baseLogs =>
      $$BaseLogsTableTableManager(_db, _db.baseLogs);
  $$BaseLogPacketsTableTableManager get baseLogPackets =>
      $$BaseLogPacketsTableTableManager(_db, _db.baseLogPackets);
  $$BaseLogProbesTableTableManager get baseLogProbes =>
      $$BaseLogProbesTableTableManager(_db, _db.baseLogProbes);
  $$BaseLogCountersTableTableManager get baseLogCounters =>
      $$BaseLogCountersTableTableManager(_db, _db.baseLogCounters);
  $$BaseLogMinutesTableTableManager get baseLogMinutes =>
      $$BaseLogMinutesTableTableManager(_db, _db.baseLogMinutes);
  $$TrackPointsTableTableManager get trackPoints =>
      $$TrackPointsTableTableManager(_db, _db.trackPoints);
  $$SessionLinkGapsTableTableManager get sessionLinkGaps =>
      $$SessionLinkGapsTableTableManager(_db, _db.sessionLinkGaps);
  $$NodeReadingsTableTableManager get nodeReadings =>
      $$NodeReadingsTableTableManager(_db, _db.nodeReadings);
  $$NeighborReportsTableTableManager get neighborReports =>
      $$NeighborReportsTableTableManager(_db, _db.neighborReports);
}
