
import 'package:flutter/material.dart';
import '../core/design.dart';
import '../data/app_state.dart';
import '../models/models.dart';
import '../widgets/ui.dart';

class NotificationPage extends StatelessWidget {
  const NotificationPage({super.key,required this.state,this.onBack});
  final AppState state;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context)=>AnimatedBuilder(
    animation:state,
    builder:(context,_){

      final events=state.events;
      final loadError=state.notificationError ?? state.backendError;

      // Menyesuaikan keterangan berdasarkan filter notifikasi.
      final emptyTitle=switch(state.notificationFilter){
        'Bahaya'=>'Belum ada notifikasi Bahaya',
        'Waspada'=>'Belum ada notifikasi Waspada',
        _=>'Belum ada notifikasi',
      };

      final emptyMessage=switch(state.notificationFilter){
        'Bahaya'=>'Notifikasi akan muncul ketika sistem mendeteksi kondisi Bahaya.',
        'Waspada'=>'Notifikasi akan muncul ketika sistem mendeteksi kondisi Waspada.',
        _=>'Notifikasi Waspada dan Bahaya akan ditampilkan di sini ketika terdeteksi oleh sistem.',
      };

      return CustomScrollView(
        slivers:[
          SliverPadding(
            padding:pagePadding.copyWith(top:12,bottom:0),
            sliver:SliverList(
              delegate:SliverChildListDelegate([
                PageHeader(title:'Notifikasi',onBack:onBack),
                Row(children:['Semua','Bahaya','Waspada'].map((label){
                  final selected=state.notificationFilter==label;
                  return Padding(padding:const EdgeInsets.only(right:8),child:ChoiceChip(
                    label:Text(label),selected:selected,showCheckmark:false,
                    selectedColor:AppColors.blue,backgroundColor:AppColors.white,
                    side:BorderSide(color:selected?AppColors.blue:AppColors.border),
                    labelStyle:txt(11,weight:FontWeight.w500,color:selected?AppColors.white:AppColors.secondary),
                    onSelected:(_)=>state.setFilter(label),
                  ));
                }).toList()),
                const SizedBox(height:13),
              ]),
            ),
          ),

          // Menampilkan keterangan ketika daftar notifikasi kosong.
          if(events.isEmpty)
            SliverFillRemaining(
              hasScrollBody:false,
              child:Center(
                child:!state.notificationsLoaded && loadError==null
                    ?const CircularProgressIndicator()
                    :Padding(
                  padding:const EdgeInsets.all(24),
                  child:Column(
                    mainAxisSize:MainAxisSize.min,
                    children:[
                      Icon(
                        loadError!=null
                            ?Icons.wifi_off_rounded
                            :Icons.notifications_none_rounded,
                        size:56,
                        color:AppColors.muted,
                      ),
                      const SizedBox(height:14),
                      Text(
                        loadError!=null
                            ?'Notifikasi gagal dimuat'
                            :emptyTitle,
                        textAlign:TextAlign.center,
                        style:txt(15,weight:FontWeight.w600),
                      ),
                      const SizedBox(height:8),
                      Text(
                        loadError!=null
                            ?'Periksa koneksi ke server.'
                            :emptyMessage,
                        textAlign:TextAlign.center,
                        style:txt(11,color:AppColors.muted,height:1.5),
                      ),
                    ],
                  ),
                ),
              ),
            )

          // Menampilkan daftar notifikasi apabila tersedia.
          else
            SliverPadding(
              padding:pagePadding.copyWith(top:0,bottom:24),
              sliver:SliverList(
                delegate:SliverChildListDelegate(
                  events.map((event)=>Padding(
                    padding:const EdgeInsets.only(bottom:12),
                    child:InkWell(
                      onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>NotificationDetailPage(event:event,isGuest:state.isGuest))),
                      borderRadius:BorderRadius.circular(16),
                      child:NotificationTile(event:event),
                    ),
                  )).toList(),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class NotificationTile extends StatelessWidget {
  const NotificationTile({super.key,required this.event});
  final AlertEvent event;
  @override Widget build(BuildContext context){final c=event.condition;return AppCard(padding:const EdgeInsets.all(13),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
    RoundIcon(icon:Icons.warning_amber_rounded,color:c.accent,background:c.pale==AppColors.danger?AppColors.dangerPale:c.pale,size:42),
    const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(event.title,style:txt(12,weight:FontWeight.w600)),const SizedBox(height:4),
      Text(event.summary,maxLines:3,overflow:TextOverflow.ellipsis,style:txt(11,color:AppColors.secondary,height:1.5)),
      const SizedBox(height:3),Text(event.when,style:txt(10,color:AppColors.muted)),
    ])),
  ]));}
}

class NotificationDetailPage extends StatelessWidget {
  const NotificationDetailPage({super.key,required this.event,this.isGuest=false});
  final AlertEvent event;
  final bool isGuest;
  @override Widget build(BuildContext context){final c=event.condition;return Scaffold(body:SafeArea(child:ListView(padding:pagePadding.copyWith(top:12),children:[
    PageHeader(title:'Detail Notifikasi',onBack:()=>Navigator.pop(context)),
    AppCard(padding:const EdgeInsets.all(17),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      StatusPill(label:c.chipLabel,color:c==Condition.danger?AppColors.dangerDark:AppColors.warningDark,background:c==Condition.danger?AppColors.dangerPale:AppColors.warningPale),
      const SizedBox(height:16),Text(event.title,style:txt(17,weight:FontWeight.w600)),const SizedBox(height:12),
      LabelValue(label:'Waktu',value:event.longDate),
      LabelValue(label:'Jenis',value:'Status ${c.chipLabel}'),
      const LabelValue(label:'Lokasi',value:'NODE-01 · Lab STI 801'),
      Text('Pesan',style:txt(11,color:AppColors.muted)),const SizedBox(height:4),Text(event.message,style:txt(12,weight:FontWeight.w500,height:1.55)),
    ])),
    if(!isGuest && c==Condition.danger) ...[const SizedBox(height:12),AppCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Respons Sistem',style:txt(13,weight:FontWeight.w600)),const SizedBox(height:9),
      for(final item in ['Alarm buzzer aktif selama kondisi Bahaya','Relay memutus suplai listrik','Water spray aktif selama kondisi Bahaya'])
        Padding(padding:const EdgeInsets.only(bottom:6),child:Row(children:[const FigmaIcon('safe_check',size:16,color:AppColors.safe),const SizedBox(width:8),Expanded(child:Text(item,style:txt(10,color:AppColors.secondary)))])),
    ]))],
    const SizedBox(height:13),PrimaryButton(label:isGuest?'Kembali ke Dashboard':'Kembali ke Daftar',outline:true,onPressed:()=>isGuest?Navigator.popUntil(context,(route)=>route.isFirst):Navigator.pop(context)),
  ])));}
}

Future<void> showStatusPopup(BuildContext context,{required AppState state,required Condition condition}) async {
  if(condition!=Condition.warning && condition!=Condition.danger)return;

  final snapshot=state.snapshot;
  final matchingEvents=state.events.where((event)=>event.condition==condition).toList();
  final detail=matchingEvents.isNotEmpty?matchingEvents.first:AlertEvent(
    id:'live-${DateTime.now().millisecondsSinceEpoch}',
    condition:condition,
    title:'Status ${condition.chipLabel} – ${snapshot.nodeId}',
    summary:condition==Condition.warning
        ?'Kondisi Waspada terkonfirmasi pada ${snapshot.nodeId}.'
        :'Kondisi Bahaya terkonfirmasi pada ${snapshot.nodeId}.',
    when:snapshot.lastSeen,
    longDate:snapshot.lastSeen,
    message:condition==Condition.warning
        ?'Kondisi Waspada terkonfirmasi. Segera periksa lokasi.'
        :'Kondisi Bahaya terkonfirmasi. Respons otomatis sistem telah dijalankan.',
    smoke:snapshot.smoke,
    temperature:snapshot.temperature,
    flame:snapshot.flame,
  );

  final smokeText=snapshot.smoke==null?'—':'${snapshot.smoke} ppm';
  final tempText=snapshot.temperature==null?'—':'${snapshot.temperature!.toStringAsFixed(1)} °C';
  final flameText=snapshot.flame==null?'—':snapshot.flame!?'Terdeteksi':'Tidak ada';
  final message=condition==Condition.warning
      ?'Kondisi Waspada terkonfirmasi berdasarkan pembacaan sensor terbaru. Segera periksa lokasi.'
      :'Kondisi Bahaya terkonfirmasi. Alarm, pemutus listrik, dan water spray aktif sesuai respons sistem.';

  await showDialog<void>(context:context,barrierDismissible:true,builder:(dialogContext)=>Dialog(
      backgroundColor:AppColors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(22)),
      insetPadding:const EdgeInsets.symmetric(horizontal:36),child:Padding(padding:const EdgeInsets.fromLTRB(20,23,20,15),child:Column(mainAxisSize:MainAxisSize.min,children:[
    RoundIcon(icon:condition.icon,color:condition.accent,background:condition==Condition.warning?AppColors.warningPale:AppColors.dangerPale,size:62),
    const SizedBox(height:14),Text('Status ${condition.chipLabel}',style:txt(19,weight:FontWeight.w600)),const SizedBox(height:13),
    Text(message,textAlign:TextAlign.center,style:txt(11,color:AppColors.secondary,height:1.6)),
    const SizedBox(height:12),AppCard(color:AppColors.background,borderColor:AppColors.background,padding:const EdgeInsets.symmetric(vertical:9,horizontal:4),child:Row(children:[
      for(final pair in [('Asap',smokeText),('Suhu',tempText),('Api',flameText)])
        Expanded(child:Column(children:[Text(pair.$1,style:txt(10,color:AppColors.muted)),const SizedBox(height:3),FittedBox(child:Text(pair.$2,style:txt(11,weight:FontWeight.w600,color:condition==Condition.warning?AppColors.warningDark:AppColors.dangerDark)))])),
    ])),
    const SizedBox(height:10),Text('${snapshot.nodeId} · ${snapshot.location} · ${snapshot.lastSeen}',style:txt(10,color:AppColors.muted)),
    const SizedBox(height:14),PrimaryButton(label:'Lihat Detail',red:condition==Condition.danger,onPressed:(){Navigator.pop(dialogContext);Navigator.of(context).push(MaterialPageRoute(builder:(_)=>NotificationDetailPage(event:detail,isGuest:state.isGuest)));}),
    const SizedBox(height:8),TextButton(onPressed:()=>Navigator.pop(dialogContext),child:Text('Tutup',style:txt(12,weight:FontWeight.w500,color:AppColors.blue))),
  ]))));
}
