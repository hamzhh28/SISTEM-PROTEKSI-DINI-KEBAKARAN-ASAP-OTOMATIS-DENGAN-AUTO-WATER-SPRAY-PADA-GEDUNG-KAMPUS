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

class HistoryData {
  const HistoryData({required this.labels, required this.values, required this.unit});
  final List<String> labels;
  final List<double> values;
  final String unit;
  double get min => values.reduce((a,b)=>a<b?a:b);
  double get max => values.reduce((a,b)=>a>b?a:b);
  double get avg => values.reduce((a,b)=>a+b)/values.length;
}
