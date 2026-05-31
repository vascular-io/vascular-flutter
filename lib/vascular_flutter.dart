export 'package:vascular_flutter/src/vascular/inbox.pb.dart';
export 'package:vascular_flutter/src/vascular/message.pb.dart';
export 'package:vascular_flutter/src/vascular/tag.pb.dart';
export 'package:vascular_flutter/src/vascular/user.pb.dart';

import 'package:fixnum/fixnum.dart';
import 'package:grpc/grpc.dart';
import 'package:vascular_flutter/src/vascular/inbox.pbgrpc.dart';
import 'package:vascular_flutter/src/vascular/message.pbgrpc.dart';
import 'package:vascular_flutter/src/vascular/user.pbgrpc.dart';
import 'package:vascular_flutter/src/vascular/tag.pbgrpc.dart';

Vascular initializeApp(
  String apiKey,
  String appKey,
  String userId,
  String endpoint, [
  List<Language> languages = const [],
  Future<String> Function()? getSessionToken,
]) {
  return Vascular(
    apiKey,
    appKey,
    userId,
    endpoint,
    languages,
    getSessionToken,
  );
}

class Vascular {
  final String _apiKey;
  final String _appKey;
  final String _userId;
  final String _endpoint;
  final List<Language> _languages;
  final Future<String> Function()? _getSessionToken;
  String _next = "";

  late final ClientChannel channel;

  Vascular(
    this._apiKey,
    this._appKey,
    this._userId,
    this._endpoint,
    this._languages, [
    this._getSessionToken,
  ]) {
    final endpoint = _parseEndpoint(_endpoint);

    channel = ClientChannel(
      endpoint.host,
      port: endpoint.port,
      options: ChannelOptions(
        credentials: ChannelCredentials.secure(),
        codecRegistry:
            CodecRegistry(codecs: const [GzipCodec(), IdentityCodec()]),
      ),
    );
  }

  Future<CallOptions> _buildCallOptions() async {
    final metadata = <String, String>{
      'app-key': _appKey,
      'api-key': _apiKey,
    };
    if (_getSessionToken != null) {
      metadata['session-token'] = await _getSessionToken!();
    }
    return CallOptions(metadata: metadata);
  }

  Future<CreateUserReply> CreateUser({String userId = ""}) async {
    final stub = UserClient(channel);

    final usrId = userId.isEmpty ? _userId : userId;

    final options = await _buildCallOptions();

    final request = CreateUserRequest()..userId = usrId;

    try {
      final user = await stub.createUser(request, options: options);
      return user;
    } on GrpcError catch (e) {
      throw ("Error calling CreateUser: ${e.message}");
    }
  }

  Future<GetUserReply> GetUser({String userId = ""}) async {
    final stub = UserClient(channel);

    final usrId = userId.isEmpty ? _userId : userId;

    final request = GetUserRequest()..userId = usrId;

    final options = await _buildCallOptions();

    try {
      final user = await stub.getUser(request, options: options);
      return user;
    } on GrpcError catch (e) {
      throw ("Error calling GetUserRequest: ${e.message}");
    }
  }

  Future<GetInboxMessagesReply> Inbox() async {
    final stub = InboxClient(channel);

    final options = await _buildCallOptions();

    final request = GetInboxMessagesRequest()
      ..userId = _userId
      ..langauges.addAll(_languages);
    try {
      final msgs = await stub.getInboxMessages(request, options: options);
      _next = msgs.next;
      return msgs;
    } on GrpcError catch (e) {
      throw ("Error calling Inbox: ${e.message}");
    }
  }

  Future<GetInboxMessagesReply?> InboxNext() async {
    final stub = InboxClient(channel);

    if (_next.isEmpty) {
      return null;
    }

    final options = await _buildCallOptions();

    final request = GetInboxMessagesRequest()
      ..userId = _userId
      ..next = _next
      ..langauges.addAll(_languages);
    try {
      final msgs = await stub.getInboxMessages(request, options: options);
      _next = msgs.next;
      return msgs;
    } on GrpcError catch (e) {
      throw ("Error calling InboxNext: ${e.message}");
    }
  }

  Future<String> ReadMessages(List<String> messagesIds) async {
    final stub = MessageClient(channel);

    final options = await _buildCallOptions();

    final request = ChangeMessagesStateRequest()
      ..userId = _userId
      ..ids.addAll(messagesIds);
    try {
      var response = await stub.readMessages(request, options: options);
      print('Vascular SDK received: ${response.status}');
      return response.status;
    } on GrpcError catch (e) {
      throw ("Error calling ReadMessages: ${e.message}");
    }
  }

  Future<String> OpenMessages(List<String> messagesIds) async {
    final stub = MessageClient(channel);

    final options = await _buildCallOptions();

    final request = ChangeMessagesStateRequest()
      ..userId = _userId
      ..ids.addAll(messagesIds);
    try {
      var response = await stub.openMessages(request, options: options);
      print('Vascular SDK received: ${response.status}');
      return response.status;
    } on GrpcError catch (e) {
      throw ("Error calling OpenMessages: ${e.message}");
    }
  }

  Future<String> DeleteMessage(String messageId) async {
    final stub = MessageClient(channel);

    final options = await _buildCallOptions();

    final request = DeleteMessageRequest()
      ..userId = _userId
      ..messageId = messageId;
    try {
      var response = await stub.deleteMessage(request, options: options);
      print('Vascular SDK received: ${response.status}');
      return response.status;
    } on GrpcError catch (e) {
      throw ("Error calling DeleteMessage: ${e.message}");
    }
  }

  Future<String> AddTags(List<String> tags) async {
    final stub = TagClient(channel);

    final options = await _buildCallOptions();

    final request = AddTagsRequest()
      ..userId = _userId
      ..names.addAll(tags);
    try {
      var response = await stub.addTags(request, options: options);
      print('Vascular SDK received: ${response.status}');
      return response.status;
    } on GrpcError catch (e) {
      throw ("Error calling AddTags: ${e.message}");
    }
  }

  Future<String> DeleteTags(List<String> tags) async {
    final stub = TagClient(channel);

    final userTags = await Tags();

    final uuids = tags
        .map((tag) => tagExist(userTags, tag))
        .where((uuid) => uuid.isNotEmpty)
        .toList();

    if (uuids.length == 0) {
      return "Nothing to delete";
    }

    final options = await _buildCallOptions();

    final request = DeleteTagsRequest()
      ..userId = _userId
      ..uuids.addAll(uuids);
    try {
      var response = await stub.deleteTags(request, options: options);
      print('Vascular SDK received: ${response.status}');
      return response.status;
    } on GrpcError catch (e) {
      throw ("Error calling DeleteTags: ${e.message}");
    }
  }

  Future<List<TagData>> Tags() async {
    final stub = TagClient(channel);

    final options = await _buildCallOptions();

    final request = GetUserTagsRequest()..userId = _userId;
    try {
      var response = await stub.getUserTags(request, options: options);
      return response.tags;
    } on GrpcError catch (e) {
      throw ("Error calling Tags: ${e.message}");
    }
  }

  Future<InboxMessage> GetMessageById(String messagesId) async {
    final stub = MessageClient(channel);

    final options = await _buildCallOptions();

    final request = GetMessageByIdRequest()
      ..userId = _userId
      ..messageId = messagesId;
    try {
      final message = await stub.getMessageById(request, options: options);
      return message;
    } on GrpcError catch (e) {
      throw ("Error calling GetMessageById: ${e.message}");
    }
  }

  Future<Int64> GetDeliveredMessages() async {
    final stub = MessageClient(channel);

    final options = await _buildCallOptions();

    final request = GetDeliveredMessagesRequest()..userId = _userId;
    try {
      final getDeliveredMessagesReply =
          await stub.getDeliveredMessages(request, options: options);
      return getDeliveredMessagesReply.count;
    } on GrpcError catch (e) {
      throw ("Error calling GetDeliveredMessages: ${e.message}");
    }
  }

  MessageData GetMessage(Map<String, MessageData> message) {
    final key = message.keys.elementAt(0);
    return message.remove(key) as MessageData;
  }
}

String tagExist(List<TagData> userTags, String tag) {
  for (var i = 0; i < userTags.length; i++) {
    if (userTags[i].name == tag) {
      return userTags[i].uuid;
    }
  }
  return "";
}

class _GrpcEndpoint {
  final String host;
  final int port;
  final bool secure;

  const _GrpcEndpoint({
    required this.host,
    required this.port,
    required this.secure,
  });
}

_GrpcEndpoint _parseEndpoint(String endpoint) {
  final normalized = endpoint.contains('://') ? endpoint : 'https://$endpoint';
  final uri = Uri.parse(normalized);

  if (uri.host.isEmpty) {
    throw ArgumentError('Invalid endpoint: $endpoint');
  }

  final secure = uri.scheme != 'http';

  return _GrpcEndpoint(
    host: uri.host,
    port: uri.hasPort ? uri.port : (secure ? 443 : 80),
    secure: secure,
  );
}
