// Ejecuta las órdenes de Ribbit (shell/services/Ribbit.qml) con piezas simuladas: node tests/ribbit/frases.js
process.chdir(__dirname+'/../..')
const fs=require('fs');const s=fs.readFileSync('shell/services/Ribbit.qml','utf8').replace(/\r/g,'')
const fn=n=>{const i=s.indexOf('    function '+n+'(');const j=s.indexOf('\n    }\n',i);const l=s.indexOf('\n',i);return s.slice(i,/\}\s*$/.test(s.slice(i,l))?l:j+6)}
const C=fs.readFileSync('shell/services/Cuando.js','utf8').replace('.pragma library','');const log=[]
const Medidas=new Function(fs.readFileSync('shell/services/Medidas.js','utf8').replace('.pragma library','')+';return {convert,num}')();const Cuando=new Function(C+';return {when,digits,level,num,plain}')()
const mk=(name,o={})=>new Proxy(o,{get:(t,k)=>k in t?t[k]:typeof k==='symbol'?undefined:(...a)=>{log.push(name+'.'+String(k)+'('+a.map(x=>typeof x==='object'?JSON.stringify(x):x).join(', ').slice(0,60)+')')},set:(t,k,v)=>{log.push(name+'.'+k+'='+v);t[k]=v;return true}})
const tm=fs.readFileSync('shell/services/Timers.qml','utf8').replace(/\r/g,'');const tf=n=>{const i=tm.indexOf('    function '+n+'(');const l=tm.indexOf('\n',i);const j=tm.indexOf('\n    }\n',i);return /\}\s*$/.test(tm.slice(i,l))?tm.slice(i,l):tm.slice(i,j+6)}
const T=new Function('Cuando',tf('parse')+tf('words')+';return {parse,words,digits:q=>Cuando.digits(q)}')(Cuando)
const app=(name,id)=>({name,id,noDisplay:false,genericName:''})
const S={Medidas,Timers:mk('Timers',{...T,list:[],next:null}),Cuando,DesktopEntries:{applications:{values:[app('Calculadora','org.gnome.Calculator'),app('Navegador web LibreWolf','librewolf'),app('Archivos','thunar')]},heuristicLookup:x=>app('x',x)},
ToplevelManager:{toplevels:{values:[{appId:'org.gnome.Calculator',close(){log.push('cierra ventana')}}]}},SystemStatus:mk('SystemStatus',{defaultSink:{},volume:.5,brightness:.5,hasBacklight:true,hasWifi:true,btAvailable:true,muted:false,hasBattery:true,battery:.8,batteryTime:'',ram:.3,cpu:.1,diskTotalGb:100,diskUsedGb:40,recording:false}),
Prefs:mk('Prefs',{appText:1,clock12h:false}),Weather:mk('Weather',{temp:'20°',desc:'Nublado',place:'Viña',days:[{},{day:'Mañana',desc:'Lluvia',max:20,min:10},{}]}),Clock:{theHour:d=>'las '+d.getHours()+':'+String(d.getMinutes()).padStart(2,'0'),hm:d=>'h'},Qt:{locale:()=>({toString:()=>'FECHA'})},
messages:{count:0},reminders:[],Media:mk('Media',{active:true,playing:true,title:'Canción',artist:'X'}),StoreTask:mk('StoreTask',{active:false}),Voice:{canHear:false},Actions:{groups:[{n:'G'}],match:()=>[]}}
for(const n of ['Quickshell','Overlays','Desk','Notifs','AppProc','ThemeFade','Doc','Wallpaper','Hyprland','screenOff','captureLater','clipRead'])S[n]=mk(n)
const names=['localAction','appNamed','factOf','webWhat','webSearch','moodAction','remind','whenLabel','netTrouble']
const body=names.filter(n=>s.includes('    function '+n+'(')).map(fn).join('\n')
const env=new Proxy(S,{has:(t,k)=>k!=='eval'&&!(k in globalThis)&&true,get:(t,k)=>k===Symbol.unscopables?undefined:k in t?t[k]:(...a)=>{log.push(String(k)+'()');return '['+String(k)+']'}})
const R=new Function('env','with(env){'+body+'\nreturn {localAction,factOf,netTrouble}}')(env)
// frases.txt: «frase <tab> lo que debe hacer» («-»: nada, la contesta el modelo). Con --anotar escribe lo que hace hoy
const F=__dirname+'/frases.txt',hace=q=>{log.length=0;const p=Cuando.plain(q);let r;try{r=R.netTrouble(p)?'red':R.factOf(p)?'dato '+R.factOf(p):R.localAction(q)}catch(e){return 'ERROR '+e.message}
 const a=[...new Set(log.map(x=>x.split(/[(=]/)[0]))].join(' ');return a||(r?'contesta':'-')}
const L=fs.readFileSync(F,'utf8').split(/\r?\n/).filter(x=>x).map(x=>x.split('\t'))
if(process.argv[2]==='--anotar')fs.writeFileSync(F,L.map(([q])=>q+'\t'+hace(q)).join('\n')+'\n')
else{let mal=0;for(const [q,e] of L){const h=hace(q);if(h!==e){mal++;console.log('mal  «'+q+'»: '+h+' (debía ser: '+e+')')}}
 console.log(mal?mal+' de '+L.length+' frases mal':'bien '+L.length+' frases de Ribbit');process.exit(mal?1:0)}
