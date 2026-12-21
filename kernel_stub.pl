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
