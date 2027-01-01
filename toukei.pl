#!/usr/bin/perl
use strict;
use warnings;

use open qw( :std :encoding(utf8) );
use utf8;
use CGI ":standard";
use CGI::Carp qw(warningsToBrowser fatalsToBrowser);
use lib qw(/var/www/html/heart/mod);
use Data::Dump qw(dump);
use POSIX;
use Scalar::Util qw(looks_like_number);

use Kahifu::Junbi;
use Kahifu::Template qw{dict};
use Hyouka::Infra qw{date_split};

my $uri = Kahifu::Template::fetch_uri(__FILE__);
my $ami = Kahifu::Template::fetch_ami($uri);

print "Content-type: text/html\n\n";

print Kahifu::Template::html_header($ami);
print "<link rel=\"stylesheet\" href=\"/chronicle/style/sumi.css\" />";
print "<link rel=\"stylesheet\" href=\"/chronicle/style/gokusaisiki.css\" />";
print "<link rel=\"stylesheet\" href=\"/chronicle/style/keitai.css\" />" if Kahifu::Infra::mobile();
print Kahifu::Template::html_saki("${\(Kahifu::Template::dict('HYOUKA_TITLE'))}<span>${\(Kahifu::Template::dict('EIGOYOU_KUUHAKU'))}${\(Kahifu::Template::dict('HYOUKA_SUBTITLE'))}</span>", undef, "Hyouka", 0);

my $dbh = Kahifu::Setuzoku::sql('kangeiroku');
my %cookie = CGI::Cookie->fetch;
my $query = CGI->new;
my %url_get = $query->Vars();

our $config = config_syutoku();
our $sanjyuujikan_seido = (defined $cookie{jikansei}) ? $cookie{jikansei}->value : $config->{sanjyuujikan_seido}; # 0 = 24h, 1 = 30h #あとは条件をもっと厳しくする

# html>enter

my $jyoukyou_list = $dbh->prepare("select * from `jyoukyou`");
$jyoukyou_list->execute();
my (%jyoukyou_type, %jyoukyou_class);
while(my $v = $jyoukyou_list->fetchrow_hashref){
    print "<style>.jyoukyou_type_$v->{id} { background-color: hsla($v->{hsl}, 1); }.jyoukyou_type_alt_$v->{id} { color: hsla($v->{hsl}, 1);  }</style>";
    $jyoukyou_type{$v->{jyoukyou}} = $v->{id};
    $jyoukyou_class{$v->{jyoukyou}} = $v->{class};
}

my $birth_year = 1986;
my $param_year = ref(param('year')) ne 'ARRAY' ? param('year') : undef;
my $kotosi = date_split(time(), 0, $sanjyuujikan_seido);
my $tosi = defined $param_year && $param_year > $birth_year ? $param_year : $kotosi;

print "<div class='toukei commander'>";
    print "<div class='hidari'>";
        print "<div class='navi'>";
			print "<a href='${\(url_get_tuke(\%url_get, 'year', ${\($tosi-1)}))}'>←</a>" if $tosi > $birth_year;
            print "<span>$tosi${\(Kahifu::Template::dict('SUFFIX_TOSI'))}</span>";
			print "<a class='migi' href='${\(url_get_tuke(\%url_get, 'year', ${\($tosi+1)}))}'>→</a>" if $tosi + 1 <= $kotosi;
        print "</div>";
    print "</div>";
print "</div>";

print "<div class='midasi bumon hantyuu_bungakukei'>";
    print "<span>文学部門</span>";
print "</div>";
my $book_query = "select *, reki.jyoukyou as reki_jyou from sakuhin saku inner join rireki reki on saku.id = reki.sid where jiten >= ? and jiten < ? and reki.jyoukyou <> '飛' and hantyuu in (6,7,16,24,68,67,103,11,25,26,18,13) order by field(reki_jyou, '終', '中', '積', '落'), jiten desc";
my $book_syutoku = $dbh->prepare($book_query);
$book_syutoku->execute(date_split($tosi, 100, $sanjyuujikan_seido, 0), date_split($tosi+1, 100, $sanjyuujikan_seido, 0));
my (@kamiari, $book, $book_keisan, @junban);
sub saigo {
    my $id = shift;
    my $junban = shift;
    my @subete = grep{$junban->[$_] == $id} keys @$junban;
    return $subete[-1];
}
while(my $b = $book_syutoku->fetchrow_hashref){
    if(defined $b->{lib} && $b->{lib} ne '' && !grep{$_ == $b->{sid}} @junban){
        my @turu = split ',', $b->{lib};
        for my $j (0 .. @turu - 1){
            if(!grep{$_ eq $turu[$j]} @kamiari){
                my $turu_query = "select * from library where id = ?";
                my $turu_syutoku = $dbh->prepare($turu_query);
                $turu_syutoku->execute($turu[$j]);
                my $turu_info = $turu_syutoku->fetchall_hashref('id');
                push @{$book}, [$b->{sid}, $b->{jiten}, $b->{midasi}, $b->{fukumidasi}, $b->{sakka}, $b->{reki_jyou}, $b->{hantyuu}, $turu_info->{$turu[$j]}{img}, $turu_info->{$turu[$j]}{color}, $turu_info->{$turu[$j]}{haikei}];
                push @kamiari, $turu[$j];
                push @junban, $b->{sid};
            }
        }
    } elsif (grep({$_ == $b->{sid}} @junban) && !($book->[saigo($b->{sid}, \@junban)][5] eq '終' && $b->{reki_jyou} ne '終') && $book->[saigo($b->{sid}, \@junban)][1] < $b->{jiten}){
        my @keys = grep{$junban[$_] == $b->{sid}} keys @junban;
        for my $i (0 .. scalar @keys - 1){
            $book->[$keys[$i]][1] = $b->{jiten};
            $book->[$keys[$i]][5] = $b->{reki_jyou};
        }
    } elsif (!grep{$_ == $b->{sid}} @junban) {
        push @{$book}, [$b->{sid}, $b->{jiten}, $b->{midasi}, $b->{fukumidasi}, $b->{sakka}, $b->{reki_jyou}, $b->{hantyuu}];
        push @junban, $b->{sid};
    }
}

my @jyou_junban = qw/ 終 中 積 落 /;
my %jyou_num_junban = map +($jyou_junban[$_] => $_), 0 .. $#jyou_junban;
@$book = sort { %jyou_num_junban{$a->[5]} <=> %jyou_num_junban{$b->[5]} || $b->[1] <=> $a->[1] } @$book;

my $tuki_iro = [[202, 100, 43], [198, 100, 48], [137, 100, 37], [318, 100, 38], [327, 100, 50], [44, 100, 50], [207, 100, 38], [0, 100, 50], [0, 0, 100], [147, 100, 34], [317, 100, 39], [0, 100, 50]];
my $tuki_haikei = [[208, 100, 97], [333, 100, 95], [320, 52, 80], [254, 39, 85], [119, 43, 79], [184, 100, 42], [200, 96, 90], [196, 96, 65], [138, 100, 38], [0, 0, 100], [196, 96, 65], [210, 100, 35]];
print "<div class='naiyou bumon'>";
print "<div class='kotosi'>";
my ($last_jyoukyou, $last_month);
for my $i (0 .. scalar @$book - 1){
    sub tatetyuuyoko {
        my $i = shift; $i =~ s/(\d{1,3})/<span>$1<\/span>/; return $i;
    }
    print "<div class='jyou_set jyoukyou_type_$jyoukyou_type{$book->[$i][5]}'><div class='jyoukyou'><span class='jyoukyou_type_alt_$jyoukyou_type{$book->[$i][5]}'>$book->[$i][5]</span></div></div>" if !defined $last_jyoukyou || $book->[$i][5] ne $last_jyoukyou;
    print "<div class='tuki tuki_${\(date_split($book->[$i][1], 1, 1))}' style='background-color: hsl(${\($tuki_haikei->[date_split($book->[$i][1], 1, 1)-1][0])}, ${\($tuki_haikei->[date_split($book->[$i][1], 1, 1)-1][1])}%, ${\($tuki_haikei->[date_split($book->[$i][1], 1, 1)-1][2])}%);color: hsl(${\($tuki_iro->[date_split($book->[$i][1], 1, 1)-1][0])}, ${\($tuki_iro->[date_split($book->[$i][1], 1, 1)-1][1])}%, ${\($tuki_iro->[date_split($book->[$i][1], 1, 1)-1][2])}%)'>${\( tatetyuuyoko(Kahifu::Template::dict('TUKI_' . date_split($book->[$i][1], 1, 1))) )}</div>" if !defined $last_month || date_split($book->[$i][1], 1, 1) ne $last_month;
    print "<div class='book jyoukyou_type_$jyoukyou_type{$book->[$i][5]} lang_${\( $book->[$i][2] =~ /[\p{Han}\p{Hiragana}\p{Katakana}]/  ? 'tate' : 'yoko')}'>";
        if(defined $book->[$i][7] && $book->[$i][7] ne ''){
            print "<div class='hyousiari'><img class='' src='/img/ref/chronicle/cover/syoseki/$book->[$i][7]'></div>";
        } else {
            print "<div class='hyousinasi' style='${\(defined $book->[$i][8] ? 'color: hsl(' . $book->[$i][8] . ')' : 'color: hsl(' . color_makase($book->[$i][0], 360) . ', 100%, 88%)' )};${\(defined $book->[$i][9] ? 'background-color: hsl(' . $book->[$i][9] . ')' : 'background-color: hsl(' . color_makase($book->[$i][0], 360) . ', 59%, 55%)' )}'>";
            print "<span class='midasi'>$book->[$i][2]</span>" if defined $book->[$i][2];
            print "<span class='fukumidasi'>$book->[$i][3]</span>" if defined $book->[$i][3];
            print "<span class='sakka'>$book->[$i][4]</span>" if defined $book->[$i][4];
            print "</div>";
        }
        $book_keisan->{total}{ "${\(date_split($book->[$i][1], 1, 1))}" } = defined $book_keisan->{total}{ "${\(date_split($book->[$i][1], 1, 1))}" } ? $book_keisan->{total}{ "${\(date_split($book->[$i][1], 1, 1))}" } + 1 : 1;
        $book_keisan->{$jyoukyou_type{$book->[$i][5]}}{ "${\(date_split($book->[$i][1], 1, 1))}" } = defined $book_keisan->{$jyoukyou_type{$book->[$i][5]}}{ "${\(date_split($book->[$i][1], 1, 1))}" } ? $book_keisan->{$jyoukyou_type{$book->[$i][5]}}{ "${\(date_split($book->[$i][1], 1, 1))}" } + 1 : 1;
        $book_keisan->{$jyoukyou_type{$book->[$i][5]}}{total} = defined $book_keisan->{$jyoukyou_type{$book->[$i][5]}}{total} ? $book_keisan->{$jyoukyou_type{$book->[$i][5]}}{total} + 1 : 1;
        $book_keisan->{total}{total} = defined $book_keisan->{total}{total} ? $book_keisan->{total}{total} + 1 : 1;
    print "</div>";
    $last_jyoukyou = $book->[$i][5];
    $last_month = date_split($book->[$i][1], 1, 1);
}
print "</div>";
print "<div class='keisan'>";
    print "<div class='hidari'>";
        print "<div>今年</div>";
        print "<div><span>${\(defined $book_keisan->{total}{total} ? $book_keisan->{total}{total} : 0 )}</span><span>冊</span></div>";
    print "</div>";
    print "<div class='migi'>";
        for my $j (2 .. 5){
            print "<div class='jyoukyou_type_$j'><div class='jyoukyou'><span class='jyoukyou_type_alt_$j'>${\(Kahifu::Template::dict('HYOUKA_JYOUKYOU_' . $j))}</span>";
            print "<span class='total jyoukyou_type_alt_$j'>${\(defined $book_keisan->{$j}{total} ? $book_keisan->{$j}{total} : 0)}</span>";
            for my $i (1 .. 12){
                print "<span class='gatu'>${\(defined $book_keisan->{$j}{$i} ? $book_keisan->{$j}{$i} : 0)}</span>";
            }
            print "</div></div>";
        }
    print "</div>";
print "</div>"; 
print "</div>"; #naiyou

print "<div class='midasi bumon'>";
    print "<span>ドラマ部門</span>";
print "</div>";
my $cour_junban = ['冬', '春', '夏', '秋', ''];
my $cour_date = ['.12.21', '.3.20', '.6.21', '.9.22', ''];
my $cour_iro = [[175, 60, 35], [75, 70, 35], [40, 22, 40], [15, 25, 33], [310, 0, 35]];
my $hajimari_no_tosi = defined param('kikan') ? param('kikan') : 1950;
my $cour_query = "select * from sakuhin where hantyuu = 10 and cast(substring(cour, 1, 4) as int) >= ?";
my $cour_syutoku = $dbh->prepare($cour_query);
$cour_syutoku->execute($hajimari_no_tosi);
my $cour_info;
my $this_jyoukyou;
while(my $c = $cour_syutoku->fetchrow_hashref){
    $this_jyoukyou = defined $c->{jyoukyou} && $c->{jyoukyou} eq '没' ? '終' : (defined $c->{jyoukyou} && $c->{jyoukyou} eq '再' ? '中' : (defined $c->{jyoukyou} ? $c->{jyoukyou} : undef));
    $cour_info->{$c->{cour}}{jyoukyou}{$c->{jyoukyou}} = defined $cour_info->{$c->{cour}}{jyoukyou}{$c->{jyoukyou}} ? $cour_info->{$c->{cour}}{jyoukyou}{$c->{jyoukyou}} + 1 : 1;
}
print "<div class='bumon drama'>";
    print "<div class='midasi syurui'>";
        print "<span>連続ドラマ</span>";
    print "</div>";
    my $retu_count = Kahifu::Infra::mobile() ? 5 : 10;
    print "<div class='chart'>";
        my $z = ceil(($kotosi - 1950) / $retu_count) - 1;
        for my $x (0 .. $z){
            my $nendai_hajimari = 1950 + ($x * $retu_count);
            my $nendai_owari = 1950 + ($x * $retu_count) + $retu_count - 1;
            print "<div class='nendai${\($x > 4 ? $x * $retu_count + 1950 : 50 + ($x * $retu_count))}s'>${\($x > 4 ? $x * $retu_count + 1950 : 50 + ($x * $retu_count))}年代</div>" if (50 + ($x * $retu_count)) % 10 == 0;
            print "<div class='tosi_mekuri'>";
            print "<div class='tosi_midasi'></div>";
            my $jyou = ['tyuu', 'otosi', 'tumi', 'owari'];
            my $jyou_data = ['中', '落', '積', '終'];
            for my $j ($nendai_hajimari .. $nendai_owari){
                print "<div class='tosi_$j'>";
                    print "<span>${j}年</span>";
                    print "<div>";
                        my $this_jyou = 0;
                        for my $l (0 .. 3){
                            $this_jyou = 0;
                            print "<span class='$jyou->[$l]'>";
                            for my $k (0 .. 3){
                                $this_jyou = ($cour_info->{$j.$cour_junban->[$k]}{jyoukyou}{$jyou_data->[$l]} or 0) + $this_jyou;
                            }
                            print $this_jyou;
                            print "</span>";
                        }
                    print "</div>";
                print "</div>";
            }
            print "</div>";
            print "<div class='data'>";
            #print dump $cour_info;
            for my $i (0 .. 3){
                print "<div class='kisetu_$i'>";
                print "<div class='kisetu_midasi'>$cour_junban->[$i]</div>";
                for my $j ($nendai_hajimari .. $nendai_owari){
                    print "<div class='cour_$j kisetu_$i'>";
                        print "<span class='tyuu'>", $cour_info->{$j.$cour_junban->[$i]}{jyoukyou}{'中'}, "</span>";
                        print "<span class='otosi'>", $cour_info->{$j.$cour_junban->[$i]}{jyoukyou}{'落'}, "</span>";
                        print "<span class='tumi'>", $cour_info->{$j.$cour_junban->[$i]}{jyoukyou}{'積'}, "</span>";
                        print "<span class='owari'>", $cour_info->{$j.$cour_junban->[$i]}{jyoukyou}{'終'}, "</span>";
                    print "</div>"; #cour/kisetu
                }
                print "</div>"; #kisetu
            }
            print "</div>"; #data
        }
    print "</div>"; #chart
print "</div>"; #bumon drama

# html>exeunt
print Kahifu::Template::html_noti();