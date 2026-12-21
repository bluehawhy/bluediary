part of 'main.dart';

class Landing extends StatelessWidget {
  const Landing({super.key,required this.onTour,required this.onRestore});
  final VoidCallback onTour;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context){
    final compact=MediaQuery.sizeOf(context).height<620;
    final narrow=MediaQuery.sizeOf(context).width<430;
    final inset=narrow?18.0:30.0;
    Widget choice({required bool primary,required String title,required String description,
        required IconData symbol,required VoidCallback action}){
      final color=primary?Colors.white:blue;
      return Semantics(button:true,label:title,hint:description,excludeSemantics:true,onTap:action,
        child:surface(Container(
          decoration:box(Colors.transparent,16,primary?null:const Color(0xffccdef7)),
          padding:EdgeInsets.symmetric(horizontal:narrow?12:17,vertical:compact?12:16),
          child:Row(children:[
            Container(width:40,height:40,decoration:box(primary?Colors.white.withOpacity(.18):active,13),
              child:Icon(symbol,color:color,size:23)),
            gap(narrow?10:14),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(title,style:font(narrow?16:17,primary?Colors.white:ink,FontWeight.w700)),
              gap(3),Text(description,style:font(narrow?12:13,primary?const Color(0xffe3f1ff):muted,FontWeight.w500))
            ])),
            Icon(Icons.chevron_right_rounded,color:color,size:22)
          ])),action,bg:primary?const Color(0xff1867cf):Colors.white,radius:16));
    }
    return Scaffold(body:DecoratedBox(
      decoration:const BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,
        colors:[Color(0xffedf7ff),Color(0xfff9fbff)])),
      child:SafeArea(child:Center(child:SingleChildScrollView(
        padding:EdgeInsets.symmetric(horizontal:narrow?14:24,vertical:18),
        child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:492),
          child:Container(clipBehavior:Clip.antiAlias,decoration:box(Colors.white,26,line).copyWith(
            boxShadow:const [BoxShadow(color:Color(0x141e579a),blurRadius:36,offset:Offset(0,12))]),
            child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              SizedBox(height:compact?135:narrow?157:185,child:Stack(fit:StackFit.expand,children:[
                Positioned.fill(bottom:32,child:Image.asset('dist/sea.webp',fit:BoxFit.cover,alignment:const Alignment(.55,.5))),
                Positioned(left:inset,bottom:0,child:Container(
                  decoration:box(Colors.white,19),padding:const EdgeInsets.all(6),
                  child:Image.asset('dist/palm-diary.webp',width:58,height:58)))
              ])),
              Padding(padding:EdgeInsets.fromLTRB(inset,8,inset,compact?20:30),child:Column(
                crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Text('블루다이어리',style:font(28,ink,FontWeight.w800)),
                  gap(4),Text('오늘의 이야기를 기록해 보세요.',style:font(15,muted,FontWeight.w500)),
                  gap(compact?17:25),
                  choice(primary:true,title:'튜토리얼 시작하기',description:'예시로 둘러보고 새 다이어리 만들기',
                    symbol:Icons.auto_stories_outlined,action:onTour),
                  gap(12),
                  choice(primary:false,title:'기존 다이어리 불러오기',description:'연동한 이메일로 인증하고 이어 쓰기',
                    symbol:Icons.cloud_download_outlined,action:onRestore)
                ]))
            ]))))))));
  }
}
