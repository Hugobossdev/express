import 'package:flutter/foundation.dart';
import 'package:miadounou/core/repositories/reputation_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
class ReputationController extends ChangeNotifier {
 ReputationController(this.repo);
 final ReputationRepository repo;
 Map<String,dynamic> data = {}, published = {};
 String? error, _path, _key;
 Map<String,dynamic>? _body;
 bool busy=false, _disposed=false;
 int _generation=0, page=1;
 bool get pending => _key!=null;
 bool current(int g)=>!_disposed && g==_generation;
 void reset() { _generation++; data={}; published={}; error=null; _path=null; _key=null; _body=null; busy=false; page=1; if(!_disposed) notifyListeners(); }
 Future<void> load(bool referral,{int targetPage=1}) async {
  if(busy) return;
  final g=_generation; busy=true; error=null; notifyListeners();
  try {
   final result=await repo.read(referral?'/referrals':'/reviews/mine?page=$targetPage');
   final publicResult=referral?<String,dynamic>{}:await repo.read('/reviews?page=$targetPage');
   if(current(g)) { data=result; published=publicResult; page=targetPage; }
  } catch(e) { if(current(g)) error=e is ApiException?e.message:'Chargement indisponible. Réessaie.'; }
  finally { if(current(g)) { busy=false; notifyListeners(); } }
 }
 Future<void> submit(String path,Map<String,dynamic> body,bool referral) async {
  if(busy||pending) return;
  _path=path; _body=Map.unmodifiable(body); _key=HttpApiClient.newIdempotencyKey();
  await retry(referral);
 }
 Future<void> retry(bool referral) async {
  if(busy||!pending) return;
  final g=_generation; busy=true; error=null; notifyListeners();
  var success=false;
  try {
   await repo.mutate(_path!,_body!,_key!);
   if(current(g)) { _key=null; _body=null; _path=null; success=true; }
  } catch(e) {
   if(current(g)) {
    error=e is ApiException?e.message:'Résultat incertain. Réessaie la même opération ou actualise.';
    if(e is ApiException && e.statusCode!=null && e.statusCode!>=400 && e.statusCode!<500 && ![408,429].contains(e.statusCode)) { _key=null; _path=null; _body=null; }
   }
  } finally { if(current(g)) { busy=false; notifyListeners(); } }
  if(success && current(g)) await load(referral);
 }
 @override void dispose() { _disposed=true; _generation++; super.dispose(); }
}
