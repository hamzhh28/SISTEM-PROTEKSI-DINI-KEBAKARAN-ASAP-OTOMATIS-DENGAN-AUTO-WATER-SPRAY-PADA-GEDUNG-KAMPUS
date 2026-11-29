
import 'package:flutter/material.dart';
import '../core/design.dart';
import '../data/app_state.dart';
import '../models/models.dart';
import '../widgets/ui.dart';
import 'notifications.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key,required this.state,this.onNotifications,this.onExit});
  final AppState state;
  final VoidCallback? onNotifications;
  final VoidCallback? onExit;
  @override State<DashboardPage> createState()=>_DashboardPageState();
}
class _DashboardPageState extends State<DashboardPage> {
  @override void initState(){super.initState();_schedulePopup();}
  @override void didUpdateWidget(covariant DashboardPage oldWidget){super.didUpdateWidget(oldWidget);_schedulePopup();}
  void _schedulePopup(){
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(!mounted)return;
      final state=widget.state;
      if((state.condition==Condition.warning || state.condition==Condition.danger)&&!state.popupShown){
        state.markPopupShown();showStatusPopup(context,state:state,condition:state.condition);
      }
    });
  }
  @override Widget build(BuildContext context){
    final state=widget.state;final s=state.snapshot;
    return ListView(padding:pagePadding.copyWith(top:12,bottom:22),children:[
      PageHeader(title:'Monitoring',trailing:Row(mainAxisSize:MainAxisSize.min,children:[
        InkWell(onTap:widget.onNotifications,borderRadius:BorderRadius.circular(30),child:Stack(children:[Container(width:38,height:38,decoration:BoxDecoration(color:AppColors.white,border:Border.all(color:AppColors.border),shape:BoxShape.circle),child:const Center(child:FigmaIcon('header_bell_alert',size:22))),Positioned(right:6,top:5,child:Container(width:7,height:7,decoration:const BoxDecoration(color:AppColors.danger,shape:BoxShape.circle)))])),
      ])),
      if(state.isGuest)...[
        AppCard(color:AppColors.bluePale,borderColor:AppColors.bluePale,padding:const EdgeInsets.symmetric(horizontal:12,vertical:10),child:Row(children:[const FigmaIcon('info',size:17),const SizedBox(width:8),Expanded(child:Text('Mode Tamu · monitoring status dan sensor',style:txt(11,color:AppColors.blue)))])),
        const SizedBox(height:12),
        _GuestStatus(snapshot:s),const SizedBox(height:12),

        // Menampilkan pembacaan sensor untuk pengguna Guest.
        const SectionHeading('Pembacaan Sensor'),

        Row(children:[
          Expanded(child:SensorCard(
            label:'Asap',
            value:s.condition==Condition.offline||s.smoke==null
                ?'—'
                :'${s.smoke} ppm',
            status:s.condition==Condition.offline||s.smoke==null
                ?'Offline'
                :s.smoke!>=350
                ?'Bahaya'
                :s.smoke!>=200
                ?'Waspada'
                :'Normal',
            kind:SensorKind.smoke,
          )),

          const SizedBox(width:8),

          Expanded(child:SensorCard(
            label:'Suhu',
            value:s.condition==Condition.offline||s.temperature==null
                ?'—'
                :'${s.temperature!.toStringAsFixed(1)} °C',
            status:s.condition==Condition.offline||s.temperature==null
                ?'Offline'
                :s.temperature!>=40
                ?'Bahaya'
                :s.temperature!>=34
                ?'Waspada'
                :'Normal',
            kind:SensorKind.temperature,
          )),

          const SizedBox(width:8),

          Expanded(child:SensorCard(
            label:'Api',
            value:s.condition==Condition.offline||s.flame==null
                ?'—'
                :s.flame!
                ?'Terdeteksi'
                :'Tidak ada',
            status:s.condition==Condition.offline||s.flame==null
                ?'Offline'
                :s.flame!
                ?'Waspada'
                :'Normal',
            kind:SensorKind.flame,
          )),
        ]),

        const SizedBox(height:12),

        AppCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Arti Status',style:txt(15,weight:FontWeight.w600)),const SizedBox(height:13),
          _statusMeaning('Aman','Kondisi normal',AppColors.safe),const SizedBox(height:9),
          _statusMeaning('Waspada','Ada indikasi, harap waspada',AppColors.warning),const SizedBox(height:9),
          _statusMeaning('Bahaya','Segera menjauh dari area',AppColors.danger),
        ])),const SizedBox(height:16),Center(child:TextButton(onPressed:widget.onExit,child:Text('Keluar Aplikasi',style:txt(13,weight:FontWeight.w500,color:AppColors.blue))))
      ] else ...[
        _RegisteredStatus(snapshot:s),
        const SizedBox(height:12),
        Row(children:[
          Expanded(child:SensorCard(label:'Asap',value:s.smoke==null?'—':'${s.smoke} ppm',status:s.condition==Condition.offline||s.smoke==null?'Offline':s.smoke!>=350?'Bahaya':s.smoke!>=200?'Waspada':'Normal',kind:SensorKind.smoke)),
          const SizedBox(width:8),Expanded(child:SensorCard(label:'Suhu',value:s.temperature==null?'—':'${s.temperature!.toStringAsFixed(1)} °C',status:s.condition==Condition.offline||s.temperature==null?'Offline':s.temperature!>=40?'Bahaya':s.temperature!>=34?'Waspada':'Normal',kind:SensorKind.temperature)),
          const SizedBox(width:8),Expanded(child:SensorCard(label:'Api',value:s.flame==null?'—':s.flame!?'Terdeteksi':'Tidak ada',status:s.flame==null?'Offline':s.flame!?'Waspada':'Normal',kind:SensorKind.flame)),
        ]),
        const SizedBox(height:14),
        const SectionHeading('Status Aktuator'),
        AppCard(padding:EdgeInsets.zero,child:Column(children:[
          _actuatorRow(Icons.volume_up_outlined,'Alarm Buzzer','Peringatan suara',s.buzzer==null?'N/A':s.buzzer!?'Aktif':'Nonaktif',s.buzzer==true?Condition.danger:Condition.safe,edge:0),
          const Divider(height:1),_actuatorRow(Icons.bolt_outlined,'Relay Pemutus Listrik','Pemutus suplai listrik',s.relayConnected==null?'N/A':s.relayConnected!?'Terhubung':'Terputus',s.relayConnected==false?Condition.danger:Condition.safe,edge:1),
          const Divider(height:1),_actuatorRow(Icons.water_drop_outlined,'Water Spray','Mini pump & nozzle',s.spray==null?'N/A':s.spray!?'Aktif':'Nonaktif',s.spray==true?Condition.danger:Condition.safe,edge:2),
        ])),
        const SizedBox(height:12),
        AppCard(child:Row(children:[
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Status Node',style:txt(11,color:AppColors.muted)),const SizedBox(height:5),StatusPill(label:s.condition==Condition.offline?'Tidak Terhubung':'Online',color:s.condition==Condition.offline?AppColors.offline:AppColors.safeDark,background:s.condition==Condition.offline?AppColors.offlinePale:AppColors.safePale)])),
          Column(crossAxisAlignment:CrossAxisAlignment.end,children:[Text('Last Seen',style:txt(11,color:AppColors.muted)),const SizedBox(height:5),Text(s.lastSeen,style:txt(12,weight:FontWeight.w500))]),
        ])),
      ],
    ]);
  }
  Widget _statusMeaning(String title,String message,Color color)=>Row(children:[Container(width:11,height:11,decoration:BoxDecoration(color:color,shape:BoxShape.circle)),const SizedBox(width:10),Text(title,style:txt(12,weight:FontWeight.w500)),const SizedBox(width:8),Expanded(child:Text(message,style:txt(11,color:AppColors.secondary)))]);
  Widget _actuatorRow(IconData icon,String name,String subtitle,String value,Condition c,{required int edge}){
    final offline=value=='N/A';final isNeutral=value=='Nonaktif';
    final chipColor=offline||isNeutral?AppColors.offline:c==Condition.danger?AppColors.danger:AppColors.safe;
    final chipBackground=offline||isNeutral?AppColors.offlinePale:c==Condition.danger?AppColors.dangerPale:AppColors.safePale;
    return Padding(padding:const EdgeInsets.symmetric(horizontal:13,vertical:11),child:Row(children:[RoundIcon(icon:icon,size:35),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(name,style:txt(12,weight:FontWeight.w500)),Text(subtitle,style:txt(10,color:AppColors.muted))])),StatusPill(label:value,color:chipColor,background:chipBackground)]));
  }
}

class _RegisteredStatus extends StatelessWidget {
  const _RegisteredStatus({required this.snapshot});
  final NodeSnapshot snapshot;

  @override Widget build(BuildContext context){
    final c=snapshot.condition;
    final danger=c==Condition.danger;
    final accent=danger?AppColors.white:c==Condition.safe?AppColors.safeDark:c==Condition.warning?AppColors.warningDark:AppColors.secondary;

    return Container(width:double.infinity,padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:c.pale,borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        RoundIcon(icon:c.icon,color:danger?AppColors.danger:c.accent,background:AppColors.white,size:42),
        const SizedBox(width:12),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Status Sistem',style:txt(11,color:accent)), Text(c.title,style:txt(24,weight:FontWeight.w700,color:accent,height:1.15)),
          Text(switch(c){Condition.safe=>'Semua parameter dalam batas normal.',Condition.warning=>'Terdapat indikasi kondisi tidak normal. Periksa lokasi.',Condition.danger=>'Kondisi Bahaya terkonfirmasi. Respons otomatis aktif.',Condition.offline=>'Node tidak mengirim data.'},style:txt(11,color:accent)),
        ])),
      ]),
      const SizedBox(height:11),Text('${snapshot.nodeId} · ${snapshot.location}',style:txt(10,color:accent)),const SizedBox(height:9),Row(children:[FigmaIcon('nav_history_inactive',size:15,color:accent),const SizedBox(width:5),Expanded(child:Text('Pembaruan terakhir: ${snapshot.lastSeen}',style:txt(10,color:accent)))]),
    ]));
  }
}

class _GuestStatus extends StatelessWidget {
  const _GuestStatus({required this.snapshot});
  final NodeSnapshot snapshot;
  @override Widget build(BuildContext context){
    final c=snapshot.condition;
    final danger=c==Condition.danger;
    final tColor=danger?AppColors.white:c==Condition.warning?AppColors.warningDark:c==Condition.safe?AppColors.safeDark:AppColors.secondary;

    // Memastikan warna waktu pembaruan terlihat pada latar putih.
    final updateColor=danger?AppColors.danger:tColor;

    return Container(width:double.infinity,padding:const EdgeInsets.fromLTRB(16,25,16,23),decoration:BoxDecoration(color:c==Condition.danger?AppColors.danger:c==Condition.warning?AppColors.warningPale:c.pale,borderRadius:BorderRadius.circular(20)),child:Column(children:[
      RoundIcon(icon:c.icon,color:c.accent,background:AppColors.white,size:78),
      const SizedBox(height:13),
      Text('Status Sistem',style:txt(13,color:tColor)),
      const SizedBox(height:7),

      // Menampilkan teks status dengan perataan tengah.
      Text(
        c.title,
        textAlign:TextAlign.center,
        style:txt(32,weight:FontWeight.w700,color:tColor),
      ),

      const SizedBox(height:12),
      Text(switch(c){Condition.safe=>'Semua parameter dalam batas normal.',Condition.warning=>'Ada indikasi kondisi tidak normal. Harap waspada.',Condition.danger=>'Kondisi Bahaya terkonfirmasi. Segera menjauh dari area.',Condition.offline=>'Node tidak mengirim data.'},textAlign:TextAlign.center,style:txt(12,color:tColor,height:1.55)),

      const SizedBox(height:13),
      Container(
        padding:const EdgeInsets.symmetric(horizontal:12,vertical:9),
        decoration:BoxDecoration(color:AppColors.white,borderRadius:BorderRadius.circular(25)),
        child:Row(
          mainAxisSize:MainAxisSize.min,
          children:[
            FigmaIcon('nav_history_inactive',color:updateColor,size:15),
            const SizedBox(width:5),
            Text(
              'Pembaruan terakhir: ${snapshot.lastSeen}',
              style:txt(10,color:updateColor),
            ),
          ],
        ),
      ),

      const SizedBox(height:15),Text('${snapshot.nodeId} · ${snapshot.location}',style:txt(10,color:tColor)),
    ]));
  }
}

class SensorCard extends StatelessWidget {
  const SensorCard({super.key,required this.label,required this.value,required this.status,required this.kind});
  final String label,value,status;
  final SensorKind kind;
  @override Widget build(BuildContext context){
    final danger=status=='Bahaya',warning=status=='Waspada',offline=status=='Offline';
    final active=danger?AppColors.danger:warning?AppColors.warning:offline?AppColors.offline:AppColors.safe;
    final pale=danger?AppColors.dangerPale:warning?AppColors.warningPale:offline?AppColors.offlinePale:AppColors.safePale;
    final icon=switch(kind){SensorKind.smoke=>Icons.air_rounded,SensorKind.temperature=>Icons.thermostat_rounded,SensorKind.flame=>Icons.local_fire_department_outlined};
    return AppCard(padding:const EdgeInsets.fromLTRB(10,10,6,10),borderColor:danger?AppColors.danger:AppColors.border,color:danger?AppColors.dangerPale:AppColors.white,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      RoundIcon(icon:icon,color:active,background:pale,size:33),const SizedBox(height:8),Text(label,style:txt(11,color:AppColors.secondary)),const SizedBox(height:5),FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerLeft,child:Text(value,style:txt(value.length>9?12:15,weight:FontWeight.w600))),const SizedBox(height:6),Text(status,style:txt(10,color:active)),
    ]));
  }
}
