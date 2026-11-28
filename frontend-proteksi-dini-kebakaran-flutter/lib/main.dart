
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
import 'screens/splash.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor:AppColors.background,
    statusBarIconBrightness:Brightness.dark,
    systemNavigationBarColor:AppColors.white,
    systemNavigationBarIconBrightness:Brightness.dark,
  ));

  runApp(const FireProtectionApp());
}

class FireProtectionApp extends StatefulWidget {
  const FireProtectionApp({super.key});
  @override State<FireProtectionApp> createState()=>_FireProtectionAppState();
}

class _FireProtectionAppState extends State<FireProtectionApp>{
  AppState? _state;

  late final Future<void> _startup;

  @override
  void initState(){
    super.initState();
    _startup = _initializeApp();
  }

  // Melakukan inisialisasi sistem selama splash screen ditampilkan.
  Future<void> _initializeApp() async {
    final minimumSplash = Future<void>.delayed(
      const Duration(milliseconds: 1000),
    );

    // Menjalankan inisialisasi Supabase dan auto-discovery
    // secara bersamaan untuk mempercepat startup aplikasi.
    await Future.wait<void>([
      if (SupabaseConfig.isConfigured)
        Supabase.initialize(
          url: SupabaseConfig.url,
          publishableKey: SupabaseConfig.anonKey,
        ).then<void>((_) {}),

      ApiService.initializeBaseUrl(),
    ]);

    if (!mounted) return;

    // Membuat state aplikasi setelah inisialisasi layanan selesai.
    final state = AppState();
    _state = state;

    // Memeriksa sesi autentikasi pengguna.
    if(SupabaseConfig.isConfigured){
      state.initializeAuth();
    }else{
      state.authReady=true;
    }

    // Memastikan splash screen tampil minimal 1 detik.
    await minimumSplash;
  }

  @override
  void dispose(){
    _state?.dispose();
    super.dispose();
  }

  @override Widget build(BuildContext context)=>MaterialApp(
    debugShowCheckedModeBanner:false,
    title:'Proteksi Dini Kebakaran',
    theme:appTheme(),

    home:FutureBuilder<void>(
      future:_startup,
      builder:(context,snapshot){

        final state = _state;

        return AnimatedBuilder(
          animation:Listenable.merge([state]),
          builder:(context,_){

            // Menampilkan splash selama proses inisialisasi.
            Widget page = const SplashPage();

            // Menampilkan pesan jika inisialisasi aplikasi gagal.
            if(snapshot.hasError){
              page = const Scaffold(
                body:Center(
                  child:Padding(
                    padding:EdgeInsets.all(24),
                    child:Text(
                      'Gagal menginisialisasi aplikasi. '
                          'Silakan buka ulang aplikasi.',
                      textAlign:TextAlign.center,
                    ),
                  ),
                ),
              );
            }

            // Menentukan halaman setelah inisialisasi selesai.
            else if(
            snapshot.connectionState == ConnectionState.done &&
                state != null
            ){
              if(!SupabaseConfig.isConfigured){
                page = const _SupabaseSetupPage();
              }
              else if(state.authReady){
                page = KeyedSubtree(
                  key:const ValueKey('app-ready'),
                  child:state.role==null
                      ?AuthPage(state:state)
                      :_HomeShell(state:state),
                );
              }
            }

            // Memberikan transisi halus dari splash screen
            // menuju halaman aplikasi tanpa mengulang animasi
            // ketika pengguna berpindah menu.
            return AnimatedSwitcher(
              duration:const Duration(milliseconds:400),
              switchInCurve:Curves.easeInOut,
              switchOutCurve:Curves.easeInOut,
              transitionBuilder:(child,animation){
                return FadeTransition(
                  opacity:animation,
                  child:child,
                );
              },
              child:page,
            );
          },
        );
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
