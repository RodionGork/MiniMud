use v5.16;
use warnings;
use File::Basename;
use lib dirname(__FILE__);
require 'dbsql.pl';
require 'utils.pl';
require 'wizard.pl';

my $amendMsgFunc = '';

my $lang = $ENV{'MUD_LANG'} // '';
if ($lang) {
    $amendMsgFunc = 'amendMsg';
    require "lang-$lang.pl";
}

