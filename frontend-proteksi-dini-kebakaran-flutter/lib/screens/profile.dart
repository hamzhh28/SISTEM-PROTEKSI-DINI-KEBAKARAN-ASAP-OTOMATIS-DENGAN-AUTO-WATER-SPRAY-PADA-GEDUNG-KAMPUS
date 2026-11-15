import 'package:flutter/material.dart';
import '../core/design.dart';
import '../data/app_state.dart';
import '../models/models.dart';
import '../widgets/ui.dart';
import 'admin.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key,required this.state});
  final AppState state;
  @override Widget build(BuildContext context)=>ListView(padding:pagePadding.copyWith(top:12,bottom:25),children:[
    const PageHeader(title:'Profil'),
    AppCard(child:Row(children:[CircleAvatar(radius:25,backgroundColor:AppColors.bluePale,child:Text(state.isAdmin?'AD':'LB',style:txt(13,weight:FontWeight.w600,color:AppColors.blue))),const SizedBox(width:12),Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(state.displayName,style:txt(13,weight:FontWeight.w600)),const SizedBox(height:5),RoleChip(role:state.role??UserRole.laboran)])])),
    const SizedBox(height:12),AppCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      LabelValue(label:'Nama',value:state.displayName),LabelValue(label:'Email',value:state.email),LabelValue(label:'Peran',value:state.isAdmin?'Administrator':'Laboran'),
      Text('Status Akun',style:txt(11,color:AppColors.muted)),const SizedBox(height:5),const StatusPill(label:'Aktif',color:AppColors.safeDark,background:AppColors.safePale),
    ])),
    if(state.isAdmin)...[const SizedBox(height:12),InkWell(borderRadius:BorderRadius.circular(16),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>UserManagementPage(state:state))),child:AppCard(padding:const EdgeInsets.symmetric(horizontal:13,vertical:16),child:Row(children:[const RoundIcon(icon:Icons.group_outlined,size:36),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Kelola Pengguna',style:txt(12,weight:FontWeight.w600)),Text('Tambah, edit, dan hapus pengguna',style:txt(10,color:AppColors.muted))])),const FigmaIcon('chevron_right',size:18,color:AppColors.muted)])))],
    const SizedBox(height:17),Center(child:TextButton(onPressed:()=>_confirmLogout(context),child:Text('Keluar (Logout)',style:txt(12,weight:FontWeight.w500,color:AppColors.danger)))),
  ]);
  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>Dialog(backgroundColor:AppColors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18)),child:Padding(padding:const EdgeInsets.fromLTRB(17,18,17,16),child:Column(mainAxisSize:MainAxisSize.min,children:[
      const RoundIcon(icon:Icons.logout_rounded,color:AppColors.danger,background:AppColors.dangerPale,size:58),const SizedBox(height:13),Text('Keluar dari akun?',style:txt(15,weight:FontWeight.w600)),const SizedBox(height:10),Text('Anda akan mengakhiri sesi ini dan kembali ke halaman login.',textAlign:TextAlign.center,style:txt(11,color:AppColors.secondary)),const SizedBox(height:17),Row(children:[Expanded(child:PrimaryButton(label:'Batal',outline:true,onPressed:()=>Navigator.pop(ctx,false))),const SizedBox(width:8),Expanded(child:PrimaryButton(label:'Keluar',red:true,onPressed:()=>Navigator.pop(ctx,true)))]),
    ]))));
    if(confirmed==true)await state.logout();
  }
}
