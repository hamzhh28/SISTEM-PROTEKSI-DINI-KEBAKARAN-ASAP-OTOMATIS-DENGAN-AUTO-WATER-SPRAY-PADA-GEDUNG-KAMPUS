import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/design.dart';
import 'core/supabase_config.dart';
import 'data/app_state.dart';
import 'services/api_service.dart';
import 'screens/auth.dart';
import 'screens/dashboard.dart';
import 'screens/history.dart';
import 'screens/notifications.dart';
import 'screens/profile.dart';
import 'widgets/ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor:AppColors.background,
    statusBarIconBrightness:Brightness.dark,
    systemNavigationBarColor:AppColors.white,
    systemNavigationBarIconBrightness:Brightness.dark,
  ));

  if (SupabaseConfig.isConfigured) {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      anonKey: SupabaseConfig.anonKey,
    );
  }

  await ApiService.initializeBaseUrl();

  runApp(const FireProtectionApp());
}

class FireProtectionApp extends StatefulWidget {
  const FireProtectionApp({super.key});
  @override State<FireProtectionApp> createState()=>_FireProtectionAppState();
}

class _FireProtectionAppState extends State<FireProtectionApp>{
  final AppState state=AppState();

  @override
  void initState(){
    super.initState();
    if(SupabaseConfig.isConfigured){
      state.initializeAuth();
    }else{
      state.authReady=true;
    }
  }

  @override void dispose(){state.dispose();super.dispose();}

  @override Widget build(BuildContext context)=>MaterialApp(
    debugShowCheckedModeBanner:false,
    title:'Proteksi Dini Kebakaran',
    theme:appTheme(),
    home:!SupabaseConfig.isConfigured
        ?const _SupabaseSetupPage()
        :AnimatedBuilder(
            animation:state,
            builder:(context,_){
              if(!state.authReady){
                return const Scaffold(
                  body:Center(child:CircularProgressIndicator()),
                );
              }
              return state.role==null
                  ?AuthPage(state:state)
                  :_HomeShell(state:state);
            },
          ),
  );
}

class _SupabaseSetupPage extends StatelessWidget {
  const _SupabaseSetupPage();
  @override Widget build(BuildContext context)=>Scaffold(
    body:SafeArea(
      child:Padding(
        padding:const EdgeInsets.all(24),
        child:Center(
          child:Column(
            mainAxisSize:MainAxisSize.min,
            children:[
              const RoundIcon(icon:Icons.settings_outlined,size:58),
              const SizedBox(height:16),
              Text('Konfigurasi Supabase belum tersedia',style:txt(17,weight:FontWeight.w600),textAlign:TextAlign.center),
              const SizedBox(height:10),
              Text('Jalankan Flutter dengan SUPABASE_URL dan SUPABASE_ANON_KEY melalui --dart-define agar autentikasi dapat digunakan.',style:txt(11,color:AppColors.secondary,height:1.5),textAlign:TextAlign.center),
            ],
          ),
        ),
      ),
    ),
  );
}

class _HomeShell extends StatelessWidget {
  const _HomeShell({required this.state});
  final AppState state;
  @override Widget build(BuildContext context){
    final guest=state.isGuest;
    final pages=<Widget>[
      DashboardPage(
        state:state,
        onNotifications:guest
            ?()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>Scaffold(body:SafeArea(child:NotificationPage(state:state,onBack:()=>Navigator.pop(context))))))
            :()=>state.setTab(2),
        onExit:()=>state.logout(),
      ),
      HistoryPage(state:state),
      NotificationPage(state:state),
      ProfilePage(state:state),
    ];
    return Scaffold(
      body:SafeArea(child:guest?pages[0]:pages[state.tab]),
      bottomNavigationBar:guest?null:SafeArea(
        top:false,
        child:Container(
          height:68,
          decoration:const BoxDecoration(color:AppColors.white,border:Border(top:BorderSide(color:AppColors.border))),
          child:Row(children:[
            _navItem(0,'home','Beranda'),
            _navItem(1,'history','Histori'),
            _navItem(2,'bell','Notifikasi'),
            _navItem(3,'profile','Profil'),
          ]),
        ),
      ),
    );
  }

  Widget _navItem(int index,String iconName,String label){
    final selected=state.tab==index;
    return Expanded(child:InkWell(onTap:()=>state.setTab(index),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[FigmaIcon(selected ? 'nav_${iconName}_active' : 'nav_${iconName}_inactive',size:23),const SizedBox(height:3),Text(label,style:txt(10,color:selected?AppColors.blue:AppColors.muted))])));
  }
}
