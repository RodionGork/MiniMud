use v5.16;
use warnings;
use POSIX ();

sub getenv {
    my ($key, $def) = @_;
    return $ENV{$key} // $def;
}

sub logCmd {
    my ($cmd, $uid, $rid) = @_;
    my $time = POSIX::strftime("%j%H%M%S", gmtime);
    open(my $file, '>>:encoding(UTF-8)', '_game.log');
    say $file "$time $uid $rid $cmd";
    close($file);
}

sub unixtimesec {
    return time();
}

1;
