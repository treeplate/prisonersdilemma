import 'dart:math' as math;

import 'interfaces.dart';
import 'player1.dart';
import 'player2.dart';

const int maxAgentsPerPlayer = 15;
const int roundsPerTournament = maxAgentsPerPlayer * maxAgentsPerPlayer * 1000;

final Random random = Random(0);

abstract class Entry extends Comparable<Entry> {
  int roundsPlayed = 0;
  double score = 0.0;
  double get normalizedScore => score / roundsPlayed;

  String get name;

  @override
  int compareTo(Entry other) {
    int result = other.normalizedScore.compareTo(normalizedScore);
    if (result != 0.0)
      return result;
    result = name.compareTo(other.name);
    if (result != 0.0)
      return result;
    return other.roundsPlayed.compareTo(roundsPlayed);
  }
}

class PlayerEntry extends Entry {
  PlayerEntry(this.player);
  final Player player;

  @override
  String get name => player.name;
}

class AgentEntry extends Entry {
  AgentEntry(this.player, this.agent);
  final PlayerEntry player;
  final Agent agent;

  @override
  String get name => '${agent.name} (${player.name})';
}

class Game extends Comparable<Game> {
  Game(this.a, this.b, this.configuration, this.random);

  AgentEntry a;
  AgentEntry b;
  final GameConfiguration configuration;
  final Random random;

  List<Round> history = <Round>[];
  History historyA = History();
  History historyB = History();

  double scoreA = 0.0;
  double scoreB = 0.0;

  int get roundsPlayed => history.length;

  AgentEntry get winner {
    if (scoreA > scoreB) {
      return a;
    }
    if (scoreB > scoreA) {
      return b;
    }
    return null;
  }

  void putWinnerFirst() {
    if (scoreB > scoreA) {
      AgentEntry c = a;
      a = b;
      b = c;
      history = history.map<Round>((Round round) => round.flip()).toList();
      History historyC = historyA;
      historyA = historyB;
      historyB = historyC;
      double scoreC = scoreA;
      scoreA = scoreB;
      scoreB = scoreC;
    }
  }

  String fingerprint(int max) {
    final StringBuffer buffer = StringBuffer();
    buffer.write('\x1B[40m');
    int length = math.min(history.length, max);
    if (length % 2 == 1)
      length -= 1;
    for (int index = 0; index < length; index += 2) {
      bool a1 = history[index].self == Decision.cooperate;
      bool a2 = history[index + 1].self == Decision.cooperate;
      bool b1 = history[index].partner == Decision.cooperate;
      bool b2 = history[index + 1].partner == Decision.cooperate;
      int combined = 0x00;
      if (a1) {
        combined += 0x01;
      }
      if (a2) {
        combined += 0x02;
      }
      if (b1) {
        combined += 0x04;
      }
      if (b2) {
        combined += 0x08;
      }
      switch (combined) {
        case 0x00: buffer.write(' '); break;
        case 0x01: buffer.write('▘'); break;
        case 0x02: buffer.write('▝'); break;
        case 0x03: buffer.write('▀'); break;
        case 0x04: buffer.write('▖'); break;
        case 0x05: buffer.write('▌'); break;
        case 0x06: buffer.write('▞'); break;
        case 0x07: buffer.write('▛'); break;
        case 0x08: buffer.write('▗'); break;
        case 0x09: buffer.write('▚'); break;
        case 0x0A: buffer.write('▐'); break;
        case 0x0B: buffer.write('▜'); break;
        case 0x0C: buffer.write('▄'); break;
        case 0x0D: buffer.write('▙'); break;
        case 0x0E: buffer.write('▟'); break;
        case 0x0F: buffer.write('█'); break;
      }
    }
    buffer.write('\x1B[0m');
    return buffer.toString();
  }

  void playRound() {
    final Round result = Round(
      a.agent.decide(historyA, configuration),
      b.agent.decide(historyB, configuration),
    );
    history.add(result);
    scoreA += _score(a, result, historyA);
    scoreB += _score(b, result.flip(), historyB);
  }

  double _score(AgentEntry entry, Round result, History history) {
    final double score = result.score(configuration);
    history.add(result.muddle(configuration, random));
    entry.score += score;
    entry.roundsPlayed += 1;
    entry.player.score += score;
    entry.player.roundsPlayed += 1;
    return score;
  }

  @override
  int compareTo(Game other) {
    int result = (other.scoreA / other.roundsPlayed).compareTo(scoreA / roundsPlayed);
    if (result != 0.0)
      return result;
    result = (other.scoreB / other.roundsPlayed).compareTo(scoreB / roundsPlayed);
    if (result != 0.0)
      return result;
    result = (other.scoreA / other.scoreB).compareTo(scoreA / scoreB);
    if (result != 0.0)
      return result;
    result = (other.roundsPlayed).compareTo(roundsPlayed);
    if (result != 0.0)
      return result;
    return 0;
  }
}

void main() {
  // Game
  final GameConfiguration configuration = GameConfiguration.lossyPeaceWarGame;

  print('');
  print('Playing ${configuration.name}...');

  // Players
	final List<PlayerEntry> players = <PlayerEntry>[
    PlayerEntry(Player1(Random(random.nextInt(4294967296)))),
    PlayerEntry(Player2(Random(random.nextInt(4294967296)))),
  ];

  // Agents
  final List<AgentEntry> agents = <AgentEntry>[];
  for (PlayerEntry entry in players) {
    int count = 0;
    for (Agent agent in entry.player.createAgents()) {
      agents.add(AgentEntry(entry, agent));
      count += 1;
      if (count >= maxAgentsPerPlayer) {
        break;
      }
    }
  }

  // Pairings
  final List<Game> games = <Game>[];
  int count = 0;
  for (AgentEntry entry1 in agents) {
    for (AgentEntry entry2 in agents.skip(count)) {
      games.add(Game(entry1, entry2, configuration, random));
    }
    count += 1;
  }

  // Tournament
  for (int roundIndex = 0; roundIndex < roundsPerTournament; roundIndex += 1) {
    games[random.nextInt(games.length)].playRound();
  }

  // Clean scores
  agents.removeWhere((AgentEntry entry) => entry.roundsPlayed == 0);
  players.removeWhere((PlayerEntry entry) => entry.roundsPlayed == 0);
  agents.sort();
  players.sort();
  for (Game game in games)
    game.putWinnerFirst();
  games.sort();

  // Print scores
  const int scoreWidth = 12;
  final int nameWidth = agents.map<String>((AgentEntry entry) => entry.name)
    .followedBy(players.map<String>((PlayerEntry entry) => entry.name))
    .map<int>((String name) => name.length)
    .reduce(math.max);
  final int gameWidth = 50;
  print('');
  print(
    '${"Ratio".padLeft(scoreWidth, " ")} │ '
    '${"Winner".padRight(nameWidth, " ")} │ '
    '${"Score".padLeft(scoreWidth, " ")} │ '
    '${"Loser".padRight(nameWidth, " ")} │ '
    '${"Score".padLeft(scoreWidth, " ")} │ '
    '${"Rounds".padLeft(scoreWidth, " ")} │ '
    'Game'
  );
  print(
    '${"─" * scoreWidth}─┼─'
    '${"─" * nameWidth}─┼─'
    '${"─" * scoreWidth}─┼─'
    '${"─" * nameWidth}─┼─'
    '${"─" * scoreWidth}─┼─'
    '${"─" * scoreWidth}─┼─'
    '${"─" * gameWidth}─',
  );
  for (Game game in games) {
    print(
      '${(game.scoreA/game.scoreB).toStringAsPrecision(6).padLeft(scoreWidth, " ")} │ '
      '${game.a.name.padRight(nameWidth, " ")} │ '
      '${(game.scoreA/game.roundsPlayed).toStringAsFixed(2).padLeft(scoreWidth, " ")} │ '
      '${game.b.name.padRight(nameWidth, " ")} │ '
      '${(game.scoreA == game.scoreB ? "TIE" : (game.scoreB/game.roundsPlayed).toStringAsFixed(2)).padLeft(scoreWidth, " ")} │ '
      '${game.roundsPlayed.toString().padLeft(scoreWidth, " ")} │ '
      '${game.fingerprint(gameWidth * 2)}',
    );
  }
  print('');
  print(
    '${"Normalized".padLeft(scoreWidth, " ")} │ '
    '${"Score".padLeft(scoreWidth, " ")} │ '
    '${"Rounds".padLeft(scoreWidth, " ")} │ '
    'Agent',
  );
  print(
    '${"─" * scoreWidth}─┼─'
    '${"─" * scoreWidth}─┼─'
    '${"─" * scoreWidth}─┼─'
    '${"─" * nameWidth}─',
  );
  for (AgentEntry entry in agents.take(20)) {
    print(
      '${entry.normalizedScore.toStringAsFixed(4).padLeft(scoreWidth, " ")} │ '
      '${entry.score.toStringAsFixed(2).padLeft(scoreWidth, " ")} │ '
      '${entry.roundsPlayed.toString().padLeft(scoreWidth, " ")} │ '
      '${entry.name}',
    );
  }
  print('');
  print(
    '${"Normalized".padLeft(scoreWidth, " ")} │ '
    '${"Score".padLeft(scoreWidth, " ")} │ '
    '${"Rounds".padLeft(scoreWidth, " ")} │ '
    'Player',
  );
  print(
    '${"─" * scoreWidth}─┼─'
    '${"─" * scoreWidth}─┼─'
    '${"─" * scoreWidth}─┼─'
    '${"─" * nameWidth}─',
  );
  for (PlayerEntry entry in players) {
    print(
      '${entry.normalizedScore.toStringAsFixed(4).padLeft(scoreWidth, " ")} │ '
      '${entry.score.toStringAsFixed(2).padLeft(scoreWidth, " ")} │ '
      '${entry.roundsPlayed.toString().padLeft(scoreWidth, " ")} │ '
      '${entry.name}',
    );
  }
  //print('Winning player: ${players.first.name}');
  print('');
  print('Winning agent: ${agents.first.name}');
  print('Player of winning agent: ${agents.first.player.name}');
  print('');
}