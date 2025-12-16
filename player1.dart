import 'interfaces.dart';

class Player1 extends Player {
  Player1(this.random);

  final Random random;

  int _agentCount = 0;

  @override
  Iterable<Agent> createAgents() sync* {
    yield _RandomAgent('Random', random);
    yield _TitForTatAgent('Pessimistic Tit for Tat', Decision.defect);
    //yield _DumbAgent('Always Defect', Decision.defect);
    yield _GrimTriggerAgent('Grim Trigger');
    yield _TitForTatAgent('Optimistic Tit for Tat', Decision.cooperate);
    //yield _DumbAgent('Always Cooperate', Decision.cooperate);
    final int secret = random.nextInt(4294967296);
    final int bitLength = 3; // random.nextInt(6) + 2;
    const int maxAgents = 10;
    for (int index = 1; index <= maxAgents; index += 1) {
      yield _SecretAgent(index, maxAgents, secret, random.nextInt(4294967296), bitLength, random, greedy: index > maxAgents ~/ 2);
    }
  }

  String get name => 'Player1';
}

class _DumbAgent extends Agent {
  _DumbAgent(this.name, this.decision);

  final String name;
  final Decision decision;

  Decision decide(History history, GameConfiguration configuration) => decision;
}

class _RandomAgent extends Agent {
  _RandomAgent(this.name, this.random);

  final String name;
  final Random random;

  Decision decide(History history, GameConfiguration configuration) {
    return random.nextBool() ? Decision.cooperate : Decision.defect;
  }
}

class _GrimTriggerAgent extends Agent {
  _GrimTriggerAgent(this.name);

  final String name;

  Decision decide(History history, GameConfiguration configuration) {
    if (history.partnerDefected > 0) {
      return Decision.defect;
    }
    return Decision.cooperate;
  }
}

class _TitForTatAgent extends Agent {
  _TitForTatAgent(this.name, this.first);

  final String name;
  final Decision first;

  Decision decide(History history, GameConfiguration configuration) {
    if (history.isEmpty) {
      return first;
    }
    switch (history.last.partner) {
      case Decision.cooperate: return Decision.cooperate;
      case Decision.defect: return Decision.defect;
    }
  }
}

class _SecretAgent extends Agent {
  _SecretAgent(this.number, this.maxAgents, this.secret, this.key, this.bitLength, this.random, { this.greedy = false });

  final int number;
  final int maxAgents;
  final int secret;
  final int key;
  final int bitLength;
  final Random random;
  final bool greedy;

  String get name => '${ greedy ? "Dominant" : "Submissive"} $number';

  int get bitMask => (1 << bitLength) - 1;

  Decision decide(History history, GameConfiguration configuration) {
    return Socket(history).run(() => algorithm(history, configuration, Socket(history)));
  }

  Decision algorithm(History history, GameConfiguration configuration, Socket socket) {
    bool foundPlayer2Handshake = false;
    try {
    /*
      // Fake Player2 handshake
      final Iterator<bool> handshakeBits = const <bool>[
        false, true, true, true, true, true, true, true, // handshake
      ].iterator;
      while (handshakeBits.moveNext()) {
        socket.writeBit(handshakeBits.current);
        if (socket.readBit() != handshakeBits.current) {
          throw HandshakeError();
        }
      }
      foundPlayer2Handshake = true;

      socket.writeInt(0xFF, 8);
      int theirPlayer2Number = socket.readInt(8);
      if (theirPlayer2Number != 0xFF) {
        socket.writeBit(false);
        socket.writeBit(false);
        socket.writeBit(false);
        if (socket.readBit() || socket.readBit() || socket.readBit())
          throw HandshakeError();
        //while (!socket.atEof) {
        //  if (socket.offset.isEven) {
        //    socket.writeBit(false);
        //    if (!socket.readBit()) {
        //      throw HandshakeError();
        //    }
        //  } else {
        //    socket.writeBit(false);
        //    if (socket.readBit()) {
        //      throw HandshakeError();
        //    }
        //  }
        //}
        return Decision.defect;
      }
    */

      // Our real handshake
      final Iterator<bool> ourKeyBits = Socket.intToBits(key, bitLength).iterator;
      final Iterator<bool> secretBits = Socket.intToBits(secret, bitLength).iterator;
      while (ourKeyBits.moveNext() && secretBits.moveNext()) {
        socket.writeBit(ourKeyBits.current);
        bool theirKeyBit = socket.readBit();
        socket.writeBit(secretBits.current ^ ourKeyBits.current);
        bool theirSecretBit = socket.readBit();
        if ((theirSecretBit ^ theirKeyBit) != secretBits.current) {
          throw HandshakeError();
        }
      }
      // If we get here we're confident we have found another one of us.
      //return Decision.cooperate;

      socket.writeInt(number, bitLength);
      int theirNumber = socket.readInt(bitLength);
      socket.writeBit(greedy);
      bool theirGreedy = socket.readBit();
      int index = 0;
      while ((index < bitLength) && socket.skip((index + 2) * (index + 2))) {
        bool bit = (secret >> index) & 0x01 > 0;
        socket.writeBit(bit);
        bool verify = socket.readBit();
        if (verify != bit) {
          throw HandshakeError();
        }
        index += 1;
      }
      if ((!theirGreedy && greedy) || (theirGreedy && greedy && (theirNumber > number))) {
        return Decision.defect;
      }
      return Decision.cooperate;
    } on HandshakeError {
      //return Decision.defect;
      if (isAlwaysCooperate(history)) {
        return Decision.defect;
      }
      if (isCopycat(history)) {
        return Decision.cooperate;
      }
      if ((history.last.partner == Decision.defect) && (random.nextDouble() > 0.99))
        return Decision.cooperate;
      return history.last.partner;
    }
  }

  bool isCopycat(History history, [ int skip = 0 ]) {
    if (history.length < 2)
      return false;
    int horizon = history.length ~/ 2;
    final List<Round> rounds = history.recent(horizon, first: skip).toList();
    Decision last = rounds.removeAt(0).self;
    for (Round round in rounds) {
      if (round.partner != last)
        return false;
      last = round.self;
    }
    return true;
  }

  bool isAlwaysCooperate(History history, [ int skip = 0 ]) {
    int horizon = history.length ~/ 2;
    for (Round round in history.recent(horizon, first: skip)) {
      if (round.partner == Decision.defect)
        return false;
    }
    return true;
  }
}

class HandshakeError implements Exception { }

class Socket {
  Socket(this.history);

  final History history;

  int _readIndex = 0;
  bool readBit() {
    if (_readIndex >= _writeIndex)
      throw StateError('cannot read more than has been written');
    if (_readIndex >= history.length)
      throw StateError('read past end of socket');
    bool result = history.rounds[_readIndex].partner == Decision.cooperate;
    _readIndex += 1;
    return result;
  }

  int _writeIndex = 0;
  void writeBit(bool value) {
    final Decision decision = value ? Decision.cooperate : Decision.defect;
    if (_writeIndex < history.length) {
      if (history.rounds[_writeIndex].self != decision)
        throw StateError('nondeterministic write');
      _writeIndex += 1;
      return;
    }
    throw _WriteAction(decision);
  }

  int readInt(int width) {
    int result = 0;
    for (int index = 0; index < width; index += 1) {
      if (readBit()) {
        result += 1 << index;
      }
    }
    return result;
  }

  void writeInt(int value, int width) {
    for (int index = 0; index < width; index += 1) {
      writeBit(((value >> index) & 0x01) > 0);
    }
  }

  bool get atEof => _readIndex == history.length;
  int get offset => _readIndex;

  bool skip(int rounds) {
    if (_readIndex != _writeIndex) {
      throw StateError('unaligned read and write before skip');
    }
    if (_writeIndex + rounds <= history.length) {
      _writeIndex += rounds;
      _readIndex += rounds;
      return true;
    }
    return false;
  }

  static Iterable<bool> intToBits(int value, int width) sync* {
    for (int index = 0; index < width; index += 1) {
      yield ((value >> index) & 0x01) > 0;
    }
  }

  Decision run(Decision Function() body) {
    try {
      return body();
    } on _WriteAction catch (action) {
      return action.value;
    }
  }
}

class _WriteAction {
  _WriteAction(this.value);
  final Decision value;
}
