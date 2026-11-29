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
  int _requestId=0;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final requestId=++_requestId;
    setState(() {
      _loading=true;
      _loadFailed=false;
      _liveHistory=null;
    });
    try {
      final res = await ApiService.fetchHistory(period, kind, offset);
      if (!mounted || requestId!=_requestId) return;
      setState(() {
        _liveHistory = res;
        _loadFailed = false;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || requestId!=_requestId) return;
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
          SizedBox(height:170,width:double.infinity,child:data.values.every((v)=>v==null)
              ?Center(child:Text('Belum ada data sensor.',style:txt(11,color:AppColors.muted)))
              :CustomPaint(painter:HistoryPainter(data:data)))
        else
          SizedBox(height:170,child:Center(child:Text(_loadFailed?'Data histori tidak dapat dimuat dari server.':'Memuat data histori...',style:txt(11,color:AppColors.muted)))),
        if(data!=null)
          Padding(padding:const EdgeInsets.only(top:8),child:Text(
            kind==SensorKind.flame
              ?'1 = pernah terdeteksi; 0 = tidak terdeteksi; kosong = tidak ada data.'
              :'Grafik rata-rata per ${period==HistoryPeriod.harian?'jam (WIB)':'hari'}. Interval tanpa data dikosongkan.',
            textAlign:TextAlign.center,style:txt(10,color:AppColors.muted,height:1.4))),
      ])),
      if(data!=null && kind!=SensorKind.flame)...[
        const SizedBox(height:12),AppCard(child:Row(children:[
          Expanded(child:_metric('Minimum',data.min,data.unit)),Expanded(child:_metric('Maksimum',data.max,data.unit)),Expanded(child:_metric('Rata-rata',data.avg,data.unit)),
        ])),
      ],
      const SizedBox(height:12),
      AppCard(color:AppColors.bluePale,borderColor:AppColors.bluePale,padding:const EdgeInsets.symmetric(horizontal:11,vertical:10),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const FigmaIcon('info',size:17),const SizedBox(width:7),Expanded(child:Text(_loading?'Memuat rekaman sensor dari database monitoring...':_loadFailed?'Data histori gagal dimuat dari server. Data contoh tidak digunakan.':'Data histori diambil langsung dari database monitoring (${_liveHistory?.totalRecords ?? 0} rekaman pada periode ini).',style:txt(10,color:AppColors.blue,height:1.5)))])),
      if(data!=null && !_loading)...[
        const SizedBox(height:12),PrimaryButton(label:'Unduh Laporan ${switch(period){HistoryPeriod.harian=>'Harian',HistoryPeriod.mingguan=>'Mingguan',HistoryPeriod.bulanan=>'Bulanan'}}',onPressed:()=>_showReportSheet(context,_liveHistory!)),
      ],
    ]);
  }
  Widget _metric(String label,double? v,String unit)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:txt(10,color:AppColors.muted)),const SizedBox(height:3),Text(v==null?'—':'${v.toStringAsFixed(1)}${unit=='°C'?' °C':unit=='ppm'?' ppm':''}',style:txt(12,weight:FontWeight.w600))]);

  Future<void> _showReportSheet(BuildContext context,HistoryResponse response) async{
    final reportPeriod=period;
    final reportDate=response.dateLabel;
    final periodName=switch(reportPeriod){HistoryPeriod.harian=>'Harian',HistoryPeriod.mingguan=>'Mingguan',HistoryPeriod.bulanan=>'Bulanan'};
    final intervalName=reportPeriod==HistoryPeriod.harian?'jam':'hari';
    await showModalBottomSheet<void>(context:context,isScrollControlled:true,backgroundColor:AppColors.white,showDragHandle:true,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(20))),builder:(sheetContext)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(20,8,20,18),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Unduh Laporan',style:txt(17,weight:FontWeight.w600)),const SizedBox(height:18),
      Text('Periode',style:txt(10,color:AppColors.muted)),Text('$periodName · $reportDate',style:txt(12,weight:FontWeight.w500)),const SizedBox(height:13),
      Text('Parameter',style:txt(10,color:AppColors.muted)),Text('Asap, Suhu, dan Api',style:txt(12,weight:FontWeight.w500)),const SizedBox(height:13),
      Text('Ringkasan',style:txt(10,color:AppColors.muted)),Text('Per $intervalName · ${response.totalRecords} rekaman',style:txt(12,weight:FontWeight.w500)),const SizedBox(height:13),
      Text('Format File',style:txt(10,color:AppColors.muted)),Text('PDF',style:txt(12,weight:FontWeight.w500)),const SizedBox(height:16),
      PrimaryButton(label:'Unduh Laporan',onPressed:() async {
        Navigator.pop(sheetContext);
        try {
          final doc=pw.Document();
          String number(double? n)=>n==null?'-':n.toStringAsFixed(1);
          List<String> metrics(HistoryStats s)=>[s.count.toString(),number(s.min),number(s.max),number(s.avg)];
          String flame(HistoryBucket b)=>b.flameCount==0?'-':b.flameDetected==0?'Tidak terdeteksi':'Terdeteksi';
          final total=response.summary;
          final numericStyle=pw.TextStyle(fontSize:9);
          pw.Widget heading(String t)=>pw.Padding(padding:const pw.EdgeInsets.only(top:12,bottom:6),child:pw.Text(t,style:pw.TextStyle(fontSize:12,fontWeight:pw.FontWeight.bold,color:PdfColors.blueGrey900)));
          pw.Widget table(List<String> headers,List<List<String>> rows)=>pw.TableHelper.fromTextArray(
            headers:headers,data:rows,
            headerDecoration:const pw.BoxDecoration(color:PdfColors.blueGrey800),
            headerStyle:pw.TextStyle(color:PdfColors.white,fontSize:8,fontWeight:pw.FontWeight.bold),
            cellStyle:numericStyle,
            cellPadding:const pw.EdgeInsets.symmetric(horizontal:5,vertical:5),
            oddRowDecoration:const pw.BoxDecoration(color:PdfColors.grey100),
            border:pw.TableBorder.all(color:PdfColors.grey300,width:.4),
            cellAlignment:pw.Alignment.center,
          );
          doc.addPage(pw.MultiPage(
            pageFormat:PdfPageFormat.a4.landscape,
            margin:const pw.EdgeInsets.all(32),
            footer:(ctx)=>pw.Row(mainAxisAlignment:pw.MainAxisAlignment.spaceBetween,children:[
              pw.Text('Early Fire | Lab STI 801 | WIB',style:pw.TextStyle(fontSize:8,color:PdfColors.blueGrey)),
              pw.Text('Halaman ${ctx.pageNumber} / ${ctx.pagesCount}',style:const pw.TextStyle(fontSize:8)),
            ]),
            build:(ctx)=>[
              pw.Text('LAPORAN MONITORING PROTEKSI DINI KEBAKARAN',style:pw.TextStyle(fontSize:17,fontWeight:pw.FontWeight.bold,color:PdfColors.blueGrey900)),
              pw.SizedBox(height:5),pw.Text('Lab STI 801 | NODE-01 | Universitas Negeri Jakarta',style:const pw.TextStyle(fontSize:10)),
              pw.Divider(color:PdfColors.blueGrey300),
              pw.Text('Periode: $periodName | $reportDate (WIB)'),
              pw.Text('Total rekaman: ${response.totalRecords} | Ringkasan per $intervalName'),
              heading('1. Ringkasan seluruh periode'),
              table(['Parameter','Sampel valid','Minimum','Maksimum','Rata-rata'],[
                ['Asap (ppm)',...metrics(total.smoke)],['Suhu (°C)',...metrics(total.temperature)],
              ]),
              pw.SizedBox(height:6),
              pw.Text(total.flameCount==0?'Deteksi api: tidak ada pembacaan valid.':'Deteksi api: ${total.flameDetected} dari ${total.flameCount} pembacaan valid terdeteksi (bukan jumlah kejadian kebakaran).',style:numericStyle),
              heading('2. Rekap pembacaan per $intervalName'),
              table(['${reportPeriod==HistoryPeriod.harian?'Waktu (WIB)':'Tanggal'}','Rekaman','Asap min (ppm)','Asap maks (ppm)','Asap rata-rata (ppm)','Suhu min (°C)','Suhu maks (°C)','Suhu rata-rata (°C)','Api positif / valid','Status api'],
                response.buckets.map((b)=>[
                  b.interval,b.records.toString(),number(b.smoke.min),number(b.smoke.max),number(b.smoke.avg),
                  number(b.temperature.min),number(b.temperature.max),number(b.temperature.avg),
                  b.flameCount==0?'-':'${b.flameDetected}/${b.flameCount}',flame(b),
                ]).toList()),
              heading('3. Keterangan'),
              pw.Text('Minimum, maksimum, dan rata-rata periode dihitung dari seluruh sampel valid, bukan rata-rata interval. Tanda (-) menunjukkan tidak ada pembacaan valid. Jumlah rekaman dapat berbeda dari jumlah sampel valid per sensor. Api positif menunjukkan pembacaan sensor dengan deteksi api, bukan jumlah kejadian terkonfirmasi.',style:numericStyle),
              pw.SizedBox(height:5),pw.Text('Sumber: sensor_reading, database monitoring Lab STI 801.',style:pw.TextStyle(fontSize:9,color:PdfColors.blueGrey)),
            ],
          ));
          await Printing.sharePdf(bytes:await doc.save(),filename:'laporan_monitoring_${reportPeriod.name}.pdf');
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
    const l=34.0,r=10.0,t=8.0,b=22.0;
    final width=size.width-l-r,height=size.height-t-b;
    if(width<=0||height<=0||data.values.isEmpty)return;
    final flame=data.unit=='status';
    final low=data.min??0.0,high=data.max??0.0;
    final padding=math.max(1.0,(high-low)*.15);
    final minVal=flame?0.0:low-padding;
    final maxVal=flame?1.0:high+padding;
    final grid=Paint()..color=AppColors.border..strokeWidth=.7;
    final divisions=flame?1:3;
    for(var i=0;i<=divisions;i++){
      final v=maxVal-(maxVal-minVal)*i/divisions;
      final yy=t+height*i/divisions;
      canvas.drawLine(Offset(l,yy),Offset(size.width-r,yy),grid);
      _drawText(canvas,flame?v.toStringAsFixed(0):'${v.toStringAsFixed(1)}${data.unit=='°C'?'°':''}',Offset(0,yy-6),8,AppColors.muted);
    }
    final n=data.values.length;
    final step=width/n;
    double x(int i)=>l+step*(i+.5);
    double y(double v)=>t+height-(v-minVal)/(maxVal-minVal)*height;
    final labelStep=n<=7?1:n==24?4:5;
    for(var i=0;i<n;i++){
      if(i%labelStep!=0&&i!=n-1)continue;
      if(i==n-1&&i%labelStep!=0&&i%labelStep<2)continue;
      _drawText(canvas,data.labels[i],Offset(x(i)-6,t+height+7),9,AppColors.muted);
    }
    final paint=Paint()..color=AppColors.blue..strokeWidth=2..style=PaintingStyle.stroke..strokeJoin=StrokeJoin.round;
    final dot=Paint()..color=AppColors.blue;
    if(flame||!line){
      for(var i=0;i<n;i++){
        final v=data.values[i];if(v==null)continue;
        if(flame&&v==0){canvas.drawCircle(Offset(x(i),y(0)),2.5,dot);continue;}
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(x(i)-step*.32,y(v),x(i)+step*.32,t+height),const Radius.circular(2)),dot);
      }
    }else{
      final path=Path();bool started=false;
      for(var i=0;i<n;i++){
        final v=data.values[i];
        if(v==null){started=false;continue;}
        if(started){path.lineTo(x(i),y(v));}else{path.moveTo(x(i),y(v));started=true;}
        canvas.drawCircle(Offset(x(i),y(v)),2.3,dot);
      }
      canvas.drawPath(path,paint);
    }
  }
  void _drawText(Canvas c,String s,Offset o,double font,Color color){final p=TextPainter(text:TextSpan(text:s,style:TextStyle(fontSize:font,color:color)),textDirection:TextDirection.ltr)..layout();p.paint(c,o);}
  @override bool shouldRepaint(covariant HistoryPainter old)=>old.data!=data||old.line!=line;
}
