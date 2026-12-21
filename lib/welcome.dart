part of 'main.dart';

class Welcome extends StatefulWidget {
  final Future<bool> Function(String) create;
  const Welcome({super.key,required this.create});
  @override
  State<Welcome> createState()=>_WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  int page=0;
  String name='';
  bool saving=false;
  static const steps=[
    (1,'하루를 한 줄씩 남겨요','채팅하듯 편하게 일기를 써요.\n사진을 붙이고 채널별로 모아 볼 수 있어요.'),
    (3,'일주일도, 한 달도 한눈에','주간과 월간 탭에서 지난 기록을 펼쳐 봐요.\n날짜를 누르면 그날의 일기로 돌아가요.'),
    (6,'작은 계획까지 챙겨요','할 일을 체크하고 마음에 드는 글은 북마크해요.\n날씨와 기분도 그날의 기록에 담아 보세요.'),
    (13,'어디서든 이어 쓰세요','설정에서 같은 이메일을 인증하면 기록이 합쳐져요.\n같은 글은 가장 최근에 수정한 내용이 남아요.'),
    (14,'다이어리 이름을 지어 주세요','이름은 나중에 설정에서 바꿀 수 있어요.')
  ];
  Future<void> next()async{
    if(saving)return;
    if(page<4){setState(()=>page++);return;}
    if(name.trim().isEmpty)return;
    setState(()=>saving=true);
    final ok=await widget.create(name.trim());
    if(!ok&&mounted)setState(()=>saving=false);
  }
  @override
  Widget build(BuildContext context){
    final step=steps[page];
    return Scaffold(backgroundColor:tint,body:SafeArea(child:LayoutBuilder(builder:(_,c){
      final compact=c.maxHeight<660;
      return Center(child:SingleChildScrollView(padding:const EdgeInsets.all(16),child:ConstrainedBox(
        constraints:const BoxConstraints(maxWidth:490),child:Container(
          decoration:box(Colors.white,26,line).copyWith(boxShadow:const [
            BoxShadow(color:Color(0x100b5193),blurRadius:30,offset:Offset(0,10))]),
          child:Column(mainAxisSize:MainAxisSize.min,children:[
            ClipRRect(borderRadius:const BorderRadius.vertical(top:Radius.circular(26)),child:SizedBox(
              height:compact?112:161,child:Stack(fit:StackFit.expand,children:[
                Image.asset('dist/sea.webp',fit:BoxFit.cover),
                const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(colors:[Color(0xdde9f8ff),Colors.transparent]))),
                Positioned(left:22,top:20,child:Row(children:[Image.asset('dist/palm-diary.webp',width:42),
                  gap(6),Text('블루다이어리',style:font(20,ink,FontWeight.w800))]))
              ]))),
            Padding(padding:EdgeInsets.fromLTRB(22,compact?12:23,22,20),child:Column(children:[
              AnimatedSwitcher(duration:const Duration(milliseconds:220),child:KeyedSubtree(key:ValueKey(page),
                child:Column(children:[
                  sticker(step.$1,compact?46:64),gap(9),
                  Text(step.$2,textAlign:TextAlign.center,style:font(22,ink,FontWeight.w800)),
                  gap(9),Text(step.$3,textAlign:TextAlign.center,style:font(14,muted,FontWeight.w500).copyWith(height:1.6))
                ]))),
              gap(18),
              if(page==4)TextFormField(autofocus:true,maxLength:30,initialValue:name,
                onFieldSubmitted:(_)=>next(),onChanged:(v)=>setState(()=>name=v),
                decoration:const InputDecoration(labelText:'다이어리 이름',hintText:'예시 · 나의 하루'))
              else Row(mainAxisAlignment:MainAxisAlignment.center,children:[
                for(int i=0;i<4;i++)AnimatedContainer(duration:const Duration(milliseconds:180),
                  width:i==page?23:7,height:7,margin:const EdgeInsets.symmetric(horizontal:3),
                  decoration:box(i==page?blue:line))
              ]),
              gap(compact?16:25),Row(children:[
                if(page>0)...[OutlinedButton(onPressed:saving?null:()=>setState(()=>page--),child:const Text('이전')),gap(10)],
                Expanded(child:FilledButton(style:FilledButton.styleFrom(minimumSize:const Size(0,47),
                  shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14))),
                  onPressed:saving||(page==4&&name.trim().isEmpty)?null:next,
                  child:Text(page==4?'만들기':page==3?'시작하기':'다음',style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16))))
              ])
            ]))
          ])))));
    })));
  }
}
