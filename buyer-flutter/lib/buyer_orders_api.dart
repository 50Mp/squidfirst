import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'account_orders.dart';
import 'buyer_display_settings.dart';
import 'buyer_notification_settings.dart';
import 'buyer_privacy.dart';
import 'buyer_profile.dart';
import 'order_history.dart';
import 'slip_recovery.dart';

class BuyerOrderDetails {
  const BuyerOrderDetails({
    required this.summary,
    required this.state,
    this.slip,
    this.maskedRecipient,
    this.paymentVerified,
    this.gameId,
    this.orderStatus,
    this.slipIssueReason,
    this.slipIssueMessage,
  });

  final HistoryOrder summary;
  final SlipOrderState state;
  final SlipOrder? slip;
  final String? maskedRecipient, gameId;
  final bool? paymentVerified;
  final String? orderStatus;
  final String? slipIssueReason, slipIssueMessage;

  bool get hasDuplicateSlip =>
      orderStatus == 'issue' &&
      paymentVerified != true &&
      slipIssueReason == 'duplicate_slip';

  bool get awaitingDelivery =>
      paymentVerified == true &&
      const {'paid', 'accepted', 'processing', 'issue'}.contains(orderStatus);

  bool get canTrackDelivery =>
      awaitingDelivery ||
      (paymentVerified == true && orderStatus == 'completed');
}

class BuyerSupportCase {
  const BuyerSupportCase(this.id, this.orderId, this.status, {this.createdAt});

  factory BuyerSupportCase.fromJson(Map<String, dynamic> data) =>
      BuyerSupportCase(
        data['id'] as String,
        data['order_id'] as String,
        data['status'] as String,
        createdAt: DateTime.tryParse('${data['created_at']}'),
      );

  final String id, orderId, status;
  final DateTime? createdAt;

  String get statusLabel => switch (status) {
    'open' => 'รับคำขอแล้ว',
    'reviewing' => 'กำลังตรวจสอบ',
    'closed' => 'ปิดเคสแล้ว',
    _ => 'กำลังอัปเดต',
  };
}

class BuyerSupportEvidence {
  const BuyerSupportEvidence(this.name, this.bytes);

  static const sizeLimit = 4 * 1024 * 1024;
  final String name;
  final Uint8List bytes;

  String? get mime => switch (name.split('.').last.toLowerCase()) {
    'png' => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'webp' => 'image/webp',
    _ => null,
  };

  bool get isValid =>
      name.trim().isNotEmpty &&
      name.trim().length <= 180 &&
      !RegExp(r'[\\/\x00-\x1f\x7f]').hasMatch(name) &&
      mime != null &&
      bytes.isNotEmpty &&
      bytes.length <= sizeLimit;
}

class BuyerProduct {
  const BuyerProduct(
    this.id,
    this.name,
    this.game,
    this.zone,
    this.price,
    this.fields,
  );
  final String id, name, game, zone, price;
  final List<String> fields;

  factory BuyerProduct.fromJson(Map<String, dynamic> data) => BuyerProduct(
    data['id'] as String,
    data['name'] as String,
    data['game_id'] as String,
    data['zone'] as String,
    data['price_usd'] as String,
    (data['required_fields'] as List).cast<String>(),
  );
}

class BuyerApiFailure implements Exception {
  const BuyerApiFailure(this.status, {this.code, this.fields = const []});
  final int status;
  final String? code;
  final List<String> fields;

  factory BuyerApiFailure.fromResponse(http.Response response) {
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is Map<String, dynamic> && data['code'] is String) {
        final fields = data['fields'];
        return BuyerApiFailure(
          response.statusCode,
          code: data['code'] as String,
          fields: fields is List
              ? fields.whereType<String>().toList()
              : const [],
        );
      }
    } on FormatException {
      // A proxy may return an error page rather than a JSON response.
    }
    return BuyerApiFailure(response.statusCode);
  }
}

class BuyerChatMessage {
  const BuyerChatMessage(this.fromBuyer, this.text);
  final bool fromBuyer;
  final String text;
}

/// The web preview runs on the same origin as the existing Buyer session.
class BuyerOrdersApi {
  BuyerOrdersApi(this._client, this._origin);

  final http.Client _client;
  final Uri _origin;
  String? _nativeSession;

  Map<String, String> get _headers => {
    'accept': 'application/json',
    if (_nativeSession case final token?) 'authorization': 'Bearer $token',
  };

  Future<void> signIn(
    String username,
    String password, {
    required bool native,
  }) async {
    final response = await _post('/auth/login', {
      'username': username,
      'password': password,
    });
    if (response.statusCode != 200) throw BuyerApiFailure(response.statusCode);
    if (native) {
      final value = RegExp(r'(?:^|,\s*)squid_session=([^;]+)')
          .firstMatch(response.headers['set-cookie'] ?? '')
          ?.group(1);
      if (value == null || value.isEmpty) throw const BuyerSignInRequired();
      _nativeSession = value;
    }
  }

  Future<void> signOut() async {
    final response = await _post('/auth/logout', {});
    if (response.statusCode != 200 && response.statusCode != 401) {
      throw BuyerApiFailure(response.statusCode);
    }
    _nativeSession = null;
  }

  Future<List<BuyerProduct>> products() async {
    final data = await _get('/shop/products');
    return (data['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(BuyerProduct.fromJson)
        .toList();
  }

  Future<BuyerProduct> product(String id) async {
    final data = await _get('/shop/products/${Uri.encodeComponent(id)}');
    final product = BuyerProduct.fromJson(data);
    if (product.id != id) throw StateError('Product changed');
    return product;
  }

  Future<String> createOrder(
    BuyerProduct product,
    Map<String, String> player,
    String key,
  ) async {
    final response = await _post(
      '/orders',
      {
        'product_id': product.id,
        'player': player,
        'expected_price_usd': product.price,
      },
      extra: {'idempotency-key': key},
    );
    if (response.statusCode != 201) {
      throw BuyerApiFailure.fromResponse(response);
    }
    return (jsonDecode(utf8.decode(response.bodyBytes))
            as Map<String, dynamic>)['id']
        as String;
  }

  Future<List<BuyerChatMessage>> chat() async {
    final data = await _get('/chat');
    return (data['messages'] as List)
        .cast<Map<String, dynamic>>()
        .map(
          (m) => BuyerChatMessage(
            m['sender'] == 'customer',
            m['text'] as String? ?? 'ไฟล์แนบ',
          ),
        )
        .toList();
  }

  Future<void> sendChat(String message, String key) async {
    final response = await _post('/chat/messages', {
      'text': message,
      'client_message_id': key,
    });
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw BuyerApiFailure(response.statusCode);
    }
  }

  Future<List<BuyerSupportCase>> supportCases({String? orderId}) async {
    final path = Uri(
      path: '/account/support-cases',
      queryParameters: {'order_id': ?orderId},
    );
    final result = await _get(path.toString());
    return (result['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(BuyerSupportCase.fromJson)
        .toList();
  }

  Future<BuyerSupportCase> openSupportCase(
    String orderId,
    String issue,
    String description,
    String key, {
    BuyerSupportEvidence? evidence,
  }) async {
    if (evidence != null && !evidence.isValid) {
      throw ArgumentError('Invalid evidence');
    }
    final response = await _post(
      '/orders/${Uri.encodeComponent(orderId)}/support-cases',
      {
        'issue': issue,
        'description': description,
        'request_key': key,
        if (evidence != null)
          'attachment': {
            'name': evidence.name,
            'mime': evidence.mime,
            'data': base64Encode(evidence.bytes),
          },
      },
    );
    if (response.statusCode != 201) throw BuyerApiFailure(response.statusCode);
    final result = BuyerSupportCase.fromJson(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
    );
    if (result.orderId != orderId) {
      throw StateError('Support case order changed');
    }
    return result;
  }

  Future<http.Response> _post(
    String path,
    Map<String, dynamic> payload, {
    Map<String, String> extra = const {},
  }) => _client.post(
    _origin.resolve(path),
    headers: {..._headers, 'content-type': 'application/json', ...extra},
    body: jsonEncode(payload),
  );

  Future<BuyerAccountOrders> account() async {
    final result = await _get('/auth/me');
    final user = result['user'] as Map<String, dynamic>;
    return BuyerAccountOrders(
      username: user['username'] as String,
      orders: await orders(),
    );
  }

  Future<BuyerProfile?> profile() async {
    final response = await _get('/account/profile');
    final profile = response['profile'] as Map<String, dynamic>?;
    return profile == null ? null : BuyerProfile.fromJson(profile);
  }

  Future<BuyerNotificationSettingsData> notificationSettings() async =>
      BuyerNotificationSettingsData.fromJson(
        await _get('/account/notification-preferences'),
      );

  Future<BuyerPrivacyData> privacySettings() async =>
      BuyerPrivacyData.fromJson(await _get('/account/privacy-preferences'));

  Future<BuyerDisplaySettingsData> displaySettings() async =>
      BuyerDisplaySettingsData.fromJson(
        await _get('/account/display-preferences'),
      );

  Future<BuyerDisplaySettingsData> saveDisplaySettings(
    BuyerDisplayPreferences preferences,
  ) async {
    final response = await _client.put(
      _origin.resolve('/account/display-preferences'),
      headers: {..._headers, 'content-type': 'application/json'},
      body: jsonEncode(preferences.toJson()),
    );
    if (response.statusCode != 200) throw BuyerApiFailure(response.statusCode);
    return BuyerDisplaySettingsData.fromJson(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
    );
  }

  Future<BuyerPrivacyData> savePrivacySettings(
    BuyerPrivacyPreferences preferences,
  ) async {
    final response = await _client.put(
      _origin.resolve('/account/privacy-preferences'),
      headers: {..._headers, 'content-type': 'application/json'},
      body: jsonEncode(preferences.toJson()),
    );
    if (response.statusCode != 200) throw BuyerApiFailure(response.statusCode);
    return BuyerPrivacyData.fromJson(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
    );
  }

  Future<BuyerNotificationSettingsData> saveNotificationSettings(
    BuyerNotificationPreferences preferences,
  ) async {
    final response = await _client.put(
      _origin.resolve('/account/notification-preferences'),
      headers: {..._headers, 'content-type': 'application/json'},
      body: jsonEncode(preferences.toJson()),
    );
    if (response.statusCode != 200) throw BuyerApiFailure(response.statusCode);
    return BuyerNotificationSettingsData.fromJson(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
    );
  }

  Future<void> saveProfile(BuyerProfile profile) async {
    final response = await _client.put(
      _origin.resolve('/account/profile'),
      headers: {..._headers, 'content-type': 'application/json'},
      body: jsonEncode(profile.toJson()),
    );
    if (response.statusCode == 409) throw const BuyerProfileHandleTaken();
    if (response.statusCode != 200) throw BuyerApiFailure(response.statusCode);
  }

  Future<List<HistoryOrder>> orders() async {
    final result = await _get('/orders');
    return (result['data'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(_order)
        .toList();
  }

  Future<BuyerOrderDetails> detail(String id) async {
    final data = await _get('/orders/${Uri.encodeComponent(id)}');
    if (data['id'] != id) throw StateError('Order ID changed');
    final snapshot = data['details'] as Map<String, dynamic>;
    final summary = _order({...snapshot, ...data});
    final state = switch (data['status']) {
      'awaiting_payment' => SlipOrderState.awaitingPayment,
      'issue' when data['payment_verified'] != true => SlipOrderState.rejected,
      'payment_review' => SlipOrderState.inReview,
      _ => SlipOrderState.closed,
    };
    final player = (snapshot['player'] as Map<String, dynamic>? ?? {}).entries;
    final isZone = RegExp('zone|server', caseSensitive: false);
    String? uid, zone;
    for (final field in player) {
      if (isZone.hasMatch(field.key)) {
        zone = '${field.value}';
      } else {
        uid ??= '${field.value}';
      }
    }
    final visible = uid == null || uid.length <= 3
        ? ''
        : uid.substring(0, (uid.length - 3).clamp(0, 5));
    final maskedRecipient = uid == null
        ? null
        : 'UID: $visible•••${zone == null ? '' : ' ($zone)'}';
    final slipIssue = data['slip_issue'] as Map<String, dynamic>?;
    final reason = slipIssue?['customer_message'] as String?;
    return BuyerOrderDetails(
      summary: summary,
      state: state,
      maskedRecipient: maskedRecipient,
      paymentVerified: data['payment_verified'] as bool?,
      gameId: snapshot['game_id'] as String?,
      orderStatus: data['status'] as String?,
      slipIssueReason: slipIssue?['reason'] as String?,
      slipIssueMessage: reason,
      slip:
          state == SlipOrderState.rejected ||
              state == SlipOrderState.awaitingPayment
          ? SlipOrder(
              id: id,
              package: summary.name,
              amount: summary.amount,
              orderedAt: summary.date,
              recipient: maskedRecipient ?? '—',
              reason: state == SlipOrderState.awaitingPayment
                  ? 'สอบถามวิธีชำระเงินกับร้าน เมื่อชำระแล้วจึงแนบหลักฐานด้านล่าง'
                  : reason ?? 'กรุณาตรวจสอบและแนบหลักฐานการชำระเงินใหม่',
            )
          : null,
    );
  }

  Future<void> uploadSlip(String id, SlipFile file) async {
    if (!file.isValid) throw ArgumentError('Invalid receipt');
    final http.Response response;
    try {
      response = await _client.post(
        _origin.resolve('/orders/${Uri.encodeComponent(id)}/receipts'),
        headers: {..._headers, 'content-type': file.mimeType!},
        body: file.bytes,
      );
    } on http.ClientException {
      throw const SlipUploadUncertain();
    }
    if (response.statusCode == 409 || response.statusCode >= 500) {
      throw const SlipUploadUncertain();
    }
    if (response.statusCode != 201) {
      throw StateError('Buyer receipt API returned ${response.statusCode}');
    }
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final response = await _client.get(
      _origin.resolve(path),
      headers: _headers,
    );
    if (response.statusCode == 401) throw const BuyerSignInRequired();
    if (response.statusCode != 200) {
      throw BuyerApiFailure.fromResponse(response);
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  HistoryOrder _order(Map<String, dynamic> data) {
    final paid = data['payment_verified'] == true;
    final (status, label) = switch (data['status']) {
      'awaiting_payment' => (HistoryFilter.action, 'รอชำระเงิน'),
      'payment_review' => (HistoryFilter.progress, 'รอตรวจหลักฐาน'),
      'issue' when !paid => (HistoryFilter.action, 'สลิปถูกตีกลับ'),
      'issue' => (HistoryFilter.action, 'รายการมีปัญหา'),
      'paid' => (HistoryFilter.progress, 'ชำระแล้ว'),
      'accepted' => (HistoryFilter.progress, 'รับรายการแล้ว'),
      'processing' => (HistoryFilter.progress, 'กำลังเติม'),
      'completed' => (HistoryFilter.completed, 'ส่งมอบสำเร็จ'),
      'cancelled' => (HistoryFilter.all, 'ยกเลิกแล้ว'),
      'refunded' => (HistoryFilter.all, 'คืนเงินแล้ว'),
      _ => (HistoryFilter.all, 'กำลังตรวจสอบ'),
    };
    final date = DateTime.tryParse('${data['created_at']}')?.toLocal();
    final amount = num.tryParse('${data['price_usd']}');
    return HistoryOrder(
      id: data['id'] as String,
      name: data['name'] as String,
      amount: amount == null ? '—' : '\$${amount.toStringAsFixed(2)} USD',
      date: date == null ? '—' : '${date.day}/${date.month}/${date.year}',
      status: status,
      statusLabel: label,
      description: paid ? 'ยืนยันการชำระเงินแล้ว' : 'ยังไม่ยืนยันการชำระเงิน',
    );
  }
}
