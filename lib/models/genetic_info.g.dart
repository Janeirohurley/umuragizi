// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'genetic_info.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class GeneticInfoAdapter extends TypeAdapter<GeneticInfo> {
  @override
  final int typeId = 9;

  @override
  GeneticInfo read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return GeneticInfo(
      animalId: fields[0] as String,
      ebv: fields[1] as double,
      inbreedingCoefficient: fields[2] as double,
      lastCalculatedAt: fields[3] as DateTime,
      version: fields[20] as int,
      lastModified: fields[21] as DateTime,
      deleted: fields[22] as bool,
    );
  }

  @override
  void write(BinaryWriter writer, GeneticInfo obj) {
    writer
      ..writeByte(7)
      ..writeByte(0)
      ..write(obj.animalId)
      ..writeByte(1)
      ..write(obj.ebv)
      ..writeByte(2)
      ..write(obj.inbreedingCoefficient)
      ..writeByte(3)
      ..write(obj.lastCalculatedAt)
      ..writeByte(20)
      ..write(obj.version)
      ..writeByte(21)
      ..write(obj.lastModified)
      ..writeByte(22)
      ..write(obj.deleted);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GeneticInfoAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
