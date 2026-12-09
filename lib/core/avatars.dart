/// Avatars proposés à la création du profil.
/// Pour utiliser vos propres images : remplacez assets/avatars/avatar_1.png … avatar_6.png (mêmes noms).
const List<String> kAvatarIds = [
  'avatar_1', 'avatar_2', 'avatar_3', 'avatar_4', 'avatar_5', 'avatar_6',
];

String avatarAsset(String? id) => 'assets/avatars/${id ?? kAvatarIds.first}.png';
