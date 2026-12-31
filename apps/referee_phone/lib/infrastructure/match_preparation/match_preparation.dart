import 'dart:convert';
import 'dart:io';

import 'package:match_core/match_core.dart';
import 'package:referee_phone/match/client_ids.dart';

enum RefereeRole { referee, assistant1, assistant2, fourthOfficial }

final class TeamOfficial {
  const TeamOfficial(this.id, this.name, this.role);

  final String id;
  final String name;
  final String role;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'role': role};

  factory TeamOfficial.fromJson(Map<String, dynamic> json) => TeamOfficial(
        json['id'] as String,
        json['name'] as String,
        json['role'] as String,
      );
}

typedef TeamKit = ({String? abbreviation, String? primary, String? secondary});

const emptyKit = (abbreviation: null, primary: null, secondary: null);

Map<String, Object?> _kitJson(TeamKit kit) => {
      'abbreviation': kit.abbreviation,
      'primary': kit.primary,
      'secondary': kit.secondary,
    };

TeamKit _readKit(Map<String, dynamic> json) => (
      abbreviation: json['abbreviation'] as String?,
      primary: json['primary'] as String?,
      secondary: json['secondary'] as String?,
    );

/// Phone-side fixture snapshot. Fields outside the existing Match Document
/// format are consultation metadata, independent of the sporting records.
final class MatchPreparation {
  const MatchPreparation({
    this.confirmed = false,
    this.kickoffMinutes,
    this.role,
    this.homeKit = emptyKit,
    this.awayKit = emptyKit,
    this.homeOfficials = const [],
    this.awayOfficials = const [],
  });

  final bool confirmed;
  final int? kickoffMinutes;
  final RefereeRole? role;
  final TeamKit homeKit;
  final TeamKit awayKit;
  final List<TeamOfficial> homeOfficials;
  final List<TeamOfficial> awayOfficials;

  bool accepts(Match match) {
    final home = match.teams.home.name?.trim();
    final away = match.teams.away.name?.trim();
    if ((home?.length ?? 0) > 80 ||
        (away?.length ?? 0) > 80 ||
        (confirmed &&
            (home == null || home.isEmpty || away == null || away.isEmpty)) ||
        (home != null &&
            home.isNotEmpty &&
            home.toLowerCase() == away?.toLowerCase())) {
      return false;
    }
    if (DateTime.tryParse(match.date) == null ||
        match.settings.halfDurationSeconds <= 0 ||
        match.settings.extraTimeHalfDurationSeconds <= 0 ||
        (kickoffMinutes != null &&
            (kickoffMinutes! < 0 || kickoffMinutes! >= 1440))) {
      return false;
    }
    final identities = <String>{};
    for (final squad in [match.squads.home, match.squads.away]) {
      final numbers = <int>{};
      for (final player in squad.players) {
        final number = player.shirtNumber;
        final name = player.name?.trim() ?? '';
        if (player.playerId.isEmpty ||
            !identities.add(player.playerId) ||
            name.length > 80 ||
            (number == null && name.isEmpty) ||
            (number != null &&
                (number < 1 || number > 99 || !numbers.add(number)))) {
          return false;
        }
      }
    }
    final hex = RegExp(r'^[0-9A-F]{6}$');
    for (final kit in [homeKit, awayKit]) {
      if ((kit.abbreviation?.length ?? 0) > 12 ||
          [kit.primary, kit.secondary]
              .whereType<String>()
              .any((color) => !hex.hasMatch(color))) {
        return false;
      }
    }
    for (final team in [homeOfficials, awayOfficials]) {
      final entries = <(String, String)>{};
      for (final official in team) {
        if (official.id.isEmpty ||
            !identities.add(official.id) ||
            official.name.trim().isEmpty ||
            official.role.trim().isEmpty ||
            official.name.length > 80 ||
            official.role.length > 80 ||
            !entries.add(
                (official.name.toLowerCase(), official.role.toLowerCase()))) {
          return false;
        }
      }
    }
    return true;
  }

  Map<String, Object?> toJson() => {
        'v': 1,
        'confirmed': confirmed,
        'kickoffMinutes': kickoffMinutes,
        'role': role?.name,
        'homeKit': _kitJson(homeKit),
        'awayKit': _kitJson(awayKit),
        'homeOfficials':
            homeOfficials.map((official) => official.toJson()).toList(),
        'awayOfficials':
            awayOfficials.map((official) => official.toJson()).toList(),
      };

  factory MatchPreparation.fromJson(Map<String, dynamic> json) {
    final minutes = json['kickoffMinutes'] as int?;
    if (json['v'] != 1 ||
        (minutes != null && (minutes < 0 || minutes >= 1440))) {
      throw const FormatException('Invalid match preparation');
    }
    List<TeamOfficial> officials(String key) => (json[key] as List<dynamic>)
        .map((item) => TeamOfficial.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    return MatchPreparation(
      confirmed: json['confirmed'] as bool,
      kickoffMinutes: minutes,
      role: json['role'] == null
          ? null
          : RefereeRole.values.byName(json['role'] as String),
      homeKit: _readKit(json['homeKit'] as Map<String, dynamic>),
      awayKit: _readKit(json['awayKit'] as Map<String, dynamic>),
      homeOfficials: officials('homeOfficials'),
      awayOfficials: officials('awayOfficials'),
    );
  }
}

final class LibraryTeam {
  const LibraryTeam({
    required this.id,
    required this.name,
    required this.kit,
    required this.players,
    required this.officials,
  });

  final String id;
  final String name;
  final TeamKit kit;
  final List<Player> players;
  final List<TeamOfficial> officials;

  Map<String, Object?> toJson() => {
        'name': name,
        'kit': _kitJson(kit),
        'players': [
          for (final player in players)
            {
              'name': player.name,
              'number': player.shirtNumber,
              'role': player.role?.name,
            },
        ],
        'officials': officials.map((official) => official.toJson()).toList(),
      };

  factory LibraryTeam.fromJson(String id, Map<String, dynamic> json) =>
      LibraryTeam(
        id: id,
        name: json['name'] as String,
        kit: _readKit(json['kit'] as Map<String, dynamic>),
        players: [
          for (final raw in json['players'] as List<dynamic>)
            Player(
              playerId: clientId(),
              name: raw['name'] as String?,
              shirtNumber: raw['number'] as int?,
              role: raw['role'] == null
                  ? null
                  : PlayerRole.values.byName(raw['role'] as String),
            ),
        ],
        officials: [
          for (final raw in json['officials'] as List<dynamic>)
            TeamOfficial.fromJson(raw as Map<String, dynamic>),
        ],
      );
}

/// Small local library and profile. Values are copied when selected into a match.
final class PreparationLibrary {
  PreparationLibrary(Directory root)
      : _directory = Directory('${root.path}/match-preparation-v1');

  final Directory _directory;

  List<LibraryTeam> readTeams() {
    if (!_directory.existsSync()) return [];
    return _directory
        .listSync(followLinks: false)
        .whereType<File>()
        .where((file) => file.path.endsWith('.team.json'))
        .map(
          (file) => LibraryTeam.fromJson(
            file.uri.pathSegments.last.split('.').first,
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
          ),
        )
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  void saveTeam(LibraryTeam team) =>
      _write('${team.id}.team.json', jsonEncode(team.toJson()));

  String? readProfile() {
    final file = File('${_directory.path}/profile.txt');
    return file.existsSync() ? file.readAsStringSync() : null;
  }

  void saveProfile(String name) => _write('profile.txt', name.trim());

  void _write(String name, String content) {
    _directory.createSync(recursive: true);
    final target = '${_directory.path}/$name';
    final temp = File('$target.tmp');
    temp.writeAsStringSync(content, flush: true);
    temp.renameSync(target);
  }
}
