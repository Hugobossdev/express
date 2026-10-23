import 'account_state.dart';

import 'package:flutter/foundation.dart';

import '../models/order_models.dart';
import '../repositories/repositories.dart';
import 'catalog_controller.dart';

class SupportController extends AccountState {
  SupportController(this._repo);
  @override
  void resetAccount() {
    invalidateAccount();
    state = LoadState.idle;
    error = null;
    tickets = [];
    notifyListeners();
  }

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
    final epoch = accountEpoch;
    state = LoadState.loading;
    error = null;
    notifyListeners();
    try {
      tickets = await accountRequest(() => _repo.fetchTickets());
      state = LoadState.ready;
    } catch (e) {
      if (e is AccountChanged) return;
      error = e.toString();
      state = LoadState.error;
      debugPrint('SupportController.load failed: $e');
    } finally {
      if (isCurrentAccount(epoch)) notifyListeners();
    }
  }

  Future<SupportTicket> createTicket(
    String subject,
    String body, {
    String? orderId,
  }) async {
    final epoch = accountEpoch;
    final ticket = await accountRequest(
      () => _repo.createTicket(subject, body, orderId: orderId),
    );
    await load();
    checkAccount(epoch);
    return ticket;
  }

  Future<void> sendMessage(String ticketId, String body) async {
    await accountRequest(() => _repo.addMessage(ticketId, body));
    tickets = await accountRequest(() => _repo.fetchTickets());
    notifyListeners();
  }

  Future<void> setStatus(String ticketId, TicketStatus status) async {
    await accountRequest(() => _repo.updateStatus(ticketId, status));
    tickets = await accountRequest(() => _repo.fetchTickets());
    notifyListeners();
  }
}
