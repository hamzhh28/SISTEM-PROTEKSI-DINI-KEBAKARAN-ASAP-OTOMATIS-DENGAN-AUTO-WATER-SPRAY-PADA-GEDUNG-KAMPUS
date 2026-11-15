import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../core/design.dart';
import '../models/models.dart';

/// SVG geometry below is exported directly from the user's original Figma SVG files.
/// Unlike icon fonts or hand-drawn replicas, these paths retain the original shape.
class FigmaIcon extends StatelessWidget {
  const FigmaIcon(this.name,{super.key,this.size=22,this.color});
  final String name;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context)=>SvgPicture.asset(
    'assets/icons/$name.svg',width:size,height:size,fit:BoxFit.contain,
    colorFilter: color==null ? null : ColorFilter.mode(color!,BlendMode.srcIn),
    semanticsLabel: name.replaceAll('_',' '),
  );
  static String nameFromMaterial(IconData icon) {
    if(icon==Icons.check_rounded || icon==Icons.check) return 'safe_check';
    if(icon==Icons.warning_amber_rounded) return 'alert_warning';
    if(icon==Icons.local_fire_department_outlined) return 'flame_safe';
    if(icon==Icons.wifi_off_rounded) return 'offline_wifi';
    if(icon==Icons.air_rounded) return 'smoke_safe';
    if(icon==Icons.thermostat_rounded) return 'temp_safe';
    if(icon==Icons.volume_up_outlined) return 'actuator_buzzer';
    if(icon==Icons.bolt_outlined) return 'actuator_relay';
    if(icon==Icons.water_drop_outlined) return 'actuator_spray';
    if(icon==Icons.group_outlined) return 'admin_users';
    if(icon==Icons.edit_outlined) return 'edit';
    if(icon==Icons.delete_outline) return 'trash';
    if(icon==Icons.logout_rounded) return 'guest_back';
    return 'info';
  }
}

class AppCard extends StatelessWidget {
  const AppCard({super.key,required this.child,this.padding=const EdgeInsets.all(15),this.color=AppColors.white,this.borderColor=AppColors.border,this.radius=16});
  final Widget child;
  final EdgeInsets padding;
  final Color color,borderColor;
  final double radius;
  @override Widget build(BuildContext context)=>Container(
    padding:padding,decoration:BoxDecoration(color:color,border:Border.all(color:borderColor),borderRadius:BorderRadius.circular(radius)),child:child);
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key,required this.label,required this.onPressed,this.red=false,this.outline=false,this.height=48});
  final String label;
  final VoidCallback? onPressed;
  final bool red,outline;
  final double height;
  @override Widget build(BuildContext context)=>SizedBox(width:double.infinity,height:height,child:outlined()
    ? OutlinedButton(onPressed:onPressed,style:OutlinedButton.styleFrom(side:BorderSide(color:red?AppColors.danger:AppColors.blue),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(11))),child:Text(label,style:txt(13,weight:FontWeight.w500,color:red?AppColors.danger:AppColors.blue)))
    : ElevatedButton(onPressed:onPressed,style:ElevatedButton.styleFrom(elevation:0,backgroundColor:red?AppColors.danger:AppColors.blue,foregroundColor:AppColors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(11))),child:Text(label,style:txt(13,weight:FontWeight.w500,color:AppColors.white))));
  bool outlined()=>outline;
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key,required this.label,required this.color,required this.background,this.small=true});
  final String label;
  final Color color,background;
  final bool small;
  @override Widget build(BuildContext context)=>Container(padding:EdgeInsets.symmetric(horizontal:small?8:10,vertical:small?4:5),decoration:BoxDecoration(color:background,borderRadius:BorderRadius.circular(24)),child:Row(mainAxisSize:MainAxisSize.min,children:[Container(width:7,height:7,decoration:BoxDecoration(color:color,shape:BoxShape.circle)),const SizedBox(width:5),Flexible(child:Text(label,overflow:TextOverflow.ellipsis,style:txt(small?10:11,weight:FontWeight.w500,color:color)))]));
}

class RoundIcon extends StatelessWidget {
  const RoundIcon({super.key,required this.icon,this.size=40,this.color=AppColors.blue,this.background=AppColors.bluePale});
  final IconData icon;
  final double size;
  final Color color,background;
  @override Widget build(BuildContext context)=>Container(width:size,height:size,decoration:BoxDecoration(shape:BoxShape.circle,color:background),child:Center(child:FigmaIcon(FigmaIcon.nameFromMaterial(icon),color:color,size:size*0.48)));
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.label,{super.key});
  final String label;
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.only(bottom:10),child:Text(label,style:txt(16,weight:FontWeight.w600)));
}

class PageHeader extends StatelessWidget {
  const PageHeader({super.key,required this.title,this.onBack,this.trailing});
  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.only(top:4,bottom:18),child:Row(children:[
    if(onBack!=null) ...[InkWell(onTap:onBack,borderRadius:BorderRadius.circular(25),child:Container(width:38,height:38,decoration:BoxDecoration(color:AppColors.white,border:Border.all(color:AppColors.border),shape:BoxShape.circle),child:const Center(child:FigmaIcon('back',size:18)))),const SizedBox(width:13)],
    Expanded(child:Text(title,style:txt(18,weight:FontWeight.w600))),
    if(trailing!=null)trailing!,
  ]));
}

class LabelValue extends StatelessWidget {
  const LabelValue({super.key,required this.label,required this.value});
  final String label,value;
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.only(bottom:12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:txt(11,color:AppColors.muted)),const SizedBox(height:3),Text(value,style:txt(13,weight:FontWeight.w500))]));
}

class RoleChip extends StatelessWidget {
  const RoleChip({super.key,required this.role});
  final UserRole role;
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),color:AppColors.bluePale),child:Text(role==UserRole.admin?'Admin':'Laboran',style:txt(10,weight:FontWeight.w600,color:AppColors.blue)));
}

String initials(String name){final segments=name.trim().split(RegExp(r'\s+'));return segments.take(2).map((v)=>v.isNotEmpty?v[0].toUpperCase():'').join();}
