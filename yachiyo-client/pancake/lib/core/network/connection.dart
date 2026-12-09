import 'dart:async';
import 'package:logger/logger.dart';
import 'package:pancake/core/model/client_notice.dart';
import 'package:web_socket_channel/status.dart' as ws_status;
import 'package:web_socket_channel/web_socket_channel.dart';

enum ConnectionStatus { disconnected, connecting, connected }

class ConnectionError {
  final ClientNotice notice;
  final String detail;

  const ConnectionError(this.notice, this.detail);
}

class PancakeConnection {
  final logger = Logger();

  WebSocketChannel? _channel;
  bool _closedNormally = false;
  bool get closedNormally => _closedNormally;

  // Deliver events while they still refer to the current channel.
  final StreamController<String> _messageController =
      StreamController<String>.broadcast(sync: true);
  Stream<String> get rawMessages => _messageController.stream;

  final StreamController<ConnectionStatus> _statusController =
      StreamController<ConnectionStatus>.broadcast(sync: true);
  Stream<ConnectionStatus> get status => _statusController.stream;

  ConnectionStatus _status = ConnectionStatus.disconnected;

  final StreamController<ConnectionError> _errorMessage =
      StreamController<ConnectionError>.broadcast(sync: true);
  Stream<ConnectionError> get errors => _errorMessage.stream;

  void _setStatus(ConnectionStatus status) {
    _status = status;
    _statusController.add(status);
  }

  void sendRaw(String data) {
    if (_status == ConnectionStatus.connected) _channel?.sink.add(data);
  }

  void _pushError(ClientNotice notice, String detail) {
    _errorMessage.add(ConnectionError(notice, detail));
  }

  Future<void> disconnect() async {
    final channel = _channel;
    _channel = null;
    if (_status != ConnectionStatus.disconnected) {
      _setStatus(ConnectionStatus.disconnected);
    }
    await channel?.sink.close();
  }

  Future<void> connect(Uri address) async {
    _closedNormally = false;
    _setStatus(ConnectionStatus.connecting);

    WebSocketChannel? channel;
    try {
      channel = WebSocketChannel.connect(address);
      _channel = channel;
      await channel.ready.timeout(const Duration(seconds: 10));
    } catch (e) {
      if (_channel != channel) return;
      logger.e("Client connection failed: ${e.toString()}");
      _pushError(ClientNotice.connectionFailed, e.toString());
      unawaited(disconnect());
      return;
    }

    // A disconnect or replacement can occur while the handshake is pending.
    final connectedChannel = channel;
    if (_channel != connectedChannel) return;
    _setStatus(ConnectionStatus.connected);
    logger.i("Client Connected.");

    connectedChannel.stream.listen(
      (message) {
        if (_channel != connectedChannel) return;
        _messageController.add(message);
      },
      onDone: () {
        if (_channel != connectedChannel) return;
        _closedNormally = connectedChannel.closeCode == ws_status.normalClosure;
        _channel = null;
        _setStatus(ConnectionStatus.disconnected);
      },
      onError: (err) {
        if (_channel != connectedChannel) return;
        logger.e("Connection error: $err");
        _pushError(ClientNotice.connectionInterrupted, err.toString());
        unawaited(disconnect());
      },
    );
  }

  Future<void> dispose() async {
    await _channel?.sink.close();
    await _messageController.close();
    await _statusController.close();
  }
}
