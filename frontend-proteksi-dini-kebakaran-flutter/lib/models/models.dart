import 'package:flutter/material.dart';
import '../core/design.dart';

enum UserRole { guest, laboran, admin }
enum Condition { safe, warning, danger, offline }
enum HistoryPeriod { harian, mingguan, bulanan }
enum SensorKind { smoke, temperature, flame }

extension ConditionInfo on Condition {
  String get title => switch (this) {
    Condition.safe => 'AMAN', Condition.warning => 'WASPADA',
    Condition.danger => 'BAHAYA', Condition.offline => 'TIDAK TERHUBUNG',
  };
  String get chipLabel => switch(this) {Condition.safe => 'Aman', Condition.warning => 'Waspada', Condition.danger => 'Bahaya', Condition.offline => 'Tidak Terhubung'};
  Color get accent => switch(this) {
    Condition.safe => AppColors.safe,
    Condition.warning => AppColors.warning,
    Condition.danger => AppColors.danger,
    Condition.offline => AppColors.offline,
  };
  Color get pale => switch(this) {
    Condition.safe => AppColors.safePale,
    Condition.warning => AppColors.warningPale,
    Condition.danger => AppColors.danger,
    Condition.offline => AppColors.offlinePale,
  };
  IconData get icon => switch(this) {
    Condition.safe => Icons.check_rounded,
    Condition.warning => Icons.warning_amber_rounded,
    Condition.danger => Icons.local_fire_department_outlined,
    Condition.offline => Icons.wifi_off_rounded,
  };
}

class NodeSnapshot {
  const NodeSnapshot({required this.condition, required this.smoke, required this.temperature,
    required this.flame, required this.buzzer, required this.relayConnected,
    required this.spray, required this.lastSeen, this.nodeId='NODE-01', this.location='Lab STI 801'});
  final Condition condition;
  final int? smoke;
  final double? temperature;
  final bool? flame;
  final bool? buzzer;
  final bool? relayConnected;
  final bool? spray;
  final String lastSeen;
  final String nodeId;
  final String location;
}

class AlertEvent {
  const AlertEvent({required this.id, required this.condition, required this.title,
    required this.summary, required this.when, required this.longDate,
    required this.message, this.smoke, this.temperature, this.flame});
  final String id;
  final Condition condition;
  final String title, summary, when, longDate, message;
  final int? smoke;
  final double? temperature;
  final bool? flame;
}

class ManagedUser {
  const ManagedUser({required this.id,required this.name,required this.email,required this.role,required this.active});
  final String id, name, email;
  final UserRole role;
  final bool active;
  ManagedUser copyWith({String? name, String? email, UserRole? role, bool? active}) => ManagedUser(id:id,name:name??this.name,email:email??this.email,role:role??this.role,active:active??this.active);
}

class HistoryStats {
  const HistoryStats({required this.count, this.min, this.max, this.avg});
  final int count;
  final double? min, max, avg;

  factory HistoryStats.fromJson(Map<String,dynamic> json)=>HistoryStats(
    count:(json['count'] as num?)?.toInt()??0,
    min:(json['min'] as num?)?.toDouble(),
    max:(json['max'] as num?)?.toDouble(),
    avg:(json['avg'] as num?)?.toDouble(),
  );
}

class HistoryBucket {
  const HistoryBucket({required this.label,required this.interval,required this.records,
    required this.smoke,required this.temperature,required this.flameCount,required this.flameDetected});
  final String label,interval;
  final int records,flameCount,flameDetected;
  final HistoryStats smoke,temperature;

  factory HistoryBucket.fromJson(Map<String,dynamic> json)=>HistoryBucket(
    label:(json['label']??'').toString(),interval:(json['interval']??'').toString(),
    records:(json['records'] as num?)?.toInt()??0,
    smoke:HistoryStats.fromJson(json['smoke'] as Map<String,dynamic>),
    temperature:HistoryStats.fromJson(json['temperature'] as Map<String,dynamic>),
    flameCount:(json['flameCount'] as num?)?.toInt()??0,
    flameDetected:(json['flameDetected'] as num?)?.toInt()??0,
  );
}

class HistoryData {
  const HistoryData({required this.labels,required this.values,required this.unit,required this.stats});
  final List<String> labels;
  final List<double?> values;
  final String unit;
  final HistoryStats stats;
  double? get min=>stats.min;
  double? get max=>stats.max;
  double? get avg=>stats.avg;
}
