
import 'package:flutter/material.dart';
import '../core/design.dart';
import '../data/app_state.dart';
import '../widgets/ui.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({super.key,required this.state});
  final AppState state;
  @override State<AuthPage> createState()=>_AuthPageState();
}

class _AuthPageState extends State<AuthPage>{
  final email=TextEditingController(),password=TextEditingController();
  String? error;

  // Mengatur visibilitas kata sandi.
  bool obscurePassword=true;

  @override void dispose(){email.dispose();password.dispose();super.dispose();}

  Future<void> login() async {
    if(widget.state.authBusy)return;
    final userEmail=email.text.trim();
    if(userEmail.isEmpty || password.text.isEmpty){
      setState(()=>error='Email dan kata sandi harus diisi.');
      return;
    }

    final result=await widget.state.loginWithCredentials(userEmail,password.text);
    if(!mounted)return;
    setState(()=>error=result);
  }

  @override Widget build(BuildContext context){
    final busy=widget.state.authBusy;
    return Scaffold(body:SafeArea(child:LayoutBuilder(builder:(context,box)=>SingleChildScrollView(child:ConstrainedBox(constraints:BoxConstraints(minHeight:box.maxHeight),child:Padding(padding:const EdgeInsets.symmetric(horizontal:24),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[

      const SizedBox(height:42),

      // Menampilkan logo aplikasi Early Fire.
      Center(
        child:Image.asset(
          'assets/images/app_icon.png',
          width:80,
          height:80,
          fit:BoxFit.contain,
        ),
      ),

      const SizedBox(height:12),Center(child:FittedBox(fit:BoxFit.scaleDown,child:Text('Proteksi Dini Kebakaran',style:txt(23,weight:FontWeight.w700)))),

      const SizedBox(height:8),

      // Menampilkan deskripsi fungsi aplikasi kepada pengguna.
      Text(
        'Memantau kondisi asap, suhu, dan deteksi api secara real-time untuk membantu mengetahui potensi kebakaran lebih dini.',
        textAlign:TextAlign.center,
        style:txt(10,color:AppColors.secondary,height:1.5),
      ),

      const SizedBox(height:39),Text('Email',style:txt(12,color:AppColors.secondary)),const SizedBox(height:7),TextField(controller:email,enabled:!busy,keyboardType:TextInputType.emailAddress,style:txt(13),onChanged:(_){if(error!=null)setState(()=>error=null);},decoration:const InputDecoration(hintText:'nama@email.com')),

      const SizedBox(height:16),
      Text('Kata Sandi',style:txt(12,color:AppColors.secondary)),
      const SizedBox(height:7),

      // Kolom kata sandi dengan fitur tampilkan dan sembunyikan.
      TextField(
        controller:password,
        enabled:!busy,
        obscureText:obscurePassword,
        style:txt(13),
        onSubmitted:(_)=>login(),
        onChanged:(_){
          if(error!=null)setState(()=>error=null);
        },
        decoration:InputDecoration(
          hintText:'••••••••',
          enabledBorder:error==null
              ?null
              :OutlineInputBorder(
            borderRadius:BorderRadius.circular(12),
            borderSide:const BorderSide(color:AppColors.danger),
          ),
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
            onPressed:busy
                ?null
                :()=>setState((){
              obscurePassword=!obscurePassword;
            }),
          ),
        ),
      ),

      if(error!=null)...[const SizedBox(height:6),Text(error!,style:txt(10,color:AppColors.danger))],
      const SizedBox(height:16),PrimaryButton(label:busy?'Memproses...':'Masuk',onPressed:busy?null:login),
      const SizedBox(height:19),Row(children:[const Expanded(child:Divider()),Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:Text('atau',style:txt(11,color:AppColors.muted))),const Expanded(child:Divider())]),
      const SizedBox(height:18),PrimaryButton(label:'Continue as Guest',outline:true,onPressed:busy?null:widget.state.guest),
      const SizedBox(height:18),Text('Laboran dan Administrator masuk menggunakan akun terdaftar. Pengguna umum dapat melanjutkan sebagai Guest.',textAlign:TextAlign.center,style:txt(10,color:AppColors.muted,height:1.5)),
      const SizedBox(height:6),Text('Lab STI · Universitas Negeri Jakarta',textAlign:TextAlign.center,style:txt(10,color:AppColors.muted)),const SizedBox(height:28),
    ])))))));
  }
}
