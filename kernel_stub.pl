use v5.16;
use warnings;
use File::Basename;
use lib dirname(__FILE__);
use POSIX;
require 'dbsql.pl';
require 'utils.pl';
require 'wizard.pl';

use Carp; $SIG{__DIE__} = sub { warn Carp::longmess(@_); };

my $amendMsgFunc = '';

my $lang = $ENV{'MUD_LANG'} // '';
if ($lang) {
    $amendMsgFunc = 'amendMsg';
    require "lang-$lang.pl";
}

my $wizPwd = $ENV{'MUD_WIZPWD'} // 'Pl0ugh!';
my $pathMem = 20;
my $timeScale = $ENV{'MUD_TIMESCALE'} // 1;
my $goSleepTime = 300 / $timeScale;
my $goExpiredTime = 600 / $timeScale;
my $maxObjInHands = 2;

my $cur;

