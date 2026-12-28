// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'share.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Share _$ShareFromJson(Map<String, dynamic> json) => _Share(
  id: json['id'] as String,
  label: json['label'] as String,
  createdAt: json['createdAt'] as String,
  expiresAt: json['expiresAt'] as String,
  trips:
      (json['trips'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  pins: json['pins'] as bool? ?? false,
  bag: json['bag'] as bool? ?? false,
  notes: json['notes'] as bool? ?? false,
  calls: json['calls'] as bool? ?? false,
  pin: json['pin'] as String? ?? '',
  locked: json['locked'] as bool? ?? false,
);

Map<String, dynamic> _$ShareToJson(_Share instance) => <String, dynamic>{
  'id': instance.id,
  'label': instance.label,
  'createdAt': instance.createdAt,
  'expiresAt': instance.expiresAt,
  'trips': instance.trips,
  'pins': instance.pins,
  'bag': instance.bag,
  'notes': instance.notes,
  'calls': instance.calls,
  'pin': instance.pin,
  'locked': instance.locked,
};
