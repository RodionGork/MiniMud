use v5.16;
use warnings;
use utf8;
use File::Basename;
use lib dirname(__FILE__);
require 'dbsql.pl';
require 'utils.pl';
require 'wizard.pl';

my $amendMsgFunc = '';

my $lang = $ENV{'MUD_LANG'} // '';
if ($lang) {
    $amendMsgFunc = 'amendMsg_' . $lang;
}

