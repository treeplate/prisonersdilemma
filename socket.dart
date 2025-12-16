import 'interfaces.dart';

class Socket {
  Socket(this.history, [this.zeroIsDefect = true ]);

  final History history;
  final bool zeroIsDefect;

  int _readIndex = 0;
  bool readBit() {
    if (_readIndex >= _writeIndex)
      throw StateError('cannot read more than has been written');
    if (_readIndex >= history.length)
      throw StateError('read past end of socket');
    bool result = history.rounds[_readIndex].partner == (zeroIsDefect ? Decision.cooperate : Decision.defect);
    _readIndex += 1;
    return result;
  }

  int _writeIndex = 0;
  void writeBit(bool value) {
    final Decision decision = (zeroIsDefect ? value : !value) ? Decision.cooperate : Decision.defect;
    if (_writeIndex < history.length) {
      if (history.rounds[_writeIndex].self != decision)
        throw StateError('nondeterministic write');
      _writeIndex += 1;
      return;
    }
    throw WriteAction(decision);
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

  void writeInt(int value, int width, [Continue doesContinue]) {
    for (int index = 0; index < width; index += 1) {
      writeBit(((value >> index) & 0x01) > 0);
      if(doesContinue != null && !doesContinue()) {
        throw BadHandshake();
      }
    }
  }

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
}

class WriteAction {
  WriteAction(this.value);
  final Decision value;
}

class BadHandshake {
  BadHandshake();
}

typedef Continue = bool Function();