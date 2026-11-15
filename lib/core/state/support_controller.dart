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
      tickets = await _repo.fetchTickets();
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

  Future<void> sendMessage(String ticketId, String body) async {
    await _repo.addMessage(ticketId, body);
    tickets = await _repo.fetchTickets();
    notifyListeners();
  }

  Future<void> setStatus(String ticketId, TicketStatus status) async {
    await _repo.updateStatus(ticketId, status);
    tickets = await _repo.fetchTickets();
    notifyListeners();
  }
}
