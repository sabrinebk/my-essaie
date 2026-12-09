import 'package:material_ui/material_ui.dart';

/// Style visuel de chaque « série » (couleurs, icône, mascotte) pour les cartes du Shadowing.
class GenreStyle {
  final String label;
  final IconData icon;
  final Color c1;
  final Color c2;
  final String fox;
  const GenreStyle(this.label, this.icon, this.c1, this.c2, this.fox);
}

const _foxHead = 'assets/images/fox_welcome_loop.webp';
const _foxHeadphones = 'assets/images/welcome_page_2.webp';
const _foxTrophy = 'assets/images/welcome_page_3.webp';

const Map<String, GenreStyle> kGenres = {
  'comedy': GenreStyle('Sitcom', Icons.theater_comedy, Color(0xFFFF9A3C), Color(0xFFFF5A14), _foxHead),
  'detective': GenreStyle('Policier', Icons.search, Color(0xFF3A3F5C), Color(0xFF1E2235), _foxHeadphones),
  'scifi': GenreStyle('Science-fiction', Icons.rocket_launch, Color(0xFF6C4BFF), Color(0xFF2B1B8C), _foxHeadphones),
  'fantasy': GenreStyle('Fantasy', Icons.auto_awesome, Color(0xFFB04BFF), Color(0xFF5B1FA6), _foxTrophy),
  'medical': GenreStyle('Série médicale', Icons.local_hospital, Color(0xFF2BB5A3), Color(0xFF0E7C7B), _foxHeadphones),
  'cooking': GenreStyle('Cuisine', Icons.restaurant, Color(0xFFFF7A59), Color(0xFFD8431F), _foxTrophy),
  'adventure': GenreStyle('Aventure', Icons.explore, Color(0xFF3FAE5A), Color(0xFF17703A), _foxHead),
  'superhero': GenreStyle('Super-héros', Icons.bolt, Color(0xFFFFB400), Color(0xFFFF6A00), _foxTrophy),
  'school': GenreStyle('École', Icons.school, Color(0xFF4A90E2), Color(0xFF2456A8), _foxHead),
  'romance': GenreStyle('Romance', Icons.favorite, Color(0xFFFF6B9D), Color(0xFFD63B76), _foxHead),
  'office': GenreStyle('Bureau', Icons.work_outline, Color(0xFF5C6B7A), Color(0xFF2F3A46), _foxHeadphones),
  'family': GenreStyle('Famille', Icons.home, Color(0xFFF2A65A), Color(0xFFD9772B), _foxHead),
  'sport': GenreStyle('Sport', Icons.sports_soccer, Color(0xFF2ECC71), Color(0xFF0E8F4A), _foxTrophy),
};

GenreStyle genreOf(String key) => kGenres[key] ?? kGenres['comedy']!;
