import 'package:json_annotation/json_annotation.dart';

part 'user_profile.g.dart';

@JsonSerializable(fieldRename: FieldRename.snake)
class UserProfile {
  const UserProfile({
    this.userId,
    required this.username,
    
    required this.nama,
    this.peran,
    required this.faculty,

    this.pfpUrl,
    required this.noHp,
    required this.angkatan,
    required this.namaPanggilan,
    required this.bio,
    required this.titikFavorit,
    this.isComplete,
  });

  @JsonKey(name: 'user_id', includeToJson: false)
  final int? userId;

  @JsonKey(includeToJson: false)
  final String username;
  final String nama;
  @JsonKey(includeToJson: false)
  final String? peran;
  @JsonKey(includeToJson: false)
  final String faculty;
  
  @JsonKey(includeToJson: false)
  final String? pfpUrl;
  final String noHp;
  
  @JsonKey(includeToJson: false)
  final String angkatan;

  final String namaPanggilan;
  final String bio;
  final String titikFavorit;
  
  @JsonKey(includeToJson: false)
  final bool? isComplete;

  factory UserProfile.fromJson(Map<String, dynamic> json) => _$UserProfileFromJson(json);

  Map<String, dynamic> toJson() => _$UserProfileToJson(this);
}
