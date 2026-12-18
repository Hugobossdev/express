import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'package:miadounou/core/realtime/order_realtime.dart';
import 'package:miadounou/core/repositories/delivery_messages.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

/// Short answers a customer often needs at the door; they only fill the field.
const deliveryQuickReplies = [
  'Je descends',
  'J’arrive dans 2 minutes',
  'Le portail est ouvert',
];

/// Text conversation with the assigned courier, open only while delivering.
class DeliveryChatPage extends StatefulWidget {
  const DeliveryChatPage({
    super.key,
    required this.orderId,
    this.api,
    this.socketFactory,
  });
  final String orderId;

  /// Tests only: with an injected [api], the realtime channel opens only
  /// when a fake socket factory is given.
  final io.Socket Function(String, Map<String, dynamic>)? socketFactory;

  /// Injected in tests; otherwise built from the app's API client.
  final DeliveryMessagesApi? api;

  @override
  State<DeliveryChatPage> createState() => _DeliveryChatPageState();
}

class _DeliveryChatPageState extends State<DeliveryChatPage>
    with WidgetsBindingObserver {
  final _field = TextEditingController();
  final _scroll = ScrollController();
  DeliveryMessagesApi? _api;
  OrderRealtime? _realtime;
  Timer? _poll;
  DeliveryChat? _chat;
  String? _loadError, _sendError;
  bool _sending = false, _paused = false;

  /// One read at a time; a request arriving meanwhile is replayed afterwards.
  bool _loading = false, _loadAgain = false;

  /// Realtime channel authorized: the poll is then only a safety net.
  bool _live = false;
  int _ticks = 0;

  /// Kept while the same text is retried after a failure.
  String? _pendingText, _pendingKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final client = context.read<HttpApiClient?>();
    _api = widget.api ?? (client == null ? null : DeliveryMessagesApi(client));
    if (_api == null) return;
    final realtimeClient = widget.api == null
        ? client
        : (widget.socketFactory == null ? null : widget.api!.api);
    if (realtimeClient != null) {
      _realtime = OrderRealtime(
        realtimeClient,
        widget.orderId,
        onChanged: () => unawaited(_load()),
        onConnection: (live) {
          _live = live;
          _ticks = 0;
        },
        socketFactory: widget.socketFactory ?? io.io,
      );
      _realtime!.syncToken();
    }
    // Realtime only invalidates; the poll is every 5 s without it, 15 s with.
    _poll = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_paused || _chat?.open == false) return;
      if (_live && ++_ticks % 3 != 0) return;
      unawaited(_load());
    });
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _paused = state != AppLifecycleState.resumed;
    _realtime?.pause(_paused);
    if (!_paused) unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _realtime?.dispose();
    _field.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) {
      _loadAgain = true;
      return;
    }
    _loading = true;
    try {
      final chat = await _api!.fetch(widget.orderId);
      if (!mounted) return;
      final grew = chat.messages.length != (_chat?.messages.length ?? 0);
      setState(() {
        _chat = chat;
        _loadError = null;
      });
      if (grew) _toBottom();
    } catch (error) {
      if (mounted) setState(() => _loadError = userErrorMessage(error));
    } finally {
      _loading = false;
      if (_loadAgain && mounted) {
        _loadAgain = false;
        unawaited(_load());
      }
    }
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
  });

  Future<void> _send() async {
    final text = _field.text.trim();
    if (text.isEmpty || _sending) return;
    if (_pendingText != text) {
      _pendingText = text;
      _pendingKey = HttpApiClient.newIdempotencyKey();
    }
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      await _api!.send(widget.orderId, text, _pendingKey!);
      _pendingText = _pendingKey = null;
      _field.clear();
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _sendError = userErrorMessage(error));
      // A refusal the same text will always get: a later retry needs a new key.
      if (error is ApiException && (error.statusCode ?? 500) < 500) {
        _pendingText = _pendingKey = null;
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final chat = _chat;
    final Widget body;
    if (_api == null) {
      body = const AppStateMessage(
        icon: Icons.chat_bubble_outline,
        title: 'Messagerie indisponible',
        message: 'La messagerie avec le livreur demande un compte connecté au service.',
      );
    } else if (chat == null) {
      body = _loadError == null
          ? const Center(child: CircularProgressIndicator())
          : AppStateMessage(
              icon: Icons.wifi_off,
              tone: AppStateTone.danger,
              title: 'Messages indisponibles',
              message: _loadError!,
              actionLabel: 'Réessayer',
              onAction: _load,
            );
    } else {
      body = Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              AppSpacing.s,
              AppSpacing.m,
              0,
            ),
            child: AppNotice(
              tone: chat.open ? AppNoticeTone.info : AppNoticeTone.warning,
              icon: chat.open ? Icons.lock_outline : Icons.block,
              message: chat.open
                  ? 'Les échanges restent dans l’app : aucun numéro de téléphone n’est partagé.'
                  : 'La messagerie est fermée : la livraison est terminée ou n’a plus de livreur.',
            ),
          ),
          if (_loadError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.m,
                AppSpacing.s,
                AppSpacing.m,
                0,
              ),
              child: Text(
                'Actualisation impossible. Les messages affichés restent valables.',
                style: t.bodySmall?.copyWith(color: AppColors.warning),
              ),
            ),
          Expanded(
            child: chat.messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.l),
                      child: Text(
                        chat.open
                            ? 'Aucun message. Écris au livreur pour préciser l’accès ou ton arrivée.'
                            : 'Aucun message échangé.',
                        textAlign: TextAlign.center,
                        style: t.bodyMedium?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ),
                  )
                : ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.all(AppSpacing.m),
                    children: [
                      for (final m in chat.messages) _Bubble(message: m),
                    ],
                  ),
          ),
        ],
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Messages avec le livreur')),
      body: body,
      bottomNavigationBar: chat?.open == true ? _composer(t) : null,
    );
  }

  Widget _composer(TextTheme t) => StickyActionBar(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final reply in deliveryQuickReplies)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.s),
                  child: ActionChip(
                    label: Text(reply),
                    onPressed: () => setState(() {
                      _field.text = reply;
                      _sendError = null;
                    }),
                  ),
                ),
            ],
          ),
        ),
        if (_sendError != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              _sendError!,
              style: t.bodySmall?.copyWith(color: AppColors.danger),
            ),
          ),
        const SizedBox(height: AppSpacing.s),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _field,
                maxLength: 500,
                minLines: 1,
                maxLines: 3,
                textInputAction: TextInputAction.send,
                decoration: const InputDecoration(
                  hintText: 'Écris au livreur…',
                  counterText: '',
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: AppSpacing.s),
            SizedBox(
              width: 54,
              height: 54,
              child: ElevatedButton(
                onPressed: _sending ? null : _send,
                style: ElevatedButton.styleFrom(padding: EdgeInsets.zero),
                child: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                          semanticsLabel: 'Envoi en cours',
                        ),
                      )
                    : const Icon(
                        Icons.send,
                        size: 20,
                        semanticLabel: 'Envoyer le message',
                      ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});
  final DeliveryChatMessage message;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final mine = message.fromMe;
    return Semantics(
      label: mine ? 'Toi' : 'Livreur',
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 300),
          margin: const EdgeInsets.only(bottom: AppSpacing.s + 2),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: mine ? AppColors.action : AppColors.white,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: mine ? AppColors.action : AppColors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message.body,
                style: t.bodyMedium?.copyWith(
                  color: mine ? Colors.white : AppColors.text,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                Formatters.time(message.createdAt),
                style: t.labelSmall?.copyWith(
                  fontSize: 12,
                  color: mine
                      ? Colors.white.withValues(alpha: 0.8)
                      : AppColors.secondaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
