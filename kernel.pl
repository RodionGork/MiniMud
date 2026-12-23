use v5.16;
use warnings;
use utf8;
use File::Basename;
use lib dirname(__FILE__);
require 'dbsql.pl';
require 'utils.pl';
require 'wizard.pl';

my $lang = $ENV{'MUD_LANG'} // 'en';
my $amendMsgFunc = 'amendMsg_' . $lang;
my $filterInputFunc = 'filterInput_' . $lang;
use v5.16;use warnings;
sub callname{(\&{$_[0]})->(@{$_[1]});}
sub delkey{delete($_[0]->{$_[1]});}
sub streq{$_[0] eq $_[1];}
sub getwdef {($_[0])->{$_[1]}//$_[2];}
sub haskey{defined $_[1]->{$_[0]};}
sub isarray{ref($_[0]) eq "ARRAY";}
sub ajoin{join $_[0], @{$_[1]}}
sub hkeys{my @res = keys(%{$_[0]}); \@res;}
sub len{scalar @{$_[0]};}
sub match{$_[0] =~ qr/$_[1]/;}
sub matchcap{my @r = $_[0] =~ qr/$_[1]/;@r?\@r:0;}
sub apop{pop @{$_[0]};}
sub apush{push @{$_[0]}, $_[1];}
sub ashift{shift @{$_[0]};}
sub asplit{my @res = split($_[0],$_[1],($_[2]//0)); \@res;}
sub subst{$_[0] =~ s/$_[1]/$_[2]/rg;}
sub trim{$_[0] =~ s/^\s+|\s+$//rg;}
sub aunshift{unshift @{$_[0]}, $_[1];}
sub writeln{say(@_);}
my $wizPwd=getenv('MUD_WIZPWD','Pl0ugh!');
my $pathMem=20;
my $timeScale=getenv('MUD_TIMESCALE',1);
my $goSleepTime=300/$timeScale;
my $goExpiredTime=600/$timeScale;
my $maxObjInHands=2;
my $cmdUnfiltered='';
my $expectedClass=0;
my $cur={};
sub splitFill{ my ($sep,$str,$lim)= @_;
  my $res=asplit($sep,$str,$lim);
  while(len($res)<$lim){
    apush($res,'');
  }
  return $res;
}
sub wr_handle{ my ($id,$v)= @_;
  kvset($id . '-h',$v);
}
sub rd_handle{ my ($id)= @_;
  return kvget($id . '-h');
}
sub wr_meta{ my ($rid,$v)= @_;
  kvset($rid . '-x',$v);
}
sub rd_meta{ my ($rid)= @_;
  return kvget($rid . '-x');
}
sub wr_msg{ my ($rid,$v)= @_;
  kvset($rid . '-m',$v);
}
sub rd_msg{ my ($rid)= @_;
  return kvget($rid . '-m');
}
sub wr_obj{ my ($rid,$v)= @_;
  kvset($rid . '-o',$v);
}
sub rd_obj{ my ($rid)= @_;
  return kvget($rid . '-o');
}
sub wr_objdes{ my ($rid,$v)= @_;
  kvset($rid . '-od',$v);
}
sub rd_objdes{ my ($rid)= @_;
  return kvget($rid . '-od');
}
sub wr_room{ my ($rid,$v)= @_;
  kvset($rid . '-r',$v);
}
sub rd_room{ my ($rid)= @_;
  return kvget($rid . '-r');
}
sub wr_roomst{ my ($rid,$v)= @_;
  kvset($rid . '-rs',$v);
}
sub rd_roomst{ my ($rid)= @_;
  my $rs=kvget($rid . '-rs');
  return $rs?$rs:{'o'=>[],'u'=>{},};
}
sub wr_roomdes{ my ($rid,$v)= @_;
  kvset($rid . '-rd',$v);
}
sub rd_roomdes{ my ($rid)= @_;
  return kvget($rid . '-rd');
}
sub wr_user{ my ($uid,$v)= @_;
  kvset($uid . '-u',$v);
}
sub rd_user{ my ($uid)= @_;
  return kvget($uid . '-u');
}
sub wr_userdata{ my ($uid,$v)= @_;
  kvset($uid . '-ud',$v);
}
sub rd_userdata{ my ($uid)= @_;
  return kvget($uid . '-ud');
}
sub action{ my ($fname,$params,$matches)= @_;
  my $i=0;
  while($i<len($params)){
    my $v=$$params[$i];
    if(match($v,'^\$\d')){
      $$params[$i]=$$matches[substr($v,1,1)-1];
    }
    $i+=1;
  }
  updateUserTimestamp();
  return callname('z_' . $fname,len($params)==1?[$$params[0]]:[$params]);
}
sub cmdMatchAndAct{ my ($pat,$cmd,$act)= @_;
  my $m=matchcap($cmd,'^(?i)' . $pat . '$');
  if(!$m){
    return '';
  }
  $expectedClass=0;
  if(streq(substr($act,0,1),'[')){
    my ($predicate,$tail)=@{splitFill(' ',substr($act,1),2)};
    my ($predargs,$act0)=@{asplit(']\s+',$tail,2)};
    if(!callname('z_' . $predicate,[[$predargs]])){
      return '';
    }
    $act=$act0;
  }
  my $res=[];
  for my $a (@{asplit('\s*;\s*',$act)}){
    if(streq(substr($a,0,1),'@')){
      my $params=[];
      my ($verb,$paramstr)=@{asplit(' ',substr($a,1),2)};
      if($paramstr){
        $params=streq(substr($paramstr,0,1),'!')?[substr($paramstr,1)]:asplit(' ',$paramstr);
      }
      my $hush=0;
      if(streq(substr($verb,0,1),'~')){
        $hush=1;
        $verb=substr($verb,1);
      }
      my $aa=action($verb,$params,$m);
      if(!$hush){
        apush($res,$aa);
      }
    }
    else{
      apush($res,msgrand($a));
    }
  }
  return ajoin("\n",$res);
}
sub expireChar{ my ($charid,$rid,$roomst)= @_;
  my $char=rd_user($charid);
  my $objs=$$char{'o'};
  if(len($objs)==0){
    return;
  }
  my $objrec=apop($objs);
  wr_user($charid,$char);
  my $proto=rd_obj($$objrec[0]);
  if(haskey('nodrop',$$proto{'f'})){
    instObj($$objrec[0],$proto);
  }
  else{
    apush($$roomst{'o'},$objrec);
    wr_roomst($rid,$roomst);
  }
}
sub hasObj{ my ($where,$what,$state)= @_;
  my $objs=$$where{'o'};
  if(!$objs){
    return -1;
  }
  my $i=0;
  while($i<len($objs)){
    my $obje=$$objs[$i];
    if(objNameMatch($what,1,$$obje[0],$$obje[3])&&(streq($state,'')||streq($state,$$obje[1]))){
      return $i;
    }
    $i+=1;
  }
  return -1;
}
sub hereUser{ my ($target,$ncase)= @_;
  if(getwdef(getwdef($$cur{'room'},'f',{}),'loner',0)){
    return [0,''];
  }
  my $users=$$cur{'roomst'}{'u'};
  for my $uid (@{hkeys($users)}){
    my $val=$$users{$uid};
    my $cases=asplit(' ',$$val[2]);
    my $name=($ncase&&$ncase<=len($cases))?$$cases[$ncase-1]:$$val[0];
    if(streq($name,$target)){
      return [$uid,$name];
    }
  }
  return [0,''];
}
sub initObj{ my ($textWithFlags,$synonyms)= @_;
  my ($text,$flags)=@{initTrailingFlags($textWithFlags)};
  my $descr=asplit('\|',$text);
  my $i=0;
  while($i<len($descr)){
    $$descr[$i]=trim($$descr[$i]);
    $i+=1;
  }
  return {'d'=>$descr,'f'=>$flags,'s'=>$synonyms,};
}
sub initRoom{ my ($initstr)= @_;
  my ($text,$flags)=@{initTrailingFlags($initstr)};
  return {'d'=>$text,'w'=>[],'f'=>$flags,};
}
sub initTrailingFlags{ my ($initstr)= @_;
  my $arg=asplit('\s+#',$initstr);
  my $text=ashift($arg);
  my $flags={};
  for my $a (@{$arg}){
    my ($f,$v)=@{splitFill(':',$a,2)};
    $$flags{$f}=numOrStr($v||1);
  }
  return [$text,$flags];
}
sub initUser{ my ($uid)= @_;
  my $start=rd_meta('start')||'start';
  my $usr={'rm'=>$start,'o'=>[],'seen'=>[],'ev'=>[],'f'=>{},};
  wr_user($uid,$usr);
  my $uhandle=randomHandle();
  my $userd={'h'=>$uhandle,'n'=>$uhandle,'g'=>'f','d'=>'',};
  wr_userdata($uid,$userd);
  wr_handle($uhandle,$uid);
  my $roomst=rd_roomst($start);
  $$roomst{'u'}{$uid}=[$uhandle,0,$$userd{'n'}];
  wr_roomst($start,$roomst);
  return $usr;
}
sub instObj{ my ($oid,$proto)= @_;
  my $start=getwdef($$proto{'f'},'s','');
  if(!$start){
    return '';
  }
  my $state=getwdef($$proto{'f'},'init',0);
  my $places=asplit(',',$start);
  my $rid=withzone2($$places[int(rand()*len($places))],$oid);
  my $roomst=rd_roomst($rid);
  if(!$roomst){
    writeln('No such room: ',$rid);
    return '';
  }
  my $obje=rd_obj($oid);
  if(!$obje){
    writeln('No such object: ',$obje);
    return '';
  }
  apush($$roomst{'o'},[$oid,$state,$$obje{'d'}[$state],$$obje{'s'}]);
  wr_roomst($rid,$roomst);
  return $rid;
}
sub isAwake{ my ($t)= @_;
  return $$cur{'ts'}-$t<=$goSleepTime;
}
sub isExpiring{ my ($t)= @_;
  return $$cur{'ts'}-$t>$goExpiredTime;
}
sub look_int{ my ($rid,$rm,$roomst,$short)= @_;
  my $descr=getwdef($rm,'d','no room #' . $rid);
  my ($res,$long)=@{splitFill('\|',$descr,2)};
  $res=paint($res,'H');
  if($short){
    $short=0;
    for my $vis (@{$$cur{'user'}{'seen'}}){
      if(streq($vis,$rid)){
        $short=1;
      }
    }
  }
  if(!streq($long,'')&&!$short){
    $res.="\n" . $long;
  }
  my $objdescr=[];
  for my $rob (@{getwdef($roomst,'o',[])}){
    apush($objdescr,paint($$rob[2],'O'));
  }
  if(len($objdescr)>0){
    $res.="\n" . msga('hereare',[ajoin(', ',$objdescr)]);
  }
  my $flags=getwdef($rm,'f',{});
  my $loner=getwdef($flags,'loner',0);
  my $uid=$$cur{'uid'};
  for my $u (@{hkeys($$roomst{'u'})}){
    if(streq($u,$uid)){
      next;
    }
    my $urec=$$roomst{'u'}{$u};
    if(!isExpiring($$urec[1])){
      my $udescr=msga(isAwake($$urec[1])?'hereuser':'heresleep',[$$urec[0]]);
      if(!$loner){
        $res.="\n" . paint($udescr,'U');
      }
    }
    else{
      expireChar($u,$rid,$roomst);
    }
  }
  markSeen($rid);
  return $res;
}
sub markSeen{ my ($rid)= @_;
  my $seen=$$cur{'user'}{'seen'};
  my $pos=0;
  while($pos<len($seen)){
    if(streq($$seen[$pos],$rid)){
      last;
    }
    $pos+=1;
  }
  if($pos<len($seen)){
    while($pos<len($seen)-1){
      $$seen[$pos]=$$seen[$pos+1];
      $pos+=1;
    }
    apop($seen);
  }
  aunshift($seen,$rid);
  while(len($seen)>$pathMem){
    apop($seen);
  }
  wr_user($$cur{'uid'},$$cur{'user'});
}
sub msg{ my ($key)= @_;
  return msga($key,[]);
}
sub msga{ my ($key,$args)= @_;
  my $msge=$key?rd_msg($key):ashift($args);
  if(!$msge){
    return 'msg: #' . $key . (len($args)?' [' . ajoin(',',$args) . ']':'');
  }
  $msge=msgrand($msge);
  my $i=0;
  while($i<len($args)){
    $msge=subst($msge,'\$' . ($i+1),$$args[$i]);
    $i+=1;
  }
  if(match($msge,'\$u')){
    my $msg1=subst($msge,'\$u',$$cur{'userd'}{'h'});
    $msge=subst($msge,'\$u',you(0));
    if($amendMsgFunc){
      $msge=callname($amendMsgFunc,[$msge,'p']);
      $msg1=callname($amendMsgFunc,[$msg1,$$cur{'userd'}{'g'}]);
    }
    my ($whomid,$msg2)=@{['','']};
    if(match($msge,'\$v')){
      my $ncase=substr($msge,index($msge,'$v')+2,1);
      my $whom=apop($args);
      $whomid=apop($args);
      $msge=subst($msge,'\$v\d',$whom);
      $msg2=subst($msg1,'\$v\d',you($ncase));
      $msg1=subst($msg1,'\$v\d',$whom);
    }
    notify($msg1,$whomid,$msg2);
  }
  return $msge;
}
sub msgrand{ my ($m)= @_;
  my $ms=asplit('\|',$m);
  return $$ms[int(rand()*len($ms))];
}
sub newUserComes{ my ($uid,$cmd)= @_;
  my $cmds=rd_meta('cmds')||[];
  if(len($cmds)==0){
    $cmds=[["ready","Banzai! :)"]];
  }
  for my $c (@{$cmds}){
    if(match($cmd,'^(?i)' . $$c[0] . '$')&&streq($$c[1],'Banzai! :)')){
      initUser($uid);
      return msg('greetnew');
    }
  }
  return msg('newuser');
}
sub notify{ my ($msg,$whomid,$msg2)= @_;
  my $uid=$$cur{'uid'};
  my $rs=$$cur{'roomst'};
  my $users=$$rs{'u'};
  if(getwdef(getwdef($$cur{'room'},'f',{}),'loner',0)){
    return;
  }
  for my $id (@{hkeys($users)}){
    my $urec=$$users{$id};
    if(streq($id,$uid)||!isAwake($$urec[1])){
      next;
    }
    my $other=rd_user($id);
    apush($$other{'ev'},streq($id,$whomid)?$msg2:$msg);
    wr_user($id,$other);
  }
}
sub numOrStr{ my ($v)= @_;
  return match($v,'^\d.*')?int($v):($v . "");
}
sub objFrom{ my ($where,$what,$detach,$nomsg)= @_;
  my $idx=hasObj($where,$what,'');
  if($idx<0){
    return [msga($nomsg,[$what]),0,0,0];
  }
  my $obje=$$where{'o'}[$idx];
  my $oid=$$obje[0];
  my $proto=rd_obj($oid);
  if($detach){
    if(haskey('noget',$$proto{'f'})){
      return [msg('noget'),0,0,0];
    }
    my $last=apop($$where{'o'});
    if($idx<len($$where{'o'})){
      $$where{'o'}[$idx]=$last;
    }
  }
  return ['',$what,$obje,$proto];
}
sub objFromRoom{ my ($what,$detach)= @_;
  return objFrom($$cur{'roomst'},$what,$detach,'noobj');
}
sub objFromUser{ my ($what,$detach)= @_;
  return objFrom($$cur{'user'},$what,$detach,'haveno');
}
sub objNameMatch{ my ($name,$flex,$oid,$syn)= @_;
  if(streq($name,$oid)||streq($name,subst($oid,'.*\.',''))){
    return 1;
  }
  for my $s (@{asplit('\,',$syn)}){
    my $cases=asplit('\|',$s);
    if(streq($name,$$cases[$flex<len($cases)?$flex:0])){
      return 1;
    }
  }
  return 0;
}
sub paint{ my ($s,$c)= @_;
  return match($s,'%:')?$s:'%:' . $c . $s . ':%';
}
sub randomHandle{
  my $noun=['zaya','ptec','pchol','wowk','lissa','luan','kyrin','bear','schmel','zhook','tigra'];
  my $adj=['happy','sad','jolly','jumping','hideous','proud','cute','stout','vulgar','creative','flying','cold','hot'];
  while(1){
    my $h=$$adj[int(rand()*len($adj))] . '-' . $$noun[int(rand()*len($noun))];
    if(!rd_handle($h)){
      return $h;
    }
  }
}
sub reportEvents{ my ($uid,$usr)= @_;
  if(!$usr){
    return '';
  }
  my $evs=[];
  for my $e (@{$$usr{'ev'}}){
    apush($evs,paint($e,'E'));
  }
  my $res=ajoin("\n",$evs);
  $$usr{'ev'}=[];
  wr_user($uid,$usr);
  return $res;
}
sub runCmd{ my ($uid,$cmd)= @_;
  $cmdUnfiltered=$cmd;
  $cmd=callname($filterInputFunc,[$cmd]);
  my ($verb,$tail)=@{splitFill(' ',$cmd,2)};
  my $usr=rd_user($uid);
  my $events=reportEvents($uid,$usr);
  if(streq($cmd,'chkevt')){
    return $events;
  }
  if(!$usr){
    return newUserComes($uid,$cmd);
  }
  if(!streq($events,'')){
    $events.="\n";
  }
  my $ud=rd_userdata($uid);
  my $rid=$$usr{'rm'};
  my $roome=rd_room($rid)||{};
  $cur={'uid'=>$uid,'user'=>$usr,'userd'=>$ud,'ts'=>unixtimesec(),'rid'=>$rid,'room'=>$roome,'roomst'=>rd_roomst($rid),};
  my $wizard=$$cur{'ts'}<($$usr{'wiz'}||0);
  if(!($wizard&&streq(substr($cmd,0,1),'!'))){
    logCmd($cmd,$$cur{'uid'},$$cur{'rid'});
  }
  for my $c (@{$$roome{'c'}||[]}){
    my $res=cmdMatchAndAct($$c[0],$cmd,$$c[1]);
    if($res){
      return $events . $res;
    }
  }
  for my $c (@{rd_meta('cmds')||[]}){
    my $res=cmdMatchAndAct($$c[0],$cmd,$$c[1]);
    if($res){
      return $events . $res;
    }
  }
  if(streq($verb,'wizpwd')&&streq($tail,$wizPwd)){
    $$usr{'wiz'}=$$cur{'ts'}+600;
    wr_user($uid,$usr);
    return '10 min';
  }
  if($wizard){
    my $first=substr($cmd,0,1);
    if(streq($first,'!')){
      return wizCmd(substr($cmdUnfiltered,1));
    }
    if(streq($first,'/')){
      return inspect($cmdUnfiltered);
    }
  }
  return $events . msg('nocmd');
}
sub updateUserTimestamp{
  my $roomst=$$cur{'roomst'};
  my $uid=$$cur{'uid'};
  if($$cur{'ts'}-$$roomst{'u'}{$uid}[1]>$goSleepTime/2){
    $$roomst{'u'}{$uid}[1]=$$cur{'ts'};
    wr_roomst($$cur{'rid'},$roomst);
  }
}
sub withzone{ my ($id)= @_;
  return withzone2($id,$$cur{'rid'});
}
sub withzone2{ my ($id,$src)= @_;
  return match($id,'\.')?$id:subst($src,'\..*','') . '.' . $id;
}
my $youcases=0;
sub you{ my ($ncase)= @_;
  if(!$youcases){
    $youcases=asplit(' ',msg('you'));
    while(len($youcases)<4){
      apush($youcases,$$youcases[0]);
    }
  }
  return $$youcases[$ncase];
}
sub z_chdescr{ my ($descr)= @_;
  $$cur{'userd'}{'d'}=$descr;
  wr_userdata($$cur{'uid'},$$cur{'userd'});
  return msg('descrchanged');
}
sub z_chgender{ my ($gen)= @_;
  $gen=substr($gen,0,1);
  $$cur{'userd'}{'g'}=$gen;
  wr_userdata($$cur{'uid'},$$cur{'userd'});
  return msg('gender.' . $gen);
}
sub z_chname{ my ($cases)= @_;
  my $nom=ashift($cases);
  if(rd_handle($nom)){
    return msg('nameexists');
  }
  wr_handle($$cur{'userd'}{'h'},'!del');
  wr_handle($nom,$$cur{'uid'});
  $$cur{'userd'}{'n'}=ajoin(' ',$cases);
  $$cur{'userd'}{'h'}=$nom;
  wr_userdata($$cur{'uid'},$$cur{'userd'});
  my $userinroom=$$cur{'roomst'}{'u'}{$$cur{'uid'}};
  $$userinroom[0]=$nom;
  $$userinroom[2]=$$cur{'userd'}{'n'};
  wr_roomst($$cur{'rid'},$$cur{'roomst'});
  aunshift($cases,$nom);
  return msga('namechanged',$cases);
}
sub z_drop{ my ($objname)= @_;
  my ($msge,$what,$obje,$proto)=@{objFromUser($objname,1)};
  if(!$obje){
    return $msge;
  }
  wr_user($$cur{'uid'},$$cur{'user'});
  if(haskey('nodrop',$$proto{'f'})){
    my $room=instObj($$obje[0],$proto);
    return msga($room?'disapp':'disint',[$what]);
  }
  apush($$cur{'roomst'}{'o'},$obje);
  wr_roomst($$cur{'rid'},$$cur{'roomst'});
  return msga('drop',[$what]);
}
sub z_examine{ my ($arg)= @_;
  my ($what,$cls)=@{splitFill(':',$arg,2)};
  if(streq($what,'here')){
    my $rd=rd_roomdes($$cur{'rid'});
    return $rd?$rd:msg('nodescr');
  }
  my $oid=0;
  my $roomst=$$cur{'roomst'};
  my $idx=hasObj($roomst,$what,'');
  if($idx>=0){
    $oid=$$roomst{'o'}[$idx][0];
  }
  else{
    my $usr=$$cur{'user'};
    $idx=hasObj($usr,$what,'');
    if($idx>=0){
      $oid=$$usr{'o'}[$idx][0];
    }
  }
  if($oid){
    my $descr=rd_objdes($oid);
    if($expectedClass){
      my $proto=rd_obj($oid);
      if(!haskey($expectedClass,$$proto{'f'})){
        return msg('nocls-' . $expectedClass);
      }
    }
    return $descr?$descr:msg('nodescr');
  }
  my $ud=$$cur{'userd'};
  if(!streq($what,'self')){
    my ($uid,$name)=@{hereUser($what,3)};
    if(!$uid){
      return msg('noobj');
    }
    $ud=rd_userdata($uid);
  }
  return $$ud{'d'}?$$ud{'d'}:msg('nodescr');
}
sub z_get{ my ($objname)= @_;
  if(len($$cur{'user'}{'o'})>=$maxObjInHands){
    return msga('nocapacity',[you(2)]);
  }
  my ($msge,$what,$obje,$proto)=@{objFromRoom($objname,1)};
  if(!$obje){
    return $msge;
  }
  wr_roomst($$cur{'rid'},$$cur{'roomst'});
  apush($$cur{'user'}{'o'},$obje);
  wr_user($$cur{'uid'},$$cur{'user'});
  return msga('get',[$what]);
}
sub z_give{ my ($args)= @_;
  my ($objword,$whom)=@{$args};
  my ($msge,$what,$obje,$proto)=@{objFromUser($objword,1)};
  if(!$obje){
    return $msge;
  }
  my ($whomid,$ncase)=@{hereUser($whom,2)};
  if(!$whomid){
    return msga('nouserhere',[$whom]);
  }
  my $recipient=rd_user($whomid);
  if(len($$recipient{'o'})>=$maxObjInHands){
    return msga('nocapacity',[$whom]);
  }
  wr_user($$cur{'uid'},$$cur{'user'});
  if(haskey('nogive',$$proto{'f'})){
    my $room=instObj($what,$proto);
    return msga('lost',[$what]) . "\n" . msga($room?'disapp':'disint',[$what]);
  }
  apush($$recipient{'o'},$obje);
  wr_user($whomid,$recipient);
  my $res=msga('give',[$what,$whomid,$whom]);
  if(streq($$cur{'uid'},$whomid)){
    $res.=' ' . msg('funny');
  }
  return $res;
}
sub z_grant{ my ($oid)= @_;
  $oid=withzone($oid);
  my $st=0;
  my $object=rd_obj($oid);
  if(!$object){
    return 'No such object';
  }
  apush($$cur{'user'}{'o'},[$oid,$st,$$object{'d'}[$st],$$object{'s'}]);
  wr_user($$cur{'uid'},$$cur{'user'});
  return msga('granted',[$$object{'d'}[$st]]);
}
sub z_haveGender{ my ($args)= @_;
  return streq($$cur{'userd'}{'g'},$$args[0]);
}
sub z_haveObj{ my ($args)= @_;
  my $args0=splitFill('=',$$args[0],2);
  my ($obj,$state)=@{$args0};
  if(streq($state,'')&&len($args)>1){
    $state=$$args[1];
  }
  $obj=withzone($obj);
  return hasObj($$cur{'user'},$obj,$state)>=0;
}
sub z_hereObj{ my ($args)= @_;
  my ($obj,$state)=@{splitFill('=',$$args[0],2)};
  if(streq($state,'')&&len($args)>1){
    $state=$$args[1];
  }
  return hasObj($$cur{'roomst'},$obj,$state)>=0;
}
sub z_inv{
  my $objdescr=[];
  for my $o (@{getwdef($$cur{'user'},'o',[])}){
    apush($objdescr,$$o[2]);
  }
  if(len($objdescr)==0){
    return msg('inv-none');
  }
  return msga('inv',[ajoin(', ',$objdescr)]);
}
sub z_look{
  return look_int($$cur{'rid'},$$cur{'room'},$$cur{'roomst'},0);
}
sub z_needClass{ my ($cls)= @_;
  $expectedClass=$cls;
  return 1;
}
sub z_objState{ my ($args)= @_;
  my ($target,$change)=@{$args};
  my ($msge,$what,$obje,$proto)=@{objFromRoom($target,0)};
  if(!$obje){
    return $msge;
  }
  if($expectedClass&&!haskey($expectedClass,$$proto{'f'})){
    return msg('nocls-' . $expectedClass);
  }
  $$obje[1]=$change;
  $$obje[2]=$$proto{'d'}[$change];
  wr_roomst($$cur{'rid'},$$cur{'roomst'});
  return msg('ok');
}
sub z_reset{
  if(len($$cur{'user'}{'o'})>0){
    return msg('nouserrst');
  }
  delkey($$cur{'roomst'}{'u'},$$cur{'uid'});
  wr_roomst($$cur{'rid'},$$cur{'roomst'});
  wr_handle($$cur{'userd'}{'h'},'!del');
  wr_user($$cur{'uid'},'!del');
  wr_userdata($$cur{'uid'},'!del');
  return msg('userreset');
}
sub z_say{
  my $phrase=subst($cmdUnfiltered,'^\S+\s+','');
  my $lastchr=substr($phrase,-1);
  my $m=streq($lastchr,'?')?'asked':streq($lastchr,'!')?'excld':'said';
  return msga($m,[$phrase]);
}
sub z_social{ my ($arg)= @_;
  if(!isarray($arg)){
    return msga('',[$arg]);
  }
  my $whom=ashift($arg);
  my $ncase=3;
  if(match($$arg[len($arg)-1],'\d+')){
    $ncase=apop($arg);
  }
  my $action=msgrand(ajoin(' ',$arg));
  my ($whomid,$ncase2)=@{hereUser($whom,$ncase)};
  if($whomid==0){
    return msga('nouserhere',[$whom]);
  }
  return msga('social' . $ncase,[$action,$whomid,$whom]);
}
sub z_teleport{ my ($where)= @_;
  $where=withzone($where);
  my $newroom=rd_room($where);
  my $newrs=rd_roomst($where);
  my $newLook=look_int($where,$newroom,$newrs,1);
  my $uhandle=$$cur{'userd'}{'h'};
  my $uid=$$cur{'uid'};
  $$cur{'user'}{'rm'}=$where;
  wr_user($uid,$$cur{'user'});
  my $userinroom=$$cur{'roomst'}{'u'}{$uid};
  delkey($$cur{'roomst'}{'u'},$uid);
  wr_roomst($$cur{'rid'},$$cur{'roomst'});
  $$userinroom[1]=$$cur{'ts'};
  $$newrs{'u'}{$uid}=$userinroom;
  wr_roomst($where,$newrs);
  msga('exits',[$uhandle]);
  $$cur{'rid'}=$where;
  $$cur{'room'}=$newroom;
  $$cur{'roomst'}=$newrs;
  msga('enters',[$uhandle]);
  return $newLook;
}
sub z_walk{ my ($userdir)= @_;
  $userdir=lc($userdir);
  for my $way (@{$$cur{'room'}{'w'}}){
    my ($dir0,$tail)=@{splitFill(' ',$way,2)};
    $dir0=subst($dir0,'^\.','');
    my ($dir,$rulestr)=@{splitFill('\?',$dir0,2)};
    if(!streq($dir,$userdir)){
      next;
    }
    if(!streq($rulestr,'')){
      my $rule=asplit('\|',$rulestr);
      my $predicate=ashift($rule);
      if(!callname('z_' . $predicate,[$rule])){
        next;
      }
    }
    my ($tgt,$msge)=@{splitFill('\|',$tail,2)};
    if(!streq($tgt,'')){
      $msge=z_teleport($tgt) . (streq($msge,'')?'':"\n");
    }
    return msgrand($msge);
  }
  return msg('noway');
}
sub z_ways{
  my $res={};
  for my $way (@{$$cur{'room'}{'w'}}){
    my $dir=subst($way,'\s.*','');
    if(!streq(substr($dir,0,1),'.')){
      $$res{subst($dir,'\|.*','')}=1;
    }
  }
  return msga('ways',[ajoin(', ',hkeys($res))]);
}
sub amendMsg_en{ my ($msg,$flex)= @_;
  return $msg;
}
sub filterInput_en{ my ($s)= @_;
  return trim(subst($s,'\s*\b(?:a|an|the)\b\s*',' '));
}
my $ves_ru={'m'=>'','f'=>'а','p'=>'и','sm'=>'ся','sf'=>'ась','sp'=>'ись','shm'=>'ёл','shf'=>'ла','shp'=>'ли','zm'=>'','zf'=>'ла','zp'=>'ли',};
sub verbEnding_ru{ my ($v,$flex)= @_;
  if(streq(substr($v,-1),'л')){
    if(!streq(substr($v,-3),'шёл')){
      return $v . $$ves_ru{$flex};
    }
    return substr($v,0,-2) . $$ves_ru{'sh' . $flex};
  }
  elsif(streq(substr($v,-3),'лся')){
    return substr($v,0,-2) . $$ves_ru{'s' . $flex};
  }
  return $v . $$ves_ru{'z' . $flex};
}
sub amendMsg_ru{ my ($msg,$flex)= @_;
  my $m=matchcap($msg,'(\S+)#v');
  my $i=0;
  while($i<len($m)){
    my $repl=verbEnding_ru($$m[$i],$flex);
    $msg=subst($msg,$$m[$i] . '#v',$repl);
    $i+=1;
  }
  return $msg;
}
sub filterInput_ru{ my ($s)= @_;
  return $s;
}
1;
