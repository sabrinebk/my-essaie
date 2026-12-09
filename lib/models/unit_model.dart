class UnitModel {
  final String id;
  final String title;
  final String description;
  final int order;
  final bool isLocked;
  final bool isCompleted;

  UnitModel({
    required this.id,
    required this.title,
    required this.description,
    required this.order,
    required this.isLocked,
    this.isCompleted = false,
  });

  factory UnitModel.fromFirestore(Map<String, dynamic> data, String id) {
    return UnitModel(
      id: id,
      title: data['title'] ?? 'Titre inconnu',
      description: data['description'] ?? 'Pas de description',
      order: (data['order'] is num) ? (data['order'] as num).toInt() : 0,
      isLocked: data['isLocked'] == true,
      isCompleted: data['isCompleted'] == true,
    );
  }
}