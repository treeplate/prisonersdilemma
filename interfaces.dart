import 'dart:math' show Random;
export 'dart:math' show Random;

import 'dart:math' as math;

// https://en.wikipedia.org/wiki/Prisoner%27s_dilemma#The_iterated_prisoner's_dilemma

// An agent on a turn can COOPERATE or DEFECT.
// If both COOPERATE, both score configuration.reward.
// If both DEFECT, both score configuration.punishment.
// If one DEFECTs (X) and the other COOPERATEs (Y), X gets 
// configuration.temptationPayoff and Y gets configuration.suckerPayoff.

enum Decision { cooperate, defect }

class GameConfiguration {
  const GameConfiguration({
    this.reward, // R: both cooperated
    this.punishment, // P: both defected
    this.suckerPayoff, // S: self cooperated, partner defected
    this.temptationPayoff, // T: self defected, partner cooperated
    this.miscommunicationProbability = 0.0,
    this.name,
  });

  // T > R > P > S: prisoner's dilemma, 2R>T+S recommended for iterated variant
  // R=T+S, P=0: donation game
  // 2R=T+S, T>S: iterated snowdrift

  static const iteratedPrisonersDilemma = GameConfiguration(
    reward: -1.0,
    punishment: -2.0,
    suckerPayoff: -3.0,
    temptationPayoff: 0.0,
    name: 'Iterated Prisoner\'s Dilemma',
  );

  static const iteratedLossyPrisonersDilemma = GameConfiguration(
    reward: -1.0,
    punishment: -2.0,
    suckerPayoff: -3.0,
    temptationPayoff: 0.0,
    name: 'Iterated Lossy Prisoner\'s Dilemma',
    miscommunicationProbability: 0.05,
  );

  static const peaceWarGame = GameConfiguration(
    // same as iteratedPrisonersDilemma but offset by 3 to be positive
    reward: 2.0,
    punishment: 1.0,
    suckerPayoff: 0.0,
    temptationPayoff: 3.0,
    name: 'Peace/War game',
  );

  static const lossyPeaceWarGame = GameConfiguration(
    // same as iteratedLossyPrisonersDilemma but offset by 3 to be positive
    reward: 2.0,
    punishment: 1.0,
    suckerPayoff: 0.0,
    temptationPayoff: 3.0,
    miscommunicationProbability: 0.05,
    name: 'Lossy Peace/War game',
  );
  const GameConfiguration.donationGame({
    double benefit,
    double cost,
    this.miscommunicationProbability = 0.0,
  }) : reward = benefit - cost,
       punishment = 0.0,
       suckerPayoff = -cost,
       temptationPayoff = benefit,
       name = 'Donation game with b=$benefit and c=$cost';

  const GameConfiguration.iteratedSnowdrift({
    double individualBenefit = 300.0,
    double totalCost = 200.0,
    this.miscommunicationProbability = 0.0,
  }) : reward = individualBenefit - totalCost / 2.0,
       punishment = 0.0,
       suckerPayoff = individualBenefit - totalCost,
       temptationPayoff = individualBenefit,
       name = 'Iterated Snowdrift with benefit=$individualBenefit, cost=${totalCost/2.0}';

  static const friendOrFoe = GameConfiguration(
    reward: 1.0,
    punishment: 0.0,
    suckerPayoff: 0.0,
    temptationPayoff: 2.0,
    name: 'Friend or Foe',
  );

  final double reward;
  final double punishment;
  final double suckerPayoff;
  final double temptationPayoff;
  final String name;

  // If this is 0.0, the game history will be accurate.
  // If this is 0.5, [Round.partner] is random.
  // If this is 1.0, [Round.partner] is always exactly wrong.
  final double miscommunicationProbability;

  @override
  String toString() => '$name (R=$reward T=$temptationPayoff S=$suckerPayoff P=$punishment)';
}

class Round {
  const Round(this.self, this.partner);

  // Self move on this round.
  final Decision self;

  // Partner move on this round.
  //
  // This is affected by [GameConfiguration.miscommunicationProbablity],
  // see [muddle].
  final Decision partner;

  double score(GameConfiguration configuration) {
    if (self == Decision.cooperate && partner == Decision.cooperate) {
      return configuration.reward;
    } else if (self == Decision.cooperate && partner == Decision.defect) {
      return configuration.suckerPayoff;
    } else if (self == Decision.defect && partner == Decision.cooperate) {
      return configuration.temptationPayoff;
    } else if (self == Decision.defect && partner == Decision.defect) {
      return configuration.punishment;
    } else {
      throw StateError('Invalid round: $self vs $partner');
    }
  }

  Round muddle(GameConfiguration configuration, Random random) {
    if (random.nextDouble() >= configuration.miscommunicationProbability) {
      return this;
    }
    switch (partner) {
      case Decision.cooperate: return Round(self, Decision.defect);
      case Decision.defect: return Round(self, Decision.cooperate);
    }
  }

  Round flip() => Round(partner, self);
}

class History {
  History();

  final List<Round> rounds = <Round>[];
  int get length => rounds.length;
  bool get isEmpty => rounds.isEmpty;
  Round get last => rounds.last;

  Iterable<Round> recent(int count, { int first = 0 }) {
    int start = math.max(first, rounds.length - count);
    return rounds.getRange(start, rounds.length);
  }

  int selfCooperated = 0;
  int partnerCooperated = 0;
  int selfDefected = 0;
  int partnerDefected = 0;

  void add(Round round) {
    rounds.add(round);
    switch (round.self) {
      case Decision.cooperate: selfCooperated += 1; break;
      case Decision.defect: selfDefected += 1; break;
    }
    switch (round.partner) {
      case Decision.cooperate: partnerCooperated += 1; break;
      case Decision.defect: partnerDefected += 1; break;
    }
  }
}

abstract class Player {
  const Player();
  String get name;
  // You may yield as many agents as you like from this method.
  // It is called once during startup, and up to maxAgentsPerPlayer
  // agents are collected and added to the arena.
  // Agents play against every other agent a random number of times.
  // The average score of every round played by every agent created
  // by this player is the score of the player.
  Iterable<Agent> createAgents();
}

abstract class Agent {
  const Agent();
  String get name;
  // Called on each round to get the decision from each agent.
  // The `history` argument contains previous moves. Self moves
  // are always accurate; partner moves may be inaccurate if the
  // game configuration miscommunicationProbabily is not 0.0.
  Decision decide(History history, GameConfiguration configuration);
}
