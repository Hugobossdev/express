import 'package:miadounou/core/repositories/http_api_client.dart';
abstract class ReputationRepository {
 Future<Map<String,dynamic>> read(String path);
 Future<void> mutate(String path, Map<String,dynamic> body, String key);
}
class HttpReputationRepository implements ReputationRepository {
 HttpReputationRepository(this.api);
 final HttpApiClient api;
 @override
 Future<Map<String,dynamic>> read(String path) => api.get(path, authenticated: !path.startsWith('/reviews?'));
 @override
 Future<void> mutate(String path, Map<String,dynamic> body, String key) async { await api.post(path, body:body, authenticated:true,idempotencyKey:key); }
}
