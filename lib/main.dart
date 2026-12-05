import 'dart:convert';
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
 String query='';
 bool busy=false;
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
 setState(()=>busy=true);
 final client=http.Client();
 try {
 final pending=<Uri>[uri.removeFragment()];
 final seen=<Uri>{};
 final found=<String>{};
 while(pending.isNotEmpty && seen.length<100){
 final page=pending.removeAt(0);
 if(!seen.add(page))continue;
 if(mounted)setState(()=>status=tr('Pages: ${seen.length} | Links: ${found.length}','صفحات: ${seen.length} | لینک‌ها: ${found.length}'));
 final request=http.Request('GET',page)..followRedirects=false;
 request.headers['Accept']='text/html';
 final response=await client.send(request).timeout(const Duration(seconds:20));
 if(response.statusCode!=200 || !(response.headers['content-type']??'').toLowerCase().contains('text/html')){throw Exception('HTTP ${response.statusCode}: HTML required');}
 final bytes=<int>[];
 await for(final chunk in response.stream.timeout(const Duration(seconds:20))){
 if(bytes.length+chunk.length>5000000){throw Exception('HTML exceeds 5 MB');}
 bytes.addAll(chunk);
 }
 final source=utf8.decode(bytes,allowMalformed:true);
 found.addAll(extractLinks(source,page,formats));
 for(final a in html.parse(source).querySelectorAll('a[href]')){
 final raw=a.attributes['href'];
 if(raw==null)continue;
 final next=page.resolve(raw).removeFragment();
 if(next.scheme!='https' || next.host.isEmpty || next.origin!=uri.origin || next.userInfo.isNotEmpty || seen.contains(next) || pending.contains(next))continue;
 if(!RegExp(r'/$|\.(html?|php|aspx)
 final prefs=await SharedPreferences.getInstance();
 await prefs.setStringList('lastLinks',found.toList());
 await prefs.setInt('lastCount',found.length);
 if(mounted)setState((){links.clear();links.addAll(found);status=tr('Found: ${found.length}','تعداد لینک‌ها: ${found.length}');});
 }catch(e){if(mounted)setState(()=>status=e.toString());}
 finally{client.close();if(mounted)setState(()=>busy=false);}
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
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('LinkHunter'),actions:[TextButton(onPressed:()=>setState(()=>persian=!persian),child:Text(persian?'EN':'فارسی'))]),body:Directionality(textDirection:persian?TextDirection.rtl:TextDirection.ltr,child:Padding(padding:const EdgeInsets.all(16),child:Column(children:[
 Text(tr('Extract URLs from authorized pages or HTML files','استخراج لینک از صفحات یا فایل‌های HTML مجاز')),
 TextField(enabled:!busy,controller:base,decoration:InputDecoration(labelText:tr('Base URL','آدرس اصلی سایت'),hintText:'https://example.org')),
 Wrap(children:[for(final f in ['mkv','mp4']) FilterChip(label:Text(f.toUpperCase()),selected:formats.contains(f),onSelected:busy?null:(v)=>setState(()=>v?formats.add(f):formats.remove(f)))]),
 FilledButton(onPressed:busy||formats.isEmpty?null:scan,child:Text(tr('Import HTML','انتخاب فایل HTML'))),
 FilledButton(onPressed:busy||formats.isEmpty?null:scanUrl,child:Text(tr('Scan authorized URL','اسکن آدرس مجاز'))),
 if(busy)const LinearProgressIndicator(),
 Text('${links.length} ${tr('links','لینک')}'),
 TextButton(onPressed:busy?null:restore,child:Text(tr('Restore last scan','بازیابی اسکن قبلی'))),
 Text(status),
 FilledButton(onPressed:links.isEmpty||busy?null:save,child:Text(tr('Export TXT','ذخیره فایل متنی'))),
 TextButton(onPressed:links.isEmpty||busy?null:() async {final ordered=links.toList();await Clipboard.setData(ClipboardData(text:ordered.join('\n')));if(mounted)setState(()=>status=tr('Copied','لینک‌ها کپی شدند'));},child:Text(tr('Copy all','کپی همه لینک‌ها'))),
 TextButton(onPressed:busy?null:()=>setState(links.clear),child:Text(tr('Clear','پاک کردن'))),
 TextField(onChanged:(value)=>setState(()=>query=value),decoration:InputDecoration(labelText:tr('Search results','جستجو در نتایج'))),
 Expanded(child:Builder(builder:(context){final filtered=links.where((link)=>link.toLowerCase().contains(query.toLowerCase())).toList();return ListView.builder(itemCount:filtered.length,itemBuilder:(context,index)=>ListTile(title:SelectableText(filtered[index])));}))
 ]))));
}
,caseSensitive:false).hasMatch(next.path) && next.path.split('/').last.contains('.'))continue;
 if(pending.length<1000)pending.add(next);
 }
 if(pending.isNotEmpty)await Future<void>.delayed(const Duration(seconds:2));
 }

 final prefs=await SharedPreferences.getInstance();
 await prefs.setStringList('lastLinks',found.toList());
 await prefs.setInt('lastCount',found.length);
 if(mounted)setState((){links.clear();links.addAll(found);status=tr('Found: ${found.length}','تعداد لینک‌ها: ${found.length}');});
 }catch(e){if(mounted)setState(()=>status=e.toString());}
 finally{client.close();if(mounted)setState(()=>busy=false);}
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
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('LinkHunter'),actions:[TextButton(onPressed:()=>setState(()=>persian=!persian),child:Text(persian?'EN':'فارسی'))]),body:Directionality(textDirection:persian?TextDirection.rtl:TextDirection.ltr,child:Padding(padding:const EdgeInsets.all(16),child:Column(children:[
 Text(tr('Extract URLs from authorized pages or HTML files','استخراج لینک از صفحات یا فایل‌های HTML مجاز')),
 TextField(enabled:!busy,controller:base,decoration:InputDecoration(labelText:tr('Base URL','آدرس اصلی سایت'),hintText:'https://example.org')),
 Wrap(children:[for(final f in ['mkv','mp4']) FilterChip(label:Text(f.toUpperCase()),selected:formats.contains(f),onSelected:busy?null:(v)=>setState(()=>v?formats.add(f):formats.remove(f)))]),
 FilledButton(onPressed:busy||formats.isEmpty?null:scan,child:Text(tr('Import HTML','انتخاب فایل HTML'))),
 FilledButton(onPressed:busy||formats.isEmpty?null:scanUrl,child:Text(tr('Scan authorized URL','اسکن آدرس مجاز'))),
 if(busy)const LinearProgressIndicator(),
 Text('${links.length} ${tr('links','لینک')}'),
 TextButton(onPressed:busy?null:restore,child:Text(tr('Restore last scan','بازیابی اسکن قبلی'))),
 Text(status),
 FilledButton(onPressed:links.isEmpty||busy?null:save,child:Text(tr('Export TXT','ذخیره فایل متنی'))),
 TextButton(onPressed:links.isEmpty||busy?null:() async {final ordered=links.toList();await Clipboard.setData(ClipboardData(text:ordered.join('\n')));if(mounted)setState(()=>status=tr('Copied','لینک‌ها کپی شدند'));},child:Text(tr('Copy all','کپی همه لینک‌ها'))),
 TextButton(onPressed:busy?null:()=>setState(links.clear),child:Text(tr('Clear','پاک کردن'))),
 TextField(onChanged:(value)=>setState(()=>query=value),decoration:InputDecoration(labelText:tr('Search results','جستجو در نتایج'))),
 Expanded(child:Builder(builder:(context){final filtered=links.where((link)=>link.toLowerCase().contains(query.toLowerCase())).toList();return ListView.builder(itemCount:filtered.length,itemBuilder:(context,index)=>ListTile(title:SelectableText(filtered[index])));}))
 ]))));
}
