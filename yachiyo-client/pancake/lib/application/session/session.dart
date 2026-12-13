import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:logger/logger.dart';
import 'package:pancake/core/identity/identity.dart';
import 'package:pancake/core/model/client_notice.dart';
import 'package:pancake/core/model/message.dart';
import 'package:pancake/core/model/state.dart';
import 'package:pancake/core/network/connection.dart';
import 'package:pancake/core/protocol/connection.dart';
import 'package:pancake/core/protocol/envelope.dart';
import 'package:pancake/core/protocol/interaction.dart';
import 'package:pancake/core/protocol/state.dart';
import 'package:pancake/core/protocol/tool.dart';
import 'package:uuid/uuid.dart';

sealed class SessionEvent {}

class SessionDisconnected extends SessionEvent {
  final bool willReconnect;
  SessionDisconnected({required this.willReconnect});
}

class SessionConnecting extends SessionEvent {}

class SessionConnected extends SessionEvent {}

class SessionRegistered extends SessionEvent {
  final String runtimeName;
  final String runtimeVersion;
  SessionRegistered(this.runtimeName, this.runtimeVersion);
}

class SessionStateReceived extends SessionEvent {
  final RuntimeState state;
  SessionStateReceived(this.state);
}

class SessionMessageAppend extends SessionEvent {
  final Message message;
  SessionMessageAppend(this.message);
}

class SessionMessageReload extends SessionEvent {
  final List<Message> messages;
  SessionMessageReload(this.messages);
}

class SessionErrorMessage extends SessionEvent {
  final ClientNotice notice;
  final String detail;
  SessionErrorMessage(this.notice, [this.detail = '']);
}

class PancakeSession {
  static const _initialRetrySeconds = 1;
  static const _maxRetrySeconds = 30;

  final PancakeConnection _connection = PancakeConnection();
  final Identity identity;

  final _eventController = StreamController<SessionEvent>.broadcast();
  Stream<SessionEvent> get events => _eventController.stream;

  Timer? _heartbeatTimer;
  Timer? _stateTimer;
  Timer? _registrationTimeout;
  Timer? _retryTimer;
  Uri? _reconnectAddress;
  int _nextRetryDelaySeconds = _initialRetrySeconds;
  int _connectionGeneration = 0;
  Future<void>? _clientIdRecovery;

  PancakeSession({required this.identity}) {
    _connection.rawMessages.listen(_handleMessage);

    _connection.status.listen((status) {
      switch (status) {
        case ConnectionStatus.connected:
          _pushSessionEvent(SessionConnected());
          _registrationTimeout = Timer(const Duration(seconds: 10), () {
            _reportConnectionError(
              ClientNotice.registrationFailed,
              'Registration timed out.',
            );
            unawaited(_connection.disconnect());
          });
          unawaited(_register());
        case ConnectionStatus.connecting:
          _pushSessionEvent(SessionConnecting());
        case ConnectionStatus.disconnected:
          _sessionDisconnected();
      }
    });

    _connection.errors.listen((error) {
      _reportConnectionError(error.notice, error.detail);
    });
  }

  void _reportConnectionError(ClientNotice notice, String detail) {
    // Automatic retries stay silent until registration succeeds.
    if (_nextRetryDelaySeconds == _initialRetrySeconds) {
      _pushSessionEvent(SessionErrorMessage(notice, detail));
    }
  }

  static Future<PancakeSession> create() async {
    final Identity identity = await Identity.create();

    return PancakeSession(identity: identity);
  }

  Future<void> disconnect() {
    _reconnectAddress = null;
    _nextRetryDelaySeconds = _initialRetrySeconds;
    if (_retryTimer != null) {
      _retryTimer?.cancel();
      _retryTimer = null;
      _pushSessionEvent(SessionDisconnected(willReconnect: false));
    }
    return _connection.disconnect();
  }

  Future<void> changeClientID(String id) async {
    bool isUUID(String value) {
      return RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
      ).hasMatch(value);
    }

    if (!isUUID(id)) {
      _pushSessionEvent(SessionErrorMessage(ClientNotice.invalidClientId));
      return;
    }

    await identity.changeID(id);
  }

  Future<void> changeClientName(String name) async {
    await identity.changeName(name);
  }

  Future<void> randomClientID() async {
    await changeClientID(Uuid().v4());
  }

  void _sessionDisconnected() {
    // Gateway normally closes a registered socket when the same ID takes over.
    if (_connection.closedNormally && _registrationTimeout == null) {
      _reconnectAddress = null;
    }
    _registrationTimeout?.cancel();
    _registrationTimeout = null;
    _connectionGeneration++;
    _stopHeartbeat();
    _stopChangeState();

    final address = _reconnectAddress;
    _pushSessionEvent(SessionDisconnected(willReconnect: address != null));
    if (address == null) return;

    _retryTimer = Timer(Duration(seconds: _nextRetryDelaySeconds), () {
      _retryTimer = null;
      unawaited(_connection.connect(address));
    });
    _nextRetryDelaySeconds = min(_nextRetryDelaySeconds * 2, _maxRetrySeconds);
  }

  Future<void> start(String address, {bool autoReconnect = false}) async {
    unawaited(disconnect());
    final uri = Uri.tryParse(address);
    if (uri == null ||
        !(uri.isScheme('ws') || uri.isScheme('wss')) ||
        uri.host.isEmpty ||
        uri.hasFragment ||
        uri.port > 65535) {
      _pushSessionEvent(
        SessionErrorMessage(
          ClientNotice.connectionFailed,
          'Invalid WebSocket address.',
        ),
      );
      return;
    }
    _reconnectAddress = autoReconnect ? uri : null;
    await _connection.connect(uri);
  }

  Future<void> _register() async {
    // The socket may reopen while the replacement client ID is being saved.
    final clientIdRecovery = _clientIdRecovery;
    if (clientIdRecovery != null) {
      final connectionGeneration = _connectionGeneration;
      await clientIdRecovery;
      if (connectionGeneration != _connectionGeneration) return;
    }
    _sendEnvelope(
      Envelope(
        category: "connection",
        type: "register",
        data: Register(
          clientType: identity.clientType,
          clientName: identity.clientName,
          clientID: identity.clientID,
        ),
      ),
    );
  }

  Future<void> _recoverFromClientIdConflict() async {
    final connectionGeneration = _connectionGeneration;
    Object? saveError;
    try {
      await randomClientID();
    } catch (error) {
      saveError = error;
    } finally {
      _clientIdRecovery = null;
    }

    if (connectionGeneration != _connectionGeneration) return;
    if (saveError == null) {
      unawaited(_connection.disconnect());
    } else {
      _pushSessionEvent(
        SessionErrorMessage(ClientNotice.saveFailed, '$saveError'),
      );
      unawaited(disconnect());
    }
  }

  void _pushSessionEvent(SessionEvent event) {
    _eventController.add(event);
  }

  // Message Handler
  void _handleMessage(String rawMessage) {
    final logger = Logger();
    logger.d("Processing json: $rawMessage");

    final Map<String, dynamic> parsedJson = jsonDecode(rawMessage);
    final envelope = Envelope.fromJson(parsedJson);
    _handleEnvelope(envelope);
  }

  void _handleEnvelope(Envelope envelope) {
    switch (envelope.category) {
      case "connection":
        _processConnection(envelope.data);
      case "interaction":
        _processInteraction(envelope.data);
      case "state":
        _processState(envelope.data);
    }
  }

  void _processConnection(DataPack data) {
    switch (data) {
      case RegisterSuccess():
        _registrationTimeout?.cancel();
        _registrationTimeout = null;
        _nextRetryDelaySeconds = _initialRetrySeconds;
        _pushSessionEvent(
          SessionRegistered(data.runtimeName, data.runtimeVersion),
        );
        _startHeartbeat();
        _startChangeState();
        _sendEnvelope(
          Envelope(
            category: "tool",
            type: "update_tools",
            data: UpdateTools(capability: <String>["message.text"], tools: []),
          ),
        );
      case RegisterError(errorType: 'client_conflict'):
        _clientIdRecovery ??= _recoverFromClientIdConflict();
      case RegisterError(:final errorType):
        _pushSessionEvent(
          SessionErrorMessage(ClientNotice.registrationFailed, errorType),
        );
        unawaited(disconnect());
    }
  }

  void _processInteraction(DataPack data) async {
    int clamp(int min, max, n) {
      if (n < min) return min;
      if (n > max) return max;
      return n;
    }

    switch (data) {
      case RuntimeMessage():
        final connectionGeneration = _connectionGeneration;
        for (var i = 0; i < data.message.length; i++) {
          final msg = data.message[i];

          if (i != 0) {
            await Future.delayed(
              Duration(milliseconds: clamp(300, 5000, 200 + 100 * msg.length)),
            );
            if (connectionGeneration != _connectionGeneration) return;
          }
          _pushSessionEvent(
            SessionMessageAppend(
              AssistantMessage(
                content: msg,
                time: DateTime.fromMillisecondsSinceEpoch(data.time * 1000),
                initiative: data.isInitiative,
              ),
            ),
          );
        }
      case RelativeMessageHistory():
        List<Message> history = [];
        for (final messageDataPack in data.messages) {
          switch (messageDataPack) {
            case RuntimeMessage():
              for (final datapack in messageDataPack.message) {
                history.add(
                  AssistantMessage(
                    content: datapack,
                    time: DateTime.fromMillisecondsSinceEpoch(
                      messageDataPack.time * 1000,
                    ),
                    initiative: messageDataPack.isInitiative,
                  ),
                );
              }
            case ClientMessage():
              history.add(
                UserMessage(
                  content: messageDataPack.message,
                  time: DateTime.fromMillisecondsSinceEpoch(
                    messageDataPack.time * 1000,
                  ),
                ),
              );
            default:
              throw FormatException(
                "Unknown message type: ${messageDataPack.type}",
              );
          }
        }
        _pushSessionEvent(SessionMessageReload(history));
      case ErrorMessage():
        _pushSessionEvent(
          SessionErrorMessage(
            ClientNotice.runtimeError,
            "${data.message} (${data.code})",
          ),
        );
    }
  }

  void _processState(DataPack data) {
    switch (data) {
      case final RuntimeStateData state:
        final RuntimeAffectData affect = state.affect;
        _pushSessionEvent(
          SessionStateReceived(
            RuntimeState(
              timetick: DateTime.fromMillisecondsSinceEpoch(
                state.timetick * 1000,
              ),
              energy: state.energy,
              affect: RuntimeAffect(
                octants: affect.octants,
                pleasure: affect.pleasure,
                arousal: affect.arousal,
                dominance: affect.dominance,
                actives: affect.actives
                    .map(
                      (item) => OCCEmotion(
                        type: item.type,
                        intensity: item.intensity,
                      ),
                    )
                    .toList(),
              ),
              concerns: state.concerns
                  .map(
                    (item) => Concern(
                      createAt: DateTime.fromMillisecondsSinceEpoch(
                        item.createAt * 1000,
                      ),
                      intensity: item.intensity,
                      memory: item.memory,
                      content: item.content,
                    ),
                  )
                  .toList(),
            ),
          ),
        );
    }
  }

  // Sending Handler
  void _sendEnvelope(Envelope envelope) {
    final data = envelope.toJson();
    _connection.sendRaw(jsonEncode(data));
  }

  void sendMessage(String message) {
    _sendEnvelope(
      Envelope(
        category: "interaction",
        type: "client_message",
        data: ClientMessage(
          message: message,
          time: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        ),
      ),
    );
    _pushSessionEvent(
      SessionMessageAppend(UserMessage(content: message, time: DateTime.now())),
    );
  }

  void reloadMessagesFromRuntime() {
    _sendEnvelope(
      Envelope(
        category: "interaction",
        type: "get_relative_message_history",
        data: GetRelativeMessageHistory(),
      ),
    );
  }

  // Timer
  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _sendEnvelope(
        Envelope(category: "connection", type: "heartbeat", data: Heartbeat()),
      ),
    );
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
  }

  void _startChangeState() {
    _stateTimer?.cancel();
    _stateTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _sendEnvelope(
        Envelope(
          category: "state",
          type: "runtime_state_request",
          data: RuntimeStateRequest(),
        ),
      ),
    );
  }

  void _stopChangeState() {
    _stateTimer?.cancel();
  }
}
