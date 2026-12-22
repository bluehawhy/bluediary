part of 'main.dart';

const uiFamily='BlueDiarySans';
TextStyle journalText({double size=17,double height=1.65})=>TextStyle(
  fontFamily:'BlueDiaryText',fontFamilyFallback:const [uiFamily],
  fontSize:size,fontWeight:FontWeight.w400,color:ink,height:height,letterSpacing:0);

const danger=Color(0xffcd4256);
const _edge=Color(0xffcfdded);
const _buttonShape=RoundedRectangleBorder(borderRadius:BorderRadius.all(Radius.circular(12)));

ThemeData diaryTheme(){
  final scheme=ColorScheme.fromSeed(seedColor:blue,primary:blue).copyWith(
    surface:Colors.white,onSurface:ink,onSurfaceVariant:muted,surfaceTint:Colors.transparent,
    surfaceContainerLowest:Colors.white,surfaceContainerLow:tint,surfaceContainer:Colors.white,
    surfaceContainerHigh:tint,surfaceContainerHighest:active,outline:_edge,outlineVariant:line,
    secondaryContainer:active,onSecondaryContainer:blue,onPrimary:Colors.white,error:danger);
  return ThemeData(useMaterial3:true,fontFamily:uiFamily,colorScheme:scheme,scaffoldBackgroundColor:Colors.white,
    dividerColor:line,tooltipTheme:const TooltipThemeData(waitDuration:Duration(milliseconds:450)),
    dividerTheme:const DividerThemeData(color:line,thickness:1,space:1),
    dialogTheme:DialogThemeData(backgroundColor:Colors.white,surfaceTintColor:Colors.transparent,
      barrierColor:const Color(0x66203552),elevation:6,shadowColor:const Color(0x33203552),
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(22)),
      titleTextStyle:font(20,ink,FontWeight.w700),contentTextStyle:font(15,ink,FontWeight.w400)),
    popupMenuTheme:PopupMenuThemeData(color:Colors.white,surfaceTintColor:Colors.transparent,
      shadowColor:const Color(0x44203552),elevation:7,textStyle:font(14),
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:const BorderSide(color:line))),
    filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(
      shape:_buttonShape,textStyle:font(14),padding:const EdgeInsets.symmetric(horizontal:18))),
    outlinedButtonTheme:OutlinedButtonThemeData(style:OutlinedButton.styleFrom(
      shape:_buttonShape,textStyle:font(14),side:const BorderSide(color:_edge))),
    textButtonTheme:TextButtonThemeData(style:TextButton.styleFrom(shape:_buttonShape,textStyle:font(14))),
    inputDecorationTheme:InputDecorationTheme(
      border:OutlineInputBorder(borderRadius:BorderRadius.circular(12)),
      labelStyle:font(14,muted),hintStyle:font(14,muted,FontWeight.w400),counterStyle:font(12,muted),
      isDense:true,contentPadding:const EdgeInsets.all(14)));
}

Widget segments<T>(Map<T,String> choices,T selected,ValueChanged<T> onSelect)=>
  Container(padding:const EdgeInsets.all(4),decoration:box(tint,13,line),child:Row(children:[
    for(final item in choices.entries)Expanded(child:Semantics(selected:item.key==selected,button:true,
      child:surface(Container(alignment:Alignment.center,padding:const EdgeInsets.symmetric(vertical:10),
        child:Text(item.value,style:font(14,item.key==selected?blue:muted,FontWeight.w700))),
        ()=>onSelect(item.key),bg:item.key==selected?Colors.white:tint,radius:9)))
  ]));

Widget diaryNotice(String message,bool success)=>Semantics(liveRegion:true,
  child:Container(constraints:const BoxConstraints(maxWidth:440),
    decoration:box(Colors.white,15,const Color(0xffd6e6fa)).copyWith(boxShadow:const [
      BoxShadow(color:Color(0x1f1e579a),blurRadius:18,offset:Offset(0,4))]),
    padding:const EdgeInsets.symmetric(horizontal:14,vertical:11),
    child:Row(mainAxisSize:MainAxisSize.min,children:[
      Icon(success?Icons.check_circle_rounded:Icons.info_outline_rounded,size:19,color:blue),
      gap(8),Flexible(child:Text(message,style:font(14)))
    ])));
