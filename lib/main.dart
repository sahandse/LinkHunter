import 'dart:convert';
import 'dart:collection';
import 'package:flutter/services.dart';
// Keep the legacy Material export for compatibility with older Flutter SDKs.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'extractor.dart';
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;

void main() => runApp(MaterialApp(home: const Hunter(), debugShowCheckedModeBanner:false, theme: ThemeData(useMaterial3:true), darkTheme: ThemeData.dark(useMaterial3:true), themeMode: ThemeMode.system));
class Hunter extends StatefulWidget {
 const Hunter({super.key});
 @override State<Hunter> createState()=>_HunterState();
}
class _HunterState extends State<Hunter> {
 final base=TextEditingController();
 final formats=<String>{'mkv','mp4'};
 final links=<String>{};
 int pages=0;
 int discovered=0;
 int completed=0;
 int failures=0;
 bool busy=false;
 bool crawling=false;
 bool paused=false;
 bool cancelled=false;
 bool persian=true;
 String tr(String en,String fa)=>persian?fa:en;
 String status='';
 @override void dispose(){base.dispose();super.dispose();}
 Future<void> scan() async {
 if(busy)return;
 final uri=Uri.tryParse(base.text.trim());
 if(uri==null || !['http','https'].contains(uri.scheme)||uri.host.isEmpty){setState(()=>status='Enter a valid base URL');return;}
 setState(()=>busy=true);
 try {
 final picked=await FilePicker.platform.pickFiles(allowMultiple:true,type:FileType.custom,allowedExtensions:['html','htm'],withData:true);
 if(picked==null)return;
 final found=<String>{};
 for(final file in picked.files){if(file.bytes!=null){found.addAll(extractLinks(utf8.decode(file.bytes!,allowMalformed:true),uri,formats));}}
 final prefs=await SharedPreferences.getInstance();
 await prefs.setInt('lastCount',found.length);
 await prefs.setStringList('lastLinks',found.toList());
 if(mounted)setState((){links.clear();links.addAll(found);status=tr('Found: ${found.length}','تعداد لینک‌های پیدا شده: ${found.length}');});
 }catch(e){if(mounted)setState(()=>status=e.toString());}
 finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> scanUrl() async {
 if(busy)return;
 final uri=Uri.tryParse(base.text.trim());
 if(uri==null || uri.scheme!='https' || uri.host.isEmpty || uri.userInfo.isNotEmpty){setState(()=>status=tr('Enter a valid HTTPS URL','آدرس HTTPS معتبر وارد کنید'));return;}
 setState((){busy=true;crawling=true;paused=false;cancelled=false;pages=0;discovered=1;completed=0;failures=0;links.clear();status='';});
 final client=http.Client();
 try {
 final pending=Queue<Uri>()..add(uri.removeFragment());
 final queued=<Uri>{uri.removeFragment()};
 final seen=<Uri>{};
 int failed=0;
 final found=<String>{};
 while(pending.isNotEmpty && !cancelled && mounted){
 while(paused && !cancelled && mounted){await Future<void>.delayed(const Duration(milliseconds:200));}
 if(cancelled || !mounted)break;
 final page=pending.removeFirst();
 if(!seen.add(page))continue;
 if(mounted)setState(()=>pages=seen.length);
 if(mounted)setState(()=>status=tr('Pages: ${seen.length} | Links: ${found.length}','صفحات: ${seen.length} | لینک‌ها: ${found.length}'));
 try {
 final request=http.Request('GET',page)..followRedirects=false;
 request.headers['Accept']='text/html';
 request.headers['User-Agent']='LinkHunter/1.0';
 final response=await client.send(request).timeout(const Duration(seconds:20));
 if(response.statusCode!=200 || !(response.headers['content-type']??'').toLowerCase().contains('text/html')){throw Exception('HTTP ${response.statusCode}: HTML required');}
 final bytes=<int>[];
 await for(final chunk in response.stream.timeout(const Duration(seconds:20))){
 if(bytes.length+chunk.length>5000000){throw Exception('HTML exceeds 5 MB');}
 bytes.addAll(chunk);
 }
 final source=utf8.decode(bytes,allowMalformed:true);
 found.addAll(extractLinks(source,page,formats));
 if(mounted)setState(()=>links.addAll(found));
 if(seen.length%20==0){
 final checkpoint=await SharedPreferences.getInstance();
 await checkpoint.setStringList('lastLinks',found.toList());
 await checkpoint.setInt('lastCount',found.length);
 }
 for(final a in html.parse(source).querySelectorAll('a[href]')){
 final raw=a.attributes['href'];
 if(raw==null)continue;
 final next=page.resolve(raw).removeFragment();
 if(next.scheme!='https' || next.host.isEmpty || next.origin!=uri.origin || next.userInfo.isNotEmpty || queued.contains(next))continue;
 final path=next.path.toLowerCase();
 if(path.split('/').last.contains('.') && !['.html','.htm','.php','.aspx'].any((ext)=>path.endsWith(ext)))continue;
 if(queued.add(next))pending.add(next);
 }
 }catch(e){
 failed++;
 if(e.toString().contains('HTTP 429') || e.toString().contains('HTTP 403')){cancelled=true;}
 if(mounted)setState(()=>status=tr('Skipped pages: $failed','صفحات ناموفق: $failed'));
 }
 if(mounted)setState((){discovered=queued.length;completed=seen.length-failed;failures=failed;});
 if(pending.isNotEmpty && !cancelled)await Future<void>.delayed(const Duration(seconds:2));
 }
 final prefs=await SharedPreferences.getInstance();
 await prefs.setStringList('lastLinks',found.toList());
 await prefs.setInt('lastCount',found.length);
 if(mounted)setState((){links.clear();links.addAll(found);status=cancelled?tr('Cancelled: ${found.length} links retained','لغو شد؛ ${found.length} لینک حفظ شد'):tr('Found: ${found.length} | Failed: $failed','تعداد لینک‌ها: ${found.length} | صفحات ناموفق: $failed');});
 }catch(e){if(mounted)setState(()=>status=e.toString());}
 finally{client.close();if(mounted)setState((){busy=false;crawling=false;paused=false;});}
 }
 Future<void> restore() async {
 final prefs=await SharedPreferences.getInstance();
 if(mounted)setState((){links.clear();links.addAll(prefs.getStringList('lastLinks')??[]);status=tr('Last scan restored','اسکن قبلی بازیابی شد');});
 }
 Future<void> save() async {
 try{
 final ordered=links.toList();
 final path=await FilePicker.platform.saveFile(fileName:'links.txt',bytes:Uint8List.fromList(utf8.encode(ordered.join('\n'))));
 if(mounted)setState(()=>status=path==null?tr('Cancelled','لغو شد'):tr('Saved','ذخیره شد'));
 }catch(e){if(mounted)setState(()=>status=e.toString());}
 }
 @override
 Widget build(BuildContext context) {
 return Directionality(
 textDirection:persian?TextDirection.rtl:TextDirection.ltr,
 child:Scaffold(
 appBar:AppBar(title:const Text('LinkHunter'),actions:[
 TextButton(onPressed:()=>setState(()=>persian=!persian),child:Text(persian?'EN':'فارسی')),
 PopupMenuButton<String>(enabled:!busy,onSelected:(value){if(value=='html'){scan();}else{restore();}},itemBuilder:(context)=>[
 PopupMenuItem(value:'html',child:Text(tr('Import HTML','انتخاب فایل HTML'))),
 PopupMenuItem(value:'restore',child:Text(tr('Restore last scan','بازیابی آخرین اسکن'))),
 ]),
 ]),
 body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:760),child:LayoutBuilder(builder:(context,constraints)=>SingleChildScrollView(
 padding:const EdgeInsets.all(16),
 child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 Card(child:Padding(padding:const EdgeInsets.all(20),child:Column(children:[
 Row(children:[
 SizedBox(width:92,height:92,child:Stack(alignment:Alignment.center,children:[
 SizedBox.expand(child:CircularProgressIndicator(value:discovered==0?0.0:((completed+failures)/discovered).clamp(0.0,1.0).toDouble(),strokeWidth:8,backgroundColor:Theme.of(context).colorScheme.surfaceContainerHighest)),
 Text(discovered==0?'0%':'${((completed+failures)*100/discovered).floor()}%',style:Theme.of(context).textTheme.headlineSmall),
 ])),
 const SizedBox(width:20),
 Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 Text(tr('Scan progress','پیشرفت استخراج'),style:Theme.of(context).textTheme.titleMedium),
 Text(tr('Discovered pages','بر اساس صفحات شناسایی‌شده')),
 Text(tr('Completed: $completed','انجام شده: $completed')),
 Text(tr('Remaining: ${discovered-completed-failures}','باقی‌مانده: ${discovered-completed-failures}')),
 Text(tr('Failed: $failures','ناموفق: $failures')),
 ])),
 ]),
 const SizedBox(height:16),
 Row(children:[for(final format in ['mkv','mp4']) Expanded(child:Padding(padding:const EdgeInsets.all(4),child:Column(children:[
 Text(format.toUpperCase(),style:Theme.of(context).textTheme.labelLarge),
 Text('${links.where((link)=>Uri.tryParse(link)?.path.toLowerCase().endsWith('.$format')??false).length}',style:Theme.of(context).textTheme.headlineSmall),
 ])))]),
 ]))),
 const SizedBox(height:12),
 TextField(enabled:!busy,controller:base,keyboardType:TextInputType.url,textDirection:TextDirection.ltr,decoration:InputDecoration(labelText:tr('Website URL','آدرس سایت'),hintText:'https://example.org',border:const OutlineInputBorder(),prefixIcon:const Icon(Icons.link))),
 const SizedBox(height:12),
 Wrap(spacing:8,children:[for(final f in ['mkv','mp4']) FilterChip(label:Text(f.toUpperCase()),selected:formats.contains(f),onSelected:busy?null:(v)=>setState(()=>v?formats.add(f):formats.remove(f)))]),
 const SizedBox(height:12),
 FilledButton.icon(onPressed:busy||formats.isEmpty?null:scanUrl,icon:const Icon(Icons.search),label:Text(tr('Extract links','شروع استخراج لینک‌ها'))),

 if(crawling)Wrap(children:[
 TextButton(onPressed:cancelled?null:()=>setState(()=>paused=!paused),child:Text(paused?tr('Resume','ادامه'):tr('Pause','توقف موقت'))),
 TextButton(onPressed:cancelled?null:()=>setState((){cancelled=true;paused=false;}),child:Text(tr('Stop','توقف اسکن'))),
 ]),
 const SizedBox(height:12),
 Row(children:[
 Expanded(child:Text(tr('Pages: $pages','صفحات: $pages'))),
 Expanded(child:Text(tr('Links: ${links.length}','لینک‌ها: ${links.length}'))),
 ]),
 if(status.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Text(status)),
 const SizedBox(height:8),
 SizedBox(height:(constraints.maxHeight*0.4).clamp(140.0,480.0).toDouble(),child:Card(child:links.isEmpty?Center(child:Text(tr('Extracted links appear here','لینک‌های استخراج‌شده اینجا نمایش داده می‌شوند'))):ListView.builder(itemCount:links.length,itemBuilder:(context,index)=>ListTile(title:SelectableText(links.elementAt(index),textDirection:TextDirection.ltr))))),
 const SizedBox(height:12),
 Wrap(spacing:8,runSpacing:8,children:[
 FilledButton.icon(onPressed:links.isEmpty||busy?null:save,icon:const Icon(Icons.download),label:Text(tr('Save TXT','ذخیره TXT'))),
 OutlinedButton.icon(onPressed:links.isEmpty||busy?null:() async {await Clipboard.setData(ClipboardData(text:links.join('\n')));if(mounted)setState(()=>status=tr('Copied','لینک‌ها کپی شدند'));},icon:const Icon(Icons.copy),label:Text(tr('Copy all','کپی همه'))),
 ]),
 ]),
 ))))),
 ));
 }
}
