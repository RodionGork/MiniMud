use v5.16;
use warnings;
use Encode qw(decode);

sub wizCmd {
    my ($cmd, $tail) = @{splitFill(' ', $_[0], 2)};
    my $fn = eval('\&w_' . $cmd);
    return &{$fn}($tail) if (defined &{$fn});
    return 'Unknown wiz command';
}

sub w_cmd {
    my ($rid, $pattern, $action) = @{splitFill(' ', $_[0], 3)};
    if ($rid eq '*') {
        my $cmds = rd_meta('cmds');
        push @$cmds, [$pattern, $action];
        wr_meta('cmds', $cmds);
        return 'command added globally';
    }
    $rid = rd_meta('zone') . ".$rid";
    my $room = rd_room($rid);
    return 'No such room' unless ($room);
    push @{$$room{'c'}}, [$pattern, $action];
    wr_room($rid, $room);
    return "command added to room #$rid";
}

sub w_import {
    my $fname = $_[0];
    kvload($fname);
    my $imports = rd_meta('import');
    unless (grep($_ eq $fname, @$imports)) {
        push @$imports, $fname;
        wr_meta('import', $imports);
    }
    return "data file $fname loaded and added to imports";
}

sub w_load {
    my $fname = $_[0] || 'gamedata.json';
    kvload($fname);
    my $imports = rd_meta('import');
    my $res = '';
    if ($imports) {
        for my $subfile (@$imports) {
            kvload($subfile);
            $res .= "subfile $subfile loaded\n";
        }
    }
    return $res . "data file $fname loaded";
}

sub w_log {
    my @params = split(/ /, $_[0]//'');
    my $cmd = 'tail -n' . (pop(@params)||7) . ' _game.log';
    $cmd .= "|head -n${params[0]}" if @params;
    return decode('UTF-8', `$cmd`);
}

sub w_msg {
    my ($key, $phrase) = @{splitFill(' ', $_[0], 2)};
    wr_msg($key, $phrase);
    return "message added for #$key";
}

sub w_nukedb {
    my $withusers = $_[0] || 0;
    kvnuke($withusers);
    return 'database nuked' . $withusers;
}

sub w_obj {
    my ($tag, $descr) = @{splitFill(' ', $_[0], 2)};
    my ($oid, $synonyms) = @{splitFill(':', $tag, 2)};
    $oid = rd_meta('zone') . ".$oid";
    my $proto = initObj($descr, $synonyms);
    wr_obj($oid, $proto);
    my $where = instObj($oid, $proto);
    if ($where) {
        $where = " and put to room #$where";
    }
    return "obj #$oid added$where";
}

sub w_odescr {
    my ($oid, $descr) = @{splitFill(' ', $_[0], 2)};
    $oid = rd_meta('zone') . ".$oid";
    wr_objdes($oid, $descr);
    return "descr added for object #$oid";
}

sub w_rdescr {
    my ($rid, $descr) = @{splitFill(' ', $_[0], 2)};
    $rid = rd_meta('zone') . ".$rid";
    wr_roomdes($rid, $descr);
    return "descr added for room #$rid";
}

sub w_room {
    my ($rid0, $descr) = @{splitFill(' ', $_[0], 2)};
    my $rid = rd_meta('zone') . ".$rid0";
    wr_room($rid, initRoom($descr));
    my $roomst = rd_roomst($rid);
    wr_roomst($rid, {}) if (!$roomst);
    if ($rid0 eq 'start') {
        wr_meta('start', $rid);
        z_teleport($rid);
    }
    return "room $rid added";
}

sub w_save {
    my $fname = $_[0] || 'gamedata.json';
    kvsave($fname);
    return "data file $fname saved";
}

sub w_saveclear {
    my $fname = $_[0] || 'gamedata.json';
    z_reset();
    kvsave($fname);
    return "data file $fname saved";
}

sub w_tlpt {
    my $tgt = shift @_;
    return 'no such room' if !defined rd_room($tgt);
    return z_teleport($tgt);
}

sub w_way {
    my ($rid1, $dir) = @{splitFill(' ', $_[0], 2)};
    $rid1 = rd_meta('zone') . ".$rid1";
    my $room = rd_room($rid1);
    return 'No source room' if (!$room);
    push @{$$room{'w'}}, $dir;
    wr_room($rid1, $room);
    return "path from $rid1 added";
}

sub w_zone {
    wr_meta('zone', $_[0]);
    return "zone changed to $_[0]";
}

sub inspect {
    my $cmd = $_[0];
    my $j = JSON::PP->new->allow_nonref;
    if (substr($cmd, 0, 2) eq '//') {
        $j = $j->pretty;
        $cmd = substr $cmd, 1;
    }
    my @cmd = split '=', substr $cmd, 1;
    my $replace;
    if (@cmd > 1) {
        $replace = $cmd[1];
        $replace = [] if ($replace eq '[]');
        $replace = {} if ($replace eq '{}');
    }
    my @path = split '/', $cmd[0];
    my $key = shift @path;
    my $par;
    my $obj = kvget($key);
    return "No such record in storage: $key" unless ($obj || @path == 0 && defined($replace));
    my $elem = $obj;
    my $subkey = $key;
    my $parIsHash = 1;
    while (@path) {
        $subkey = shift @path;
        $par = $elem;
        $parIsHash = ref($elem) eq 'HASH';
        $elem = $parIsHash ? $$elem{$subkey} : $$elem[$subkey];
        return "No subkey: $subkey" unless (defined($elem) || @path == 0 && defined($replace));
    }
    return $j->encode($elem//"No leaf for key $subkey") unless (defined $replace);
    if ($replace ne '-') {
        if ($parIsHash) {
            $$par{$subkey} = $replace;
        } else {
            $$par[$subkey] = $replace;
        }
    } else {
        if ($parIsHash) {
            delete $$par{$subkey};
        } else {
            splice @$par, $subkey, 1;
        }
    }
    kvset($key, $obj//$replace);
    return "saved '$key': $replace";
}

1;
