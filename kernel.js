function callname(f,a){return eval(f)(...a);}
function delkey(a,k){delete a[k]}
function eq(a,b){return a == b}
function getwdef(h,k,d){let res=h[k];return typeof(res)!=="undefined"?res:d}
function haskey(k,o){return typeof(Object.hasOwn)=="function"?Object.hasOwn(o,k):k in o}
function int(x){return Math.trunc(x)}
function isarray(a){return Array.isArray(a)}
function join(sep,a){return a.join(sep)}
function len(a){return a.length}
function lower(a){return a.toLowerCase()}
function match(s,r){let f=r.match(/\(\?([iusm])+\)/);if(f){r=r.replace(f[0],"");f=f[1]}else{f=""}return s.match(new RegExp(r,f))!==null}
function matchcap(s,r){let f=r.match(/\(\?([iusm])+\)/);if(f){r=r.replace(f[0],"");f=f[1]}else{f=""}let x = s.match(new RegExp(r,f));return x!==null?x.slice(1):false}
function pop(a){return a.pop()}
function push(a,x){a.push(x)}
function shift(a){return a.shift()}
function split(sep,a,lim){if(arguments.length<3)return a.split(new RegExp(sep));let r=[];while(--lim){let m=a.match(sep);if(m===null)break;r.push(a.slice(0,m.index));a=a.slice(m.index+m[0].length)}r.push(a);return r}
function spos(s,x){return s.indexOf(x)}
function ss(s,p,l){if(typeof(l)=="undefined")l=s.length-p;if(p<0)p+=s.length;let t=(l<0)?s.length+l:p+l;return s.substring(p,t)}
function subst(a,p,s){return a.replace(new RegExp(p,"g"),s)}
function trim(s){return s.trim()}
function unshift(a,e){a.unshift(e)}
function writeln(..._){console.log(_.join(""))}
let wizPwd=getenv('MUD_WIZPWD','Pl0ugh!');
let pathMem=20;
let timeScale=getenv('MUD_TIMESCALE',1);
let goSleepTime=300/timeScale;
let goExpiredTime=600/timeScale;
let maxObjInHands=2;
let cmdUnfiltered='';
let expectedClass=0;
let cur={};
function splitFill(sep,str,lim){
  let res=split(sep,str,lim);
  while(len(res)<lim){
    push(res,'');
  }
  return res;
}
function wr_handle(id,v){
  kvset(id+'-h',v);
}
function rd_handle(id){
  return kvget(id+'-h');
}
function wr_meta(rid,v){
  kvset(rid+'-x',v);
}
function rd_meta(rid){
  return kvget(rid+'-x');
}
function wr_msg(rid,v){
  kvset(rid+'-m',v);
}
function rd_msg(rid){
  return kvget(rid+'-m');
}
function wr_obj(rid,v){
  kvset(rid+'-o',v);
}
function rd_obj(rid){
  return kvget(rid+'-o');
}
function wr_objdes(rid,v){
  kvset(rid+'-od',v);
}
function rd_objdes(rid){
  return kvget(rid+'-od');
}
function wr_room(rid,v){
  kvset(rid+'-r',v);
}
function rd_room(rid){
  return kvget(rid+'-r');
}
function wr_roomst(rid,v){
  kvset(rid+'-rs',v);
}
function rd_roomst(rid){
  let rs=kvget(rid+'-rs');
  return rs?rs:{'o':[],'u':{},};
}
function wr_roomdes(rid,v){
  kvset(rid+'-rd',v);
}
function rd_roomdes(rid){
  return kvget(rid+'-rd');
}
function wr_user(uid,v){
  kvset(uid+'-u',v);
}
function rd_user(uid){
  return kvget(uid+'-u');
}
function wr_userdata(uid,v){
  kvset(uid+'-ud',v);
}
function rd_userdata(uid){
  return kvget(uid+'-ud');
}
function action(fname,params,matches){
  let i=0;
  while(i<len(params)){
    let v=params[i];
    if(match(v, String.raw`^\$\d`)){
      params[i]=matches[ss(v,1,1)-1];
    }
    i+=1;
  }
  updateUserTimestamp();
  return callname('z_'+fname,len(params)==1?[params[0]]:[params]);
}
function cmdMatchAndAct(pat,cmd,act){
  let m=matchcap(cmd,'^(?i)'+pat+'$');
  if(!m){
    return '';
  }
  expectedClass=0;
  if(eq(ss(act,0,1),'[')){
    let [predicate,tail]=splitFill(' ',ss(act,1),2);
    let [predargs,act0]=split( String.raw`]\s+`,tail,2);
    if(!callname('z_'+predicate,[[predargs]])){
      return '';
    }
    act=act0;
  }
  let res=[];
  for(let a of split( String.raw`\s*;\s*`,act)){
    if(eq(ss(a,0,1),'@')){
      let params=[];
      let [verb,paramstr]=split(' ',ss(a,1),2);
      if(paramstr){
        params=eq(ss(paramstr,0,1),'!')?[ss(paramstr,1)]:split(' ',paramstr);
      }
      let hush=0;
      if(eq(ss(verb,0,1),'~')){
        hush=1;
        verb=ss(verb,1);
      }
      let aa=action(verb,params,m);
      if(!hush){
        push(res,aa);
      }
    }
    else{
      push(res,msgrand(a));
    }
  }
  return join("\n",res);
}
function expireChar(charid,rid,roomst){
  let char=rd_user(charid);
  let objs=char['o'];
  if(len(objs)==0){
    return;
  }
  let objrec=pop(objs);
  wr_user(charid,char);
  let proto=rd_obj(objrec[0]);
  if(haskey('nodrop',proto['f'])){
    instObj(objrec[0],proto);
  }
  else{
    push(roomst['o'],objrec);
    wr_roomst(rid,roomst);
  }
}
function hasObj(where,what,state){
  let objs=where['o'];
  if(!objs){
    return -1;
  }
  let i=0;
  while(i<len(objs)){
    let obje=objs[i];
    if(objNameMatch(what,1,obje[0],obje[3])&&(eq(state,'')||eq(state,obje[1]))){
      return i;
    }
    i+=1;
  }
  return -1;
}
function hereUser(target,ncase){
  if(getwdef(getwdef(cur['room'],'f',{}),'loner',0)){
    return [0,''];
  }
  let users=cur['roomst']['u'];
  for(let uid of Object.keys(users)){
    let val=users[uid];
    let cases=split(' ',val[2]);
    let name=(ncase&&ncase<=len(cases))?cases[ncase-1]:val[0];
    if(eq(name,target)){
      return [uid,name];
    }
  }
  return [0,''];
}
function initObj(textWithFlags,synonyms){
  let [text,flags]=initTrailingFlags(textWithFlags);
  let descr=split( String.raw`\|`,text);
  let i=0;
  while(i<len(descr)){
    descr[i]=trim(descr[i]);
    i+=1;
  }
  return {'d':descr,'f':flags,'s':synonyms,};
}
function initRoom(initstr){
  let [text,flags]=initTrailingFlags(initstr);
  return {'d':text,'w':[],'f':flags,};
}
function initTrailingFlags(initstr){
  let arg=split( String.raw`\s+#`,initstr);
  let text=shift(arg);
  let flags={};
  for(let a of arg){
    let [f,v]=splitFill(':',a,2);
    flags[f]=numOrStr(v||1);
  }
  return [text,flags];
}
function initUser(uid){
  let start=rd_meta('start')||'start';
  let usr={'rm':start,'o':[],'seen':[],'ev':[],'f':{},};
  wr_user(uid,usr);
  let uhandle=randomHandle();
  let userd={'h':uhandle,'n':uhandle,'g':'f','d':'',};
  wr_userdata(uid,userd);
  wr_handle(uhandle,uid);
  let roomst=rd_roomst(start);
  roomst['u'][uid]=[uhandle,0,userd['n']];
  wr_roomst(start,roomst);
  return usr;
}
function instObj(oid,proto){
  let start=getwdef(proto['f'],'s','');
  if(!start){
    return '';
  }
  let state=getwdef(proto['f'],'init',0);
  let places=split(',',start);
  let rid=withzone2(places[int(Math.random()*len(places))],oid);
  let roomst=rd_roomst(rid);
  if(!roomst){
    writeln('No such room: ',rid);
    return '';
  }
  let obje=rd_obj(oid);
  if(!obje){
    writeln('No such object: ',obje);
    return '';
  }
  push(roomst['o'],[oid,state,obje['d'][state],obje['s']]);
  wr_roomst(rid,roomst);
  return rid;
}
function isAwake(t){
  return cur['ts']-t<=goSleepTime;
}
function isExpiring(t){
  return cur['ts']-t>goExpiredTime;
}
function look_int(rid,rm,roomst,short){
  let descr=getwdef(rm,'d','no room #'+rid);
  let [res,long]=splitFill( String.raw`\|`,descr,2);
  res=paint(res,'H');
  if(short){
    short=0;
    for(let vis of cur['user']['seen']){
      if(eq(vis,rid)){
        short=1;
      }
    }
  }
  if(!eq(long,'')&&!short){
    res+="\n"+long;
  }
  let objdescr=[];
  for(let rob of getwdef(roomst,'o',[])){
    push(objdescr,paint(rob[2],'O'));
  }
  if(len(objdescr)>0){
    res+="\n"+msga('hereare',[join(', ',objdescr)]);
  }
  let flags=getwdef(rm,'f',{});
  let loner=getwdef(flags,'loner',0);
  let uid=cur['uid'];
  for(let u of Object.keys(roomst['u'])){
    if(eq(u,uid)){
      continue;
    }
    let urec=roomst['u'][u];
    if(!isExpiring(urec[1])){
      let udescr=msga(isAwake(urec[1])?'hereuser':'heresleep',[urec[0]]);
      if(!loner){
        res+="\n"+paint(udescr,'U');
      }
    }
    else{
      expireChar(u,rid,roomst);
    }
  }
  markSeen(rid);
  return res;
}
function markSeen(rid){
  let seen=cur['user']['seen'];
  let pos=0;
  while(pos<len(seen)){
    if(eq(seen[pos],rid)){
      break;
    }
    pos+=1;
  }
  if(pos<len(seen)){
    while(pos<len(seen)-1){
      seen[pos]=seen[pos+1];
      pos+=1;
    }
    pop(seen);
  }
  unshift(seen,rid);
  while(len(seen)>pathMem){
    pop(seen);
  }
  wr_user(cur['uid'],cur['user']);
}
function msg(key){
  return msga(key,[]);
}
function msga(key,args){
  let msge=key?rd_msg(key):shift(args);
  if(!msge){
    return 'msg: #'+key+(len(args)?' ['+join(',',args)+']':'');
  }
  msge=msgrand(msge);
  let i=0;
  while(i<len(args)){
    msge=subst(msge, String.raw`\$`+(i+1),args[i]);
    i+=1;
  }
  if(match(msge, String.raw`\$u`)){
    let msg1=subst(msge, String.raw`\$u`,cur['userd']['h']);
    msge=subst(msge, String.raw`\$u`,you(0));
    if(amendMsgFunc){
      msge=callname(amendMsgFunc,[msge,'p']);
      msg1=callname(amendMsgFunc,[msg1,cur['userd']['g']]);
    }
    let [whomid,msg2]=['',''];
    if(match(msge, String.raw`\$v`)){
      let ncase=ss(msge,spos(msge,'$v')+2,1);
      let whom=pop(args);
      whomid=pop(args);
      msge=subst(msge, String.raw`\$v\d`,whom);
      msg2=subst(msg1, String.raw`\$v\d`,you(ncase));
      msg1=subst(msg1, String.raw`\$v\d`,whom);
    }
    notify(msg1,whomid,msg2);
  }
  return msge;
}
function msgrand(m){
  let ms=split( String.raw`\|`,m);
  return ms[int(Math.random()*len(ms))];
}
function newUserComes(uid,cmd){
  let cmds=rd_meta('cmds')||[];
  if(len(cmds)==0){
    cmds=[["ready","Banzai! :)"]];
  }
  for(let c of cmds){
    if(match(cmd,'^(?i)'+c[0]+'$')&&eq(c[1],'Banzai! :)')){
      initUser(uid);
      return msg('greetnew');
    }
  }
  return msg('newuser');
}
function notify(msg,whomid,msg2){
  let uid=cur['uid'];
  let rs=cur['roomst'];
  let users=rs['u'];
  if(getwdef(getwdef(cur['room'],'f',{}),'loner',0)){
    return;
  }
  for(let id of Object.keys(users)){
    let urec=users[id];
    if(eq(id,uid)||!isAwake(urec[1])){
      continue;
    }
    let other=rd_user(id);
    push(other['ev'],eq(id,whomid)?msg2:msg);
    wr_user(id,other);
  }
}
function numOrStr(v){
  return match(v, String.raw`^\d.*`)?int(v):(v+"");
}
function objFrom(where,what,detach,nomsg){
  let idx=hasObj(where,what,'');
  if(idx<0){
    return [msga(nomsg,[what]),0,0,0];
  }
  let obje=where['o'][idx];
  let oid=obje[0];
  let proto=rd_obj(oid);
  if(detach){
    if(haskey('noget',proto['f'])){
      return [msg('noget'),0,0,0];
    }
    let last=pop(where['o']);
    if(idx<len(where['o'])){
      where['o'][idx]=last;
    }
  }
  return ['',what,obje,proto];
}
function objFromRoom(what,detach){
  return objFrom(cur['roomst'],what,detach,'noobj');
}
function objFromUser(what,detach){
  return objFrom(cur['user'],what,detach,'haveno');
}
function objNameMatch(name,flex,oid,syn){
  if(eq(name,oid)||eq(name,subst(oid, String.raw`.*\.`,''))){
    return 1;
  }
  for(let s of split( String.raw`\,`,syn)){
    let cases=split( String.raw`\|`,s);
    if(eq(name,cases[flex<len(cases)?flex:0])){
      return 1;
    }
  }
  return 0;
}
function paint(s,c){
  return match(s,'%:')?s:'%:'+c+s+':%';
}
function randomHandle(){
  let noun=['zaya','ptec','pchol','wowk','lissa','luan','kyrin','bear','schmel','zhook','tigra'];
  let adj=['happy','sad','jolly','jumping','hideous','proud','cute','stout','vulgar','creative','flying','cold','hot'];
  while(1){
    let h=adj[int(Math.random()*len(adj))]+'-'+noun[int(Math.random()*len(noun))];
    if(!rd_handle(h)){
      return h;
    }
  }
}
function reportEvents(uid,usr){
  if(!usr){
    return '';
  }
  let evs=[];
  for(let e of usr['ev']){
    push(evs,paint(e,'E'));
  }
  let res=join("\n",evs);
  usr['ev']=[];
  wr_user(uid,usr);
  return res;
}
function runCmd(uid,cmd){
  cmdUnfiltered=cmd;
  cmd=callname(filterInputFunc,[cmd]);
  let [verb,tail]=splitFill(' ',cmd,2);
  let usr=rd_user(uid);
  let events=reportEvents(uid,usr);
  if(eq(cmd,'chkevt')){
    return events;
  }
  if(!usr){
    return newUserComes(uid,cmd);
  }
  if(!eq(events,'')){
    events+="\n";
  }
  let ud=rd_userdata(uid);
  let rid=usr['rm'];
  let roome=rd_room(rid)||{};
  cur={'uid':uid,'user':usr,'userd':ud,'ts':unixtimesec(),'rid':rid,'room':roome,'roomst':rd_roomst(rid),};
  let wizard=cur['ts']<(usr['wiz']||0);
  if(!(wizard&&eq(ss(cmd,0,1),'!'))){
    logCmd(cmd,cur['uid'],cur['rid']);
  }
  for(let c of roome['c']||[]){
    let res=cmdMatchAndAct(c[0],cmd,c[1]);
    if(res){
      return events+res;
    }
  }
  for(let c of rd_meta('cmds')||[]){
    let res=cmdMatchAndAct(c[0],cmd,c[1]);
    if(res){
      return events+res;
    }
  }
  if(eq(verb,'wizpwd')&&eq(tail,wizPwd)){
    usr['wiz']=cur['ts']+600;
    wr_user(uid,usr);
    return '10 min';
  }
  if(wizard){
    let first=ss(cmd,0,1);
    if(eq(first,'!')){
      return wizCmd(ss(cmdUnfiltered,1));
    }
    if(eq(first,'/')){
      return inspect(cmdUnfiltered);
    }
  }
  return events+msg('nocmd');
}
function updateUserTimestamp(){
  let roomst=cur['roomst'];
  let uid=cur['uid'];
  if(cur['ts']-roomst['u'][uid][1]>goSleepTime/2){
    roomst['u'][uid][1]=cur['ts'];
    wr_roomst(cur['rid'],roomst);
  }
}
function withzone(id){
  return withzone2(id,cur['rid']);
}
function withzone2(id,src){
  return match(id, String.raw`\.`)?id:subst(src, String.raw`\..*`,'')+'.'+id;
}
let youcases=0;
function you(ncase){
  if(!youcases){
    youcases=split(' ',msg('you'));
    while(len(youcases)<4){
      push(youcases,youcases[0]);
    }
  }
  return youcases[ncase];
}
function z_chdescr(descr){
  cur['userd']['d']=descr;
  wr_userdata(cur['uid'],cur['userd']);
  return msg('descrchanged');
}
function z_chgender(gen){
  gen=ss(gen,0,1);
  cur['userd']['g']=gen;
  wr_userdata(cur['uid'],cur['userd']);
  return msg('gender.'+gen);
}
function z_chname(cases){
  let nom=shift(cases);
  if(rd_handle(nom)){
    return msg('nameexists');
  }
  wr_handle(cur['userd']['h'],'!del');
  wr_handle(nom,cur['uid']);
  cur['userd']['n']=join(' ',cases);
  cur['userd']['h']=nom;
  wr_userdata(cur['uid'],cur['userd']);
  let userinroom=cur['roomst']['u'][cur['uid']];
  userinroom[0]=nom;
  userinroom[2]=cur['userd']['n'];
  wr_roomst(cur['rid'],cur['roomst']);
  unshift(cases,nom);
  return msga('namechanged',cases);
}
function z_drop(objname){
  let [msge,what,obje,proto]=objFromUser(objname,1);
  if(!obje){
    return msge;
  }
  wr_user(cur['uid'],cur['user']);
  if(haskey('nodrop',proto['f'])){
    let room=instObj(obje[0],proto);
    return msga(room?'disapp':'disint',[what]);
  }
  push(cur['roomst']['o'],obje);
  wr_roomst(cur['rid'],cur['roomst']);
  return msga('drop',[what]);
}
function z_examine(arg){
  let [what,cls]=splitFill(':',arg,2);
  if(eq(what,'here')){
    let rd=rd_roomdes(cur['rid']);
    return rd?rd:msg('nodescr');
  }
  let oid=0;
  let roomst=cur['roomst'];
  let idx=hasObj(roomst,what,'');
  if(idx>=0){
    oid=roomst['o'][idx][0];
  }
  else{
    let usr=cur['user'];
    idx=hasObj(usr,what,'');
    if(idx>=0){
      oid=usr['o'][idx][0];
    }
  }
  if(oid){
    let descr=rd_objdes(oid);
    if(expectedClass){
      let proto=rd_obj(oid);
      if(!haskey(expectedClass,proto['f'])){
        return msg('nocls-'+expectedClass);
      }
    }
    return descr?descr:msg('nodescr');
  }
  let ud=cur['userd'];
  if(!eq(what,'self')){
    let [uid,name]=hereUser(what,3);
    if(!uid){
      return msg('noobj');
    }
    ud=rd_userdata(uid);
  }
  return ud['d']?ud['d']:msg('nodescr');
}
function z_get(objname){
  if(len(cur['user']['o'])>=maxObjInHands){
    return msga('nocapacity',[you(2)]);
  }
  let [msge,what,obje,proto]=objFromRoom(objname,1);
  if(!obje){
    return msge;
  }
  wr_roomst(cur['rid'],cur['roomst']);
  push(cur['user']['o'],obje);
  wr_user(cur['uid'],cur['user']);
  return msga('get',[what]);
}
function z_give(args){
  let [objword,whom]=args;
  let [msge,what,obje,proto]=objFromUser(objword,1);
  if(!obje){
    return msge;
  }
  let [whomid,ncase]=hereUser(whom,2);
  if(!whomid){
    return msga('nouserhere',[whom]);
  }
  let recipient=rd_user(whomid);
  if(len(recipient['o'])>=maxObjInHands){
    return msga('nocapacity',[whom]);
  }
  wr_user(cur['uid'],cur['user']);
  if(haskey('nogive',proto['f'])){
    let room=instObj(what,proto);
    return msga('lost',[what])+"\n"+msga(room?'disapp':'disint',[what]);
  }
  push(recipient['o'],obje);
  wr_user(whomid,recipient);
  let res=msga('give',[what,whomid,whom]);
  if(eq(cur['uid'],whomid)){
    res+=' '+msg('funny');
  }
  return res;
}
function z_grant(oid){
  oid=withzone(oid);
  let st=0;
  let object=rd_obj(oid);
  if(!object){
    return 'No such object';
  }
  push(cur['user']['o'],[oid,st,object['d'][st],object['s']]);
  wr_user(cur['uid'],cur['user']);
  return msga('granted',[object['d'][st]]);
}
function z_haveGender(args){
  return eq(cur['userd']['g'],args[0]);
}
function z_haveObj(args){
  let args0=splitFill('=',args[0],2);
  let [obj,state]=args0;
  if(eq(state,'')&&len(args)>1){
    state=args[1];
  }
  obj=withzone(obj);
  return hasObj(cur['user'],obj,state)>=0;
}
function z_hereObj(args){
  let [obj,state]=splitFill('=',args[0],2);
  if(eq(state,'')&&len(args)>1){
    state=args[1];
  }
  return hasObj(cur['roomst'],obj,state)>=0;
}
function z_inv(){
  let objdescr=[];
  for(let o of getwdef(cur['user'],'o',[])){
    push(objdescr,o[2]);
  }
  if(len(objdescr)==0){
    return msg('inv-none');
  }
  return msga('inv',[join(', ',objdescr)]);
}
function z_look(){
  return look_int(cur['rid'],cur['room'],cur['roomst'],0);
}
function z_needClass(cls){
  expectedClass=cls;
  return 1;
}
function z_objState(args){
  let [target,change]=args;
  let [msge,what,obje,proto]=objFromRoom(target,0);
  if(!obje){
    return msge;
  }
  if(expectedClass&&!haskey(expectedClass,proto['f'])){
    return msg('nocls-'+expectedClass);
  }
  obje[1]=change;
  obje[2]=proto['d'][change];
  wr_roomst(cur['rid'],cur['roomst']);
  return msg('ok');
}
function z_reset(){
  if(len(cur['user']['o'])>0){
    return msg('nouserrst');
  }
  delkey(cur['roomst']['u'],cur['uid']);
  wr_roomst(cur['rid'],cur['roomst']);
  wr_handle(cur['userd']['h'],'!del');
  wr_user(cur['uid'],'!del');
  wr_userdata(cur['uid'],'!del');
  return msg('userreset');
}
function z_say(){
  let phrase=subst(cmdUnfiltered, String.raw`^\S+\s+`,'');
  let lastchr=ss(phrase,-1);
  let m=eq(lastchr,'?')?'asked':eq(lastchr,'!')?'excld':'said';
  return msga(m,[phrase]);
}
function z_social(arg){
  if(!isarray(arg)){
    return msga('',[arg]);
  }
  let whom=shift(arg);
  let ncase=3;
  if(match(arg[len(arg)-1], String.raw`\d+`)){
    ncase=pop(arg);
  }
  let action=msgrand(join(' ',arg));
  let [whomid,ncase2]=hereUser(whom,ncase);
  if(whomid==0){
    return msga('nouserhere',[whom]);
  }
  return msga('social'+ncase,[action,whomid,whom]);
}
function z_teleport(where){
  where=withzone(where);
  let newroom=rd_room(where);
  let newrs=rd_roomst(where);
  let newLook=look_int(where,newroom,newrs,1);
  let uhandle=cur['userd']['h'];
  let uid=cur['uid'];
  cur['user']['rm']=where;
  wr_user(uid,cur['user']);
  let userinroom=cur['roomst']['u'][uid];
  delkey(cur['roomst']['u'],uid);
  wr_roomst(cur['rid'],cur['roomst']);
  userinroom[1]=cur['ts'];
  newrs['u'][uid]=userinroom;
  wr_roomst(where,newrs);
  msga('exits',[uhandle]);
  cur['rid']=where;
  cur['room']=newroom;
  cur['roomst']=newrs;
  msga('enters',[uhandle]);
  return newLook;
}
function z_walk(userdir){
  userdir=lower(userdir);
  for(let way of cur['room']['w']){
    let [dir0,tail]=splitFill(' ',way,2);
    dir0=subst(dir0, String.raw`^\.`,'');
    let [dir,rulestr]=splitFill( String.raw`\?`,dir0,2);
    if(!eq(dir,userdir)){
      continue;
    }
    if(!eq(rulestr,'')){
      let rule=split( String.raw`\|`,rulestr);
      let predicate=shift(rule);
      if(!callname('z_'+predicate,[rule])){
        continue;
      }
    }
    let [tgt,msge]=splitFill( String.raw`\|`,tail,2);
    if(!eq(tgt,'')){
      msge=z_teleport(tgt)+(eq(msge,'')?'':"\n");
    }
    return msgrand(msge);
  }
  return msg('noway');
}
function z_ways(){
  let res={};
  for(let way of cur['room']['w']){
    let dir=subst(way, String.raw`\s.*`,'');
    if(!eq(ss(dir,0,1),'.')){
      res[subst(dir, String.raw`\|.*`,'')]=1;
    }
  }
  return msga('ways',[join(', ',Object.keys(res))]);
}
function amendMsg_en(msg,flex){
  return msg;
}
function filterInput_en(s){
  return trim(subst(s, String.raw`\s*\b(?:a|an|the)\b\s*`,' '));
}
let ves_ru={'m':'','f':'а','p':'и','sm':'ся','sf':'ась','sp':'ись','shm':'ёл','shf':'ла','shp':'ли','zm':'','zf':'ла','zp':'ли',};
function verbEnding_ru(v,flex){
  if(eq(ss(v,-1),'л')){
    if(!eq(ss(v,-3),'шёл')){
      return v+ves_ru[flex];
    }
    return ss(v,0,-2)+ves_ru['sh'+flex];
  }
  else if(eq(ss(v,-3),'лся')){
    return ss(v,0,-2)+ves_ru['s'+flex];
  }
  return v+ves_ru['z'+flex];
}
function amendMsg_ru(msg,flex){
  let m=matchcap(msg, String.raw`(\S+)#v`);
  let i=0;
  while(i<len(m)){
    let repl=verbEnding_ru(m[i],flex);
    msg=subst(msg,m[i]+'#v',repl);
    i+=1;
  }
  return msg;
}
function filterInput_ru(s){
  return s;
}
