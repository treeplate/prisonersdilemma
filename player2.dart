import 'interfaces.dart';
import 'socket.dart';
import 'dart:io';
import 'dart:isolate';
import 'dart:cli';
import 'dart:async';

class Player2 implements Player {
  Player2(this.random, [this.name = "Player2"]);
  final Random random;
  final String name;
  Iterable<Agent> createAgents() sync* {
    yield* List.generate(30, (x) => random.nextBool() ? Simpleton() : GreedyAgent(x, random.nextBool()));
  }
}

// Algorithms correspond to the algorithms in https://ncase.me/trust/ (except for GreedyAgent, which is not from that).

/*import 'dart:io';
void main() { 
  stdin.echoMode = false;
  stdin.lineMode = false;
  while(true) {
  }
}
*/

class Copycat implements Agent {
  final Random random = Random(0);
  Decision decide(History history, GameConfiguration configuration) {
    return history.rounds.isEmpty ? Decision.cooperate : history.rounds.last.partner;
  }
  String get name => "Copycat";
}

class Copykitten implements Agent {
  final Random random = Random(0);
  Decision decide(History history, GameConfiguration configuration) {
    if(history.rounds.length < 2) return Decision.cooperate;
    if(history.rounds.last.partner == Decision.defect && history.rounds[history.length - 2].partner == Decision.defect) return Decision.defect;
    return Decision.cooperate;
  }
  String get name => "Copykitten";
}

class Simpleton implements Agent {
  Decision decide(History history, GameConfiguration configuration) {
    if(history.rounds.length < 1) return Decision.cooperate;
    if(history.last.partner == Decision.cooperate) {
      return history.last.self;
    } else {
      return history.last.self == Decision.cooperate ? Decision.defect : Decision.cooperate;
    }
  }
  String get name => "Simpleton";
}

class AlwaysX implements Agent {
  AlwaysX(this.name, this.decision);
  final Decision decision;
  Decision decide(History history, GameConfiguration configuration) => decision;
  final String name;
}

class Grudger implements Agent {
  Decision decide(History history, GameConfiguration configuration) => history.partnerDefected > 0 ? Decision.defect : Decision.cooperate; // was: history.any((x) => x.partner == Decision.defect)
  String get name => "Grudger";
}

class GreedyAgent implements Agent {
  GreedyAgent(this.value, this.greedy);
  final int value;
  final bool greedy;
  String get name => greedy ? "Greedy Agent #$value" : "Non-Greedy Agent #$value";
  Decision decide(History history, GameConfiguration configuration) {
    try {
      Socket socket = Socket(history, false);
      socket.writeInt(1, 8);
      int theirHandshake = socket.readInt(8);
      if(theirHandshake == 1) { 
        socket.writeInt(value, 8);
        int theirValue = socket.readInt(8);
        socket.writeBit(true);
        if(!socket.readBit()) throw BadHandshake();
        socket.writeBit(greedy);
        socket.writeBit(true);
        if(socket.readBit() != greedy) {
          //
        }
        if(!socket.readBit()) throw BadHandshake();
        if(theirValue > value && greedy) {
          return Decision.defect;
        }
        return Decision.cooperate; 
      }
      else throw BadHandshake();
    } on WriteAction catch(action) {
      return action.value;
    } on BadHandshake {
      return Decision.defect;
    }
  }
}

class IsolatedAgent implements Agent {
  final ReceivePort port = ReceivePort();
  SendPort sendPort;
  Completer<Decision> decision = Completer();
  IsolatedAgent(void Function(SendPort) fun) {
    port.listen((x) {
      if(x is SendPort) sendPort = x;
      decision.complete(x ? Decision.cooperate : Decision.defect); 
      decision = Completer();
    });
    Isolate.spawn(fun, port.sendPort);
  }
  String get name => "Isolate";
  Decision decide(History history, GameConfiguration configuration) { 
    sendPort.send(history.last.partner == Decision.cooperate ? true : false);
    return waitFor(decision.future);
  }
}
