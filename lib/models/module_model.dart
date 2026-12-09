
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
    this.isLocked = false,
    this.isCompleted = false,
  });

  factory UnitModel.fromFirestore(
    Map<String, dynamic> data,
    String id,
  ) {
    return UnitModel(
      id: id,
      title: data['title'] as String? ?? 'Titre inconnu',
      description: data['description'] as String? ?? 'Pas de description',
      order: (data['order'] as num?)?.toInt() ?? 0,
      isLocked: data['isLocked'] == true,
      isCompleted: data['isCompleted'] == true,
    );
  }
}

class ModuleModel {
  final String id;
  final String title;
  final String type;
  final String duration;
  final int order;
  final bool isLocked;
  final bool isCompleted;

  ModuleModel({
    required this.id,
    required this.title,
    required this.type,
    required this.duration,
    required this.order,
    this.isLocked = false,
    this.isCompleted = false,
  });

  factory ModuleModel.fromFirestore(
    Map<String, dynamic> data,
    String id,
  ) {
    return ModuleModel(
      id: id,
      title: data['title'] as String? ?? 'Module sans titre',
      type: (data['type'] as String? ?? '').trim().toLowerCase(),
      duration: data['duration'] as String? ?? '',
      order: (data['order'] as num?)?.toInt() ?? 0,
      isLocked: data['isLocked'] == true,
      isCompleted: data['isCompleted'] == true,
    );
  }
}
