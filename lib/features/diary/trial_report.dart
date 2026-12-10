import 'dart:convert';
import '../../data/local/app_database.dart';

String encodeTrialReport(List<DataRowMap> trials) =>
    const JsonEncoder.withIndent('  ').convert({
      'format': 'nutrilens.weighed-trials/1',
      'trials': [
        for (final trial in trials)
          {
            'id': trial['id'],
            'dish': trial['title'],
            'date': (trial['measured_at'] as String).split('T').first,
            'foods': [
              for (final item in AppDatabase.trialItems(trial))
                {
                  'name': item.name,
                  'status': item.missed
                      ? 'missed'
                      : item.absent
                          ? 'extra'
                          : 'matched',
                  'measured_g': item.measured,
                  'ai_low_g': item.low,
                  'ai_high_g': item.high,
                  'ai_midpoint_g': item.midpoint,
                  'ai_minus_measured_g': item.difference,
                  'within_range':
                      item.missed || item.absent ? null : item.covered,
                }
            ]
          }
      ]
    });
