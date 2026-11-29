
import 'package:flutter/material.dart';
import '../core/design.dart';
import '../data/app_state.dart';
import '../models/models.dart';
import '../widgets/ui.dart';

class UserManagementPage extends StatefulWidget {
  const UserManagementPage({super.key,required this.state});
  final AppState state;
  @override State<UserManagementPage> createState()=>_UserManagementPageState();
}

class _UserManagementPageState extends State<UserManagementPage> {
  @override
  void initState(){
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_)=>widget.state.loadUsers());
  }

  @override
  Widget build(BuildContext context)=>AnimatedBuilder(
    animation:widget.state,
    builder:(context,_){
      final state=widget.state;
      return Scaffold(body:SafeArea(child:ListView(padding:pagePadding.copyWith(top:12,bottom:30),children:[
        PageHeader(title:'Kelola Pengguna',onBack:()=>Navigator.pop(context)),
        if(state.usersBusy && state.users.isEmpty)
          const Padding(padding:EdgeInsets.symmetric(vertical:32),child:Center(child:CircularProgressIndicator()))
        else ...[
          Text('${state.users.length} pengguna terdaftar',style:txt(11,color:AppColors.muted)),
          if(state.userManagementError!=null)...[
            const SizedBox(height:8),
            Text(state.userManagementError!,style:txt(10,color:AppColors.danger)),
          ],
          const SizedBox(height:12),
          ...state.users.map((u)=>Padding(padding:const EdgeInsets.only(bottom:9),child:AppCard(padding:const EdgeInsets.symmetric(horizontal:10,vertical:12),child:Row(children:[
            CircleAvatar(radius:19,backgroundColor:AppColors.bluePale,child:Text(initials(u.name),style:txt(10,weight:FontWeight.w600,color:AppColors.blue))),const SizedBox(width:10),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(u.name,overflow:TextOverflow.ellipsis,style:txt(11,weight:FontWeight.w600)),Text(u.email,overflow:TextOverflow.ellipsis,style:txt(9,color:AppColors.muted)),const SizedBox(height:5),Wrap(spacing:5,children:[RoleChip(role:u.role),StatusPill(label:u.active?'Aktif':'Nonaktif',color:u.active?AppColors.safeDark:AppColors.offline,background:u.active?AppColors.safePale:AppColors.offlinePale)])])),
            InkWell(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>UserFormPage(state:state,user:u))),child:const RoundIcon(icon:Icons.edit_outlined,size:31,color:AppColors.secondary,background:AppColors.background)),const SizedBox(width:5),
            InkWell(onTap:()=>_askDelete(context,u),child:const RoundIcon(icon:Icons.delete_outline,size:31,color:AppColors.danger,background:AppColors.dangerPale)),
          ])))),
          const SizedBox(height:6),
          PrimaryButton(label:'Tambah Pengguna',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>UserFormPage(state:state)))),
        ],
      ])));
    },
  );

  Future<void> _askDelete(BuildContext context,ManagedUser u) async{
    if(u.id==widget.state.currentUserId){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Akun yang sedang digunakan tidak dapat dihapus.')));
      return;
    }
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>Dialog(backgroundColor:AppColors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18)),child:Padding(padding:const EdgeInsets.all(19),child:Column(mainAxisSize:MainAxisSize.min,children:[
      const RoundIcon(icon:Icons.delete_outline,color:AppColors.danger,background:AppColors.dangerPale,size:55),const SizedBox(height:13),Text('Hapus pengguna?',style:txt(16,weight:FontWeight.w600)),const SizedBox(height:9),Text('Akun ${u.name} akan dihapus dari Supabase Auth dan User Profile.',textAlign:TextAlign.center,style:txt(11,color:AppColors.secondary)),const SizedBox(height:18),Row(children:[Expanded(child:PrimaryButton(label:'Batal',outline:true,onPressed:()=>Navigator.pop(ctx,false))),const SizedBox(width:8),Expanded(child:PrimaryButton(label:'Hapus',red:true,onPressed:()=>Navigator.pop(ctx,true)))]),
    ]))));
    if(yes!=true)return;
    final error=await widget.state.removeUser(u.id);
    if(!mounted)return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(error??'Pengguna berhasil dihapus.')));
  }
}

class UserFormPage extends StatefulWidget {
  const UserFormPage({super.key,required this.state,this.user});
  final AppState state;
  final ManagedUser? user;
  @override State<UserFormPage> createState()=>_UserFormPageState();
}

class _UserFormPageState extends State<UserFormPage> {
  final keyForm=GlobalKey<FormState>();
  late final TextEditingController nameCtrl=TextEditingController(text:widget.user?.name??'');
  late final TextEditingController emailCtrl=TextEditingController(text:widget.user?.email??'');
  final TextEditingController passwordCtrl=TextEditingController();
  late UserRole role=widget.user?.role??UserRole.laboran;
  late bool active=widget.user?.active??true;
  bool saving=false;

  // Mengatur visibilitas kata sandi pengguna baru.
  bool obscurePassword=true;

  @override void dispose(){nameCtrl.dispose();emailCtrl.dispose();passwordCtrl.dispose();super.dispose();}

  @override Widget build(BuildContext context){
    final editing=widget.user!=null;
    final editingSelf=widget.user?.id==widget.state.currentUserId;
    return Scaffold(body:SafeArea(child:ListView(padding:pagePadding.copyWith(top:12,bottom:25),children:[
      PageHeader(title:editing?'Edit Pengguna':'Tambah Pengguna',onBack:()=>Navigator.pop(context)),
      Form(key:keyForm,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Nama Lengkap',style:txt(12,color:AppColors.secondary)),const SizedBox(height:7),
        TextFormField(controller:nameCtrl,enabled:!saving,style:txt(12),decoration:const InputDecoration(hintText:'Masukkan nama lengkap'),validator:(v)=>(v==null||v.trim().length<3)?'Nama minimal 3 karakter':null),const SizedBox(height:18),
        Text('Email',style:txt(12,color:AppColors.secondary)),const SizedBox(height:7),
        TextFormField(controller:emailCtrl,enabled:!saving,keyboardType:TextInputType.emailAddress,style:txt(12),decoration:const InputDecoration(hintText:'nama@email.com'),validator:(v)=>(v==null||!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()))?'Masukkan email yang valid':null),

        if(!editing)...[
          const SizedBox(height:18),
          Text('Kata Sandi Awal',style:txt(12,color:AppColors.secondary)),
          const SizedBox(height:7),

          // Kolom kata sandi awal dengan fitur tampilkan dan sembunyikan.
          TextFormField(
            controller:passwordCtrl,
            enabled:!saving,
            obscureText:obscurePassword,
            style:txt(12),
            decoration:InputDecoration(
              hintText:'Minimal 8 karakter',
              suffixIcon:IconButton(
                icon:Icon(
                  obscurePassword
                      ?Icons.visibility_outlined
                      :Icons.visibility_off_outlined,
                  color:AppColors.muted,
                  size:20,
                ),
                tooltip:obscurePassword
                    ?'Tampilkan kata sandi'
                    :'Sembunyikan kata sandi',
                onPressed:saving
                    ?null
                    :()=>setState((){
                  obscurePassword=!obscurePassword;
                }),
              ),
            ),
            validator:(v)=>(v==null||v.length<8)
                ?'Kata sandi minimal 8 karakter'
                :null,
          ),
        ],

        const SizedBox(height:18),
        Text('Hak Akses',style:txt(12,color:AppColors.secondary)),const SizedBox(height:9),Row(children:[
          for(final candidate in [UserRole.admin,UserRole.laboran])Padding(padding:const EdgeInsets.only(right:10),child:ChoiceChip(label:Text(candidate==UserRole.admin?'Administrator':'Laboran'),selected:role==candidate,showCheckmark:false,selectedColor:AppColors.blue,backgroundColor:AppColors.white,side:BorderSide(color:role==candidate?AppColors.blue:AppColors.border),labelStyle:txt(11,color:role==candidate?AppColors.white:AppColors.secondary),onSelected:saving?null:(_)=>setState(()=>role=candidate))),
        ]),
        const SizedBox(height:15),
        Row(children:[Expanded(child:Text('Akun aktif',style:txt(12,weight:FontWeight.w500))),Switch(value:active,activeThumbColor:AppColors.white,activeTrackColor:AppColors.blue,onChanged:saving||editingSelf?null:(v)=>setState(()=>active=v))]),
        if(editingSelf)Text('Akun yang sedang digunakan tidak dapat dinonaktifkan.',style:txt(9,color:AppColors.muted)),
        const SizedBox(height:14),
        PrimaryButton(label:saving?'Menyimpan...':(editing?'Simpan Perubahan':'Tambah Pengguna'),onPressed:saving?null:_save),
        if(editing && !editingSelf)...[const SizedBox(height:12),Center(child:TextButton(onPressed:saving?null:()=>_deleteSelf(context),child:Text('Hapus Pengguna',style:txt(12,color:AppColors.danger))))],
      ])),
    ])));
  }

  Future<void> _save() async{
    if(!keyForm.currentState!.validate())return;
    setState(()=>saving=true);
    final name=nameCtrl.text.trim(),email=emailCtrl.text.trim();
    String? error;

    if(widget.user!=null){
      final user=ManagedUser(id:widget.user!.id,name:name,email:email,role:role,active:active);
      error=await widget.state.editUser(user);
    }else{
      error=await widget.state.addUser(name:name,email:email,password:passwordCtrl.text,role:role,active:active);
    }

    if(!mounted)return;
    setState(()=>saving=false);
    if(error!=null){
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(error)));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.user!=null?'Data pengguna berhasil diperbarui.':'Pengguna berhasil ditambahkan.')));
    Navigator.pop(context);
  }

  Future<void> _deleteSelf(BuildContext context) async{
    if(widget.user==null || widget.user!.id==widget.state.currentUserId)return;
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Hapus pengguna?'),content:Text('Hapus ${widget.user!.name} dari akun terdaftar?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Batal')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Hapus'))]));
    if(yes!=true)return;
    final error=await widget.state.removeUser(widget.user!.id);
    if(!mounted)return;
    if(error!=null){
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(error)));
      return;
    }
    Navigator.pop(context);
  }
}
