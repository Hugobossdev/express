import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/reputation_repository.dart';
import 'package:miadounou/core/state/reputation_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';

class ReputationPage extends StatefulWidget {
 const ReputationPage({super.key,this.referral=false});
 final bool referral;
 @override State<ReputationPage> createState()=>_ReputationPageState();
}
class _ReputationPageState extends State<ReputationPage> {
 late final SessionController session;
 late final ReputationController controller;
 int epoch=0, rating=5;
 String? orderId;
 final text=TextEditingController();
 @override void initState() {
  super.initState(); session=context.read<SessionController>(); epoch=session.accountEpoch;
  controller=ReputationController(context.read<ReputationRepository>());
  session.addListener(changed);
  if(session.user!=null) controller.load(widget.referral);
 }
 void changed() {
  if(epoch!=session.accountEpoch) {
   epoch=session.accountEpoch; controller.reset(); text.clear(); orderId=null; rating=5;
   if(session.user!=null) controller.load(widget.referral);
  }
  if(mounted) setState((){});
 }
 @override void dispose() { session.removeListener(changed); controller.dispose(); text.dispose(); super.dispose(); }
 String status(dynamic value)=>{'PENDING':'En attente','PUBLISHED':'Publié','REJECTED':'Refusé / retiré','REWARDED':'Points attribués','REVOKED':'Révoqué'}[value]??'$value';
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:Text(widget.referral?'Parrainage':'Avis et notes')),
  body:session.user==null?const Center(child:Text('Connecte-toi pour continuer.')):AnimatedBuilder(animation:controller,builder:(context,_) {
   final blocked=controller.busy||controller.pending;
   final eligible=(controller.data['eligibleOrders'] as List?)??[];
   final rules=controller.data['rules'] as Map?;
   return ListView(padding:const EdgeInsets.all(16),children:[
    if(controller.busy) const LinearProgressIndicator(),
    if(controller.error!=null) Text(controller.error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
    TextButton(onPressed:controller.busy?null:()=>controller.load(widget.referral,targetPage:controller.page),child:const Text('Actualiser')),
    if(controller.pending) TextButton(onPressed:controller.busy?null:()=>controller.retry(widget.referral),child:const Text('Reprendre le même envoi')),
    if(widget.referral) ...[
     if(rules!=null) Text('${rules['points']} points pour chacun après la première commande payée et livrée du filleul : minimum ${rules['minimumTotal']} FCFA de produits après remise, hors frais. Code à saisir avant toute commande ; première commande à créer sous ${rules['validityDays']} jours. Maximum ${rules['maxReferrals']} filleuls. Un remboursement annule les points.'),
     const Text('Pour obtenir ton code, tu dois avoir une commande payée et livrée. Aucun avantage n’est accordé pour publier un avis.'),
     if(controller.data['code']!=null) ...[
      SelectableText(controller.data['code'] as String),
      TextButton(onPressed:()=>Clipboard.setData(ClipboardData(text:controller.data['code'] as String)),child:const Text('Copier mon code')),
     ] else FilledButton(onPressed:blocked?null:()=>controller.submit('/referrals/code',{},true),child:const Text('Obtenir mon code')),
     if(controller.data['received']!=null) Text('Mon parrainage : ${status((controller.data['received'] as Map)['status'])}')
     else ...[
      TextField(controller:text,enabled:!blocked,maxLength:36,decoration:const InputDecoration(labelText:'Code de mon parrain')),
      FilledButton(onPressed:blocked?null:()=>controller.submit('/referrals/claim',{'code':text.text.trim()},true),child:const Text('Utiliser ce code')),
     ],
     for(final row in (controller.data['items'] as List?)??[]) ListTile(title:Text(status(row['status'])),subtitle:Text('${row['points']} points par bénéficiaire')),
    ] else ...[
     const Text('Un avis par commande payée et livrée, soumis à modération. Tous les niveaux de note sont acceptés. Ne publie aucune coordonnée ni donnée personnelle.'),
     if(eligible.isEmpty) const Text('Aucune commande éligible sur cette page.'),
     if(eligible.isNotEmpty) ...[
      DropdownButtonFormField<String>(key:ValueKey('${controller.page}:${eligible.map((e)=>e['id']).join(',')}'),initialValue:eligible.any((e)=>e['id']==orderId)?orderId:null,
       items:[for(final row in eligible) DropdownMenuItem(value:row['id'] as String,child:Text('Commande ${(row['id'] as String).substring(0,8)}'))],
       onChanged:blocked?null:(v)=>setState(()=>orderId=v),decoration:const InputDecoration(labelText:'Commande livrée')),
      Row(children:[for(var n=1;n<=5;n++) IconButton(tooltip:'$n sur 5',onPressed:blocked?null:()=>setState(()=>rating=n),icon:Icon(n<=rating?Icons.star:Icons.star_border))]),
      TextField(controller:text,enabled:!blocked,maxLength:2000,maxLines:3,decoration:const InputDecoration(labelText:'Ton expérience')),
      FilledButton(onPressed:blocked||!eligible.any((e)=>e['id']==orderId)?null:()=>controller.submit('/reviews',{'orderId':orderId,'rating':rating,'body':text.text.trim()},false),child:const Text('Envoyer pour modération')),
     ],
     const Text('Mes avis'),
     for(final row in (controller.data['items'] as List?)??[]) ListTile(title:Text('${row['rating']}/5 — ${status(row['status'])}'),subtitle:Text('${row['body']}\n${row['reason']??''}')),
     const Text('Avis publiés — achats vérifiés'),
     for(final row in (controller.published['items'] as List?)??[]) ListTile(title:Text('${row['rating']}/5 — Client vérifié'),subtitle:Text('${row['body']}')),
     Row(children:[TextButton(onPressed:controller.busy||controller.page<=1?null:()=>controller.load(false,targetPage:controller.page-1),child:const Text('Précédent')),
      Text('Page ${controller.page}'),TextButton(onPressed:controller.busy||!(controller.data['hasMore']==true||controller.published['hasMore']==true)?null:()=>controller.load(false,targetPage:controller.page+1),child:const Text('Suivant'))]),
    ],
   ]);
  }),
 );
}
