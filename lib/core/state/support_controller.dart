import 'package:flutter/foundation.dart';

import '../models/order_models.dart';
import '../repositories/repositories.dart';
import 'catalog_controller.dart';
import '../validation/user_error_message.dart';

class SupportController extends ChangeNotifier {
  bool _disposed = false;
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  SupportController(this._repo);
  final SupportRepository _repo;

  LoadState state = LoadState.idle;
  String? error;
  List<SupportTicket> tickets = [];

  /// Null until loaded, and after a failure: the help card then stays as is.
  BusinessContact? contact;

  Future<void> loadContact() async {
    try {
      contact = await _repo.fetchBusinessContact();
      notifyListeners();
    } catch (e) {
      debugPrint('SupportController.loadContact failed: $e');
    }
  }

  SupportTicket? byId(String id) {
    for (final t in tickets) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<void> load() async {
    state = LoadState.loading;
    error = null;
    notifyListeners();
    try {
      tickets = _keepMessages(await _repo.fetchTickets());
      state = LoadState.ready;
    } catch (e) {
      error = userErrorMessage(e);
      state = LoadState.error;
      debugPrint('SupportController.load failed: $e');
    } finally {
      notifyListeners();
    }
  }

  Future<SupportTicket> createTicket(
    String subject,
    String body, {
    String? orderId,
  }) async {
    final ticket = await _repo.createTicket(subject, body, orderId: orderId);
    await load();
    return ticket;
  }

  // La liste du serveur ne contient pas les messages : on garde ceux déjà chargés.
  List<SupportTicket> _keepMessages(List<SupportTicket> fresh) => [
    for (final t in fresh)
      t.messages.isEmpty && byId(t.id) != null
          ? t.copyWith(messages: byId(t.id)!.messages)
          : t,
  ];

  /// Charge la conversation complète d'un ticket (messages et réponses du support).
  Future<void> loadTicket(String ticketId) async {
    final ticket = await _repo.fetchTicket(ticketId);
    tickets = [for (final t in tickets) t.id == ticketId ? ticket : t];
    notifyListeners();
  }

  Future<void> sendMessage(String ticketId, String body) async {
    await _repo.addMessage(ticketId, body);
    await loadTicket(ticketId);
  }

  Future<void> setStatus(String ticketId, TicketStatus status) async {
    await _repo.updateStatus(ticketId, status);
    tickets = _keepMessages(await _repo.fetchTickets());
    notifyListeners();
  }
}
