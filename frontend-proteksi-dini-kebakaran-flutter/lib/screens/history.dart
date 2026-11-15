import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../core/design.dart';
import '../data/app_state.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key,required this.state});
  final AppState state;
  @override State<HistoryPage> createState()=>_HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  HistoryPeriod period=HistoryPeriod.mingguan;
  SensorKind kind=SensorKind.temperature;
  int offset=0;

  HistoryResponse? _liveHistory;
  bool _loading=false;
  bool _loadFailed=false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.fetchHistory(period, kind, offset);
      if (!mounted) return;
      setState(() {
        _liveHistory = res;
        _loadFailed = false;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _liveHistory = null;
        _loadFailed = true;
        _loading = false;
      });
    }
  }

  String get dateLabel => _liveHistory?.dateLabel ?? switch(period){
    HistoryPeriod.harian=>'Hari ini',
    HistoryPeriod.mingguan=>'7 Hari Terakhir',
    HistoryPeriod.bulanan=>'Bulan Ini'
  };

  String get kindName=>switch(kind){SensorKind.smoke=>'Asap',SensorKind.temperature=>'Suhu',SensorKind.flame=>'Api'};

  @override Widget build(BuildContext context){
    final data = _liveHistory?.data;
    return ListView(padding:pagePadding.copyWith(top:12,bottom:24),children:[
      const PageHeader(title:'Histori'),
      Container(height:36,padding:const EdgeInsets.all(4),decoration:BoxDecoration(color:AppColors.offlinePale,borderRadius:BorderRadius.circular(10)),child:Row(children:[
        for(final item in HistoryPeriod.values)Expanded(child:GestureDetector(onTap:(){setState((){period=item;offset=0;});_loadHistory();},child:Container(alignment:Alignment.center,decoration:BoxDecoration(color:period==item?AppColors.white:Colors.transparent,borderRadius:BorderRadius.circular(7)),child:Text(switch(item){HistoryPeriod.harian=>'Harian',HistoryPeriod.mingguan=>'Mingguan',HistoryPeriod.bulanan=>'Bulanan'},style:txt(11,weight:period==item?FontWeight.w600:FontWeight.w400,color:period==item?AppColors.ink:AppColors.secondary))))),
      ])),
      const SizedBox(height:10),Row(children:[IconButton(icon:const FigmaIcon('chevron_left',size:18),onPressed:(){setState(()=>offset--);_loadHistory();},visualDensity:VisualDensity.compact),Expanded(child:Text(dateLabel,textAlign:TextAlign.center,style:txt(12,weight:FontWeight.w500))),IconButton(icon:const FigmaIcon('chevron_right',size:18),onPressed:offset>=0?null:(){setState(()=>offset++);_loadHistory();},visualDensity:VisualDensity.compact)]),
      const SizedBox(height:9),AppCard(padding:const EdgeInsets.fromLTRB(10,13,10,12),child:Column(children:[
        Row(children:[
          for(final item in SensorKind.values)Padding(padding:const EdgeInsets.only(right:7),child:ChoiceChip(label:Text(switch(item){SensorKind.smoke=>'Asap',SensorKind.temperature=>'Suhu',SensorKind.flame=>'Api'}),selected:kind==item,showCheckmark:false,backgroundColor:AppColors.white,selectedColor:AppColors.blue,side:BorderSide(color:kind==item?AppColors.blue:AppColors.border),labelStyle:txt(10,color:kind==item?AppColors.white:AppColors.secondary),onSelected:(_){setState(()=>kind=item);_loadHistory();})),
          const Spacer(),
          if(_loading) const SizedBox(width:14,height:14,child:CircularProgressIndicator(strokeWidth:2)),
        ]),
        const SizedBox(height:11),
        if(data!=null)
          SizedBox(height:170,width:double.infinity,child:CustomPaint(painter:HistoryPainter(data:data)))
        else
          SizedBox(height:170,child:Center(child:Text(_loadFailed?'Data histori tidak dapat dimuat dari server.':'Memuat data histori...',style:txt(11,color:AppColors.muted)))),
        if(!_loading && _liveHistory!=null && _liveHistory!.totalRecords==0)
          Padding(padding:const EdgeInsets.only(top:6),child:Text('Belum ada rekaman sensor pada rentang waktu ini.',style:txt(10,color:AppColors.muted))),
      ])),
      if(data!=null)...[
        const SizedBox(height:12),AppCard(child:Row(children:[
          Expanded(child:_metric('Minimum',data.min,data.unit)),Expanded(child:_metric('Maksimum',data.max,data.unit)),Expanded(child:_metric('Rata-rata',data.avg,data.unit)),
        ])),
      ],
      const SizedBox(height:12),
      AppCard(color:AppColors.bluePale,borderColor:AppColors.bluePale,padding:const EdgeInsets.symmetric(horizontal:11,vertical:10),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const FigmaIcon('info',size:17),const SizedBox(width:7),Expanded(child:Text(_loadFailed?'Server Node.js belum terhubung. Data contoh tidak digunakan.':'Data histori diambil langsung dari database monitoring (${_liveHistory?.totalRecords ?? 0} rekaman pada periode ini).',style:txt(10,color:AppColors.blue,height:1.5)))])),
      if(data!=null)...[
        const SizedBox(height:12),PrimaryButton(label:'Unduh Laporan ${switch(period){HistoryPeriod.harian=>'Harian',HistoryPeriod.mingguan=>'Mingguan',HistoryPeriod.bulanan=>'Bulanan'}}',onPressed:()=>_showReportSheet(context,data)),
      ],
    ]);
  }
  Widget _metric(String label,double v,String unit)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:txt(10,color:AppColors.muted)),const SizedBox(height:3),Text('${v.toStringAsFixed(1)}${unit=='°C'?' °C':unit=='ppm'?' ppm':''}',style:txt(12,weight:FontWeight.w600))]);
  Future<void> _showReportSheet(BuildContext context,HistoryData data) async{
    await showModalBottomSheet<void>(context:context,isScrollControlled:true,backgroundColor:AppColors.white,showDragHandle:true,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(20))),builder:(sheetContext)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(20,8,20,18),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Unduh Laporan',style:txt(17,weight:FontWeight.w600)),const SizedBox(height:18),
      Text('Periode',style:txt(10,color:AppColors.muted)),Text('${switch(period){HistoryPeriod.harian=>'Harian',HistoryPeriod.mingguan=>'Mingguan',HistoryPeriod.bulanan=>'Bulanan'}} · $dateLabel',style:txt(12,weight:FontWeight.w500)),const SizedBox(height:13),
      Text('Parameter',style:txt(10,color:AppColors.muted)),Text(kindName,style:txt(12,weight:FontWeight.w500)),const SizedBox(height:13),
      Text('Format File',style:txt(10,color:AppColors.muted)),Text('PDF',style:txt(12,weight:FontWeight.w500)),const SizedBox(height:16),
      PrimaryButton(label:'Unduh Laporan',onPressed:() async {
        Navigator.pop(sheetContext);
        try {
          final doc=pw.Document();
          doc.addPage(pw.MultiPage(build:(ctx)=>[
            pw.Header(level:0,child:pw.Text('Laporan Monitoring Proteksi Dini Kebakaran')),
            pw.Text('Node: NODE-01  |  Lokasi: Lab STI 801'),pw.Text('Periode: $dateLabel'),pw.Text('Parameter: $kindName'),
            pw.SizedBox(height:18),
            pw.TableHelper.fromTextArray(headers:['Waktu','$kindName (${data.unit})'],data:List.generate(data.values.length,(i)=>[data.labels[i],data.values[i].toStringAsFixed(1)])),
            pw.SizedBox(height:15),pw.Text('Minimum ${data.min.toStringAsFixed(1)}, maksimum ${data.max.toStringAsFixed(1)}, rata-rata ${data.avg.toStringAsFixed(1)} ${data.unit}'),
            pw.SizedBox(height:12),pw.Text('Sumber: Sistem Monitoring Lab STI 801 (Database Live).',style:pw.TextStyle(color:PdfColors.blueGrey)),
          ]));
          await Printing.sharePdf(bytes:await doc.save(),filename:'laporan_monitoring_${period.name}.pdf');
        }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Ekspor tidak berhasil: $e')));}
      }),const SizedBox(height:6),Center(child:TextButton(onPressed:()=>Navigator.pop(sheetContext),child:Text('Batal',style:txt(12,color:AppColors.blue)))),
    ]))));
  }
}

class HistoryPainter extends CustomPainter {
  HistoryPainter({required this.data,this.line=true});
  final HistoryData data;
  final bool line;
  @override void paint(Canvas canvas,Size size){
    const l=33.0,r=5.0,t=7.0,b=22.0;
    final width=size.width-l-r,height=size.height-t-b;
    final minVal=math.max(0.0,data.min-(data.max-data.min)*0.35);
    final maxVal=math.max(minVal+1,data.max+(data.max-data.min)*0.2);
    final grid=Paint()..color=AppColors.border..strokeWidth=.7;
    for(var i=0;i<=3;i++){
      final y=t+(height/3)*i;
      canvas.drawLine(Offset(l,y),Offset(size.width-r,y),grid);
      _drawText(canvas,'${(maxVal-(maxVal-minVal)/3*i).round()}${data.unit=='°C'?'°':''}',Offset(0,y-6),9,AppColors.muted);
    }
    for(var i=0;i<data.labels.length;i++){
      final x=l+(width/(data.labels.length-1))*i;
      _drawText(canvas,data.labels[i],Offset(x-8,t+height+7),9,AppColors.muted);
    }
    double x(int i)=>l+(width/(data.values.length-1))*i;
    double y(int i)=>t+height-(data.values[i]-minVal)/(maxVal-minVal)*height;
    if(line){
      final p=Path()..moveTo(x(0),y(0));
      for(var i=1;i<data.values.length;i++) {
        p.lineTo(x(i),y(i));
      }
      final fill=Path.from(p)..lineTo(x(data.values.length-1),t+height)..lineTo(x(0),t+height)..close();
      canvas.drawPath(fill,Paint()..color=AppColors.blue.withValues(alpha:.10));
      canvas.drawPath(p,Paint()..color=AppColors.blue..strokeWidth=2.0..style=PaintingStyle.stroke..strokeJoin=StrokeJoin.round);
    }else{
      final w=width/(data.values.length*1.7);
      for(var i=0;i<data.values.length;i++) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x(i)-w/2,y(i),x(i)+w/2,t+height),const Radius.circular(3)),Paint()..color=AppColors.blue);
      }
    }
  }
  void _drawText(Canvas c,String s,Offset o,double font,Color color){final p=TextPainter(text:TextSpan(text:s,style:TextStyle(fontSize:font,color:color)),textDirection:TextDirection.ltr)..layout();p.paint(c,o);}
  @override bool shouldRepaint(covariant HistoryPainter old)=>old.data!=data||old.line!=line;
}