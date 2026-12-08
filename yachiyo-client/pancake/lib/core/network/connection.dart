import 'dart:async';
import 'package:logger/logger.dart';
import 'package:pancake/core/model/client_notice.dart';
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

  final StreamController<String> _messageController =
      StreamController<String>.broadcast();
  Stream<String> get rawMessages => _messageController.stream;

  final StreamController<ConnectionStatus> _statusController =
      StreamController<ConnectionStatus>.broadcast();
  Stream<ConnectionStatus> get status => _statusController.stream;

  ConnectionStatus _status = ConnectionStatus.disconnected;
  ConnectionStatus get currentStatus => _status;

  final StreamController<ConnectionError> _errorMessage =
      StreamController<ConnectionError>.broadcast();
  Stream<ConnectionError> get errors => _errorMessage.stream;

  void _setStatus(ConnectionStatus status) {
    _status = status;
    _statusController.add(status);
  }

  void sendRaw(String data) {
    _channel?.sink.add(data);
  }

  void _pushError(ClientNotice notice, String detail) {
    _errorMessage.add(ConnectionError(notice, detail));
  }

  Future<void> disconnect() async {
    await _channel?.sink.close();
    if (_channel != null) _setStatus(ConnectionStatus.disconnected);
    _channel = null;
  }

  Future<void> connect(String address) async {
    await disconnect();
    _setStatus(ConnectionStatus.connecting);

    try {
      final channel = WebSocketChannel.connect(Uri.parse(address));

      try {
        await channel.ready;
        _channel = channel;
        _setStatus(ConnectionStatus.connected);

        logger.i("Client Connected.");

        channel.stream.listen(
          (message) {
            if (_channel != channel) return;
            _messageController.add(message);
          },

          onDone: () {
            if (_channel != channel) return;
            _channel = null;
            _setStatus(ConnectionStatus.disconnected);
          },

          onError: (err) {
            if (_channel != channel) return;
            logger.e("Connection error: ${err.toString()}");
            _pushError(ClientNotice.connectionInterrupted, err.toString());
            _channel = null;
            _setStatus(ConnectionStatus.disconnected);
          },
        );
      } catch (e) {
        logger.e("Client connection failed: ${e.toString()}");
        _pushError(ClientNotice.connectionFailed, e.toString());
        _setStatus(ConnectionStatus.disconnected);
      }
    } catch (e) {
      logger.e("Client connection failed: ${e.toString()}");
      _pushError(ClientNotice.connectionFailed, e.toString());
      _setStatus(ConnectionStatus.disconnected);
    }
  }

  Future<void> dispose() async {
    await _channel?.sink.close();
    await _messageController.close();
    await _statusController.close();
  }
}
