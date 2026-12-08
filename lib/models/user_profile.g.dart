// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_profile.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

UserProfile _$UserProfileFromJson(Map<String, dynamic> json) => UserProfile(
  username: json['username'] as String,
  nama: json['nama'] as String,
  peran: json['peran'] as String?,
  faculty: json['faculty'] as String,
  noHp: json['no_hp'] as String,
  angkatan: json['angkatan'] as String,
  namaPanggilan: json['nama_panggilan'] as String,
  bio: json['bio'] as String,
  titikFavorit: json['titik_favorit'] as String,
  isComplete: json['is_complete'] as bool?,
);

Map<String, dynamic> _$UserProfileToJson(UserProfile instance) =>
    <String, dynamic>{
      'nama': instance.nama,
      'no_hp': instance.noHp,
      'nama_panggilan': instance.namaPanggilan,
      'bio': instance.bio,
      'titik_favorit': instance.titikFavorit,
    };
