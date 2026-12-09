import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class DatabaseImporter {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> importAllLevels() async {
    final List<String> jsonFiles = [
      'assets/data/a1_content.json',
      'assets/data/a2_content.json',
      'assets/data/b1_content.json',
      'assets/data/b2_content.json',
      'assets/data/c1_content.json',
      'assets/data/c2_content.json',
    ];

    try {
      for (String filePath in jsonFiles) {
        final String response = await rootBundle.loadString(filePath);
        final Map<String, dynamic> data = json.decode(response);
        final level = data['level'];
        String levelId = level['id'];

        await _db.collection('levels').doc(levelId).set({
          'name': level['name'],
          'description': level['description'],
          'order': level['order'],
          'isLocked': level['isLocked'],
        });

        List<dynamic> units = level['units'] ?? [];
        for (var unit in units) {
          String unitId = unit['id'];
          await _db.collection('levels').doc(levelId).collection('units').doc(unitId).set({
            'title': unit['title'],
            'description': unit['description'],
            'order': unit['order'],
            'isLocked': unit['isLocked'],
          });

          List<dynamic> modules = unit['modules'] ?? [];
          for (var module in modules) {
            String moduleId = module['id'];
            // Merge metadata so importing the curriculum never deletes cached lesson content.
            await _db.collection('levels').doc(levelId).collection('units').doc(unitId).collection('modules').doc(moduleId).set({
              'title': module['title'],
              'topic': module['topic'] ?? module['title'],
              'type': module['type'],
              'duration': module['duration'],
              'estimatedDurationMinutes': int.tryParse(
                    (module['duration'] ?? '').toString().replaceAll(RegExp(r'[^0-9]'), ''),
                  ) ?? 5,
              'order': module['order'],
              'isLocked': module['isLocked'],
            }, SetOptions(merge: true));
          }
        }
        debugPrint("✅ Niveau $levelId importé.");
      }
      debugPrint("🎉 IMPORTATION TERMINÉE !");
    } catch (e) {
      debugPrint("❌ Erreur : $e");
    }
  }
}