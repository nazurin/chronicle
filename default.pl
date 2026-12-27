#!/usr/bin/perl
use strict;
use warnings;

use CGI ":standard";
use CGI::Carp qw(warningsToBrowser fatalsToBrowser);
use lib qw(/var/www/html/heart/mod);
use Data::Dump qw(dump);
use DateTime;
use DBI;
use URI;
use List::Util qw( sum max );
use JSON;
use open qw( :std :encoding(utf8) );
use utf8;
use Encode qw( decode_utf8 );
use POSIX;
use Scalar::Util qw(looks_like_number);
use Digest::SHA qw( sha256 );

use Kahifu::Junbi;
use Kahifu::Template qw{dict};
use Kahifu::Setuzoku;
use Kahifu::Key;
use Hyouka::Infra qw(jyoukyou_settei midasi_settei sakka_settei title_settei midasi_tekisetuka date date_split url_get_tuke url_get_hazusi url_get_irekae week week_border week_count week_delta hash_max_key color_makase image_makase ten_henkan config_syutoku isbn_check isbn_check_13 ordinal cour bikou_syori);

my $uri = Kahifu::Template::fetch_uri(__FILE__);
my $ami = Kahifu::Template::fetch_ami($uri);

my $dbh = Kahifu::Setuzoku::sql('kangeiroku');
my %cookie = CGI::Cookie->fetch;
my $query = CGI->new;
my @title_post = $query->param;
my %url_get = $query->Vars();

if (request_method eq 'POST'){
	my $param_siborikomi_hantyuu = param('page_siborikomi_hantyuu');
	my $param_page_siborikomi_jyoukyou = param('page_siborikomi_jyoukyou');
	my $param_narabi = param('narabi');
	my $param_jun = param('jun');
	my $param_seido = param('jikansei');
	my $param_override = param('override');
	my $cookie_siborikomi_hantyuu = Kahifu::Infra::cookie_seisei('hyouka_siborikomi_hantyuu', $param_siborikomi_hantyuu);
	print "Set-Cookie: $cookie_siborikomi_hantyuu\n" if defined param('page_siborikomi_hantyuu');
	my $cookie_siborikomi_jyoukyou = Kahifu::Infra::cookie_seisei('hyouka_siborikomi_jyoukyou', $param_page_siborikomi_jyoukyou);
	print "Set-Cookie: $cookie_siborikomi_jyoukyou\n" if defined param('page_siborikomi_jyoukyou');
	my $cookie_narabi = Kahifu::Infra::cookie_seisei('hyouka_narabi', $param_narabi);
	print "Set-Cookie: $cookie_narabi\n" if defined param('narabi');
	my $cookie_jun = Kahifu::Infra::cookie_seisei('hyouka_jun', $param_jun);
	print "Set-Cookie: $cookie_jun\n" if defined param('jun');
	my $cookie_jikanseido = Kahifu::Infra::cookie_seisei('jikansei', $param_seido);
	print "Set-Cookie: $cookie_jikanseido\n" if defined param('jikansei');
	my $cookie_override = Kahifu::Infra::cookie_seisei('override', $param_override);
	print "Set-Cookie: $cookie_override\n" if defined param('override');
	my $query=new CGI;
	
	delete($url_get{narabikae_kettei});
	delete($url_get{page_siborikomi_hantyuu});
	delete($url_get{page_siborikomi_jyoukyou});
	delete($url_get{narabi});
	delete($url_get{jun});
	delete($url_get{jikansei});
	delete($url_get{override});
	
	if(defined param('paginate')){
		my $cookie_paginate_colle = Kahifu::Infra::cookie_seisei('hyouka_paginate', 1);
		print "Set-Cookie: $cookie_paginate_colle\n";
		delete($url_get{paginate});
		$uri = url_get_hazusi(\%url_get, 'paginate');
	} elsif(defined param('favorite')){
		my $cookie_paginate_colle = Kahifu::Infra::cookie_seisei('hyouka_paginate', 2);
		print "Set-Cookie: $cookie_paginate_colle\n";
		delete($url_get{favorite});
		$uri = url_get_hazusi(\%url_get, 'favorite');
	} elsif(defined param('rireki')){
		my $cookie_paginate_colle = Kahifu::Infra::cookie_seisei('hyouka_paginate', 3);
		print "Set-Cookie: $cookie_paginate_colle\n";
		delete($url_get{rireki});
		$uri = url_get_hazusi(\%url_get, 'rireki');
	} elsif(defined param('music')){
		my $cookie_paginate_colle = Kahifu::Infra::cookie_seisei('hyouka_paginate', 4);
		print "Set-Cookie: $cookie_paginate_colle\n";
		delete($url_get{music});
		$uri = url_get_hazusi(\%url_get, 'music');
	}
	
	if(defined param('narabikae_kettei')){
		$uri = url_get_tuke(\%url_get, 'kensaku', decode_utf8(param('kensaku'))) if defined param('kensaku') && param('kensaku') ne '';
	} elsif (defined param('kaijyo')){
		delete($url_get{kaijyo});
		$uri = url_get_hazusi(\%url_get, 'kensaku');
	}

	delete($url_get{siborikomu_form});
	delete($url_get{yuukoukikan});
	delete($url_get{hantyuu_form});
	delete($url_get{kouhoran_hyouji});
	delete($url_get{kaijyo_dendou});
	#delete($url_get{hantyuu});
	if(defined param('siborikomu_form')){
		if(defined param('hantyuu_form') && param('hantyuu_form') ne ''){
			my @hantyuu_array = split /[:;,、；\s\/]+/, decode_utf8(param('hantyuu_form'));
			my $hantyuu_sitazi;
			for my $i (0 .. scalar(@hantyuu_array) - 1){
				$hantyuu_sitazi .= ", " if $i > 0;
				$hantyuu_sitazi .= "?";
			}
			my $hantyuu_get_query = "select hantyuu from hantyuu_alias where kotoba in (${hantyuu_sitazi})";
			my $hantyuu_get = $dbh->prepare($hantyuu_get_query);
			$hantyuu_get->execute(@hantyuu_array);
			my @hantyuu_syori;
			while(my $v = $hantyuu_get->fetchrow_arrayref){
				push @hantyuu_syori, $v->[0];
			}
			my $hantyuu_syori_turu = join ',', @hantyuu_syori;
			$url_get{hantyuu} = $hantyuu_syori_turu;
		}
		if(defined param('kouhoran_hyouji')){
			$url_get{kouhoran} = undef;
		} elsif (defined param('kouhoran_hihyouji')){
			delete($url_get{kouhoran_hihyouji});
			delete($url_get{kouhoran});
		}
		if(defined param('yuukoukikan')){
			$url_get{kikan} = param('yuukoukikan') if param('yuukoukikan') ne '';
		} 
		if(defined param('kaijyo_dendou')){
			delete($url_get{kikan});
			delete($url_get{hantyuu});
		}
		my $base_uri = $ENV{REQUEST_URI};
		$base_uri =~ s/\?.*//;
		my $uri_object = URI->new($base_uri);
		$uri_object->query_form(%url_get);
		print $query->redirect($uri_object);
	} else {
		print $query->redirect($uri);
	}
}
our $ninsyou = (defined $cookie{kangeiroku_ninsyou} && unpack('H*', sha256($cookie{kangeiroku_ninsyou})) == Kahifu::Key::hyouka_sesame) || Kahifu::Template::tenmei;
our $config = config_syutoku();

our $style = (defined $cookie{hyouka_style}) ? $cookie{hyouka_style}->value : $config->{style};
our $narabi = (defined $cookie{hyouka_narabi}) ? $cookie{hyouka_narabi}->value : $config->{narabi};
our $jun = (defined $cookie{hyouka_jun}) ? $cookie{hyouka_jun}->value : $config->{jun};
our $sitei_gengo = (defined $cookie{hyouka_gengo}) ? $cookie{hyouka_gengo}->value : $config->{sitei_gengo};
our $siborikomi_hantyuu = (defined $cookie{hyouka_siborikomi_hantyuu}) ? $cookie{hyouka_siborikomi_hantyuu}->value : $config->{siborikomi_hantyuu};
our $siborikomi_jyoukyou = (defined $cookie{hyouka_siborikomi_jyoukyou}) ? $cookie{hyouka_siborikomi_jyoukyou}->value : $config->{siborikomi_jyoukyou};
our $paginate = (defined $cookie{hyouka_paginate}) ? $cookie{hyouka_paginate}->value : $config->{paginate};
our $sanjyuujikan_seido = (defined $cookie{jikansei}) ? $cookie{jikansei}->value : $config->{sanjyuujikan_seido}; # 0 = 24h, 1 = 30h #あとは条件をもっと厳しくする
our $override = (defined $cookie{override}) ? $cookie{override}->value : $config->{override}; # 0 = 24h, 1 = 30h #あとは条件をもっと厳しくする
our $page = (defined param('page') && param('page') != 1 && $ninsyou) ? param('page') : 1;
our $page_offset = ($page != 1) ? 20 * (param('page')-1) : 0;
our $ongaku_page_offset = ($page != 1) ? 100 * (param('page')-1) : 0;
our $week = (defined param('week') && param('week') != 0 && $ninsyou) ? param('week') : 0;

my $imagenzai = time();
my $sanjyuujikansei_offset = $sanjyuujikan_seido * 21600;

my @josuu_tati = $dbh->selectall_array("select `josuu`, `ja`, `en` from `josuu` order by `sort` asc, `id` asc");
my $josuu_tati_tekilang;
for my $j (@josuu_tati){ $josuu_tati_tekilang->{$j->[0]}{ja} = defined $j->[1] ? $j->[1] : undef; $josuu_tati_tekilang->{$j->[0]}{en} = defined $j->[2] ? ' '.$j->[2] : undef; }

print "Content-type: text/html; charset=utf-8\n\n";
print Kahifu::Template::html_header($ami);
print "<link rel=\"stylesheet\" href=\"/chronicle/style/sumi.css\" />";
print "<link rel=\"stylesheet\" href=\"/chronicle/style/";
print $style;
print ".css\" />";
print "<link rel=\"stylesheet\" href=\"/chronicle/style/keitai.css\" />" if Kahifu::Infra::mobile();
print "<script src='/heart/js/nijyuurefresh.js'></script>";
print "<script src='/heart/js/Sortable.min.js'></script>" if defined param('hensyuu') && $paginate == 2;
print "<script src='/heart/js/jquery-sortable.js'></script>" if defined param('hensyuu') && $paginate == 2;
print Kahifu::Template::html_saki("${\(Kahifu::Template::dict('HYOUKA_TITLE'))}<span>${\(Kahifu::Template::dict('EIGOYOU_KUUHAKU'))}${\(Kahifu::Template::dict('HYOUKA_SUBTITLE'))}</span>", undef, "Hyouka", 0);

#withの準備をする
my ($with_list, @with_party, %with_kigou, %with_color);
$with_list = $dbh->prepare("select * from `with`");
$with_list->execute();
while(my $v = $with_list->fetchrow_hashref){
	$with_kigou{$v->{party}} = $v->{kigou};
	$with_color{$v->{party}} = $v->{hsl};
	push @with_party, $v->{party};
}
sub with_sengen {
	my $with_pass = shift;
	my $with_color = shift;
	my $with_kigou = shift;
	my $with_return;
	$with_return .= "<span class='with'>";
	my @with = split /,/,$with_pass;
	for my $p (0 .. scalar @with - 1){
		my $color = defined $with_color->{$with[$p]} && $with_color->{$with[$p]} ne '' ? " style='color: hsl($with_color->{$with[$p]}, 1)'" : '';
		$with_return .= "<span${color}>" . $with_kigou->{$with[$p]} . "</span>";
	}
	$with_return .= "</span>";
	return $with_return;
}

# html>enter 
#print @title_post;
#
#　さくひんの中
#　タグ、履歴、関連人物、なが感想などなど
#
#

if(defined param('id') && param('id')){
	my $sakuhin_query = "select * from sakuhin s left join img_sansyou i on s.id = i.sid where s.id = ?";
	my $sakuhin_syutoku = $dbh->prepare($sakuhin_query);
	my $passthrough_id = param('id');
	$sakuhin_syutoku->execute($passthrough_id);
	my $sakuhin_info = $sakuhin_syutoku->fetchall_hashref('id');
	my @sakuhin_colle = split ',', $sakuhin_info->{$passthrough_id}{colle};
	my $colle_placeholders = join ", ", ("?") x @sakuhin_colle;
	my $seed = $sakuhin_info->{$passthrough_id}{time};
	my $haikei = defined $sakuhin_info->{$passthrough_id}{haikei} ? ", linear-gradient(to left, transparent 0%, #fff 80%), linear-gradient(to bottom, transparent 0%, #fff 400px), url('https://image.tmdb.org/t/p/w400" . $sakuhin_info->{$passthrough_id}{haikei} . "')" : '';
	my $haikei_size = defined $sakuhin_info->{$passthrough_id}{haikei} ? ", contain" : "";
	my $haikei_blend = defined $sakuhin_info->{$passthrough_id}{haikei} ? "normal, multiply, normal, normal" : "normal";
	my $haikei_position = defined $sakuhin_info->{$passthrough_id}{haikei} ? "top left, top right, bottom right" : "top left, bottom right";
	print "<div class='sakuhinbako' style=\"background-size: auto, auto, auto, auto${haikei_size}; background-image: url('${\(image_makase('flower/png', $seed))}'), url('${\(image_makase('flower/png', $seed+1))}')${haikei}; background-blend-mode: ${haikei_blend}; background-position: ${haikei_position}\">";
		print "<div class='hidari' style=\"\">";
			print "<a class='modoru' href='${\(url_get_hazusi(\%url_get, 'id'))}'>${\(Kahifu::Template::dict('MODORU'))}</a>";
			#my $betudai;
			#$betudai->{midasi} = from_json($sakuhin_info->{$passthrough_id}{betumei}) if defined $sakuhin_info->{$passthrough_id}{betumei} && $sakuhin_info->{$passthrough_id}{betumei};
			#$betudai->{fukumidasi} = from_json($sakuhin_info->{$passthrough_id}{fukubetumei}) if defined $sakuhin_info->{$passthrough_id}{fukubetumei} && $sakuhin_info->{$passthrough_id}{fukubetumei};
			#$betudai->{sakka} = from_json($sakuhin_info->{$passthrough_id}{sakkabetumei}) if defined $sakuhin_info->{$passthrough_id}{sakkabetumei} && $sakuhin_info->{$passthrough_id}{sakkabetumei};
			print "<div class='heading' style='text-shadow: 0px -1px 0.5px hsl(${\(color_makase($seed, 360))}, 59%, 55%), 0px 1px 0.5px hsl(${\(color_makase($seed, 360))}, 59%, 55%), -1px 0px 0.5px hsl(${\(color_makase($seed, 360))}, 59%, 55%), 1px 0px 0.5px hsl(${\(color_makase($seed, 360))}, 59%, 55%), 1px 1px 0.5px hsl(${\(color_makase($seed, 360))}, 59%, 55%), -1px 1px 0.5px hsl(${\(color_makase($seed, 360))}, 59%, 55%), -1px -1px 0.5px hsl(${\(color_makase($seed, 360))}, 59%, 55%), 1px -1px 0.5px hsl(${\(color_makase($seed, 360))}, 59%, 55%), 2px 2px 1px hsl(${\(color_makase($seed, 360))}, 100%, 25%); color: hsl(${\(color_makase($seed, 360)+10)}, 100%, 88%);'>";
				my $sakuhin_midasi = midasi_settei(midasi_tekisetuka($sakuhin_info->{$passthrough_id}{midasi}, $sakuhin_info->{$passthrough_id}{betumei}, $sakuhin_info->{$passthrough_id}{colle}, $sitei_gengo));
				if($sakuhin_midasi =~ /[\p{Han}\p{Hiragana}\p{Katakana}]/){
					print Kahifu::Infra::fuji($sakuhin_midasi);
				} else {
					print "<span class='hiwabun'>$sakuhin_midasi</span>";
				}
			print "</div>";
			print "<div class='subheading'>";
				my $sakuhin_fukumidasi = midasi_settei(midasi_tekisetuka($sakuhin_info->{$passthrough_id}{fukumidasi}, $sakuhin_info->{$passthrough_id}{fukubetumei}, $sakuhin_info->{$passthrough_id}{colle}, $sitei_gengo));
				if($sakuhin_fukumidasi =~ /[\p{Han}\p{Hiragana}\p{Katakana}]/){
					my @sakuhin_fukumidasi_char = split //, $sakuhin_fukumidasi;
					print "<span class='fuji'>";
					for my $i (0 .. scalar @sakuhin_fukumidasi_char - 1){
						print "<span>$sakuhin_fukumidasi_char[$i]</span>";
					}
					print "</span>";
				} else {
					print "<span class='hiwabun'>$sakuhin_fukumidasi</span>";
				}
			print "</div>";
			print "<div class='sakka'>";
				print midasi_settei(midasi_tekisetuka($sakuhin_info->{$passthrough_id}{sakka}, $sakuhin_info->{$passthrough_id}{sakkabetumei}, $sakuhin_info->{$passthrough_id}{colle}, $sitei_gengo));
			print "</div>";
			print "<div class='bunsyou'>";
			my $kansou_query = "select * from kansou_long where sid = ?";
			my $kansou_syutoku = $dbh->prepare($kansou_query);
			$kansou_syutoku->execute($passthrough_id);
			my $kansou_info = $kansou_syutoku->fetchall_hashref('sid');
			print Kahifu::Infra::bunsyou($kansou_info->{$passthrough_id}{kansou}) if defined $kansou_info->{$passthrough_id}{kansou};
			print "</div>";
			my $kutikomi_query = "select id, sid, `text`, jiten, kakusu, syurui, rank, rank2, `point`, `mal_pt`, `al_pt`, `bl_pt`, `hantei`, `zpoint`, `zmal_pt`, `zal_pt`, `zbl_pt`, `zhantei`, `jikansa`
			from (
			select id, sid, `text`, jiten, kakusu, syurui, 
				\@rank:=if((\@rank2>4 and syurui<>7), \@rank+1, if(syurui=7, \@rank, \@rank+1)) as rank,
				\@rank2:=if(syurui=7, 4, if(\@rank2>=4 and syurui<>7, \@rank2+1, \@rank2)) as rank2,
				null as `point`, null as `mal_pt`, null as `al_pt`, null as `bl_pt`, null as `hantei`,
				null as `zpoint`, null as `zmal_pt`, null as `zal_pt`, null as `zbl_pt`, null as `zhantei`, null as `jikansa`
			from kutikomi cross join (select \@rank:=0, \@rank2:=0) as _init where sid = ?
			union
			select id, sid, null as `text`, jiten, 0 as kakusu, 77 as syurui, 0 as rank, 0 as rank2,
				`point`, mal_pt, al_pt, bl_pt, hantei,
				if(row_number() over (order by jiten desc) = 1 and row_number() over (order by jiten asc) <> 1 and `jiten` - first_value(`jiten`) over (order by jiten asc) < 86400, first_value(`point`) over (order by jiten asc), lead(`point`) over (order by jiten desc)) as `zpoint`,
				if(row_number() over (order by jiten desc) = 1 and row_number() over (order by jiten asc) <> 1 and `jiten` - first_value(`jiten`) over (order by jiten asc) < 86400, first_value(`mal_pt`) over (order by jiten asc), lead(`mal_pt`) over (order by jiten desc)) as `zmal_pt`,
				if(row_number() over (order by jiten desc) = 1 and row_number() over (order by jiten asc) <> 1 and `jiten` - first_value(`jiten`) over (order by jiten asc) < 86400, first_value(`al_pt`) over (order by jiten asc), lead(`al_pt`) over (order by jiten desc)) as `zal_pt`,
				if(row_number() over (order by jiten desc) = 1 and row_number() over (order by jiten asc) <> 1 and `jiten` - first_value(`jiten`) over (order by jiten asc) < 86400, first_value(`bl_pt`) over (order by jiten asc), lead(`bl_pt`) over (order by jiten desc)) as `zbl_pt`,
				if(row_number() over (order by jiten desc) = 1 and row_number() over (order by jiten asc) <> 1 and `jiten` - first_value(`jiten`) over (order by jiten asc) < 86400, first_value(`hantei`) over (order by jiten asc), lead(`hantei`) over (order by jiten desc)) as `zhantei`,
				if(row_number() over (order by jiten desc) = 1, 86400,`jiten` - (lead(`jiten`) over (order by jiten desc))) as `jikansa`
			from tensuu_rireki where sid = ?
			order by jiten desc
			) as t
			order by 
				case when rank2 < 4 then jiten end desc,
				case when rank2 >= 4 then rank2 end asc, jiten asc";
			my $kutikomi_syutoku = $dbh->prepare($kutikomi_query);
			$kutikomi_syutoku->execute($passthrough_id, $passthrough_id);
			sub hyouka {
				my $hantyuu = shift;
				my $value = shift;
				my $zenkai = shift;
				my $lang = shift//'ja';
				my ($echo, $echo2, $echo3);
				my $hanteitati = {'k' => 8, 's' => 7, 'r' => 6, 'y' => 5, 'b' => 3, 'd' => 2, 'f' => 1};
				$echo .= Kahifu::Template::dict('HYOUKA_SUBJECT_' . uc($hantyuu));
				$echo2 .= "<span class='type_$hantyuu${\($hantyuu eq 'hantei' ? \" hannyou grade_$value\" : '')}'>${\($hantyuu eq 'hantei' && defined $value ? Kahifu::Template::dict('SAKUHIN_HANTEI_' . uc($value)) : (defined $value ? $value : ''))}</span>";
				if(defined $value && defined $zenkai && (($hantyuu ne 'hantei' && $zenkai > $value) || ($hantyuu eq 'hantei' && $hanteitati->{$zenkai} > $hanteitati->{$value}))){
					$echo3 .= Kahifu::Template::dict('HYOUKA_VERB_KOUKAKU');
				} elsif (defined $value && defined $zenkai && (($hantyuu ne 'hantei' && $zenkai < $value) || ($hantyuu eq 'hantei' && $hanteitati->{$zenkai} < $hanteitati->{$value}))){
					$echo3 .= Kahifu::Template::dict('HYOUKA_VERB_SYOUKAKU');
				} elsif (!defined $value && defined $zenkai) {
					$echo3 .= Kahifu::Template::dict('HYOUKA_VERB_SAKUJYO');
					$echo2 = "";
				} elsif (defined $value && !defined $zenkai && $hantyuu eq 'hantei') {
					$echo3 .= Kahifu::Template::dict('HYOUKA_VERB_KUDASU');
					$echo = Kahifu::Template::dict('HYOUKA_SUBJECT_HANTEI_NI');
				}  else {
					$echo3 .= Kahifu::Template::dict('HYOUKA_VERB_HENKOU');
				}
				if($lang eq 'ja'){
					return "<span class='gyou'>" . $echo . $echo2 . $echo3 . Kahifu::Template::dict('KUTEN') . "</span>" if (defined $value && defined $zenkai && $value ne $zenkai) || ( (!defined $value && defined $zenkai) || (defined $value && !defined $zenkai) );
				} else {
					return "<span class='gyou'>" . $echo . $echo3 . $echo2 . Kahifu::Template::dict('KUTEN') . "</span>" if (defined $value && defined $zenkai && $value ne $zenkai) || ( (!defined $value && defined $zenkai) || (defined $value && !defined $zenkai) );
				}
			}
			while(my $kutikomi_info = $kutikomi_syutoku->fetchrow_hashref){
				if($kutikomi_info->{syurui} == 77 &&
					($kutikomi_info->{jikansa} >= 86400 || !defined $kutikomi_info->{jikansa}) &&
					(
					(hyouka('mal', $kutikomi_info->{mal_pt}, $kutikomi_info->{zmal_pt}, $Kahifu::Junbi::lang) ne '') ||
					(hyouka('al', $kutikomi_info->{al_pt}, $kutikomi_info->{zal_pt}, $Kahifu::Junbi::lang) ne '') || 
					(hyouka('bl', $kutikomi_info->{bl_pt}, $kutikomi_info->{zbl_pt}, $Kahifu::Junbi::lang) ne '') ||
					(hyouka('point', $kutikomi_info->{point}, $kutikomi_info->{zpoint}, $Kahifu::Junbi::lang) ne '') ||
					(hyouka('hantei', $kutikomi_info->{hantei}, $kutikomi_info->{zhantei}, $Kahifu::Junbi::lang) ne '')
					)
				){
					print "<div class='kutikomi type_$kutikomi_info->{syurui} lang_${Kahifu::Junbi::lang}'>";
						print "<div class='header'>";
						print "<span class='syurui'>", Kahifu::Template::dict('KUTIKOMI_TYPE_'.$kutikomi_info->{syurui}), "</span>";
						print "<span class='body'>";
							print hyouka('mal', $kutikomi_info->{mal_pt}, $kutikomi_info->{zmal_pt}, $Kahifu::Junbi::lang);
							print hyouka('al', $kutikomi_info->{al_pt}, $kutikomi_info->{zal_pt}, $Kahifu::Junbi::lang);
							print hyouka('bl', $kutikomi_info->{bl_pt}, $kutikomi_info->{zbl_pt}, $Kahifu::Junbi::lang);
							print hyouka('point', $kutikomi_info->{point}, $kutikomi_info->{zpoint}, $Kahifu::Junbi::lang);
							print hyouka('hantei', $kutikomi_info->{hantei}, $kutikomi_info->{zhantei}, $Kahifu::Junbi::lang);
						print "</span>";
						print "<span class='title'>", date($kutikomi_info->{jiten}, 8), "</span>";
						print "</div>";
					print "</div>";
				} elsif ($kutikomi_info->{syurui} != 77) {
				print "<div class='kutikomi type_$kutikomi_info->{syurui} lang_${Kahifu::Junbi::lang}${\( sub { return ' hankakusi' if defined $kutikomi_info->{kakusu} && $kutikomi_info->{kakusu}==1 }->() )}'>";
				print "<div class='header'><span class='syurui'>", Kahifu::Template::dict('KUTIKOMI_TYPE_'.$kutikomi_info->{syurui}), "</span>";
				print "<span class='title'>";
				if(Kahifu::Template::tenmei){
					print "<form action='sakunai.pl' method='post'><input type='hidden' name='reference' value='$passthrough_id'><input type='hidden' name='kutikomi_id' value='$kutikomi_info->{id}'><button type='button' class='kakejiku_hannyou text' data-kakejiku='kutikomi_hensyuu_$kutikomi_info->{id}'>", Kahifu::Template::dict('KUTIKOMI_HENSYUU'), "</button>";
					print $kutikomi_info->{kakusu} != 1 ? "<input class='text' type='submit' name='kutikomi_ingen' value='${\(Kahifu::Template::dict('KUTIKOMI_HIHYOUJI'))}'>" : "<input class='text' type='submit' name='kutikomi_ingen' value='${\(Kahifu::Template::dict('KUTIKOMI_HYOUJI'))}'>";
					print "<button type='button' class='kakejiku_hannyou text' data-kakejiku='kutikomi_sakujyo'>", Kahifu::Template::dict('KUTIKOMI_SAKUJYO'), "</button></form>";
				}
				print date($kutikomi_info->{jiten}, 8), "</span></div>";
				print "<div class='naiyou'>${\($kutikomi_info->{syurui} == 7 ? Kahifu::Infra::rupo($kutikomi_info->{text}, $Kahifu::Junbi::langa) : Kahifu::Infra::bunsyou($kutikomi_info->{text}))}</div>";
				print "<form method='post' id='sakunai_kansou_$kutikomi_info->{id}' action='sakunai.pl'><input type='hidden' name='kutikomi_id' value='$kutikomi_info->{id}'><input type='hidden' name='jiten' value='$kutikomi_info->{jiten}'><div data-kakejiku='kutikomi_hensyuu_$kutikomi_info->{id}'><div class='syurui'><input type='radio' id='kutikomi_syurui1_$kutikomi_info->{id}' name='syurui' value='1' ${\( sub { return 'checked=checked' if defined $kutikomi_info->{syurui} && $kutikomi_info->{syurui}==1 }->() )}><label for='kutikomi_syurui1_$kutikomi_info->{id}'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_1'))}</span></label><input type='radio' id='kutikomi_syurui2_$kutikomi_info->{id}' name='syurui' value='2' ${\( sub { return 'checked=checked' if defined $kutikomi_info->{syurui} && $kutikomi_info->{syurui}==2 }->() )}><label for='kutikomi_syurui2_$kutikomi_info->{id}'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_2'))}</span></label><input type='radio' id='kutikomi_syurui3_$kutikomi_info->{id}' name='syurui' value='3' ${\( sub { return 'checked=checked' if defined $kutikomi_info->{syurui} && $kutikomi_info->{syurui}==3 }->() )}><label for='kutikomi_syurui3_$kutikomi_info->{id}'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_3'))}</span></label><input type='radio' id='kutikomi_syurui4_$kutikomi_info->{id}' name='syurui' value='4' ${\( sub { return 'checked=checked' if defined $kutikomi_info->{syurui} && $kutikomi_info->{syurui}==4 }->() )}><label for='kutikomi_syurui4_$kutikomi_info->{id}'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_4'))}</span></label><input type='radio' id='kutikomi_syurui5_$kutikomi_info->{id}' name='syurui' value='5' ${\( sub { return 'checked=checked' if defined $kutikomi_info->{syurui} && $kutikomi_info->{syurui}==5 }->() )}><label for='kutikomi_syurui5_$kutikomi_info->{id}'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_5'))}</span></label><input type='radio' id='kutikomi_syurui7_$kutikomi_info->{id}' name='syurui' value='7' ${\( sub { return 'checked=checked' if defined $kutikomi_info->{syurui} && $kutikomi_info->{syurui}==7 }->() )}><label for='kutikomi_syurui7_$kutikomi_info->{id}'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_7'))}</span></label><input type='radio' id='kutikomi_syurui6_$kutikomi_info->{id}' name='syurui' value='6' ${\( sub { return 'checked=checked' if defined $kutikomi_info->{syurui} && $kutikomi_info->{syurui}==6 }->() )}><label for='kutikomi_syurui6_$kutikomi_info->{id}'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_6'))}</span></label></div><textarea name='kutikomi' form='sakunai_kansou_$kutikomi_info->{id}'>", $kutikomi_info->{text}, "</textarea><input name='kutikomi_hensyuu' type='submit' value='${\(Kahifu::Template::dict('SOUSIN'))}'></div><div data-kakejiku='kutikomi_sakujyo'>${\(Kahifu::Template::dict('SAKUJYO_TYUUI'))}</div></form>";
				print "</div>";
				}
			}
			print "<div data-kakejiku='kansou_long' class='kakejiku'><span>${\(Kahifu::Template::dict('KANSOU_HENSYUU_DESC'))}<span class='sinsyuku'>＋</span></span></div>" if Kahifu::Template::tenmei;
			print "<form method='post' id='sakunai_kansou' action='sakunai.pl'><input type='hidden' name='reference' value='${passthrough_id}'><div data-kakejiku='kansou_long'><textarea name='text' form='sakunai_kansou'>", $kansou_info->{$passthrough_id}{kansou}//'', "</textarea><input name='kansou_sousin' type='submit' value='${\(Kahifu::Template::dict('SOUSIN'))}'></div></form>";
			print "<div data-kakejiku='kutikomi' class='kakejiku'><span>${\(Kahifu::Template::dict('KUTIKOMI_KAKEJIKU'))}<span class='sinsyuku'>＋</span></span></div>" if Kahifu::Template::tenmei;
			print "<form method='post' id='sakunai_kutikomi' action='sakunai.pl'><input type='hidden' name='reference' value='${passthrough_id}'><div data-kakejiku='kutikomi'><div class='syurui'><input type='radio' id='kutikomi_syurui1' name='syurui' value='1' checked='checked'><label for='kutikomi_syurui1'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_1'))}</span></label><input type='radio' id='kutikomi_syurui2' name='syurui' value='2'><label for='kutikomi_syurui2'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_2'))}</span></label><input type='radio' id='kutikomi_syurui3' name='syurui' value='3'><label for='kutikomi_syurui3'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_3'))}</span></label><input type='radio' id='kutikomi_syurui4' name='syurui' value='4'><label for='kutikomi_syurui4'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_4'))}</span></label><input type='radio' id='kutikomi_syurui5' name='syurui' value='5'><label for='kutikomi_syurui5'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_5'))}</span></label><input type='radio' id='kutikomi_syurui7' name='syurui' value='7'><label for='kutikomi_syurui7'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_7'))}</span></label><input type='radio' id='kutikomi_syurui6' name='syurui' value='6'><label for='kutikomi_syurui6'><span>${\(Kahifu::Template::dict('KUTIKOMI_TYPE_6'))}</span></label></div><textarea name='kutikomi' form='sakunai_kutikomi'></textarea><input name='kutikomi_sousin' type='submit' value='${\(Kahifu::Template::dict('SOUSIN'))}'></div></form>";
			print "<div data-kakejiku='ten' class='kakejiku'><span>${\(Kahifu::Template::dict('TENSUU'))}<span class='sinsyuku'>${\(Kahifu::Template::dict('SINSYUKU_PLUS'))}</span></span></div>" if Kahifu::Template::tenmei;
			print "<form method='post' id='sakunai_tennsuu' action='tensuu.pl'><input type='hidden' name='reference' value='${passthrough_id}'><div data-kakejiku='ten'><!--div class='radio_box'><input type='radio' id='hard0' name='hard_kousin' value='0' checked='checked'><label for='hard0'>${\(Kahifu::Template::dict('TENSUU_HARD_KOUSIN_0'))}<span></span></label><input type='radio' id='hard1' name='hard_kousin' value='1'><label for='hard1'>${\(Kahifu::Template::dict('TENSUU_HARD_KOUSIN_1'))}<span></span></label></div--><input name='tensuu_kojin' placeholder='私式→", $sakuhin_info->{$passthrough_id}{point}//'', "' value='", $sakuhin_info->{$passthrough_id}{point}//'', "'><input name='tensuu_kojin_hantei' placeholder='私式判定→", $sakuhin_info->{$passthrough_id}{hantei}//'', "' value='", $sakuhin_info->{$passthrough_id}{hantei}//'', "'><input name='tensuu_mal_pt' placeholder='ﾏｲｱﾆ→", $sakuhin_info->{$passthrough_id}{mal_pt}//'', "／10' value='", $sakuhin_info->{$passthrough_id}{mal_pt}//'', "'><input name='tensuu_al_pt' placeholder='ｱﾆﾘｽﾄ→", $sakuhin_info->{$passthrough_id}{al_pt}//'', "／100' value='", $sakuhin_info->{$passthrough_id}{al_pt}//'', "'><input name='tensuu_bl_pt' placeholder='ﾌﾞｸﾛｸﾞ→", $sakuhin_info->{$passthrough_id}{bl_pt}//'', "／10' value='", $sakuhin_info->{$passthrough_id}{bl_pt}//'', "'><input name='tensuu_sousin' type='submit' value='${\(Kahifu::Template::dict('SOUSIN'))}'></div></form>";
		print "</div>";
		print "<div class='migi'>";
			print "<div class='tensuu'>", ten_henkan($sakuhin_info->{$passthrough_id}{point}), "</div>" if defined $sakuhin_info->{$passthrough_id}{point};
			print "<div class='hantei${\(defined $sakuhin_info->{$passthrough_id}{hantei} ? ' grade_' . $sakuhin_info->{$passthrough_id}{hantei} : '' )}'>", (defined $sakuhin_info->{$passthrough_id}{hantei} && defined Kahifu::Template::dict('SAKUHIN_HANTEI_' . uc($sakuhin_info->{$passthrough_id}{hantei})) ? Kahifu::Template::dict('SAKUHIN_HANTEI_' . uc($sakuhin_info->{$passthrough_id}{hantei})) : '判定未実装'), "</div>" if defined $sakuhin_info->{$passthrough_id}{hantei};
			my $collection_query = "select * from collection where midasi_seisiki in ($colle_placeholders)";
			my $collection_syutoku = $dbh->prepare($collection_query);
			$collection_syutoku->execute(@sakuhin_colle);
			while(my $v = $collection_syutoku->fetchrow_hashref){
				my $colle_seed = $v->{jiten} + 2;
				print "<div style='background-color: hsl(${\(color_makase($colle_seed))}, 60%, 88%)' class='colle'>";
					print "<a href='${\(url_get_tuke(\%url_get, 'collection', $v->{id}))}'>";
					print midasi_settei($v->{midasi});
					print "</a>";
					if($v->{tag} eq 'period'){
						print "<div class='$v->{tag}'>" . date($sakuhin_info->{$passthrough_id}{kaisi}, 7, $sanjyuujikan_seido, 0) . "</div>" if defined $sakuhin_info->{$passthrough_id}{kaisi} && $sakuhin_info->{$passthrough_id}{kaisi} ne '';
					} else {
						print my $sakuhin_bikou = ${\( sub { return "<div class='$v->{tag}'>" . bikou_syori(from_json($v->{bikou})->{param('id')}) . "</div>" if ref(from_json($v->{bikou})) ne 'ARRAY' && defined from_json($v->{bikou})->{param('id')} }->() )} if defined $v->{bikou} && $v->{bikou} ne '';
					}
				print "</div>";
			}
			if((defined $sakuhin_info->{$passthrough_id}{isbn} || defined $sakuhin_info->{$passthrough_id}{isbn13}) && ($sakuhin_info->{$passthrough_id}{isbn} || $sakuhin_info->{$passthrough_id}{isbn13})){
				print "<div class='isbn' style='background-color: hsla(${\(color_makase($sakuhin_info->{$passthrough_id}{isbn10}))}, 60%, 88%, 0.6)'>";
				my ($isbn, $syuume, $syuume_syori, $isbn10);
				$syuume = 0;
				for my $p (split '\+\+', $sakuhin_info->{$passthrough_id}{isbn}){
					my $gyou = (index($p, '::') != -1) ? split ('\:\:', $p) : $p;
					my $gyou_value = (ref $gyou eq 'ARRAY') ? $gyou->[1] : $gyou;
					my $last_isbn = '';
					my $naisyuume = 0;
					for my $q (split ',', $gyou_value){
						$q = substr($last_isbn, 0, 10 - length($q)) . $q if length($q) != 10;
						$isbn10->[$syuume]{isbn}[$naisyuume]{check} = substr $q, -1, 1;
						$naisyuume++;
					}
					$syuume++;
				}
				$syuume = 0;
				for my $p (split '\+\+', $sakuhin_info->{$passthrough_id}{isbn13}){
					my $gyou = index($p, '::') != -1 ? [split('\:\:', $p)] : $p;
					my $gyou_key = (ref $gyou eq 'ARRAY') ? $gyou->[0] : undef;
					my $gyou_value = (ref $gyou eq 'ARRAY') ? $gyou->[1] : $gyou;
					my $last_isbn = '';
					my $naisyuume = 0;
					$isbn->[$syuume]{title} = $gyou_key;
					for my $g (split ',', $gyou_value){
						$g = substr($last_isbn, 0, 13 - length($g)) . $g if length($g) != 13;
						$last_isbn = $g;
						my $loop_isbn = $g;
						my ($syuppan_itti, $isbn_head, $isbn_group, $isbn_syuppan, $isbn_title, $isbn_check, $isbn_syuppan_text, $isbn_group_text);
						while(!$syuppan_itti){
							$loop_isbn = substr $loop_isbn, 0, -1;
							my $isbn_query = "select * from isbn where ${loop_isbn} = concat(`head`,`group`,coalesce(`syuppan`,''))";
							my $isbn_syutoku = $dbh->prepare($isbn_query);
							$isbn_syutoku->execute();
							while(my $v = $isbn_syutoku->fetchrow_hashref){
								$isbn_head = $v->{head};
								$isbn_group = $v->{group};
								$isbn_syuppan = $v->{syuppan};
								$isbn_syuppan_text = $v->{name};
								$isbn_title = $g =~ s/$isbn_head$isbn_group$isbn_syuppan//r;
								$isbn_check = substr $isbn_title, -1, 1;
								$isbn_title = substr $isbn_title, 0, -1;
								my $isbn_group_query = "select name from isbn where `syuppan` is null and `group` = ${isbn_group} and `head` = ${isbn_head} limit 1";
								$isbn_group_text = from_json($dbh->selectrow_array($isbn_group_query));
								$syuppan_itti = 1;
							}
							$syuppan_itti = 1 if length $loop_isbn <= 4;
						} #while !syuppan_itti
						$isbn->[$syuume]{isbn}[$naisyuume]{head} = $isbn_head;
						$isbn->[$syuume]{isbn}[$naisyuume]{group} = $isbn_group;
						$isbn->[$syuume]{isbn}[$naisyuume]{syuppan} = $isbn_syuppan;
						$isbn->[$syuume]{isbn}[$naisyuume]{title} = $isbn_title;
						$isbn->[$syuume]{isbn}[$naisyuume]{check} = $isbn_check;
						$isbn->[$syuume]{isbn}[$naisyuume]{text}{syuppan} = $isbn_syuppan_text;
						$isbn->[$syuume]{isbn}[$naisyuume]{text}{group} = $isbn_group_text;
						$naisyuume++;
					}
					$syuume++;
				}
				for my $q (0 .. scalar @$isbn - 1){
					if(scalar(@$isbn) - 1 > 0){
						print "<div class='syuu'>";
						print defined $isbn->[$q]{title} ? $isbn->[$q]{title} : ($q+1) . ${\( sub { return ordinal_en($q+1) if $Kahifu::Junbi::lang eq 'en' }->() )} . ${\(Kahifu::Template::dict('ISBN_SYUU_HEADING'))};
						print "</div>";
					}
					for my $r (0 .. scalar(@{$isbn->[$q]{isbn}}) - 1){
						print "<div class='group' style='background-color: hsla(${\(color_makase($isbn->[$q]{isbn}[$r]{group}+7, 2880)%360)}, 100%, 35%, 0.5)'>", $isbn->[$q]{isbn}[$r]{text}{group}->{$Kahifu::Junbi::lang}, "</div>" if defined $isbn->[$q]{isbn}[$r]{group} && !($r > 0 && $isbn->[$q]{isbn}[$r-1]{text}{group}->{$Kahifu::Junbi::lang} eq $isbn->[$q]{isbn}[$r]{text}{group}->{$Kahifu::Junbi::lang});
						print "<div class='syuppan' style='background-color: hsla(${\(color_makase($isbn->[$q]{isbn}[$r]{syuppan}+7, 2880)%360)}, 100%, 35%, 0.5)'>${\(midasi_settei($isbn->[$q]{isbn}[$r]{text}{syuppan}))}</div>" if defined $isbn->[$q]{isbn}[$r]{syuppan} && !($r > 0 && $isbn->[$q]{isbn}[$r-1]{text}{syuppan} eq $isbn->[$q]{isbn}[$r]{text}{syuppan}); #上に置きます…paddingの変更を忘れずに

						print "<span class='isbn10'>$isbn->[$q]{isbn}[$r]{group}-", ${\( sub { return $isbn->[$q]{isbn}[$r]{syuppan} if defined $isbn->[$q]{isbn}[$r]{syuppan}}->())}, ${\( sub { return "-" if defined $isbn->[$q]{isbn}[$r]{syuppan}}->())}, "$isbn->[$q]{isbn}[$r]{title}-", ${\( sub { return "<span class='nintei'>" if isbn_check($isbn->[$q]{isbn}[$r]{group}.$isbn->[$q]{isbn}[$r]{syuppan}.$isbn->[$q]{isbn}[$r]{title}.$isbn10->[$q]{isbn}[$r]{check}) eq $isbn10->[$q]{isbn}[$r]{check} ; return "<span class='funintei'>"; }->() )}, $isbn10->[$q]{isbn}[$r]{check},"</span></span>" if defined $isbn10->[$q]{isbn}[$r]{check};

						print "<span class='isbn13'><span class='group' style='color: hsl(${\(color_makase($isbn->[$q]{isbn}[$r]{group}+7, 2880)%360)}, 100%, 35%)'>$isbn->[$q]{isbn}[$r]{head}-$isbn->[$q]{isbn}[$r]{group}</span>-", ${\( sub { return "<span class='syuppan' style='color: hsl(${\(color_makase($isbn->[$q]{isbn}[$r]{syuppan}+7, 2880)%360)}, 100%, 35%)'>$isbn->[$q]{isbn}[$r]{syuppan}</span>" if defined $isbn->[$q]{isbn}[$r]{syuppan}}->())}, ${\( sub { return "-" if defined $isbn->[$q]{isbn}[$r]{syuppan}}->())}, "$isbn->[$q]{isbn}[$r]{title}-", ${\( sub { return "<span class='nintei'>" if isbn_check_13($isbn->[$q]{isbn}[$r]{head}.$isbn->[$q]{isbn}[$r]{group}.$isbn->[$q]{isbn}[$r]{syuppan}.$isbn->[$q]{isbn}[$r]{title}.$isbn->[$q]{isbn}[$r]{check}) eq substr $isbn->[$q]{isbn}[$r]{check}, -1, 1; return "<span class='funintei'>"; }->() )}, $isbn->[$q]{isbn}[$r]{check},"</span></span>";
					}
				}
				print "</div>";
			}
			if(defined $sakuhin_info->{$passthrough_id}{ndc}){
				print "<div class='ndc'>";
				my @sitazi_bind;
				my $collection = [sprintf('%03s', (floor($sakuhin_info->{$passthrough_id}{ndc}/100) * 100)), sprintf('%03s', (floor($sakuhin_info->{$passthrough_id}{ndc}/10))*10), sprintf('%03s', floor($sakuhin_info->{$passthrough_id}{ndc})), substr($sakuhin_info->{$passthrough_id}{ndc}, 0, 5), $sakuhin_info->{$passthrough_id}{ndc}];
				my $ndc_query = "select * from ndc where ndc in (?, ?, ?, ?, ?)";
				my $ndc_syutoku = $dbh->prepare($ndc_query);
				push @sitazi_bind, @$collection;
				$ndc_syutoku->execute(@sitazi_bind);
				my $i = 0;
				my ($last_category, $category_hyouji, @category_hyouji_array);
				while(my $v = $ndc_syutoku->fetchrow_hashref){
					my $category = $v->{category};
					my $keta = $i < 3 ? substr($v->{ndc}, $i, 1) : substr($v->{ndc}, $i+1, 1);
					if(defined $last_category){
						($category_hyouji = $category) =~ s/^$last_category//;
						$category_hyouji =~ s/^\s+|\s+$//g;
						@category_hyouji_array = split(' ', $category_hyouji);
					}
					print "<div class='category' style='background-color: hsla(${\($i < 3 ? color_makase($v->{ndc}, 2880)%360 : color_makase($keta, 2600)%360)}, 100%, 35%, 0.5)'>";
						print "<span class='namae'>";
						if(defined $category_hyouji){
							for my $i (0 .. scalar @category_hyouji_array - 1){
								print "<span>$category_hyouji_array[$i]</span>";
							}
						} else {
							print $category;
						}
						print "</span>";
						print "<span class='keta'>$keta</span>";
					print "</div>";
					$last_category = $category;
					$i = $i+1;
				}
				print "</div>";
			}
			if(defined $sakuhin_info->{$passthrough_id}{lib}){
				my (@turu, $turu_sitazi);
				@turu = split /,/,$sakuhin_info->{$passthrough_id}{lib};
				for(my $i=0; $i<scalar(@turu); $i++){$turu_sitazi .= '?,'}
				$turu_sitazi =~ s/,\s*$//; #　後端のコンマを削除す
				$turu_sitazi = '0' if not defined $turu_sitazi;
				my $hondana_meirei = ("select * from library where `id` in (${turu_sitazi})");
				my $hondana_syutoku = $dbh->prepare($hondana_meirei);
				$hondana_syutoku->execute(@turu);
				my $hondana_rows = $hondana_syutoku->rows;
				print "<div class='baitai'>";
					my ($midasi_sougou_hajime, $sougougyou, $i);
					while(my $v = $hondana_syutoku->fetchrow_hashref){
						$i = $i + 1;
						my @midasi_sougou = split /\s+/, $v->{item};
						if($midasi_sougou_hajime eq $midasi_sougou[0] || $i == 1){
							push @{$sougougyou->{item}}, $v->{item};
							push @{$sougougyou->{sakka}}, $v->{sakka} if grep{$_ ne $v->{sakka}} $sougougyou->{sakka};
							push @{$sougougyou->{img}}, $v->{img} if defined $v->{img} && $v->{img} ne '' && grep{$_ ne $v->{img}} $sougougyou->{img};
							push @{$sougougyou->{insatubi}}, $v->{insatubi} if defined $v->{insatubi} && $v->{insatubi} ne '' && grep{$_ ne $v->{insatubi}} $sougougyou->{insatubi};
							push @{$sougougyou->{hakkoubi}}, $v->{hakkoubi} if defined $v->{hakkoubi} && $v->{hakkoubi} ne '' && grep{$_ ne $v->{hakkoubi}} $sougougyou->{hakkoubi};
							push @{$sougougyou->{yarite}}, $v->{yarite} if defined $v->{yarite} && $v->{yarite} ne '' && grep{$_ ne $v->{yarite}} $sougougyou->{yarite};
						} elsif ($midasi_sougou_hajime ne $midasi_sougou[0]){
							$sougougyou = undef;
							$sougougyou->{item} = $v->{item};
							$sougougyou->{sakka} = $v->{sakka};
							$sougougyou->{img} = $v->{img};
							$sougougyou->{insatubi} = $v->{insatubi};
							$sougougyou->{hakkoubi} = $v->{hakkoubi};
							$sougougyou->{yarite} = $v->{yarite};
						}
						if( (defined $midasi_sougou_hajime && ($midasi_sougou_hajime ne $midasi_sougou[0] || $i == $hondana_rows)) || $i == 1 && $hondana_rows == 1){
							# printする際
							print "<div class='item lang_${\( ($v->{item} =~ /[\p{Han}\p{Hiragana}\p{Katakana}]/ || $v->{sakka} =~ /(?![＝訳著編])[\p{Han}\p{Hiragana}\p{Katakana}]/) && defined $v->{img} && $v->{img} ? 'tate' : 'yoko')}' style='${\( defined $v->{color} ? \"color: hsl($v->{color});\" : (defined $v->{haikei} ? '' : (((Kahifu::Infra::sitei_rand($v->{sakka}, 100)/100)**2)*100 > 55 ? 'color: black;' : 'color: white;') ) )}${\(defined $v->{haikei} ? \"background-color: hsl($v->{haikei});\" : \"background-color: hsl(${\(Kahifu::Infra::sitei_rand($v->{sakka}, 360))}, ${\(((Kahifu::Infra::sitei_rand($v->{sakka}, 100)/100)**2)*100)}%, ${\(((Kahifu::Infra::sitei_rand($v->{sakka}, 100)/100)**2)*100)}%);\")}'>";
								print "<div class='kami'>";
									print "<div class='jyouhou'>";
										print "<div class='item'><span>";
										print "${\( sub { if(ref(@midasi_sougou) eq 'ARRAY' && defined $midasi_sougou[1] && substr($midasi_sougou[1], 0, 1) =~ /[0-9]|[０-９]/){ return $midasi_sougou[0]; } elsif(ref($sougougyou->{item}) ne 'ARRAY'){ return $sougougyou->{item}; } else { print $sougougyou->{item}[$_]++ foreach @{$sougougyou->{item}}; return; } }->() )}";
										print "</span></div>";
										print "<div class='sakka'><span>$v->{sakka}</span></div>";
									print "</div>";
									print "<div class='mitame${\(defined $sougougyou->{img} && scalar @{$sougougyou->{img}} > 1 ? ' extend' : '')}${\(defined $sougougyou->{img} && scalar @{$sougougyou->{img}} >= 2 && scalar @{$sougougyou->{img}} <= 4 ? ' extend_2' : (defined $sougougyou->{img} && scalar @{$sougougyou->{img}} >= 5 ? ' extend_3' : ' extend_4' ) )}'>";
										if(defined $sougougyou->{img} && $sougougyou->{img}){
											for my $j (0 .. scalar @{$sougougyou->{img}} - 1){
												print "<img src='/img/ref/chronicle/cover/syoseki/$sougougyou->{img}[$j]'>";
											}
										}
									print "</div>";
								print "</div>";
								print "<div class='simo'>";
									print "<div class='hantyuu'>";
										print "<span class='hannyou type_$v->{hantyuu}'>${\(Kahifu::Template::dict('HYOUKA_HANTYUU_' . $v->{hantyuu}))}</span>";
									print "</div>";
		;							print "<div class='date'>";
										my @insatubi = split '/', $v->{insatubi};
										if(defined $v->{hakkoubi} && $v->{hakkoubi}){
										print "<div class='hakkoubi'>";
											print "<span>${\(defined $v->{hakkoubi} && $v->{insatubi} && $v->{hakkoubi} eq $insatubi[0] || (defined $insatubi[1] && $insatubi[1] == 1) ? Kahifu::Template::dict('HONDANA_SYOHAN') : Kahifu::Template::dict('HONDANA_HAKKOUBI'))}</span>";
											print "<span class='hakkoubi'>${\(date($v->{hakkoubi}, (length($v->{hakkoubi}) != 8 ? 1 : 0), 0, 0))}</span>";
										print "</div>";
										}
										if(defined $insatubi[1] && $insatubi[1] > 1){
											print "<div class='insatubi'>";
												(my $insatu_hidarigawa = Kahifu::Template::dict('HONDANA_INSATUBI_TOKUTEI')) =~ s/\?/$insatubi[1]/;
												print "<span>${\(defined $insatubi[1] && looks_like_number($insatubi[1]) ? $insatu_hidarigawa : (defined $insatubi[1] && defined Kahifu::Template::dict('INSATU_' . uc($insatubi[1])) ? Kahifu::Template::dict('INSATU_' . uc($insatubi[1])) : Kahifu::Template::dict('HONDANA_INSATUBI') ) )}</span>";
												print "<span class='insatubi'>${\(defined $insatubi[0] && $insatubi[0] ne '' ? date($insatubi[0], (length($insatubi[0]) != 8 ? 1 : 0), 0, 0) : Kahifu::Template::dict('FUMEI') )}</span>";
											print "</div>";
										}
										if(defined $v->{date} && $v->{date} ne ''){
											print "<div class='syutokubi'>";
												print "<span>${\(Kahifu::Template::dict('HONDANA_NYUUSYUBI'))}</span>";
												print "<span>${\(date($v->{date}, 1, 0))}</span>";
											print "</div>";
										}
									print "</div>";
									print "<div class='yarite'>";
											my @yarite = split '/', $v->{yarite};
											(my $yori = Kahifu::Template::dict('HONDANA_YORI')) =~ s/\?/<span class='saki'>$yarite[0]<\/span>/;
											print "<span class='${\(defined $yarite[1] ? 'shop' : 'watasi')}'>$yori</span>";
										print "</div>";
								print "</div>";
							print "</div>";
						}
						$midasi_sougou_hajime = $midasi_sougou[0];
					}
				print "</div>";
			}
			print "<div class='kansyourirekisyo'>";
			print "<form action='sakunai.pl' method='post'>";
			# 鑑賞履歴（作品ページ内）
				my $rireki_query = "select * from rireki where sid = ?";
				my $rireki_syutoku = $dbh->prepare($rireki_query);
				$rireki_syutoku->execute($passthrough_id);
				print "<div class='midasi'><span>${\(Kahifu::Template::dict('KANSYOURIREKISYO'))}</span></div>";
				print "<div class='rireki'>";
				print "<div class='gyou touroku'>";
					print "<div class='jiten${\( sub { return ' mikakutei' if $sakuhin_info->{$passthrough_id}{mikakutei}==1 }->() )}'>", date($sakuhin_info->{$passthrough_id}{time}, $sakuhin_info->{$passthrough_id}{mikakutei}, $sanjyuujikan_seido), "</div>";
					print "<div class='jyou'>${\(Kahifu::Template::dict('TOUROKU_JYOU'))}</div>";
				print "</div>";
				print "<div class='gyou'>";
					print "<div class='jiten${\( sub { return ' mikakutei' if defined $sakuhin_info->{$passthrough_id}{mikakutei} && $sakuhin_info->{$passthrough_id}{mikakutei}==1 }->() )}'>", date($sakuhin_info->{$passthrough_id}{hajimari}, $sakuhin_info->{$passthrough_id}{mikakutei}, $sanjyuujikan_seido), "</div>";
					print "<div class='jyou'>${\(Kahifu::Template::dict('HAJIMARI_JYOU'))}</div>";
				print "</div>";
				while(my $v = $rireki_syutoku->fetchrow_hashref){
					print "<div class='gyou' data-rireki='${\( sub { return $v->{id} if defined $v->{id} }->() )}'>";
						print "<div class='jiten${\( sub { return ' mikakutei' if defined $v->{mkt} && $v->{mkt}==1 }->() )}'>", date($v->{jiten}, $v->{mkt}, $sanjyuujikan_seido), "</div>";
						print "<div class='jyou'>", jyoukyou_settei($v->{jyoukyou}, $sakuhin_info->{$passthrough_id}{hajimari}, $v->{owari}, 609, $sakuhin_info->{$passthrough_id}{eternal}, $sakuhin_info->{$passthrough_id}{syuuryou}), "</div>";
						print "<div class='with'>";
						my @with;
						@with = split /,/,$v->{with} if defined $v->{with};
						for my $p (0 .. scalar @with - 1){
							print "<span style='color: hsl(${\( sub { return $with_color{$with[$p]} if defined $with_color{$with[$p]}; }->() )}, 1)'>${\( sub { return $with_kigou{$with[$p]} if defined $with_kigou{$with[$p]}; }->() )}</span>" if defined $p;
						}
						print "</div>";
						print "<div class='sintyoku'>$v->{part}／$v->{whole}${\($josuu_tati_tekilang->{$v->{josuu}}{$Kahifu::Junbi::lang} or '')}</div>";
						print "<div class='memo'>${\(midasi_settei($v->{text}))}</div>" if defined $v->{text};
					print "</div>";
					print "<div class='gyou hensyuu' data-rireki='", $v->{id}, "'>";
						print "<input type='hidden' name='reference' value='", $v->{id}, "'>";
						print "<div class='jiten_hi'>";
							print "<div class='jiten_y'><input type='text' name='jiten_y'  placeholder='${\( sub { return date_split($v->{jiten}, 0) if defined $v->{jiten} }->() )}' value='${\( sub { return date_split($v->{jiten}, 0) if defined $v->{jiten} }->() )}'>${\(Kahifu::Template::dict('TOSI') or 0)}</div>";
							print "<div class='jiten_m'><input type='text' name='jiten_m'  placeholder='${\( sub { return date_split($v->{jiten}, 1) if defined $v->{jiten} }->() )}' value='${\( sub { return date_split($v->{jiten}, 1) if defined $v->{jiten} }->() )}' value='${\( sub { return date_split($v->{jiten}, 1) if defined $v->{jiten} }->() )}' value='${\( sub { return date_split($v->{jiten}, 1) if defined $v->{jiten} }->() )}'>${\(Kahifu::Template::dict('TUKI') or 0)}</div>";
							print "<div class='jiten_d'><input type='text' name='jiten_d'  placeholder='${\( sub { return date_split($v->{jiten}, 2) if defined $v->{jiten} }->() )}' value='${\( sub { return date_split($v->{jiten}, 2) if defined $v->{jiten} }->() )}' value='${\( sub { return date_split($v->{jiten}, 2) if defined $v->{jiten} }->() )}' value='${\( sub { return date_split($v->{jiten}, 2) if defined $v->{jiten} }->() )}'>${\(Kahifu::Template::dict('HI') or 0)}</div>";
						print "</div>";
						print "<div class='jiten_jikan'>";
							print "<div class='jiten_h'><input type='text' name='jiten_h' placeholder='${\( sub { return date_split($v->{jiten}, 3) if defined $v->{jiten} }->() )}' value='${\( sub { return date_split($v->{jiten}, 3) if defined $v->{jiten} }->() )}' value='${\( sub { return date_split($v->{jiten}, 3) if defined $v->{jiten} }->() )}' value='${\( sub { return date_split($v->{jiten}, 3) if defined $v->{jiten} }->() )}'>${\(Kahifu::Template::dict('JI') or 0)}</div>";
							print "<div class='jiten_i'><input type='text' name='jiten_i'  placeholder='${\(sprintf(\"%02s\", date_split($v->{jiten}, 4)))}' value='${\(sprintf(\"%02s\", date_split($v->{jiten}, 4)))}'>${\(Kahifu::Template::dict('FUN') or 0)}</div>";
							print "<div class='jiten_s'><input type='text' name='jiten_s'  placeholder='${\(sprintf(\"%02s\", date_split($v->{jiten}, 10)))}' value='${\(sprintf(\"%02s\", date_split($v->{jiten}, 10)))}'>${\(Kahifu::Template::dict('BYOU') or 0)}</div>";
							print "<div class='jiten_unix'><input type='text'  name='jiten_unix' placeholder='", $v->{jiten}, "'></div>";
						print "</div>";
						print "<div class='sintyoku'>";
							my $jyoukyou_list = $dbh->prepare("select jyoukyou from `jyoukyou` where id not in (1, 8, 9, 10, 11, 12)");
							$jyoukyou_list->execute();
							print "<select name='jyoukyou'>";
							while(my $w = $jyoukyou_list->fetchrow_hashref){
								print "<option value='$w->{jyoukyou}' ${\( sub { return ' selected=selected' if $w->{jyoukyou} eq $v->{jyoukyou} }->() )}>$w->{jyoukyou}</option>";
							}
							print "</select>";
							print "<div class='part'><input type='text'  name='part' placeholder='", $v->{part}, "' value='", $v->{part}, "'></div>／";
							print "<div class='whole'><input type='text' name='whole'  placeholder='", $v->{whole}, "' value='", $v->{whole}, "'></div>";
							print "<div class='josuu'><input type='text' name='josuu'  placeholder='", $v->{josuu}, "' value='", $v->{josuu}, "'></div>";
							print "<div class='mikakutei'><select name='mikakutei' ><option value='1'${\( sub { return ' selected=selected' if defined $v->{mkt} && $v->{mkt}==1 }->() )}>${\(Kahifu::Template::dict('MIKAKUTEI_JYOU'))}</option><option value='0'${\( sub { return ' selected=selected' if (defined $v->{mkt} && $v->{mkt}==0) || !defined $v->{mkt} }->() )}>${\(Kahifu::Template::dict('KAKUTEI_JYOU'))}</option></select></div>";
						print "</div>";
						print "<div class='text'>";
							print "<input type='text'  name='text' placeholder='", $v->{text}, "' value='", $v->{text}, "'>";
						print "</div>";
						print "<div class='with'>";
							print "<span>with</span>";
							print "<input type='text'  name='with' placeholder='${\( sub { return $v->{with} if defined $v->{with} }->() )}' value='${\( sub { return $v->{with} if defined $v->{with} }->() )}'>";
						print "</div>";
					print "</div>";
				}
				print "</div>";
				print "<div class='rireki_sousin'><input name='rireki_sousin' type='submit' value='${\(Kahifu::Template::dict('SOUSIN'))}'></div>";
			print "</form>";
			print "</div>";
		print "</div>";
	print "</div>";
	
	print '<script>
	$(\'div.sakuhinbako > div.migi > div.kansyourirekisyo > form > div.rireki > div.gyou > div.jiten\').on(\'click\', function() {
		$(\'div.sakuhinbako > div.migi > div.kansyourirekisyo > form > div.rireki > div.gyou.hensyuu[data-rireki=\' + $(this).parent().attr(\'data-rireki\') + \']\').slideToggle();
		$(\'div.rireki_sousin\').show();
	});
  	</script>';
	print Kahifu::Template::html_noti('Hyouka');
	exit;
}

# 
#　カタログ一覧
#　カタログ、履歴、蒐集などなど
#
#
my ($kensaku, $kensaku_sitazi, $gyaku_kensaku_sitazi, $hantyuu_sibori_sitazi, $hantyuu_turu_sitazi, $jyoukyou_sibori_sitazi, $reki_jyoukyou_sibori_sitazi, $narabikae_sitazi, $jun_sitazi, @sitazi_bind, @sitazi_bind_2);
$gyaku_kensaku_sitazi = defined param('yoteiran') && param('yoteiran') == 1 ? "" : "(`yotei` <> 1 or `yotei` is null) and ";
if (defined param('kensaku') && param('kensaku')){
	$kensaku = "${\(decode_utf8(param('kensaku')))}";
	my @kensaku_insi = split ' AND ', $kensaku;
	for my $i (0 .. scalar @kensaku_insi - 1){
		$kensaku_sitazi .= " and (`midasi` like ? or `fukumidasi` like ? or `sakka` like ? or `betumei` like ? or `fukubetumei` like ? or `sakkabetumei` like ? or `colle` like replace(?, '\%colle:', '%') or `isbn13` like replace(?, '\%isbn:', '%'))";
		$gyaku_kensaku_sitazi = "";
		push @sitazi_bind, ("%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%");
		push @sitazi_bind_2, ("%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%", "%${kensaku_insi[$i]}%") if $page == 1;
	}
} else { $kensaku_sitazi = ""; }
if (defined $siborikomi_hantyuu && $siborikomi_hantyuu && $siborikomi_hantyuu ne '50'){ 
	if(index($siborikomi_hantyuu, ',') != -1){
		my @hantyuu_turu = split /,/,$siborikomi_hantyuu;
		for(my $i=0; $i<scalar(@hantyuu_turu); $i++){$hantyuu_turu_sitazi .= '?,'}
		$hantyuu_turu_sitazi =~ s/,\s*$//; #　後端のコンマを削除す
		$hantyuu_sibori_sitazi = "and (`hantyuu` in (" . $hantyuu_turu_sitazi . "))";
		push @sitazi_bind, (@hantyuu_turu);
		push @sitazi_bind_2, (@hantyuu_turu) if $page == 1;
	} else {
		$hantyuu_sibori_sitazi = "and (`hantyuu` in (?))";
		push @sitazi_bind, ($siborikomi_hantyuu);
		push @sitazi_bind_2, ($siborikomi_hantyuu) if $page == 1;
	}
} else { $hantyuu_sibori_sitazi = ""; }
if (defined $siborikomi_jyoukyou && $siborikomi_jyoukyou && $siborikomi_jyoukyou ne '1'){ 
	$jyoukyou_sibori_sitazi = "and (`jyoukyou` in (?)${\(Kahifu::Template::dict('HYOUKA_JYOUKYOU_SITAZI_' . ${\($siborikomi_jyoukyou)}))})"; #ちょっと危ない
	$reki_jyoukyou_sibori_sitazi = "and (reki.`jyoukyou` in (?)${\(Kahifu::Template::dict('HYOUKA_JYOUKYOU_SITAZI_' . ${\($siborikomi_jyoukyou)}))})";
	push @sitazi_bind, ("${\(Kahifu::Template::dict('HYOUKA_JYOUKYOU_' . ${\($siborikomi_jyoukyou)}))}");
	push @sitazi_bind_2, ("${\(Kahifu::Template::dict('HYOUKA_JYOUKYOU_' . ${\($siborikomi_jyoukyou)}))}") if $page == 1;
} else { $jyoukyou_sibori_sitazi = ""; }
my @narabi_henkan = ('`owari`', '`hajimari`', '`time`', '`point`', 'rpad(if(kaisi>1000, kaisi, lpad(kaisi, 4, 0)), 8, 0)');
my @jun_henkan = ('desc', 'asc');
my $narabi_tuuka = (defined $narabi_henkan[$narabi-1]) ? $narabi_henkan[$narabi-1] : $narabi_henkan[0];
my $jun_tuuka = (defined $jun_henkan[$jun]) ? $jun_henkan[$jun] : $jun_henkan[0];
my $junni_tuuka = ($jun == 0) ? 'asc' : 'desc';

# paginateの準備をする
#josuu_tatiを上に移動させた。
my @sizi_tati = $dbh->selectall_array("select `sizi` from `josuu_sizi`");
my ($current_turu, @r, @current_list, $row_count, $page_saigo, $meirei_presitami, $meirei_sitami, $count_sitami, $page_subete);
my ($kansyou_current_rows, $kansyou_all_rows);
my (@hantyuu_type, @hantyuu_data, @hantyuu_class, %jyoukyou_type, %jyoukyou_class, @jyoukyou_name);
my (@meirei, @daimei);
#　paginate=3の
my (@week_border_original, $week_limit_lower, $week_limit_upper, $koyomi_week_count, $dst_musi_week_limit_lower);
my (@rireki_sakuhin, @rireki_count);
my ($hantyuu_syutoku, %koyomi_hantyuu_winner);
my ($rirekiran);
my $listen_index = 0;
my (@listen_time, @listen_info_artist, @listen_info_album, @listen_info_track, %listen_session_hash_artist, %listen_session_hash_album, %listen_session_hash_track);
if($paginate == 1){
	#　最初のページの行数を数える（鑑賞中＋鑑賞ずみ）
	$meirei_presitami = $dbh->prepare("select `id` from `sakuhin` where ${gyaku_kensaku_sitazi} (`jyoukyou` = '中' or `jyoukyou` = '再' or `current` = 1) and (`current` is null or `current` != 2) ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi}");
	$meirei_presitami->execute();
	$kansyou_current_rows = $meirei_presitami->rows();
	# $row_count = ($page == 1) ? $kansyou_current_rows + 20 : 20;
	$row_count = 20;
	#　idたちを集める
	# 旧meirei: select `id` from `sakuhin` where ((!(`jyoukyou` = '中' or `jyoukyou` = '再') and (`current` is null or `current` != 1)) or ((`jyoukyou` = '中' or `jyoukyou` = '再') and `current` = 2))||(((`jyoukyou` = '中' or `jyoukyou` = '再' or (`current` = 1)) and (`current` is null or `current` != 2))) order by `owari` desc limit ${row_count} offset ?
	$meirei_sitami = ($page == 1) ? $dbh->prepare("select * from 
		(select `id`, `owari`, `hajimari`, `time`, `point`, `junni`, `kaisi` from `sakuhin` where ${gyaku_kensaku_sitazi} (((`jyoukyou` = '中' or `jyoukyou` = '再' or (`current` = 1)) and (`current` is null or `current` != 2))) ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi}) a union select * from (select `id`, `owari`, `hajimari`, `time`, `point`, `junni`, `kaisi` from `sakuhin` where ${gyaku_kensaku_sitazi} (!(`jyoukyou` = '中' or `jyoukyou` = '再') and ((`current` is null or `current` != 1)) or ((`jyoukyou` = '中' or `jyoukyou` = '再') and `current` = 2)) ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi} order by ${narabi_tuuka} ${jun_tuuka}, `junni` ${junni_tuuka} limit ${row_count} offset ? ) b order by ${narabi_tuuka} ${jun_tuuka}, `junni` ${junni_tuuka}") : $dbh->prepare("select `id`, `midasi` from `sakuhin` where ${gyaku_kensaku_sitazi} ((!(`jyoukyou` = '中' or `jyoukyou` = '再') and (`current` is null or `current` != 1)) || ((`jyoukyou` = '中' or `jyoukyou` = '再') and `current` = 2)) ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi} order by ${narabi_tuuka} ${jun_tuuka}, `junni` ${junni_tuuka} limit ${row_count} offset ?");
		# 修正→`id`だけでmeireiと不一致になります。一体どうして？？？
	$page != 1 ? $meirei_sitami->execute(@sitazi_bind, $page_offset) : 	$meirei_sitami->execute(@sitazi_bind, @sitazi_bind_2, $page_offset);
	while(my $v = $meirei_sitami->fetchrow_hashref){
		push @current_list, $v->{id};	
	}
	$current_turu = join(',', @current_list);
	$current_turu = 0 if $current_turu eq '';
	@r = $dbh->selectall_array("select * from `rireki` where `sid` in ($current_turu)");
	#　クエリーに伴って全ての行数を数える
	$count_sitami = $dbh->prepare("select `id` from `sakuhin` where ${gyaku_kensaku_sitazi} (((!(`jyoukyou` = '中' or `jyoukyou` = '再') and (`current` is null or `current` != 1)) or ((`jyoukyou` = '中' or `jyoukyou` = '再') and `current` = 2))||(((`jyoukyou` = '中' or `jyoukyou` = '再' or (`current` = 1)) and (`current` is null or `current` != 2)))) ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi}");
	$count_sitami->execute(@sitazi_bind);
	$kansyou_all_rows = $count_sitami->rows();
	$page_subete = ceil((($kansyou_all_rows - $kansyou_current_rows - 20) / 20) + 1);
	
	@meirei = ("select * from `sakuhin` where ${gyaku_kensaku_sitazi} ((`jyoukyou` = '中' or `jyoukyou` = '再' or (`current` = 1)) ${kensaku_sitazi} and (`current` is null or `current` != 2)) ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi} order by ${narabi_tuuka} ${jun_tuuka}, `junni` ${junni_tuuka}", "select * from `sakuhin` where ${gyaku_kensaku_sitazi} ((!(`jyoukyou` = '中' or `jyoukyou` = '再') and (`current` is null or `current` != 1)) || ((`jyoukyou` = '中' or `jyoukyou` = '再') and `current` = 2)) ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi} order by ${narabi_tuuka} ${jun_tuuka}, `junni` ${junni_tuuka} limit 20 offset ?");
	@daimei = ("${\(Kahifu::Template::dict('TITLE_KANSYOUTYUU'))}", "${\(Kahifu::Template::dict('TITLE_KANSYOUZUMI'))}");
} elsif($paginate == 2){
	# コレクション検索機能など

} elsif ($paginate == 3){
	# 暦を作るには…
	@week_border_original = week_border(${\(week($imagenzai))[0]}, ${\(week($imagenzai))[1]}, $sanjyuujikan_seido);
	$week_limit_lower = $week_border_original[0] - (($week - 0) * 604800); #lower = 古いの方
	$week_limit_upper = $week_border_original[0] - (($week - 1) * 604800); #upper = 新しいの方
	$dst_musi_week_limit_lower = ($week_border_original[0] - (($week - 0) * 604800)) + 3600;
	$koyomi_week_count = week_count(${\(week($dst_musi_week_limit_lower))[0]}) == 1 ? 52 : 53; # yr from yr,wk of weeklimlower to count
	#　part != 前のpart & jyou!=終（再開の場合を除く）	→週別（yearweek）で範疇の頻度を
	$hantyuu_syutoku = "select YEARWEEK(FROM_UNIXTIME(reki.`jiten` - ${sanjyuujikansei_offset}), 1) as `week`, `jiten`, `hantyuu`, count(*) as `count` from (SELECT (\@partpre = part AND \@sidpre=sid AND `jyoukyou` not in ('終','葉','中')) AS unchanged_status, rireki.*, \@partpre := part, \@sidpre := sid from rireki, (select \@partpre:=NULL, \@sidpre:=NULL) AS x order by sid, jiten) as reki left join sakuhin saku on reki.sid = saku.id ${kensaku_sitazi} where not unchanged_status ${hantyuu_sibori_sitazi} ${reki_jyoukyou_sibori_sitazi} and substring(YEARWEEK(FROM_UNIXTIME(reki.`jiten` - ${sanjyuujikansei_offset}), 1), 1, 4) = ? group by `hantyuu`, `week` union all select YEARWEEK(FROM_UNIXTIME(`date` - ${sanjyuujikansei_offset}), 1) as `week`, `date` as `jiten`, 900 as `hantyuu`, floor((count(*) * 4.427)/60)/1.5 as `count` from (select `name` as `midasi`, `album` as `fukumidasi`, `artist` as `sakka`, 0 as `with`, 0 as `betumei`, 0 as `fukubetumei`, 0 as `sakkabetumei`, 0 as `isbn`, 0 as `isbn13`, 0 as `colle`, 900 as `hantyuu`, '終' as `jyoukyou`, listen.* from `listen`) as listen where 1=1 ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi} group by `week` order by jiten desc";
	#music_syutoku = "select YEARWEEK(FROM_UNIXTIME(`date`), 1) as `week`, 900 as `hantyuu`, floor((count(*) * 4.427)/60) as `count` from `listen` group by `week`"
	my $koyomi_hantyuu = $dbh->prepare($hantyuu_syutoku);
	$koyomi_hantyuu->execute(@sitazi_bind, ${\(week($dst_musi_week_limit_lower))[0]}, @sitazi_bind);
	sub collapse_hantyuu {
		my $hantyuu = shift;
		my $mode = shift//0;
		if($mode == 1){
			return 51 if grep{$_ eq $hantyuu} 6,7,16,24,68,67,103,11,25,26,18,13;
			return 52 if grep{$_ eq $hantyuu} 14,17,9,10,8;
			return 53 if grep{$_ eq $hantyuu} 12,15,102;
			return 54;
		}
		return 7 if $hantyuu == 16 || $hantyuu == 24;
		return 68 if $hantyuu == 67;
		return 6 if $hantyuu == 25 || $hantyuu == 26 || $hantyuu == 18;
		return 14 if $hantyuu == 17;
		return 12 if $hantyuu == 15 || $hantyuu == 102;
		return $hantyuu;
	}
	my ($hantyuu_atumari, $last_week_hantyuu, $hantyuu_syori, $hantyuukei_syori, $hantyuukei_atumari);
	while(my $v = $koyomi_hantyuu->fetchrow_hashref){
		undef %{$hantyuu_atumari} if defined $last_week_hantyuu && $v->{week} != $last_week_hantyuu;
		undef %{$hantyuukei_atumari} if defined $last_week_hantyuu && $v->{week} != $last_week_hantyuu;
		$last_week_hantyuu = $v->{week};

		$hantyuu_syori = collapse_hantyuu($v->{hantyuu});
		$hantyuu_atumari->{"$hantyuu_syori"} += $v->{count} if $hantyuu_syori ne '';

		$hantyuukei_syori = collapse_hantyuu($v->{hantyuu}, 1);
		$hantyuukei_atumari->{"$hantyuukei_syori"}{total} += $v->{count} if $hantyuukei_syori ne '';
		if($hantyuukei_syori ne '' && $hantyuu_syori ne '' && (defined $hantyuu_atumari->{"$hantyuu_syori"} && defined $hantyuukei_atumari->{"$hantyuukei_syori"}{winner}{count} && $hantyuu_atumari->{"$hantyuu_syori"} > $hantyuukei_atumari->{"$hantyuukei_syori"}{winner}{count}) || !defined $hantyuukei_atumari->{"$hantyuukei_syori"}{winner}{count}){
			$hantyuukei_atumari->{"$hantyuukei_syori"}{winner}{hantyuu} = $hantyuu_syori;
			$hantyuukei_atumari->{"$hantyuukei_syori"}{winner}{count} = $hantyuu_atumari->{"$hantyuu_syori"}
		}

		my @hantyuu_inner_array = !defined $kensaku ? ($v->{week}, $hantyuukei_atumari->{"$hantyuukei_syori"}{winner}{hantyuu}, $hantyuukei_atumari->{"$hantyuukei_syori"}{winner}{count}, $hantyuukei_syori, $hantyuukei_atumari->{$hantyuukei_syori}, $hantyuukei_atumari->{"$hantyuukei_syori"}{total}) :
		($v->{week}, $hantyuu_syori, $hantyuu_atumari->{$hantyuu_syori});


		$koyomi_hantyuu_winner{$v->{week}} = \@hantyuu_inner_array if( 
			defined $koyomi_hantyuu_winner{$v->{week}} && $v->{week} eq $koyomi_hantyuu_winner{$v->{week}}[0] &&
			defined $hantyuu_atumari->{$hantyuu_syori} && 
			(defined $hantyuukei_atumari->{"$hantyuukei_syori"}{total} && $hantyuukei_atumari->{"$hantyuukei_syori"}{total} >= max((defined $hantyuukei_atumari->{51}{total} ? $hantyuukei_atumari->{51}{total} : 0), (defined $hantyuukei_atumari->{52}{total} ? $hantyuukei_atumari->{52}{total} : 0), (defined $hantyuukei_atumari->{53}{total} ? $hantyuukei_atumari->{53}{total} : 0), (defined $hantyuukei_atumari->{54}{total} ? $hantyuukei_atumari->{54}{total} : 0)) || (defined $kensaku && $koyomi_hantyuu_winner{$v->{week}}[2] < $hantyuu_atumari->{$hantyuu_syori})
			) || not defined $koyomi_hantyuu_winner{$v->{week}} );
	}

	#audioscrobbler/listen組み込み
	my $listen_row_iter;
	# 	my $listen_query = "select * from (select *,  `name` as `midasi`, `album` as `fukumidasi`, `artist` as `sakka`, 900 as `hantyuu`, '終' as `jyoukyou`, lead(`date`) over (order by `date`) - `date` as `lag` from `listen`) as `listen` where `date` < ? && `date` >= ? ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi}"; # 処理時間が長すぎたため、`lag`を保存するようにしました。400ms->20msになりましたが、更新時（現在kousin.plの264-266行を参照）に800msくらいのupdateクエリーを行う必要があります。一得一失うんぬん。
	my $listen_query = "select * from (select *,  `name` as `midasi`, `album` as `fukumidasi`, `artist` as `sakka`, 900 as `hantyuu`, 0 as `with`, 0 as `betumei`, 0 as `fukubetumei`, 0 as `sakkabetumei`, 0 as `isbn`, 0 as `isbn13`, 0 as `colle`, '終' as `jyoukyou` from `listen`) as `listen` where `date` < ? && `date` >= ? ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi}";
	my $listen_syutoku = $dbh->prepare($listen_query);
	$listen_syutoku->execute($week_limit_upper, $week_limit_lower, @sitazi_bind);
	my $listen_row_count = $listen_syutoku->rows;
	while(my $v = $listen_syutoku->fetchrow_hashref){
		$listen_row_iter++;
		$listen_session_hash_artist{$v->{artist}}++;
		$listen_session_hash_album{$v->{album}}++;
		$listen_session_hash_track{$v->{name}}++;
		if((defined $v->{lag} && $v->{lag} > 1800) || $listen_row_iter == $listen_row_count){
			push @listen_time, $v->{date};
			push @listen_info_artist, to_json(\%listen_session_hash_artist);
			push @listen_info_album, to_json(\%listen_session_hash_album);
			push @listen_info_track, to_json(\%listen_session_hash_track);
			undef %listen_session_hash_artist;
			undef %listen_session_hash_album;
			undef %listen_session_hash_track;
			$listen_index++;
		}
	}

	@meirei = ("select reki.*, saku.midasi, saku.betumei, saku.colle, saku.hantyuu, saku.kakusu, saku.syuuryou from (select (\@partpre = part and \@sidpre=sid and `jyoukyou` not in ('終','葉','中')) as unchanged_status, rireki.*, \@partpre := part, \@sidpre := sid from rireki, (select \@partpre:=NULL, \@sidpre:=NULL) as x order by sid, jiten) as reki left join sakuhin saku on reki.sid = saku.id where not unchanged_status and reki.jiten >= ? and reki.jiten <= ? ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${reki_jyoukyou_sibori_sitazi} union all select 0 as unchanged_status, 0 as id, sid, jiten, saku.hantyuu as part, 0 as whole, syurui as jyoukyou, 0 as josuu, 0 as mkt, `text`, 0 as `with`, 0 `\@partpre := part`, 0 as `\@sidpre=sid`, saku.midasi as midasi, saku.betumei as betumei, saku.colle as colle, 700 as hantyuu, kutikomi.kakusu, saku.syuuryou as syuuryou from kutikomi left join sakuhin saku on kutikomi.sid = saku.id where jiten >= ? and jiten <= ? ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi} order by jiten desc;", "select reki.jiten, saku.hantyuu from (select (\@partpre = part and \@sidpre=sid and `jyoukyou` not in ('終','葉','中')) as unchanged_status, rireki.*, \@partpre := part, \@sidpre := sid from rireki, (select \@partpre:=NULL, \@sidpre:=NULL) as x order by sid, jiten) as reki left join sakuhin saku on reki.sid = saku.id where not unchanged_status ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${reki_jyoukyou_sibori_sitazi} and reki.jiten >= ? and reki.jiten <= ? order by jiten desc;");
} elsif ($paginate == 4){
	# 音楽室の準備…
	if(!defined $config->{kousinji} || date_split(time(), 50) ne date_split($config->{kousinji}, 50)){
		do '/var/www/html/chronicle/mainiti.pl';
	}

	$meirei_presitami = $dbh->prepare("select `id`, `name` as `midasi`, `album` as `fukumidasi`, `artist` as `sakka`, null as `betumei`, null as `fukubetumei`, null as `sakkabetumei`, null as `isbn`, null as `isbn13`, null as `hantyuu`, null as `jyoukyou`, null as `colle` from `listen` having 1=1 ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi}");
	$meirei_presitami->execute(@sitazi_bind);
	$kansyou_all_rows = $meirei_presitami->rows();
	$page_subete = ceil((($kansyou_all_rows - 100) / 100) + 1);

	my @ongaku_narabi_henkan = ('`date`', '`name`', '`album`', '`artist`');
	my $ongaku_narabi_tuuka = (defined $ongaku_narabi_henkan[$narabi-1]) ? $ongaku_narabi_henkan[$narabi-1] : $ongaku_narabi_henkan[0];
	my $row_count = 100;

	@meirei = ("select *, `name` as `midasi`, `album` as `fukumidasi`, `artist` as `sakka`, null as `betumei`, null as `fukubetumei`, null as `sakkabetumei`, null as `hantyuu`, null as `isbn`, null as `isbn13`, null as `jyoukyou`, null as `colle` from `listen` having 1=1 ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi} order by ${ongaku_narabi_tuuka} ${jun_tuuka} limit ${row_count} offset ?");
}
if(!(Kahifu::Template::tenmei() || $ninsyou)){
	print "<form action='aikotoba.pl' method='post'>";
	print "<div class='aikotoba'>";
		print "<span>${\(Kahifu::Template::dict('AIKOTOBA_SETUMEI'))}</span>";
		print "<input type='text' name='pass'>";
		print "<input type='submit' name='aikotoba_submit' value='submit'>";
	print "</div>";
	print "</form>";
}

print "<div class='commander' style=\"background-image: url('${\(image_makase('flower/png', date_split($imagenzai, 51)+1))}')\">";
#background-image: url("data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' version='1.1' font-style='italic' font-family='Times New Roman' height='24px' width='150px'><text x='0' y='20' fill='white' stroke='black' font-size='24'>No.65: Daisy</text></svg>"), url('/img/websozai/himawari_no_kobeya/png/2bigflo65.png');
#background-position: bottom right, center;
#background-repeat: no-repeat, repeat;
sub navi {
	my $paginate = shift//1;
	my $echo;
	$echo .= "<div class='navi'>";
		if($paginate == 1 || $paginate == 4){
			$echo .= "<a href='${\(url_get_tuke(\%url_get, 'page', ${\($page-1)}))}'>←</a>" if $page != 1;
			$echo .= "<span>";
			$echo .= "page ";
			$echo .= my $page = (defined param('page')) ? param('page') : 1;
			$echo .= "${\(Kahifu::Template::dict('SLASH'))}";
			$echo .= $page_subete;
			$echo .= "</span>";
			$echo .= "<a class='migi' href='${\(url_get_tuke(\%url_get, 'page', ${\($page+1)}))}'>→</a>" if $page + 1 <= $page_subete;
		} elsif ($paginate == 2){
			$echo .= "<a href='${\(url_get_hazusi(\%url_get, 'collection'))}'>${\(Kahifu::Template::dict('MODORUZEYO'))}</a>" if defined param('collection');
			$echo .= "<a href='${\(url_get_hazusi(\%url_get, 'directory'))}'>${\(Kahifu::Template::dict('MODORUZEYO'))}</a>" if defined param('directory');
			$echo .= "<span>${\(Kahifu::Template::dict('COLLECTION_HEADING'))}</span>" if !(defined param('collection') || defined param('directory'));
		} elsif ($paginate == 3){
			$echo .= "<a href='${\(url_get_tuke(\%url_get, 'week', ${\($week-1)}))}'>←</a>" if $week != 0;
			$echo .= "<span>${\(sub { return $week>0 ? \"第${week}週\" : \"${\(Kahifu::Template::dict('WEEK_TITLE_FIRST'))}\" }->())}${\(Kahifu::Template::dict('EIGOYOU_KUUHAKU'))}${\(Kahifu::Template::dict('NYORO'))}${\(week($dst_musi_week_limit_lower))[0]}${\(Kahifu::Template::dict('SUFFIX_TOSI'))}${\(Kahifu::Template::dict('EIGOYOU_KUUHAKU'))}${\(map { s/###/${\(week($dst_musi_week_limit_lower))[1]}/; $_ } do { ${\(Kahifu::Template::dict('WEEK_TITLE'))} }) }${\(Kahifu::Template::dict('NYORO'))}</span>";
			$echo .= "<a class='migi' href='${\(url_get_tuke(\%url_get, 'week', ${\($week+1)}))}'>→</a>" if $week + 1;
		} elsif ($paginate == 4){
			$echo .= "<a href='${\(url_get_tuke(\%url_get, 'page', ${\($page-1)}))}'>←</a>" if $page != 1;
			$echo .= "<span>";
			$echo .= "page ";
			$echo .= my $page = (defined param('page')) ? param('page') : 1;
			$echo .= "${\(Kahifu::Template::dict('SLASH'))}";
			$echo .= $page_subete;
			$echo .= "</span>";
			$echo .= "<a class='migi' href='${\(url_get_tuke(\%url_get, 'page', ${\($page+1)}))}'>→</a>" if $page + 1 <= $page_subete;
		}
	$echo .= "</div>";
	return $echo;
}
	print "<div class='hidari'>";
		print navi($paginate);
		if($paginate < 3){
			print "<div class='hanrei'>";
				print "<span>${\(Kahifu::Template::dict('HYOUKA_STYLE'))}</span>";
				print "<div id='settei_sakura' data-style='style/sakura.css' class='theme sakura'>${\(Kahifu::Template::dict('HYOUKA_STYLE_1'))}</div>";
				print "<div id='settei_gokusaisiki' data-style='style/gokusaisiki.css' class='theme gokusaisiki'>${\(Kahifu::Template::dict('HYOUKA_STYLE_2'))}</div>";
				print "<div id='settei_flora' data-style='style/flora.css' class='theme flora'>${\(Kahifu::Template::dict('HYOUKA_STYLE_3'))}</div>";
				print "<div id='settei_shoreline' data-style='style/shoreline.css' class='theme shoreline'>${\(Kahifu::Template::dict('HYOUKA_STYLE_4'))}</div>";
			print "</div>";

			print "<div class='hanrei'>";
				print "<span>${\(Kahifu::Template::dict('HYOUKA_GENGO_SETTEI'))}</span>";
				print "<div id='settei_original' data-lang='1' class='lang original'>${\(Kahifu::Template::dict('HYOUKA_GENGO_SETTEI_1'))}</div>";
				print "<div id='settei_learned' data-lang='2' class='lang learned'>${\(Kahifu::Template::dict('HYOUKA_GENGO_SETTEI_2'))}</div>";
				print "<div id='settei_browser' data-lang='3' class='lang browser'>${\(Kahifu::Template::dict('HYOUKA_GENGO_SETTEI_3'))}</div>";
			print "</div>";
			
			print "<div class='hanrei button'>";
				print "<span>${\(Kahifu::Template::dict('HYOUKA_HANTYUU'))}</span>";
				my $hantyuu_list = $dbh->prepare("select * from `hantyuu` where kakusu <> 1");
				$hantyuu_list->execute();
				while(my $v = $hantyuu_list->fetchrow_hashref){
					print "<div data-nokori='$v->{hantyuu}' class='hantyuu_$v->{class}'>${\(Kahifu::Template::dict('HYOUKA_HANTYUU_' . $v->{orig_id}))}</div>";
					push @hantyuu_type, $v->{orig_id};
					push @hantyuu_data, $v->{hantyuu};
					push @hantyuu_class, $v->{class};
				}
			print "</div>";
			print "<div class='hanrei jyoukyou_itirann'>";
				print "<span>${\(Kahifu::Template::dict('HYOUKA_JYOUKYOU'))}</span>";
				my $jyoukyou_list = $dbh->prepare("select * from `jyoukyou`");
				$jyoukyou_list->execute();
				while(my $v = $jyoukyou_list->fetchrow_hashref){
					print "<div title='${\(Kahifu::Template::dict('HYOUKA_JYOU_KAISETU_' . $v->{id}))}' class='jyoukyou${\( sub { return ' all' if $v->{id}==1})->()}' data-name='$v->{jyoukyou}'><span class='jyoukyou_type_$v->{id} $v->{class}'>${\(Kahifu::Template::dict('HYOUKA_JYOUKYOU_' . $v->{id}))}</span></div>" if $v->{jyoukyou} ne "葉" && $v->{jyoukyou} ne "飛";
					print "<style>.jyoukyou_type_$v->{id} { color: hsla($v->{hsl}, 1); }.jyoukyou_type_alt_$v->{id} { color: hsla(${\(substr($v->{hsl}, 0, -3))}30%, 1); }</style>";
					$jyoukyou_type{$v->{jyoukyou}} = $v->{id};
					$jyoukyou_class{$v->{jyoukyou}} = $v->{class};
					push @jyoukyou_name, $v->{jyoukyou};
				}
			print "</div>";
		} elsif ($paginate == 3) {
			my $hantyuu_list = $dbh->prepare("select * from `hantyuu` where kakusu <> 1");
			$hantyuu_list->execute();
			while(my $v = $hantyuu_list->fetchrow_hashref){
				push @hantyuu_type, $v->{orig_id};
				push @hantyuu_data, $v->{hantyuu};
				push @hantyuu_class, $v->{class};
			}
			my $jyoukyou_list = $dbh->prepare("select * from `jyoukyou`");
			$jyoukyou_list->execute();
			while(my $v = $jyoukyou_list->fetchrow_hashref){
				print "<style>.jyoukyou_type_$v->{id} { color: hsla($v->{hsl}, 1); }</style>";
				$jyoukyou_type{$v->{jyoukyou}} = $v->{id};
				$jyoukyou_class{$v->{jyoukyou}} = $v->{class};
				push @jyoukyou_name, $v->{jyoukyou};
			}
			print "<div class='koyomi'>";
				for(my $i = $koyomi_week_count; $i > 0; $i--){
					print "<div class='sihanki'>" if ($i == 53 || ($i == 52 && $koyomi_week_count == 52)) || ($i % 13 == 0 && $i < 52);
					my $week_abs = week_delta($imagenzai, ${\(week_border(${\(week($dst_musi_week_limit_lower))[0]}, $i))[0]});
					print "<div class='syuu hannyou type_${\(sub { return ${koyomi_hantyuu_winner{${\(week($dst_musi_week_limit_lower))[0]}.${\(sprintf(\"%02s\", $i))}}[1]} if defined ${koyomi_hantyuu_winner{${\(week($dst_musi_week_limit_lower))[0]}.${\(sprintf(\"%02s\", $i))}}[1]}}->())} ${\(sub { return ' highlight_syuu' if $week_abs==$week && ${\(week_border(${\(week($dst_musi_week_limit_lower))[0]}, $i))[0]} < $imagenzai }->())}'>";
						print "<span>";
						print ${\(week_border(${\(week($dst_musi_week_limit_lower))[0]}, $i))[0]} < $imagenzai && $week != $week_abs ? "<a href='${\(url_get_tuke(\%url_get, 'week', $week_abs))}'>$i</a>" : "<span>$i</span>";
						print "</span>";
					print "</div>";
					print "</div>" if ($i % 13 == 1 && $i != 53);
				}
			print "</div>";
			print "<div class='syuu_mekuri'>";
				print "<div class='tosituki'>";
					print "<div class='year'>";
					print ${\(date_split($week_limit_lower, 0))} eq ${\(date_split($week_limit_upper, 0))} ? "<span class='hito'>${\(date_split($dst_musi_week_limit_lower, 0))}</span>" : "<span class='futa'>${\(date_split($week_limit_lower, 0))}<br>${\(date_split($week_limit_upper, 0, $sanjyuujikan_seido))}</span>";
					print "</div>";
					print "<div class='month'>";
					print ${\(date_split($week_limit_lower, 1))} eq ${\(date_split($week_limit_upper, 1))} ? "<span class='hito'>${\(date_split($dst_musi_week_limit_lower, 1))}</span>" : "<span class='futa'><sup>${\(date_split($week_limit_lower, 1))}</sup>⁄<sub>${\(date_split($week_limit_upper, 1))}</sub></span>";
					print "</div>";
				print "</div>";
				my $day = 0;
				my $rireki_nijiran = $dbh->prepare($meirei[1]);
				$rireki_nijiran->execute($week_limit_lower, $week_limit_upper, @sitazi_bind);
				my $rireki_nijiran_result = $rireki_nijiran->fetchall_arrayref();
				#for(my $i=0; $i<scalar(@$rireki_nijiran_result); $i++){$rireki_nijiran_result->[$i] = $rireki_nijiran_result->[$i][0]}
				for(my $i = 0; $i < 7; $i++){
					#　既に実行されていますからもう一度実行できないということです。
					#　実装する場合にはfetchallはたまたselectallで事前に使いなさい。それでforでループして。
					my $day_count = 0;
					my %mekuri_color;
					foreach my $j (@$rireki_nijiran_result){
						$day_count++ if $j->[0] > $week_limit_lower+$day && $j->[0] < $week_limit_lower+$day+86400;
						$mekuri_color{$j->[1]}++ if $j->[0] > $week_limit_lower+$day && $j->[0] < $week_limit_lower+$day+86400;
					}
					print %mekuri_color ? "<div class='youbi hannyou type_${\(hash_max_key(%mekuri_color))}'>" : "<div class='youbi'>";
						print "<div class='youbi day_${\(date_split($dst_musi_week_limit_lower+$day, 6))}'>${\(date_split($dst_musi_week_limit_lower+$day, 5))}</div>";
						print "<div class='hiduke'>${\(date_split($dst_musi_week_limit_lower+$day, 2))}</div>";
						print "<div class='kensuu'><span>${day_count}${\(Kahifu::Template::dict('JOSUU_KEN'))}</span></div>";
					print "</div>";
					$day = $day + 86400;
				}
			print "</div>";
		} elsif ($paginate == 4){
			sub hamarimono_seisei {
				my $namae = shift;
				my $syurui = shift;
				my $hamarido = shift;
				my $jun = shift;
				my $jun_max = shift;
				my $hana;
				my $img;
				my ($kihon_x, $kihon_y, $sin_x, $sin_y);
				my $kihon_xy = [
					[4.5, 5.75],
					[18.25, 4],
					[13, 8],
					[21, 7],
					[1, 3],
					[14, 0],
				];
				$sin_x = $kihon_xy->[$jun][0] - ($hamarido/2);
				$sin_y = $kihon_xy->[$jun][1] - ($hamarido/2);
				$img = "https://kahifu.net/node/img/prim/cosmos.png" if $syurui eq 'kasyu';
				$img = "https://kahifu.net/node/img/prim/mokkoubara.png" if $syurui eq 'uta';
				$img = "https://kahifu.net/node/img/prim/tutuzi.png" if $syurui eq 'album';
				$hana .= "<div style='filter: hue-rotate(${\(Kahifu::Infra::sitei_rand(${namae}, 360))}deg) brightness(110%) contrast(160%); left: ${sin_x}rem; top: ${sin_y}rem; width: ${hamarido}rem; height: ${hamarido}rem; z-index: ${\($jun_max-$jun)}' class='hamari jun_$jun'>";
					$hana .= "<img src='$img'>";
					$hana .= "<span>$namae</span>";
				$hana .= "</div>";
			}
			print "<div class='hamarimono'>";
			print "<img src='/img/ref/chronicle/kosumosu.jpg'>";
			my $hamarimono = $config->{hamarimono};
			for my $i (0 .. scalar @$hamarimono - 1){
				print hamarimono_seisei($hamarimono->[$i]{namae}, $hamarimono->[$i]{syurui}, $hamarimono->[$i]{hamarido}, $i, scalar(@$hamarimono)-1);
			}
			print "</div>";
		}
	print "</div>";
	
	print "<div class='migi'>";
		print "<div class='open'>";
			print "<span>${\(Kahifu::Template::dict('HYOUKA_TITLE'))}</span><span>${\(Kahifu::Template::dict('EIGOYOU_KUUHAKU'))}${\(Kahifu::Template::dict('HYOUKA_SUBTITLE'))}</span>";
		print "</div>";
		print "<div class='maegaki'>";
			#print "<p class='alt $Kahifu::Junbi::langa'>${\(Kahifu::Template::dict('HYOUKA_MAEGAKI', $Kahifu::Junbi::langa))}</p>";
			print "<p>${\(Kahifu::Template::dict('HYOUKA_MAEGAKI'))}</p>";
			print "<div class='jikanseido type_$sanjyuujikan_seido'>";
				print "<form method='post'>";
				print "<img src='https://kahifu.net/node/img/prim/mokkoubara.png'>";
				print "<span>${\( defined $sanjyuujikan_seido && $sanjyuujikan_seido == 1 ? Kahifu::Infra::fuji(Kahifu::Template::dict('JIKANSEI_30'), 0) : Kahifu::Infra::fuji(Kahifu::Template::dict('JIKANSEI_24'), 0) )}</span>";
				print "<input type='submit' name='jikansei' value='${\(defined $sanjyuujikan_seido && $sanjyuujikan_seido == 1 ? 0 : 1 )}'>";
				print "</form>";
			print "</div>";
		print "</div>";
		print "<div class='kinkyou'>";
			print "<p><span>${\(Kahifu::Template::dict('KINKYOU_HEADING'))}</span>さあ、どうでしょうね。</p>";
		print "</div>";
		print "<div class='control lang_${Kahifu::Junbi::lang}'>";
			print "<form method='post'>";
			print "<input type='submit' name='paginate' value='${\(Kahifu::Template::dict('PAGINATE_1'))}'";
				print " disabled=disabled" if $paginate == 1;
			print ">";
			print "<input type='submit' name='favorite' value='${\(Kahifu::Template::dict('PAGINATE_2'))}'";
				print " disabled=disabled" if $paginate == 2;
			print ">";
			print "<input type='submit' name='music' value='${\(Kahifu::Template::dict('PAGINATE_4'))}'";
				print " disabled=disabled" if $paginate == 4;
			print ">";
			print "<input type='submit' name='rireki' value='${\(Kahifu::Template::dict('PAGINATE_3'))}'";
				print " disabled=disabled" if $paginate == 3;
			print ">";
			print "</form>";
		print "</div>";
		print "<div class='narabikae'>";
			print "<form method='post'>";
			print "<div class='hidari'>";
				print "<div class='siborikomibako lang_${Kahifu::Junbi::lang}'>";
					print "<select name='page_siborikomi_hantyuu' class='hantyuu_all'>";
					for my $i (0 .. scalar @hantyuu_type - 1) {
						print "<option class='hantyuu_$hantyuu_class[$i]' value='$hantyuu_data[$i]' ${\( sub { return 'selected=selected' if ${siborikomi_hantyuu} eq $hantyuu_data[$i] }->() )}>${\(Kahifu::Template::dict('HYOUKA_HANTYUU_' . $hantyuu_type[$i]))}</option>";
					}
					print "</select>";
					print "<select class='jyoukyou_type_1' name='page_siborikomi_jyoukyou'>";
					for my $i (0 .. scalar @jyoukyou_name - 2) {
						print "<option class='jyoukyou_type_${\($i+1)}${\( sub { return ' ' . $jyoukyou_class{$jyoukyou_name[$i]} if defined $jyoukyou_name[$i] && defined $jyoukyou_class{$jyoukyou_name[$i]} }->() )}' value='${\($i+1)}' ${\( sub { return 'selected=selected' if defined ${siborikomi_jyoukyou} && ${siborikomi_jyoukyou}==${\($i+1)} }->() )}>${\(Kahifu::Template::dict('HYOUKA_JYOUKYOU_' . ${\($i+1)}))}</option>";
					}
					print "</select>";
					print "<select name='narabi'>";
						print "<option value='1'${\( sub { return 'selected=selected' if $narabi==1 }->() )}>${\(Kahifu::Template::dict('NARABIKAE_1'))}</option>";
						print "<option value='2'${\( sub { return 'selected=selected' if $narabi==2 }->() )}>${\(Kahifu::Template::dict('NARABIKAE_2'))}</option>";
						print "<option value='3'${\( sub { return 'selected=selected' if $narabi==3 }->() )}>${\(Kahifu::Template::dict('NARABIKAE_3'))}</option>";
						print "<option value='4'${\( sub { return 'selected=selected' if $narabi==4 }->() )}>${\(Kahifu::Template::dict('NARABIKAE_4'))}</option>";
						print "<option value='5'${\( sub { return 'selected=selected' if $narabi==5 }->() )}>${\(Kahifu::Template::dict('NARABIKAE_5'))}</option>";
					print "</select>";
					print "<select name='jun'>";
						print "<option value='0'${\( sub { return 'selected=selected' if $jun==0 }->() )}>↓</option>"; #降順
						print "<option value='1'${\( sub { return 'selected=selected' if $jun==1 }->() )}>↑</option>"; #昇順				
					print "</select>";
				print "</div>";
				print "<div class='kensakubako'>";
					print "<input type='text' name='kensaku' placeholder='${\(Kahifu::Template::dict('KENSAKU_PLACEHOLDER'))}' value='${\( sub { return $kensaku if defined ${kensaku} }->() )}'>";
				print "</div>";
				if(defined param('directory') && param('directory') eq 'hantei'){
					print "<div class='yuusen'>";
						print "<input name='override' id='override0' type='radio' value='0'${\( sub { return \" checked='checked'\" if !defined $override || $override==0 }->() )}><label for='override0'>${\(Kahifu::Template::dict('SIBORIKOMI_OVERRIDE_0'))}</label>";
						print "<input name='override' id='override1' type='radio' value='1'${\( sub { return \" checked='checked'\" if defined $override && $override==1 }->() )}><label for='override1'>${\(Kahifu::Template::dict('SIBORIKOMI_OVERRIDE_1'))}</label>";
					print "</div>";
				}
			print "</div>";
			print "<div class='botanbako'>";
				print "<input type='submit' value='${\(Kahifu::Template::dict('KETTEI'))}' name='narabikae_kettei'>";
				print "<input type='submit' value='${\(Kahifu::Template::dict('KAIJYO'))}' name='kaijyo'>" if (param('kensaku'));
			print "</div>";
			print "</form>";
		print "</div>";
	print "</div>";
print "</div>";

#　初期レイアウト（頁化欄）
#　PAGINATE=1
#
if($paginate == 1){
	# 管理人　→記録ツール
	if(Kahifu::Template::tenmei()){
		print "<div data-kakejiku='tau' class='kakejiku tau'>";
			print "<span>${\(Kahifu::Template::dict('RIREKI_SINSYUKU'))}<span class='sinsyuku'>${\(Kahifu::Template::dict('SINSYUKU_PLUS'))}</span></span>";
		print "</div>";
		print "<div data-kakejiku='tau' class='form tau'>";
			print "<form method='post' action='tausyori.pl'>";
				my $soutei_rireki = $dbh->prepare("select `tautulli`.*, `sakuhin`.`midasi`, `sakuhin`.`whole`, `sakuhin`.`josuu`, `c`.`with`, `c`.`part` as `zenpart` from `tautulli` left join `sakuhin` on `sakuhin`.`id` = `tautulli`.`sid` left join (select a.* from `rireki` a left outer join `rireki` b on a.sid = b.sid and a.jiten < b.jiten where b.sid is null) c on `c`.`sid` = `tautulli`.`sid` where `status` = 0");
				$soutei_rireki->execute();
				while(my $v = $soutei_rireki->fetchrow_hashref){
					print "<div class='gyou type_$v->{stop}'>";
						print "<input type='hidden' name='id' value='$v->{id}'>";
						print "<input type='hidden' name='pid' value='$v->{pid}'>";
						print "<div class='hidari'>";
						print "<div class='sinkou'>";
							print "<input type='hidden' name='zenpart' value='${\(defined $v->{zenpart} ? $v->{zenpart} : undef)}'>";
							print "<input type='hidden' name='genpart' value='$v->{part}'>";
							print "<span><input type='text' name='part' value='${\(defined $v->{zenpart} && $v->{part} + 0 == 0 ? $v->{zenpart} : $v->{part})}' placeholder='$v->{part}'></span>";
							print "<span>${\(Kahifu::Template::dict('SLASH'))}</span>";
							print "<span><input type='text' name='whole' value='' placeholder='${\(defined $v->{whole} ? $v->{whole} : undef)}'></span>";
						print "</div>";
						print "<div class='jiten'>";
							print "<input type='hidden' name='hajimari' value='$v->{start}'>";
							print "<input type='hidden' name='jiten' value='$v->{jiten}'>";
							print "<span>${\(date_split($v->{jiten}, 7, $sanjyuujikan_seido) . '&nbsp;' . date_split($v->{jiten}, 11, $sanjyuujikan_seido) . ':' . sprintf(\"%02s\", date_split($v->{jiten}, 4, $sanjyuujikan_seido)))}</span>";
						print "</div>";
						print "<div class='midasi'>";
							print "<sup><input type='text' name='sid' value='${\(defined $v->{sid} ? $v->{sid} : undef)}'></sup><span>${\(defined $v->{midasi} ? $v->{midasi} : undef)}</span>";
						print "</div>";
						print "<div class='dainigyou'>";
							print "<div class='with'><span>with</span><input type='text' name='with' value='${\(defined $v->{with} ? $v->{with} : undef)}' placeholder='${\(defined $v->{with} ? $v->{with} : undef)}'></div>";
							print "<div class='mode'><select placeholder='${\(Kahifu::Template::dict('HEADING_JYOUKYOU'))}' name='mode'><option value='0'>${\(Kahifu::Template::dict('KOUSIN_MAKASE'))}</option><option value='1'>${\(Kahifu::Template::dict('KOUSIN_TUMU'))}</option><option value='2'>${\(Kahifu::Template::dict('KOUSIN_OTOSU'))}</option><option value='3'>${\(Kahifu::Template::dict('KOUSIN_SAI'))}</option><option value='7' disabled>${\(Kahifu::Template::dict('KOUSIN_MOTO'))}</option><option value='4'>${\(Kahifu::Template::dict('KOUSIN_TOBU'))}</option><option value='5'>${\(Kahifu::Template::dict('KOUSIN_HAPPA'))}</option></select></div>";
							print "<div class='memo'><span>memo</span><input type='text' name='memo' value='' placeholder='${\(defined $v->{memo} ? $v->{memo} : undef)}'></div>";
							print "</div>";
						print "</div>";
						print "<div class='meirei'>";
							print "<input class='musi' id='$v->{sid}_$v->{jiten}0' name='meirei_$v->{id}' type='radio' value='0' checked='checked'><label for='$v->{sid}_$v->{jiten}0'>無視</label>";
							print "<input class='kyakka'  id='$v->{sid}_$v->{jiten}1' name='meirei_$v->{id}' type='radio' value='1'><label for='$v->{sid}_$v->{jiten}1'>却下</label>";
							print "<input class='juri'  id='$v->{sid}_$v->{jiten}2' name='meirei_$v->{id}' type='radio' value='2'><label for='$v->{sid}_$v->{jiten}2'>受理</label>";
						print "</div>";
					print "</div>";
				}
				print "<div class='hazusi'><input type='submit' name='tausousin' value='${\(Kahifu::Template::dict('SOUSIN'))}'></div>";
			print "</form>";
		print "</div>";

		print "<div data-kakejiku='kiroku' class='kakejiku kiroku'>";
			print "<span>${\(Kahifu::Template::dict('KIROKU_SINSYUKU'))}<span class='sinsyuku'>${\(Kahifu::Template::dict('SINSYUKU_PLUS'))}</span></span>";
		print "</div>";
		print "<div data-kakejiku='kiroku' class='form kiroku'>";
			print "<form method='post' action='kiroku.pl'>";
			print "<div class='cream'><span class='fixed'>${\(Kahifu::Template::dict('KIROKU_TITLE'))}</span><input type='text' name='midasi' placeholder='${\(Kahifu::Template::dict('KIROKU_TITLE_PLACEHOLDER'))}'></div>";
			print "<div class='cream'><span class='fixed'>${\(Kahifu::Template::dict('KIROKU_SUBTITLE'))}</span><input type='text' name='fukumidasi' placeholder='${\(Kahifu::Template::dict('KIROKU_SUBTITLE_PLACEHOLDER'))}'></div>";
			print "<div class='sky'><span class='fixed'>${\(Kahifu::Template::dict('KIROKU_SAKKA'))}</span><input type='text' name='sakka' placeholder='${\(Kahifu::Template::dict('KIROKU_SAKKA_PLACEHOLDER'))}'></div>";
			print "<div class='mint'><span class='fixed'>${\(Kahifu::Template::dict('KIROKU_HANTYUU'))}</span><input type='text' name='hantyuu' placeholder='${\(Kahifu::Template::dict('KIROKU_HANTYUU_PLACEHOLDER'))}'></div>";
			print "<div class='strawberry colle'><span class='block'>${\(Kahifu::Template::dict('KIROKU_COLLECTION'))}</span><input type='text' name='genkan' placeholder='ge/ka'><input type='text' name='colle' placeholder='${\(Kahifu::Template::dict('KIROKU_COLLECTION_PLACEHOLDER'))}'></div>";
			print "<div class='ajisai'><span class='block'>${\(Kahifu::Template::dict('KIROKU_BIKOU'))}</span><input type='text' name='bikou' placeholder='${\(Kahifu::Template::dict('KIROKU_BIKOU_PLACEHOLDER'))}'></div>";
			print "<div class='ajisai kikan'><span class='fixed'>${\(Kahifu::Template::dict('KIROKU_COUR'))}</span><input type='text' name='kaisi' placeholder='20140806'><input type='text' name='syuuryou' placeholder='20231226'><input type='text' name='cour' placeholder='${\(Kahifu::Template::dict('KIROKU_COUR_PLACEHOLDER'))}'></div>";
			print "<div class='ajisai'><span class='fixed'>${\(Kahifu::Template::dict('KIROKU_WHOLE'))}</span><input type='text' name='whole' placeholder='${\(Kahifu::Template::dict('KIROKU_WHOLE_PLACEHOLDER'))}'></div>";
			print "<div class='meadow'><span>${\(Kahifu::Template::dict('KIROKU_JOSUU'))}</span>";
				print "<select placeholder='${\(Kahifu::Template::dict('KIROKU_JOSUU_PLACEHOLDER'))}' name='josuu'>";
				print "<option value='無'>${\(Kahifu::Template::dict('NONE'))}</option>";
				for my $j (@josuu_tati){ print "<option value='$j->[1]'>$j->[0]</option>"; }
				print "</select>&nbsp;";
			print "</div>";
			print "<div class='cream'><span class='fixed'>${\(Kahifu::Template::dict('KIROKU_MIKAKUTEI'))}</span>";
				print "<div class='radio_box'><input type='radio' id='mikakutei1' name='mikakutei' value='1'><label for='mikakutei1'>${\(Kahifu::Template::dict('KIROKU_MIKAKUTEI_OPTION_1'))}<span></span></label><input type='radio' id='mikakutei0' name='mikakutei' value='0' checked><label for='mikakutei0'>${\(Kahifu::Template::dict('KIROKU_MIKAKUTEI_OPTION_2'))}<span></span></label></div>";
			print "</div>";
			print "<div class='cream'><span class='fixed'>${\(Kahifu::Template::dict('KIROKU_KANSYOUZUMI'))}</span>";
				print "<div class='radio_box'><input type='radio' id='kansyouzumi1' name='kansyouzumi' value='1'><label for='kansyouzumi1'>${\(Kahifu::Template::dict('KIROKU_KANSYOUZUMI_OPTION_1'))}<span></span></label><input type='radio' id='kansyouzumi0' name='kansyouzumi' value='0' checked><label for='kansyouzumi0'>${\(Kahifu::Template::dict('KIROKU_KANSYOUZUMI_OPTION_2'))}<span></span></label></div>";
			print "</div>";
			print "<div class='cream'><span class='fixed'>${\(Kahifu::Template::dict('KIROKU_YOTEI'))}</span>";
				print "<div class='radio_box'><input type='radio' id='yotei0' name='yotei' value='0' checked><label for='yotei0'>${\(Kahifu::Template::dict('KIROKU_YOTEI_OPTION_1'))}<span></span></label><input type='radio' id='yotei1' name='yotei' value='1'><label for='yotei1'>${\(Kahifu::Template::dict('KIROKU_YOTEI_OPTION_2'))}<span></span></label></div>";
			print "</div>";
			print "<div class='meadow'><span class='block'>${\(Kahifu::Template::dict('KIROKU_HAJIMARI'))}</span>";
				print "<div class='time_box'>";
				print "<input type='text' name='tosi_hajimari' placeholder='${\(date_split($imagenzai, 0))}'>${\(Kahifu::Template::dict('TOSI'))}";
				print "<input type='text' name='tuki_hajimari' placeholder='${\(date_split($imagenzai, 1))}'>${\(Kahifu::Template::dict('TUKI'))}";
				print "<input type='text' name='hi_hajimari' placeholder='${\(date_split($imagenzai, 2))}'>${\(Kahifu::Template::dict('HI'))}";
				print "<input type='text' name='ji_hajimari' placeholder='${\(date_split($imagenzai, 3))}'>${\(Kahifu::Template::dict('JI'))}";
				print "<input type='text' name='fun_hajimari' placeholder='${\(sprintf(\"%02s\", date_split($imagenzai, 4)))}'>${\(Kahifu::Template::dict('FUN'))}";
				print "<input type='text' name='unix_hajimari' placeholder='${imagenzai}'>";
				print "</div>";
			print "</div>";
			print "<div class='ajisai hazusi'><input type='submit' value='${\(Kahifu::Template::dict('KIROKU_SUBMIT'))}'></div>";
			print "</form>";
		print "</div>";
	}
	my $loop_hajime = 0;
	$loop_hajime = 1 if $page != 1;
	for(my $loop = $loop_hajime; ($loop < 2 && $ninsyou) || $loop < 1; $loop++){
		print "<div class='info'>";
		print "<div class='sakuhin'>$daimei[$loop]";
		# page in here
		print "</div>";
		print "<div class='jyou'>${\(Kahifu::Template::dict('HEADING_JYOUKYOU'))}</div>";
		print "<div class='hantyuu'>${\(Kahifu::Template::dict('HEADING_HANTYUU'))}</div>";
		print "<div class='ten'>${\(Kahifu::Template::dict('HEADING_POINT'))}</div>" if $narabi == 4;
		print "<div class='date'>${\(Kahifu::Template::dict('HEADING_DATE'))}</div>" if $narabi == 5;
		print "</div>";
		#print decode_utf8(param('kensaku')) if param('kensaku');
		#$dbh->trace(2); #debug sql
		push @sitazi_bind, ($page_offset) if $loop == 1;
		my $sakuhin = $dbh->prepare($meirei[$loop]);
		$sakuhin->execute(@sitazi_bind);
		while(my $v = $sakuhin->fetchrow_hashref){
		if(((not defined $v->{kakusu}) || $v->{kakusu}!=1) || Kahifu::Template::tenmei()){
			print "<div class='koumoku type_$v->{hantyuu}${\( sub { return ' hankakusi' if defined $v->{kakusu} && $v->{kakusu}==1 }->() )}'>";
				print "<div class='sakuhinmei'>";
					print "<p class='fuku_midasi sakifuku $v->{id}'>" . midasi_tekisetuka($v->{fukumidasi}, $v->{fukubetumei}, $v->{colle}, $sitei_gengo) . "</p>" if $v->{fukumidasi} ne '' && (defined $v->{sakifuku} && $v->{sakifuku} == 1);
					print "<p id='$v->{id}' class='midasi $v->{id}' data-kansou='$v->{id}'>";
					my $tekisetu_reference = midasi_tekisetuka($v->{midasi}, $v->{betumei}, $v->{colle}, $sitei_gengo);
					print midasi_settei($tekisetu_reference, $v->{mikakutei}, $v->{current}, $kensaku);
					print "</p>";
					print "<p class='fuku_midasi $v->{id}'>" . title_settei(midasi_tekisetuka($v->{fukumidasi}, $v->{fukubetumei}, $v->{colle}, $sitei_gengo)) . "</p>" if $v->{fukumidasi} ne '' && (!defined $v->{sakifuku} || $v->{sakifuku} == 0);
					print "<span class='sakka'>" . sakka_settei(midasi_tekisetuka($v->{sakka}, $v->{sakkabetumei}, $v->{colle}, $sitei_gengo), $kensaku) . "</span>" if defined $v->{sakka};				
				print "</div>";
				print "<div class='jyou'>";
					my $jyoukyou_syori = jyoukyou_settei($v->{jyoukyou}, $v->{hajimari}, $v->{owari}, $v->{current}, $v->{eternal}, $v->{syuuryou});
					print "<div title='${\(Kahifu::Template::dict('HYOUKA_JYOU_KAISETU_' . $jyoukyou_type{$jyoukyou_syori}))}' class='jyoukyou' data-jyoutype='$v->{jyoukyou}' data-jyoukyou='$v->{id}'>";
						print "<span class='jyoukyou_type_$jyoukyou_type{$jyoukyou_syori} $jyoukyou_class{$jyoukyou_syori}'>";
						print $jyoukyou_syori;
						print "</span>";
					print "</div>";
					print "<span class='jyouhou' data-jyouhou='$v->{id}'>";
					print $v->{part};
					print defined $v->{eternal} && $v->{eternal} == 1 ? "" : "／$v->{whole}";
					print $josuu_tati_tekilang->{$v->{josuu}}{"$Kahifu::Junbi::lang"};
					print "</span>";
				print "</div>";
				print "<div class='hantyuu'>";
					print "<a href='${\(url_get_tuke(\%url_get, 'id', $v->{id}))}'>";
					print "${\(Kahifu::Template::dict('HYOUKA_HANTYUU_' . $v->{hantyuu} . (defined $v->{fukuhantyuu} && $v->{fukuhantyuu} > 0 ? '_' . $v->{fukuhantyuu} : '' ) ))}";
					print "</a>";
				print "</div>";
				print "<div class='ten'>", $v->{point}, "</div>" if $narabi == 4;
				if($narabi == 5){
					print "<div class='date'>${\( defined $v->{kaisi} && $v->{kaisi} != '' ? substr($v->{kaisi}, 0, 4) : '' )}<span class='cour_${\( defined $v->{cour} ? (substr($v->{cour}, 4, 1) eq '冬' ? '1' : (substr($v->{cour}, 4, 1) eq '春' ? '2' : (substr($v->{cour}, 4, 1) eq '夏' ? '3' : (substr($v->{cour}, 4, 1) eq '秋' ? '4' : '5')))) : '' )}'>${\( defined $v->{kaisi} && length(sprintf(\"%04d\", $v->{kaisi})) == 8 ? '<sup>' . (substr($v->{kaisi}, 4, 1) eq '0' ? substr($v->{kaisi}, 5, 1) : substr($v->{kaisi}, 4, 2)) . '</sup>&frasl;<sub>' . (substr($v->{kaisi}, 6, 1) eq '0' ? substr($v->{kaisi}, 7, 1) : substr($v->{kaisi}, 6, 2)) . '</sub>' : (defined $v->{kaisi} && length(sprintf(\"%04d\", $v->{kaisi})) == 6 ? '<sup>' . (substr($v->{kaisi}, 4, 1) eq '0' ? substr($v->{kaisi}, 5, 1) : substr($v->{kaisi}, 4, 2)) . '</sup>&frasl;<sub>x</sub>' : '') )}</span></div>";
				}
				# 更新するために Initialize "activity_kousin"
				print "<div id='ak_$v->{id}' class='activity_kousin'>";
				print "<form method='post' action='kousin.pl'>";
					print "<input type='hidden' name='reference' value='$v->{id}'>";
					print "<input type='number' size='5' placeholder='${\(Kahifu::Template::dict('KOUSIN_PART_PLACEHOLDER'))}' name='part' value='$v->{part}'>";
					print "／<input type='number' size='5' placeholder='${\(Kahifu::Template::dict('KOUSIN_WHOLE_PLACEHOLDER'))}' name='whole' value='$v->{whole}'>";
					print "<select placeholder='${\(Kahifu::Template::dict('KIROKU_JOSUU_PLACEHOLDER'))}' name='josuu'>";
					for my $j (@josuu_tati){ print "<option value='$j->[1]'>$j->[0]</option>"; }
					print "</select>&nbsp;";
					print "<select placeholder='${\(Kahifu::Template::dict('HEADING_JYOUKYOU'))}' name='mode'>";
						print "<option value='0'>${\(Kahifu::Template::dict('KOUSIN_MAKASE'))}</option>";
						print "<option value='1'>${\(Kahifu::Template::dict('KOUSIN_TUMU'))}</option>";
						print "<option value='2'>${\(Kahifu::Template::dict('KOUSIN_OTOSU'))}</option>";
						print "<option value='3'>${\(Kahifu::Template::dict('KOUSIN_SAI'))}</option>";
						print "<option value='7' disabled>${\(Kahifu::Template::dict('KOUSIN_MOTO'))}</option>";
						print "<option value='4'>${\(Kahifu::Template::dict('KOUSIN_TOBU'))}</option>";
						print "<option value='5'>${\(Kahifu::Template::dict('KOUSIN_HAPPA'))}</option>";
					print "</select>　";
					print "<input type='submit' name='kiroku' value='${\(Kahifu::Template::dict('KIROKU_SUBMIT'))}'>";
					print "<div class='text_collection'><input type='text' size='30' placeholder='${\(Kahifu::Template::dict('KOUSIN_TITLE_PLACEHOLDER'))}' name='title' value=''><span>with</span><input type='text' size='10' placeholder='' name='with' value=''></div>";
					print "<div class='hiduke_collection'>";
						print "<div class='kousin_hiduke'>";
							print "<span>${\(Kahifu::Template::dict('KOUSIN_MIKAKUTEI_1'))}</span>";
							print "<input id='jikoku_mikakutei1' type='radio' name='jikoku_mikakutei' value='1'>";
							print "<label for='jikoku_mikakutei1'><span>${\(Kahifu::Template::dict('FORM_YES'))}</span></label>";
							print "<input id='jikoku_mikakutei2' type='radio' name='jikoku_mikakutei' value='0' checked='checked'>";
							print "<label for='jikoku_mikakutei2'><span>${\(Kahifu::Template::dict('FORM_NO'))}</span></label>";
							print "<span>${\(Kahifu::Template::dict('KOUSIN_MIKAKUTEI_2'))}</span>";
							print "<br>";
							print "<input type='text' size='6' placeholder='${\(date_split($imagenzai, 0))}' name='tosi_owari'>";
							print "<input type='text' size='3' placeholder='${\(date_split($imagenzai, 1))}' name='tuki_owari'>";
							print "<input type='text' size='3' placeholder='${\(date_split($imagenzai, 2))}' name='hi_owari'>";
							print "<input type='text' size='3' placeholder='${\(date_split($imagenzai, 3))}' name='ji_owari'>";
							print "<input type='text' size='3' placeholder='${\(sprintf(\"%02s\", date_split($imagenzai, 4)))}' name='fun_owari'>";
							print "<br>";
							print "<input type='text' size='29' placeholder='$imagenzai' name='unix_owari' value=''>";
						print "</div>";
						print "<div class='hajimari_hiduke'>";
							print "<span>${\(Kahifu::Template::dict('KOUSIN_HAJIMARI'))}</span>";
							print "<br>";
							print "<input type='text' size='6' placeholder='${\(date_split($v->{hajimari}, 0))}' name='tosi_hajimari'>";
							print "<input type='text' size='3' placeholder='${\(date_split($v->{hajimari}, 1))}' name='tuki_hajimari'>";
							print "<input type='text' size='3' placeholder='${\(date_split($v->{hajimari}, 2))}' name='hi_hajimari'>";
							print "<input type='text' size='3' placeholder='${\(date_split($v->{hajimari}, 3))}' name='ji_hajimari'>";
							print "<input type='text' size='3' placeholder='${\(sprintf(\"%02s\", date_split($v->{hajimari}, 4)))}' name='fun_hajimari'>";
							print "　";
							print "<input type='text' size='3' placeholder='${\(Kahifu::Template::dict('KOUSIN_JUNNI'))}' name='junni'>";
							print "<br>";
							print "<input type='text' size='29' placeholder='$v->{hajimari}' name='unix_hajimari' value=''>";
						print "</div>";
						print "<div class='sakujyo'>";
							print "<span>${\(Kahifu::Template::dict('SAKUJYO'))}</span>";
							print "<br>";
							print "<input type='submit' name='sakujyo' value='${\(Kahifu::Template::dict('SAKUJYO'))}'>&nbsp;";
							print "<input type='submit' name='touroku_sakujyo' value='${\(Kahifu::Template::dict('TOUROKU_SAKUJYO'))}'>";
						print "</div>";
					print "</div>";
				print "</form>";
				print "</div>";
				# 履歴を初期化する Initialize "rireki"
				print "<div id='a_$v->{id}' class='activity'>";
				print "<div class='rireki_kakera'><div class='rirekinai_jyoukyou'><div class='jyoukyou'><span class='jyoukyou_type_1'>${\(Kahifu::Template::dict('HAJIMARI_JYOU'))}</span></div></div><div title='", date_split($v->{hajimari}, 8, $sanjyuujikan_seido),"' class='rirekinai_hiduke${\( sub { return ' mikakutei\'><span class=\'mikakutei_kome\'>※</span><span class=\'' if $v->{mikakutei}==1 }->() )}'>", date($v->{hajimari}, $v->{mikakutei}, $sanjyuujikan_seido),"</span></div></div>";
				my $kansyou_kaisuu = 0;
				foreach(@r){
					if ($_->[1] == $v->{id}){
						print "<div class='rireki_kakera'>";
							print "<div class='rirekinai_jyoukyou'>";
								print "<div title='${\(Kahifu::Template::dict('HYOUKA_JYOU_KAISETU_' . $jyoukyou_type{$jyoukyou_syori}))}' class='jyoukyou'>";
								my $jyoukyou_syori = jyoukyou_settei($_->[5], $_->[2], $_->[2], 609, 609, $v->{syuuryou});
								print "<span class='jyoukyou_type_$jyoukyou_type{$jyoukyou_syori} $jyoukyou_class{$jyoukyou_syori}'>";
								print $jyoukyou_syori;
								print "</div>";
								$kansyou_kaisuu++ if $_->[5] eq '終';
								print "<span class='kaisuu'>${\(Kahifu::Infra::nihon_suuji($kansyou_kaisuu))}</span>" if defined $kansyou_kaisuu && $kansyou_kaisuu > 1 && $_->[5] eq '終';
							print "</div>";
							print "<div title='", date_split($_->[2], 8, $sanjyuujikan_seido),"' class='rirekinai_hiduke'>";
							print defined $_->[7] && $_->[7]== 1 ? "<span class='mikakutei_kome'>※</span>" : "";
							print date($_->[2], $_->[7], $sanjyuujikan_seido);
							print "</div>";
							print "<div class='rirekinai_sinkou'>";
							print $_->[3];
							print defined $v->{eternal} && $v->{eternal} == 1 ? "" : "／$_->[4]";
							print $_->[6];
							print "</div>";
							print "<div class='rireki_with'>";
							my @with;
							@with = split /,/,$_->[9] if defined $_->[9];
							for my $p (0 .. scalar @with - 1){
								print "<span style='color: hsl(${\( sub { return $with_color{$with[$p]} if defined $with[$p] && defined $with_color{$with[$p]} }->() )}, 1)'>" . $with_kigou{$with[$p]} . "</span>";
							}
							print "</div>";
							print "<div class='rireki_title'>";
							print title_settei($_->[8]) if defined $_->[8];
							print "</div>";
						print "</div>";
					}
				}
				print "</div>";
				# 感想箱（kansou）を初期化
				print "<div class='kansou' data-kansou='$v->{id}'>";
					#print "<p>";
					print Kahifu::Infra::bunsyou($v->{kansou}) if defined $v->{kansou};
					print "<a class='tuduki' href='${\(url_get_tuke(\%url_get, 'id', $v->{id}))}'>${\(Kahifu::Template::dict('KANSOU_TUDUKI'))}</a>" if defined $v->{extend} && $v->{extend} == 1;
					#print "</p>";
				print "</div>";
				# 作品編集箱（kansou_kousin）を初期化
				print "<div id='kk_$v->{id}' class='kansou_kousin'>";
					if(defined $v->{yotei} && $v->{yotei} == 1){
						print "<form id='hajime_$v->{id}' method='post' action='hajime.pl'>";
							print "<input type='hidden' name='reference' value='$v->{id}'>";
							print "<input type='submit' name='sousin_hajime' value='${\(Kahifu::Template::dict('KOUMOKU_HAJIME'))}'>";
						print "</form>";
					}
					print "<form id='jisyo_$v->{id}' method='post' action='jisyokousin.pl'>";
						print "<span class='index'>$v->{id}</span>";
						print "<input type='hidden' name='reference' value='$v->{id}'>";
						print "<input type='submit' name='sousin_jisyo' value='${\(Kahifu::Template::dict('KOUMOKU_JISYO_SOUSIN'))}'>";
					print "</form>";
					print "<form id='kansou_$v->{id}' method='post' action='kansou.pl' >";
					print "<input type='hidden' name='reference' value='$v->{id}'>";
					print "<div class='midasi_kousin'>";
						print "<div><div>${\(Kahifu::Template::dict('KIROKU_TITLE'))}</div><div><input type='text' size='30' placeholder='$v->{midasi}' name='midasi' value=\"", $v->{midasi}//'',"\"></div></div>";
						print "<div><div>${\(Kahifu::Template::dict('KIROKU_HANTYUU'))}</div><div><input type='text' size='15' placeholder='$v->{hantyuu}' name='hantyuu' value='", ${\(Kahifu::Template::dict('HYOUKA_HANTYUU_' . $v->{hantyuu} . (defined $v->{fukuhantyuu} && $v->{fukuhantyuu} > 0 ? (defined Kahifu::Template::dict('HYOUKA_HANTYUU_' . $v->{hantyuu} . '_N' . $v->{fukuhantyuu} ) ? '_N' . $v->{fukuhantyuu} : '_' . $v->{fukuhantyuu} ) : '' ) ))}//'', "'></div></div>";
						print "<div><div>${\(Kahifu::Template::dict('KIROKU_SUBTITLE'))}</div><div><input type='text' size='30' placeholder='", $v->{fukumidasi}//'', "' name='fukumidasi' value='", $v->{fukumidasi}//'', "'></div></div>";
						print "<div><div>${\(Kahifu::Template::dict('KIROKU_SAKKA'))}</div><div><input type='text' size='20' placeholder='", $v->{sakka}//'', "' name='sakka' value='", $v->{sakka}//'', "'></div></div>";
						print "<div><div>${\(Kahifu::Template::dict('KIROKU_BETUMEI'))}</div><div><input type='text' size='20' name='kanri' value=''></div></div>";
					print "</div>";
					betumei_template($v->{betumei}, Kahifu::Template::dict('KIROKU_BETUMEI'));
					betumei_template($v->{fukubetumei}, Kahifu::Template::dict('KIROKU_FUKUBETUMEI'), 'fuku');
					betumei_template($v->{sakkabetumei}, Kahifu::Template::dict('KIROKU_SAKKABETUMEI'), 'sakka');
					print "<div class='extra'>";
						print "<div><div>${\(Kahifu::Template::dict('KIROKU_THEME'))}</div><div><input type='text' size='20' placeholder='", $v->{theme}//'', "' name='theme' value='", $v->{theme}//'', "'></div></div>";
						print "<div><div>${\(Kahifu::Template::dict('KIROKU_GYOUSUU'))}</div><div><input type='text' size='20' placeholder='", $v->{gyousuu}//'', "' name='gyousuu' value='${\(sub { return $v->{gyousuu} if defined $v->{gyousuu} }->())}'></div></div>";
						print "<div><div>${\(Kahifu::Template::dict('KIROKU_BG_IMG'))}</div><div><input type='text' size='40' placeholder='", $v->{bg_img}//'', "' name='bg_img' value='", $v->{bg_img}//'', "'></div></div>";
						print "<div><div>${\(Kahifu::Template::dict('KIROKU_ETERNAL'))}</div><div><input id='mugen$v->{id}1' type='radio' name='eternal' value='1'${\( sub { return 'checked=checked' if defined $v->{eternal} && $v->{eternal}==1 }->() )}><label for='mugen$v->{id}1'>${\(Kahifu::Template::dict('IRI'))}</label><input id='mugen$v->{id}2' type='radio' name='eternal' value='0'${\( sub { return 'checked=checked' if defined $v->{eternal} && $v->{eternal}==0 || not defined $v->{eternal} }->() )}><label for='mugen$v->{id}2'>${\(Kahifu::Template::dict('KIRI'))}</label></div></div>";
						print "<div><div>${\(Kahifu::Template::dict('KIROKU_CURRENT'))}</div><div><input id='current$v->{id}1' type='radio' name='current' value='1'${\( sub { return 'checked=checked' if defined $v->{current} && $v->{current}==1 }->() )}><label for='current$v->{id}1'>${\(Kahifu::Template::dict('AGE'))}</label><input id='current$v->{id}2' type='radio' name='current' value='0'${\( sub { return 'checked=checked' if defined $v->{current} && $v->{current}==0 || not defined $v->{current} }->() )}><label for='current$v->{id}2'>${\(Kahifu::Template::dict('KIRI'))}</label><input id='current$v->{id}3' type='radio' name='current' value='2'${\( sub { return 'checked=checked' if defined $v->{current} && $v->{current}==2 }->() )}><label for='current$v->{id}3'>${\(Kahifu::Template::dict('SAGE'))}</label><input id='current$v->{id}4' type='radio' name='current' value='3'${\( sub { return 'checked=checked' if defined $v->{current} && $v->{current}==3 }->() )}><label for='current$v->{id}4'>${\(Kahifu::Template::dict('DARAKU'))}</label></div></div>";
					print "</div>";
					print "<div class='super_extra'>";
						print "<div><div>${\(Kahifu::Template::dict('KIROKU_MIKAKUTEI_ALT'))}</div><div><input id='mikakutei$v->{id}1' type='radio' name='mikakutei' value='1'${\( sub { return 'checked=checked' if defined $v->{mikakutei} && $v->{mikakutei}==1 }->() )}><label for='mikakutei$v->{id}1'>${\(Kahifu::Template::dict('IRI'))}</label><input id='mikakutei$v->{id}0' type='radio' name='mikakutei' value='0'${\( sub { return 'checked=checked' if defined $v->{mikakutei} && $v->{mikakutei}==0 || not defined $v->{mikakutei} }->() )}><label for='mikakutei$v->{id}0'>${\(Kahifu::Template::dict('KIRI'))}</label></div></div>";
						print "<div><div>${\(Kahifu::Template::dict('KIROKU_OFFSET'))}</div><input type='number' min='0' size='4' placeholder='", $v->{offset}//'', "' name='offset' value='", $v->{offset}//'', "'></div>";
						print "<div class='yotei'><div>${\(Kahifu::Template::dict('KIROKU_YOTEI_ALT'))}</div><div><input id='yotei$v->{id}1' type='radio' name='yotei' value='1'${\( sub { return 'checked=checked' if defined $v->{yotei} && $v->{yotei}==1 }->() )}><label for='yotei$v->{id}1'>${\(Kahifu::Template::dict('IRI'))}</label><input id='yotei$v->{id}0' type='radio' name='yotei' value='0'${\( sub { return 'checked=checked' if defined $v->{yotei} && $v->{yotei}==0 || not defined $v->{yotei} }->() )}><label for='yotei$v->{id}0'>${\(Kahifu::Template::dict('KIRI'))}</label></div></div>" if $v->{part} == 0;
						print "<div><div>${\(Kahifu::Template::dict('KIROKU_FUKUSAKINI'))}</div><div><input id='sakifuku$v->{id}1' type='radio' name='sakifuku' value='1'${\( sub { return 'checked=checked' if defined $v->{sakifuku} && $v->{sakifuku}==1 }->() )}><label for='sakifuku$v->{id}1'>${\(Kahifu::Template::dict('IRI'))}</label><input id='sakifuku$v->{id}0' type='radio' name='sakifuku' value='0'${\( sub { return 'checked=checked' if defined $v->{sakifuku} && $v->{sakifuku}==0 || not defined $v->{sakifuku} }->() )}><label for='sakifuku$v->{id}0'>${\(Kahifu::Template::dict('KIRI'))}</label></div></div>";
					print "</div>";
					print "<div class='ext'><div><div><a target='_blank' href='https://myanimelist.net/${\( sub { return $v->{hantyuu} == 13 ? 'manga' : 'anime' }->() )}/${\( sub { return $v->{mal_id} if defined $v->{mal_id}}->() ) }'>MALID</a></div><div><input name='mal_id' value='${\( sub { return $v->{mal_id} if defined $v->{mal_id}}->() ) }' type='number' placeholder='${\( sub { return $v->{mal_id} if defined $v->{mal_id}}->() ) }'></div></div><div><div><a target='_blank' href='https://anilist.co/${\( sub { return $v->{hantyuu} == 13 ? 'manga' : 'anime' }->() )}/${\( sub { return $v->{al_id} if defined $v->{al_id}}->() ) }'>ALID</a></div><div><input name='al_id' value='${\( sub { return $v->{al_id} if defined $v->{al_id}}->() ) }' type='number' placeholder='${\( sub { return $v->{al_id} if defined $v->{al_id}}->() ) }'></div></div></div>" if grep{$_ eq $v->{hantyuu}} 13, 14, 17;
					print "<div class='ext isbn'><div><div><a target='_blank' href='https://isbnsearch.org/isbn/${\( sub { return defined $v->{isbn} && $v->{isbn} ne '' ? $v->{isbn} : (defined $v->{isbn13} && $v->{isbn13} ne '' ? $v->{isbn13} : '' ) }->() )}/'>ISBN</a></div><div><input name='isbn' value='${\( sub { return $v->{isbn} if defined $v->{isbn}}->() ) }' type='text' placeholder='${\( sub { return $v->{isbn} if defined $v->{isbn}}->() ) }'></div></div><div><div><a target='_blank' href='https://isbnsearch.org/isbn/${\( sub { return defined $v->{isbn} && $v->{isbn} ne '' ? $v->{isbn} : (defined $v->{isbn13} && $v->{isbn13} ne '' ? $v->{isbn13} : '' ) }->() )}/'>ISBN-13</a></div><div><input name='isbn13' value='${\( sub { return $v->{isbn13} if defined $v->{isbn13}}->() ) }' type='text' placeholder='${\( sub { return $v->{isbn13} if defined $v->{isbn13}}->() ) }'></div></div></div>" if grep{$_ eq $v->{hantyuu}} 6,7,16,24,68,67,103,11,25,26,18,13; #bungakukei
					print "<div class='ext isbn'><div><div><a target='_blank' href='https://www.librarything.com/mds/${\( sub { return defined $v->{ddc} && $v->{ddc} ne '' ? $v->{ddc} : '' }->() )}'>DDC</a></div><div><input name='ddc' value='${\( sub { return $v->{ddc} if defined $v->{ddc}}->() ) }' type='text' placeholder='${\( sub { return $v->{ddc} if defined $v->{ddc}}->() ) }'></div></div><div><div><a target='_blank' href='https://ci.nii.ac.jp/books/search${\( sub { return defined $v->{ndc} && $v->{ndc} ne '' ? '?clas=' . $v->{ndc} : '' }->() )}/'>NDC</a></div><div><input name='ndc' value='${\( sub { return $v->{ndc} if defined $v->{ndc}}->() ) }' type='text' placeholder='${\( sub { return $v->{ndc} if defined $v->{ndc}}->() ) }'></div></div></div>" if grep{$_ eq $v->{hantyuu}} 6,7,16,24,68,67,103,11,25,26,18,13; #bungakukei
					print "<div class='cour'><div><div>${\(Kahifu::Template::dict('KIROKU_KIKAN'))}</div><div><input type='text' size='10' name='kaisi' placeholder='${\( sub { return $v->{kaisi} if defined $v->{kaisi}}->() ) }' value='${\( sub { return $v->{kaisi} if defined $v->{kaisi}}->() ) }'><input type='text' size='10' name='syuuryou' placeholder='${\( sub { return $v->{syuuryou} if defined $v->{syuuryou}}->() ) }' value='${\( sub { return $v->{syuuryou} if defined $v->{syuuryou}}->() ) }'></div><div><input type='text' size='6' name='cour' placeholder='${\( sub { return $v->{cour} if defined $v->{cour}}->() ) }' value='${\( sub { return $v->{cour} if defined $v->{cour}}->() ) }'></div></div></div>";
					print "<div class='colle'><div><div>${\(Kahifu::Template::dict('KIROKU_COLLECTION_ALT'))}</div><div><input type='text' size='30' name='collection' placeholder='' value='", $v->{colle}//'', "'></div></div></div>";
					print "<div class='colle'><div><div>${\(Kahifu::Template::dict('KIROKU_HONDANA'))}</div><div><input type='text' size='30' name='hondana' placeholder='' value='", $v->{lib}//'', "'></div></div></div>";
					print "<div class='bunsyou'><textarea name='kansou' form='kansou_$v->{id}'>", $v->{kansou}//'', "</textarea></div>";
					print "<div class='meirei'><input type='submit' name='kousin' value='${\(Kahifu::Template::dict('KIROKU_KOUSIN'))}'></div>";
					print "</form>";
				print "</div>";
			print "</div>";
		} # if kakusu etc.
		}	# while sakuhin…
	}
	print "<script>
	\$(function()
			{
			\$('div.navi > span').click(function()
			  {
				var span = \$(this);
				var text = ${page};
				var new_text = prompt(\"${\(Kahifu::Template::dict('PAGE_NUMBER'))}\", text);
				const params = new URLSearchParams(window.location.search);
				if (new_text != null && Number.isInteger(parseInt(text)) && new_text != text){
					params.set('page', new_text);
					window.location.search = params;
				}
			  });
			});	
		</script>";
} elsif($paginate == 2){
	#　コレクション（蒐集・殿堂欄）
	#　PAGINATE=2
	#
	my ($midasi_recall, $meisyou_recall, $hyouji_ja, $hyouji_en, $turu_recall, $tag_recall, $sort1_recall, $sort2_recall, $gaiyouran_recall, $bikou_recall, $hide_recall, $bikouiti_recall, $kansou_hyouji_recall);
	if(Kahifu::Template::tenmei()){
		if(defined param('collection')){
			my $meirei = ("select * from collection where `id` = ?");
			my $collection_sitami = $dbh->prepare($meirei);
			my $collection_id = (defined param('collection')) ? param('collection') : '1';
			$collection_sitami->execute($collection_id);
			my $v = $collection_sitami->fetchrow_hashref;
			$midasi_recall = $v->{midasi};
			$meisyou_recall = $v->{midasi_seisiki};
			my $hyouji_recall = $v->{hyouji};
			my $unserialize_hyouji = from_json($hyouji_recall);
			$hyouji_ja = $unserialize_hyouji->{ja};
			$hyouji_en = $unserialize_hyouji->{en};
			$turu_recall = $v->{turu};
			$tag_recall = $v->{tag};
			$gaiyouran_recall = $v->{gaiyouran};
			if(!($v->{tag} eq 'period' && $v->{sort1} ne 'COMIC')){
				my $bikou_get = $v->{bikou};
				my $bikou_unserialized = from_json($bikou_get);
				if(ref($bikou_unserialized) ne "ARRAY"){
					foreach my $key ( keys %$bikou_unserialized ) { 
					$bikou_recall .= $key . "::" . $bikou_unserialized->{$key} . "++\n";
					}
				} else { $bikou_recall = ""; }
			}
			$bikouiti_recall = $v->{bikouiti};
			$hide_recall = $v->{hide};
			$kansou_hyouji_recall = $v->{kansou_hyouji};
			$sort1_recall = $v->{sort1};
			$sort2_recall = $v->{sort2};
		}
		print "<div data-kakejiku='colle_info' class='kakejiku colle_info'>";
			print "<span>${\(Kahifu::Template::dict('COLLE_SINSYUKU'))}<span class='sinsyuku'>${\(Kahifu::Template::dict('SINSYUKU_PLUS'))}</span></span>";
		print "</div>";
		print "<div data-kakejiku='colle_info' class='form colle_info'>";
			print "<form id='collection_form' method='post' action='collection.pl'>";
			print "<div class='cream'><span class='block'>${\(Kahifu::Template::dict('COLLE_MIDASI'))}</span><input type='text' name='midasi' placeholder='見出し' value='${\(sub { return $midasi_recall if defined $midasi_recall }->())}'></div>";
			print "<div class='cream'><span class='block'>${\(Kahifu::Template::dict('COLLE_MIDASI_SEISIKI'))}</span><input type='text' name='midasi_seisiki' placeholder='正式名称' value='${\(sub { return $meisyou_recall if defined $midasi_recall }->())}'></div>";
			print "<div class='ajisai'><span class='block'>${\(Kahifu::Template::dict('COLLE_HYOUJI_JA'))}</span><input type='text' name='hyouji/ja' placeholder='日本語の何か' value='${\(sub { return $hyouji_ja if defined $hyouji_ja }->())}'></div>";
			print "<div class='ajisai'><span class='block'>${\(Kahifu::Template::dict('COLLE_HYOUJI_EN'))}</span><input type='text' name='hyouji/en' placeholder='英語の何か' value='${\(sub { return $hyouji_en if defined $hyouji_en }->())}'></div>";
			print "<div class='strawberry'><span class='block'>${\(Kahifu::Template::dict('COLLE_TURU'))}</span><input type='text' name='turu' placeholder='1,2,4,7' value='${\(sub { return $turu_recall if defined $turu_recall }->())}'></div>";
			print "<div class='mint'><span class='block'>${\(Kahifu::Template::dict('COLLE_TAG'))}</span><input type='text' name='tag' placeholder='award' value='${\(sub { return $tag_recall if defined $tag_recall }->())}'></div>";
			print "<div class='mint'><span class='block'>${\(Kahifu::Template::dict('COLLE_SORT'))}</span><input type='text' name='sort_iti' placeholder='${\(sub { return $sort1_recall if defined $sort1_recall }->())}' value='${\(sub { return $sort1_recall if defined $sort1_recall }->())}'><input type='text' name='sort_ni' placeholder='${\(sub { return $sort2_recall if defined $sort2_recall }->())}' value='${\(sub { return $sort2_recall if defined $sort2_recall }->())}'></div>";
			print "<div class='ajisai'><span class='fixed'>${\(Kahifu::Template::dict('COLLE_DESCRIPTION'))}</span><textarea form='collection_form' name='gaiyouran'>${\(sub { return $gaiyouran_recall if defined $gaiyouran_recall }->())}</textarea></div>";
			print "<div class='mint'><span class='block'>${\(Kahifu::Template::dict('COLLE_BIKOU'))}</span><textarea form='collection_form' name='bikou'>${\(sub { return $bikou_recall if defined $bikou_recall }->())}</textarea></div>";
			print "<div class='cream'><span>${\(Kahifu::Template::dict('COLLE_KAKUSU'))}</span>";
				print "<div class='radio_box'><input type='radio' id='collekakusu0' name='hide' value='0'${\( sub { return ' checked=checked' if defined $hide_recall && $hide_recall == 0 || not defined $hide_recall }->() )}><label for='collekakusu0'>${\(Kahifu::Template::dict('COLLE_KAKUSU_OPTION_1'))}<span></span></label><input type='radio' id='collekakusu1' name='hide' value='1' ${\( sub { return ' checked=checked' if defined $hide_recall && $hide_recall == 1 }->() )}><label for='collekakusu1'>${\(Kahifu::Template::dict('COLLE_KAKUSU_OPTION_2'))}<span></span></label></div>";
			print "</div>";
			print "<div class='cream'><span>${\(Kahifu::Template::dict('COLLE_BIKOUITI'))}</span>";
				print "<div class='radio_box'><input type='radio' id='bikoustyle1' name='bikouiti' value='1'${\( sub { return ' checked=checked' if defined $bikouiti_recall && $bikouiti_recall==1 }->() )}><label for='bikoustyle1'><span>${\(Kahifu::Template::dict('HIDARI'))}</span></label><input type='radio' id='bikoustyle0' name='bikouiti' value='0'${\( sub { return ' checked=checked' if defined $bikouiti_recall && $bikouiti_recall==0 || not defined $bikouiti_recall }->() )}><label for='bikoustyle0'>${\(Kahifu::Template::dict('MIGI'))}<span></span></label><input type='radio' id='bikoustyle2' name='bikouiti' value='2'${\( sub { return ' checked=checked' if defined $bikouiti_recall && $bikouiti_recall==2 }->() )}><label for='bikoustyle2'><span>${\(Kahifu::Template::dict('UE'))}</span></label><input type='radio' id='bikoustyle3' name='bikouiti' value='3'${\( sub { return ' checked=checked' if defined $bikouiti_recall && $bikouiti_recall==3 }->() )}><label for='bikoustyle3'>${\(Kahifu::Template::dict('SITA'))}<span></span></label><input type='radio' id='bikoustyle4' name='bikouiti' value='4'${\( sub { return ' checked=checked' if defined $bikouiti_recall && $bikouiti_recall==4 }->() )}><label for='bikoustyle4'>${\(Kahifu::Template::dict('SITA'))}${\(Kahifu::Template::dict('SLASH'))}${\(Kahifu::Template::dict('MIGI'))}<span></span></label></div>";
			print "</div>";
			print "<div class='cream'><span>${\(Kahifu::Template::dict('COLLE_KANSOU_HYOUJI'))}</span>";
				print "<div class='radio_box'><input type='radio' id='kansouhyouji0' name='kansou_hyouji' value='0'${\( sub { return ' checked=checked' if defined $kansou_hyouji_recall && $kansou_hyouji_recall==0 || not defined $kansou_hyouji_recall }->() )}><label for='kansouhyouji0'><span>${\(Kahifu::Template::dict('HIHYOUJI'))}</span></label><input type='radio' id='kansouhyouji1' name='kansou_hyouji' value='1'${\( sub { return ' checked=checked' if defined $kansou_hyouji_recall && $kansou_hyouji_recall==1 }->() )}><label for='kansouhyouji1'>${\(Kahifu::Template::dict('HYOUJI'))}<span></span></label></div>";
			print "</div>";
			print "<div class='ajisai hazusi'><input type='submit' name='${\( sub { return defined param('collection') ? 'colle_hensyuu' : 'colle_sinkiroku' }->() )}' value='${\(Kahifu::Template::dict('COLLE_SUBMIT'))}'></div>";
			print "</form>";
		print "</div>";
	}
	if(defined param('collection')){
		#　コレクション内 （Inside the collection）
		my $meirei = ("select * from collection where `id` = ?");
		my $collection = $dbh->prepare($meirei);
		my $collection_id = (defined param('collection')) ? param('collection') : '1';
		$collection->execute($collection_id);
		my $v = $collection->fetchrow_hashref;
		# 蔓の内容を決まる、特にspecial scenario colle=1
		my (@turu, $turu_sitazi);
		my %jyoukyou_colle;
		if($v->{id} == 1){
			# 予定欄の蔓を設定
			my $turu_meirei = "select saku.`id` from sakuhin saku left join rireki reki on reki.sid = saku.id where reki.sid is null order by saku.`time` desc";
			@turu = $dbh->selectall_array($turu_meirei);
			for(my $i=0; $i<scalar(@turu); $i++){$turu[$i] = $turu[$i][0]}
		} elsif($v->{midasi_seisiki} eq 'watchlist') {
			my $turu_meirei = "select saku.`id` from sakuhin saku left join rireki reki on reki.sid = saku.id where reki.sid is null and saku.`yotei` = 1 order by saku.`time` desc";
			@turu = $dbh->selectall_array($turu_meirei);
			for(my $i=0; $i<scalar(@turu); $i++){$turu[$i] = $turu[$i][0]}
		} else {
			@turu = split /,/,$v->{turu};
		}
		for(my $i=0; $i<scalar(@turu); $i++){$turu_sitazi .= '?,'}
		$turu_sitazi =~ s/,\s*$//; #　後端のコンマを削除す
		$turu_sitazi = '0' if not defined $turu_sitazi;
		#　備考を決まる
		my $bikou = from_json($v->{bikou});
		#　第二次命令　→作品欄から抽出す
		my $dainiji_sitazi = defined $v->{bikou} ? "field (id, ${turu_sitazi})" : "kaisi asc";
		my $dainiji_meirei = ("select * from sakuhin where `id` in (${turu_sitazi}) ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi} order by ${dainiji_sitazi}");
		my $sakuhinran = $dbh->prepare($dainiji_meirei);
		defined $v->{bikou} ? $sakuhinran->execute(@turu, @sitazi_bind, @turu) : $sakuhinran->execute(@turu, @sitazi_bind);
		print "<div class='colle heading'>";
			print "<span>";
			print midasi_settei($v->{midasi});
			print defined $v->{hyouji} && $v->{hyouji} && (defined from_json($v->{hyouji})->{$Kahifu::Junbi::lang}) && (from_json($v->{hyouji})->{$Kahifu::Junbi::lang}) && (from_json($v->{hyouji})->{$Kahifu::Junbi::lang} ne $v->{midasi}) ? "<span class='honnyaku'>${\(from_json($v->{hyouji})->{$Kahifu::Junbi::lang})}</span>" : "";
			print "</span>";
		print "</div>";
		print "<div class='colle gaiyouran'>";
			print Kahifu::Infra::bunsyou($v->{gaiyouran}) if defined $v->{gaiyouran};
		print "</div>";
		print "<div class='control'><input form='colle_box' type='submit' name='saisettei' value='${\(Kahifu::Template::dict('COLLE_SAISETTEI'))}'><input form='colle_box' type='submit' name='jidou_hiduke_sort' style='float: right' value='${\(Kahifu::Template::dict('COLLE_JIDOU_HIDUKE_SORT'))}'></div>" if defined param('hensyuu');
		print "<form id='colle_box' method='post' action='narabikae.pl'>" if defined param('hensyuu');
		print "<input type='hidden' name='collection' value='$v->{id}'>";
		while(my $w = $sakuhinran->fetchrow_hashref){
			print "<div class='colle koumoku bikou_$v->{bikouiti} type_$w->{hantyuu}'>";
				print "<input type='hidden' name='junban' value='$w->{id}'>";
				print "<div class='sakuhinmei bikou_$v->{bikouiti}'>";
					print "<div class='omake id'><span>$w->{id}</span></div>" if defined param('hensyuu');
					print "<div class='bikou ue${\(defined $v->{bikou} ? ' extra_' . bikou_syori($bikou->{$w->{id}}, 1) : '')}'><span>${\(defined $v->{bikou} ? bikou_syori($bikou->{$w->{id}}) : date($w->{kaisi}, 7, $sanjyuujikan_seido, 0) )}</span></div>" if $v->{bikouiti} == 2;
					print "<div class='bikou hidari${\(defined $v->{bikou} ? ' extra_' . bikou_syori($bikou->{$w->{id}}, 1) : '')}'><span>${\(defined $bikou ? bikou_syori($bikou->{$w->{id}}, 0) : date($w->{kaisi}, 7, $sanjyuujikan_seido, 0) )}</span></div>" if $v->{bikouiti} == 1;
					print "<div>";
						print "<p class='fuku_midasi $w->{id}'>" . midasi_tekisetuka($w->{fukumidasi}, $w->{fukubetumei}, $w->{colle}) . "</p>" if $w->{fukumidasi} ne '' && (defined $w->{sakifuku} && $w->{sakifuku} == 1);
						print "<p id='$w->{id}' class='midasi $w->{id}' data-kansou='$w->{id}'>";
						print "<a href='${\(url_get_tuke(\%url_get, 'id', $w->{id}))}'>";
						my $tekisetu_reference = midasi_tekisetuka($w->{midasi}, $w->{betumei}, $w->{colle}, $sitei_gengo);
						print midasi_settei($tekisetu_reference, $w->{mikakutei}, $w->{current}, $kensaku);
						print "</a>";
						print "</p>";
						print "<p class='fuku_midasi $w->{id}'>" . midasi_tekisetuka($w->{fukumidasi}, $w->{fukubetumei}, $w->{colle}) . "</p>" if $w->{fukumidasi} ne '' && (!defined $w->{sakifuku} || $w->{sakifuku} == 0);
						my $sakka_hyouji = Kahifu::Infra::mobile() ? 0 : 1;
						print "<p class='sakka'>" . sakka_settei(midasi_tekisetuka($w->{sakka}, $w->{sakkabetumei}, $w->{colle}, $sitei_gengo), $kensaku, $sakka_hyouji) . "</p>" if defined $w->{sakka};	
					print "</div>";			
				print "</div>";
				print "<div class='jyou'>";
					print "<div class='jyoukyou' data-jyoutype='$w->{jyoukyou}' data-jyoukyou='$w->{id}'>";
						my $jyoukyou_syori = jyoukyou_settei($w->{jyoukyou}, $w->{hajimari}, $w->{owari}, 90, $w->{eternal}, $w->{syuuryou});
						print "<span title='${\(Kahifu::Template::dict('HYOUKA_JYOU_KAISETU_' . $jyoukyou_type{$jyoukyou_syori}))}' class='jyoukyou_type_$jyoukyou_type{$jyoukyou_syori} $jyoukyou_class{$jyoukyou_syori}'>";
						print $jyoukyou_syori;
						$jyoukyou_colle{$jyoukyou_syori}++;
						print "</span>";
					print "</div>";
					print "<span class='jyouhou' data-jyouhou='$w->{id}'>";
					print $w->{part};
					print defined $w->{eternal} && $w->{eternal} == 1 ? "" : "／$w->{whole}";
					print $josuu_tati_tekilang->{$w->{josuu}}{"$Kahifu::Junbi::lang"};
					print "</span>";
				print "</div>";
				print "<div class='hantyuu'>";
					print "${\(Kahifu::Template::dict('HYOUKA_HANTYUU_' . $w->{hantyuu} . (defined $w->{fukuhantyuu} && $w->{fukuhantyuu} > 0 ? '_' . $w->{fukuhantyuu} : '' ) ))}";
				print "</div>";
				print "<div class='bikou migi'><span>${\( sub { return $bikou->{$w->{id}} if ref($bikou) ne 'ARRAY' && defined $v->{bikou}; return date($w->{kaisi}, 7, $sanjyuujikan_seido, 0) if !defined $v->{bikou}; }->() )}</span></div>" if !defined param('hensyuu') && (! defined $v->{bikouiti} || defined $v->{bikouiti} && $v->{bikouiti} eq 0) && ref($bikou) ne 'ARRAY' && defined $bikou->{$w->{id}} && $bikou->{$w->{id}} ne '';
				print "<div class='bikou migi'><textarea rows=1 id='colle_box' name='test'>", ${\( sub { return $bikou->{$w->{id}} if ref($bikou) ne 'ARRAY' }->() )},"</textarea></div>" if defined param('hensyuu');
				print "<div class='bikou sita'>${\(defined $v->{bikou} ? $bikou->{$w->{id}} : date($w->{kaisi}, 7, $sanjyuujikan_seido, 0) )}</div>" if $v->{bikouiti} == 3 || $v->{bikouiti} == 4;
				print "<div class='kansou' data-kansou='$v->{id}'>";
					print Kahifu::Infra::bunsyou($w->{kansou}) if defined $v->{kansou_hyouji} && $v->{kansou_hyouji} == 1;
				print "</div>";
			print "</div>";
		}
		print "</form>" if defined param('hensyuu'); #form id=colle_box
		print "<div class='colle youyaku'>";
			while(my($k, $v) = each %jyoukyou_colle) {
				print "<div class='jyoukyou'><span class='jyoukyou_type_$jyoukyou_type{$k} $jyoukyou_class{$k}'>${k}&nbsp;${v}</span></div>";
			}
		print "</div>";
		print "<script>
			var box = document.getElementById('colle_box');
			Sortable.create(box, {
				filter: '.control',
				animation: 100,
				delay: 250,
				delayOnTouchOnly: true
			});
		</script>" if Kahifu::Template::tenmei();
	} elsif(defined param('directory') && param('directory') eq 'isbn'){

	} elsif(defined param('directory') && param('directory') eq 'dendou'){
		my $cour_junban = ['冬', '春', '夏', '秋', ''];
		my $cour_date = ['.12.21', '.3.20', '.6.21', '.9.22', ''];
		my $cour_iro = [[175, 60, 35], [75, 70, 35], [40, 22, 40], [15, 25, 33], [310, 0, 35]];
		my $dendou_query = "select * from dendou";
		my $dendou_syutoku = $dbh->prepare($dendou_query);
		$dendou_syutoku->execute();
		my $dendou_bumon;
		my $dendou_bumon_atukai;
		while(my $d = $dendou_syutoku->fetchrow_hashref){
			push @$dendou_bumon, $d->{midasi_seisiki};
			$dendou_bumon_atukai->{$d->{midasi_seisiki}} = $d->{extra};
		}
		my $waku_query = "select midasi_seisiki, sort1 from collection where tag in ('waku', 'wakeame', 'kyoku')";
		my $waku_syutoku = $dbh->prepare($waku_query);
		$waku_syutoku->execute();
		my $waku;
		while(my $d = $waku_syutoku->fetchrow_hashref){
			if($d->{sort1} eq 'FUJI' || $d->{sort1} eq 'KTV'){
				$waku->{$d->{midasi_seisiki}} = 'CX';
			} elsif ($d->{sort1} eq 'ASAHI'){
				$waku->{$d->{midasi_seisiki}} = 'EX';
			} else {
				$waku->{$d->{midasi_seisiki}} = $d->{sort1};
			}
		}
		my @keys_waku = keys %$waku;

		print "<div data-kakejiku='dendou' class='kakejiku dendou'>";
			print "<span>${\(Kahifu::Template::dict('DENDOU_SINSYUKU'))}<span class='sinsyuku'>${\(Kahifu::Template::dict('SINSYUKU_PLUS'))}</span></span>";
		print "</div>";
		print "<div data-kakejiku='dendou' class='form dendou'>";
			print "<form method='post' id='dendou_form' action='dendou.pl'>";
			print "<div class='cream'><span class='fixed'>${\(Kahifu::Template::dict('DENDOU_KIROKU_SAKUHIN'))}</span><input type='text' name='bangou' placeholder='${\(Kahifu::Template::dict('DENDOU_KIROKU_SAKUHIN_PL'))}'></div>";
			print "<div class='pumpkin'><span class='fixed'>${\(Kahifu::Template::dict('DENDOU_KIROKU_POINT'))}</span><input type='text' name='pt' placeholder=''></div>";
			print "<div class='sea'><span class='fixed'>${\(Kahifu::Template::dict('DENDOU_KIROKU_EXTRA'))}</span><input type='text' name='extra' placeholder='${\(Kahifu::Template::dict('DENDOU_KIROKU_EXTRA_PL'))}'></div>";
			print "<div class='fuji'><span class='fixed'>${\(Kahifu::Template::dict('DENDOU_KIROKU_BUMON'))}</span>";
				print "<select name='midasi_seisiki'>";
				for my $j (0 .. scalar @$dendou_bumon - 1){ print "<option value='$dendou_bumon->[$j]'>${\(Kahifu::Template::dict('DENDOU_'.uc($dendou_bumon->[$j])))}</option>"; }
				print "</select>&nbsp;";
			print "</div>";
			print "<div class='meadow'>";
				print "<div class='time_box'>";
				print "<input type='text' name='tosi_hajimari' placeholder='${\(date_split($imagenzai, 0))}'>${\(Kahifu::Template::dict('TOSI'))}";
				print "<input type='text' name='tuki_hajimari' placeholder='${\(date_split($imagenzai, 1))}'>${\(Kahifu::Template::dict('TUKI'))}";
				print "<input type='text' name='hi_hajimari' placeholder='${\(date_split($imagenzai, 2))}'>${\(Kahifu::Template::dict('HI'))}";
				print "<input type='text' name='ji_hajimari' placeholder='${\(date_split($imagenzai, 3))}'>${\(Kahifu::Template::dict('JI'))}";
				print "<input type='text' name='fun_hajimari' placeholder='${\(sprintf(\"%02s\", date_split($imagenzai, 4)))}'>${\(Kahifu::Template::dict('FUN'))}";
				print "<input type='text' name='unix_hajimari' placeholder='${imagenzai}'>";
				print "</div>";
			print "</div>";
			print "<div class='strawberry'><span class='fixed'>${\(Kahifu::Template::dict('COLLE_DESCRIPTION'))}</span><textarea form='dendou_form' name='gaiyouran'></textarea></div>";
			print "<div class='ajisai hazusi'><input type='submit' name='tuika' value='${\(Kahifu::Template::dict('KIROKU_SUBMIT'))}'></div>";
			print "</form>";
		print "</div>";
		if(defined param('courset') && Kahifu::Template::tenmei()){
			my $sakuhin_query = "select id, syuuryou, hantyuu from sakuhin where hantyuu <> 13";
			my $sakuhin_syutoku = $dbh->prepare($sakuhin_query);
			$sakuhin_syutoku->execute();			
			while(my $v = $sakuhin_syutoku->fetchrow_hashref){
				my $syuuryou = $v->{syuuryou};
				my $syoriyou_hantyuu = $v->{hantyuu};
				my $cour = cour($syuuryou, $syoriyou_hantyuu);
				my $cour_kousin_query = "update sakuhin set cour = ? where id = ? and syuuryou is not null and cour is null";
				my $cour_kousin = $dbh->prepare($cour_kousin_query);
				$cour_kousin->execute($cour, $v->{id});
			}
		}

		my ($hajimari_recall, $hantyuu_recall, @hantyuu_list, $dendou_hantyuu_sitazi);
		print "<form method='post'>";
		print "<div class='dendou_siborikomi lang_${Kahifu::Junbi::lang}'>";
			print "<input type='hidden' name='siborikomu_form' value='1'>";
			print "<div class='hajimari'>";
				print "<span class='midasi'>${\(Kahifu::Template::dict('TAISYOUJIKANTAI'))}</span>";
				print "<span class='jikan'><input name='yuukoukikan' placeholder='${\(defined param('kikan') ? param('kikan') : 1980 )}' value='${\(defined param('kikan') ? param('kikan') : '' )}'><span>" . Kahifu::Template::dict('TOSI')."</span></span>";
			print "</div>";
			print "<div class='hantyuu'>";
				print "<span class='midasi'>${\(Kahifu::Template::dict('TAISYOUHANTYUUMEI'))}</span>";
				print "<input name='hantyuu_form' placeholder='";
					my $hantyuu_hyouji;
					if(!defined param('hantyuu') || (defined param('hantyuu') && param('hantyuu') eq '')){
						$dendou_hantyuu_sitazi .= '?';
						push @hantyuu_list, 10;
						$hantyuu_hyouji = Kahifu::Template::dict('HYOUKA_HANTYUU_' . 10);
					} else {
						@hantyuu_list = split ',', param('hantyuu');
						for(my $i=0; $i<scalar(@hantyuu_list); $i++){$dendou_hantyuu_sitazi .= '?,'}
						$dendou_hantyuu_sitazi =~ s/,\s*$//; #　後端のコンマを削除す
						for my $i (0 .. scalar @hantyuu_list - 1){
							$hantyuu_hyouji .= Kahifu::Template::dict('DOKUTEN_COMMA') if $i > 0;
							$hantyuu_hyouji .= Kahifu::Template::dict('HYOUKA_HANTYUU_' . $hantyuu_list[$i]);
						}
					}
					print $hantyuu_hyouji;
				print "' value='${\( defined param('hantyuu') ? $hantyuu_hyouji : '')}'>";
			print "</div>";
			print "<input type='submit' value='${\(Kahifu::Template::dict('SOUSIN'))}'>";
			print defined param('kouhoran') ? "<input type='submit' name='kouhoran_hihyouji' value='${\(Kahifu::Template::dict('KOUHORAN_HIHYOUJI'))}'>" : "<input type='submit' name='kouhoran_hyouji' value='${\(Kahifu::Template::dict('KOUHORAN_HYOUJI'))}'>";
			print "<input type='submit' name='kaijyo_dendou' value='${\(Kahifu::Template::dict('KAIJYO'))}'>" if defined param('kikan') || defined param('hantyuu');
		print "</div>";
		print "<input type='hidden' name='directory' value='dendou'>";
		#while(my($p, $q) = each %url_get) { 
		#	print "<input type='hidden' name='$p' value='$q'>";
		#}
		print "</form>";

		my $hajimari_no_tosi = defined param('kikan') ? param('kikan') : 1980;
		my $cour_query = "select * from sakuhin where hantyuu in (${dendou_hantyuu_sitazi}) and cast(substring(cour, 1, 4) as int) >= ?";
		my $cour_syutoku = $dbh->prepare($cour_query);
		$cour_syutoku->execute(@hantyuu_list, $hajimari_no_tosi);
		my $cour_info;
		while(my $c = $cour_syutoku->fetchrow_hashref){
			$cour_info->{$c->{cour}}{$c->{id}}{midasi} = $c->{midasi};
			$cour_info->{$c->{cour}}{$c->{id}}{fukumidasi} = $c->{fukumidasi};
			$cour_info->{$c->{cour}}{$c->{id}}{sakka} = $c->{sakka};
			$cour_info->{$c->{cour}}{$c->{id}}{betumei} = $c->{betumei};
			$cour_info->{$c->{cour}}{$c->{id}}{fukubetumei} = $c->{fukubetumei};
			$cour_info->{$c->{cour}}{$c->{id}}{sakkabetumei} = $c->{sakkabetumei};
			$cour_info->{$c->{cour}}{$c->{id}}{colle} = $c->{colle};
			$cour_info->{$c->{cour}}{$c->{id}}{jyoukyou} = $c->{jyoukyou};
		}
		#print dump $cour_info;
		print "<div class='dendou'>";
		for my $i ($hajimari_no_tosi .. date_split($imagenzai, 0)){
			for my $j (0 .. 4){
				if(defined $cour_info->{$i.$cour_junban->[$j]}){
					my ($cour, @cour_turu, $cour_turu_sitazi, $sitazi, $cour_subete);
					for my $k (keys %{$cour_info->{$i.$cour_junban->[$j]}}){
						push @cour_turu, $k;
						$cour_turu_sitazi .= '?, ';
					}
					$cour_turu_sitazi =~ s/,\s*$//; #　後端のコンマを削除す
					$sitazi = " and (`sid` in (" . $cour_turu_sitazi . "))";
					my $cour_jusyou_query = "select t.* from dendou_rireki t where t.jiten = (select max(t1.jiten) from dendou_rireki t1 where t1.midasi_seisiki = t.midasi_seisiki and t1.sid = t.sid) ${sitazi}";
					my $cour_jusyou_syutoku = $dbh->prepare($cour_jusyou_query);
					$cour_jusyou_syutoku->execute(@cour_turu);
					while(my $c = $cour_jusyou_syutoku->fetchrow_hashref){
						if (!defined $cour->{$c->{midasi_seisiki}} || defined $c->{pt} && $c->{pt} > $cour->{$c->{midasi_seisiki}}{pt}) {
							$cour->{$c->{midasi_seisiki}}{sid} = $c->{sid};
							$cour->{$c->{midasi_seisiki}}{pt} = $c->{pt};
							$cour->{$c->{midasi_seisiki}}{extra} = $c->{extra};
							$cour->{$c->{midasi_seisiki}}{text} = $c->{text};
							$cour->{$c->{midasi_seisiki}}{jiten} = $c->{jiten};
						}
						$cour_subete->{$c->{midasi_seisiki}}{$c->{sid}}{pt} = $c->{pt};
						$cour_subete->{$c->{midasi_seisiki}}{$c->{sid}}{extra} = $c->{extra};
						$cour_subete->{$c->{midasi_seisiki}}{$c->{sid}}{text} = $c->{text};
						$cour_subete->{$c->{midasi_seisiki}}{$c->{sid}}{jiten} = $c->{jiten};
					}
					if(defined $cour || (defined param('kouhoran') && Kahifu::Template::tenmei()) || (defined param('kouhoran') && param('kouhoran') eq 'zen')){
						print "<div class='cour' style=\"background-color: hsl(${\($cour_iro->[$j][0] + color_makase($j+$i, $cour_iro->[$j][1]))}, 90%, $cour_iro->[$j][2]%)\">";
							print "<div class='midasi'><span class='cour'>$i$cour_junban->[$j]</span><span class='date'>($i$cour_date->[$j])</span></div>";
							if(defined $cour){
								for my $l (0 .. scalar @$dendou_bumon - 1){
									print "<div class='gyou type_$dendou_bumon_atukai->{$dendou_bumon->[$l]}'>";
									print "<div class='bumon' data-cour='$i$j$l'>";
										print '★', Kahifu::Template::dict('DENDOU_'.uc($dendou_bumon->[$l]));
									print "</div>";
									print "<div class='jusyou'>";
									print defined $cour->{$dendou_bumon->[$l]} && $cour->{$dendou_bumon->[$l]}? bumon_tekisetuka(\%url_get, $cour->{$dendou_bumon->[$l]}{sid}, midasi_tekisetuka($cour_info->{$i.$cour_junban->[$j]}{$cour->{$dendou_bumon->[$l]}{sid}}{midasi}, $cour_info->{$i.$cour_junban->[$j]}{$cour->{$dendou_bumon->[$l]}{sid}}{betumei}, $cour_info->{$i.$cour_junban->[$j]}{$cour->{$dendou_bumon->[$l]}{sid}}{colle}, $sitei_gengo), $cour->{$dendou_bumon->[$l]}{extra}, $waku->{$dendou_bumon->[$l]}, $dendou_bumon_atukai->{$dendou_bumon->[$l]}) : "<span class='mitei'>未定</span>";
									print "</div>";
									print "<div class='hoka' id='kouho_$i$j$l'>";
										print "<div class='kuuhaku'></div>";
										print "<div class='kouho'>";
										print "<div class='text'><span>$cour->{$dendou_bumon->[$l]}{text}</span></div>" if defined $cour->{$dendou_bumon->[$l]}{text};
										print "<div class='pt'><span>${\(Kahifu::Template::dict('SAIJYOUI'))}</span><span class='tensuu'>$cour->{$dendou_bumon->[$l]}{pt}${\(Kahifu::Template::dict('TEN'))}</span></div>" if defined $cour->{$dendou_bumon->[$l]}{pt};
										my $n = 1;
										for my $m ( sort { $cour_subete->{$dendou_bumon->[$l]}{$b}{pt} <=> $cour_subete->{$dendou_bumon->[$l]}{$a}{pt} } keys %{$cour_subete->{$dendou_bumon->[$l]}} ) {
											if($n > 1){
												print "<div>";
												print "<span class='jun'>${\($Kahifu::Junbi::lang ne 'ja' ? Kahifu::Template::dict('KURAI').$n : $n.Kahifu::Template::dict('KURAI') )}</span>";
												print "<span class='midasi'>";
													print bumon_tekisetuka(\%url_get, $m, midasi_tekisetuka($cour_info->{$i.$cour_junban->[$j]}{$m}{midasi}, $cour_info->{$i.$cour_junban->[$j]}{$m}{betumei}, $cour_info->{$i.$cour_junban->[$j]}{$m}{colle}, $sitei_gengo), $cour_subete->{$dendou_bumon->[$l]}{$m}{extra}, $waku->{$dendou_bumon->[$l]}, $dendou_bumon_atukai->{$dendou_bumon->[$l]});
												print "</span>";
												print "<span class='tensuu'>$cour_subete->{$dendou_bumon->[$l]}{$m}{pt}${\(Kahifu::Template::dict('TEN'))}</span>";
												print "</div>";
											}
											$n++;
										}
										print "</div>";
									print "</div>";
									print "</div>";
								}
							}
							if(1 == 1 || defined param('kouhoran')){
								print "<div class='kouhoran'>";
								print "<span>${\(Kahifu::Template::dict('DENDOU_KOUHO'))}</span>";
								for my $k (keys %{$cour_info->{$i.$cour_junban->[$j]}}){
									print "<span class='jyoukyou_type_alt_${\(defined $jyoukyou_type{$cour_info->{$i.$cour_junban->[$j]}{$k}{jyoukyou}} ? $jyoukyou_type{$cour_info->{$i.$cour_junban->[$j]}{$k}{jyoukyou}} : 'x')}'>";
									print "<sup class='id'>$k</sup>";
									print "<input type='hidden' name='bangou' value='$k'>";
									print midasi_tekisetuka($cour_info->{$i.$cour_junban->[$j]}{$k}{midasi}, $cour_info->{$i.$cour_junban->[$j]}{$k}{betumei}, $cour_info->{$i.$cour_junban->[$j]}{$k}{colle}, $sitei_gengo);
									print "<span style='font-size: 0.8em;'>";
									print midasi_tekisetuka($cour_info->{$i.$cour_junban->[$j]}{$k}{fukumidasi}, $cour_info->{$i.$cour_junban->[$j]}{$k}{fukubetumei}, $cour_info->{$i.$cour_junban->[$j]}{$k}{colle}, $sitei_gengo);
									print "</span>";
									print "</span>";
								}
								print "</div>";
							}
						print "</div>";
					}
				}
			}
		}
		print "</div>";
		print "<script>
		\$('sup.id').click(function(){
			\$('.form.dendou').show();
			\$('.form.dendou').get(0).scrollIntoView({behavior: 'smooth'});
			\$('.form.dendou form input[name=bangou]').val(\$(this).siblings('input[name=bangou]').val());
		});
		\$('.bumon').on('click', function() {
			\$('.hoka.active').add('#kouho_' + \$(this).attr('data-cour')).toggleClass('active');
		});
		</script>";
	} elsif(defined param('directory') && param('directory') eq 'hantei') {
		my $jun_tuuka_gyaku = defined $jun_tuuka && $jun_tuuka eq 'desc' ? 'asc' : $jun_tuuka;
		my $meirei = "select id, midasi, fukumidasi, sakka, betumei, fukubetumei, sakkabetumei, colle, hantyuu, point, hantei from sakuhin where hantei is not null and hantei <> '' ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi} order by ${\($override != 1 ? \"field(`hantei`, 'k', 's', 'r', 'y', 'a', 'b', 'd', 'f') ${jun_tuuka_gyaku}, ${narabi_tuuka} ${jun_tuuka}\" : \"${narabi_tuuka} ${jun_tuuka}, field(`hantei`, 'k', 's', 'r', 'y', 'a', 'b', 'd', 'f') ${jun_tuuka_gyaku}\")}, point ${jun_tuuka}";
		my $colleran = $dbh->prepare($meirei);
		$colleran->execute(@sitazi_bind);
		my $hantei_itirann;
		print "<div class='hantei_box lang_${Kahifu::Junbi::lang}'>";
		while(my $v = $colleran->fetchrow_hashref){
			$hantei_itirann->{$v->{hantei}} = defined $hantei_itirann->{$v->{hantei}} ? $hantei_itirann->{$v->{hantei}} + 1 : 1;
			print "<div class='koumoku type_$v->{hantyuu}'>";
				print "<div class='sakuhinmei'>";
					print "<p id='$v->{id}' class='midasi $v->{id}' data-kansou='$v->{id}'>";
					my $tekisetu_reference = midasi_tekisetuka($v->{midasi}, $v->{betumei}, $v->{colle}, $sitei_gengo);
					print "<a href='${\(url_get_tuke(\%url_get, 'id', $v->{id}))}'>";
					print midasi_settei($tekisetu_reference, 0, 0, $kensaku);
					print "</a>";
					print "</p>";
					print "<p class='fuku_midasi $v->{id}'>" . title_settei(midasi_tekisetuka($v->{fukumidasi}, $v->{fukubetumei}, $v->{colle}, $sitei_gengo)) . "</p>" if $v->{fukumidasi} ne '';
					print "<span class='sakka'>" . sakka_settei(midasi_tekisetuka($v->{sakka}, $v->{sakkabetumei}, $v->{colle}, $sitei_gengo), $kensaku) . "</span>" if defined $v->{sakka};
				print "</div>";
				print "<div class='hantei'>";
					print "<div class='grade hannyou grade_$v->{hantei}'>${\(Kahifu::Template::dict('SAKUHIN_HANTEI_' . uc($v->{hantei})) )}</div>";
					print "<div class='score'>$v->{point}</div>" if defined $v->{point} && $v->{point} ne '';
				print "</div>";
			print "</div>";
		}
		print "<div class='colle youyaku'>";
			while(my($k, $v) = each %{$hantei_itirann}) {
				print "<div class='hantei'><span class='hannyou ura grade_$k'><span>${\(Kahifu::Template::dict('SAKUHIN_HANTEI_' . uc($k)) )}</span><span>${v}</span></span></div>";
			}
		print "</div>";		
		print "</div>";
	} else {
		#　一覧コレクション外 （Collection listing）	
		#my $meirei = "select id, midasi, hyouji, turu, color from collection";
		my $meirei = ("select id, midasi, midasi_seisiki, tag, hyouji, turu, color, sort1, sort2 from collection where tag <> 'favorite' order by field(`tag`, 'yotei', 'favorite', 'award', 'waku', 'wakuame', 'kyoku', 'misc', 'period', 'tag'), `sort1` asc, `sort2` asc");
		my $colleran = $dbh->prepare($meirei);
		$colleran->execute();
		print "<div class='collection_container lang_${Kahifu::Junbi::lang}'>";
		print "<div class='collection_box'>";
		print "<div class='koumoku'><div class='midasi'><span><a href='${\(url_get_irekae(\%url_get, 'directory', 'isbn', 'collection'))}'>${\(Kahifu::Template::dict('ISBN_COLLECTION_HEADING'))}</a></span></div></div>";
		print "<div class='koumoku'><div class='midasi'><span class='dendou'><a href='${\(url_get_irekae(\%url_get, 'directory', 'dendou', 'collection'))}'>${\(Kahifu::Template::dict('DENDOU_COLLECTION_HEADING'))}</a></span></div></div>";
		print "<div class='koumoku'><div class='midasi'><span class='hantei'><a href='${\(url_get_irekae(\%url_get, 'directory', 'hantei', 'collection'))}'>${\(Kahifu::Template::dict('HANTEI_COLLECTION_HEADING'))}</a></span></div></div>";
		my $colle_waku;
		push @$colle_waku, ["isbn", "isbn"];
		push @$colle_waku, ["favorite", "favorite"];
		push @$colle_waku, ["favorite", "favorite"];
		while(my $v = $colleran->fetchrow_hashref){
			push @$colle_waku, [$v->{tag}, $v->{tag} . $v->{sort1}];
			print "<div class='koumoku type_${\( sub { return $v->{color} if defined $v->{color} }->() )}'>";
				print "<div class='midasi'>";
					print "<span>";
					print "<a href='${\(url_get_tuke(\%url_get, 'collection', $v->{id}))}'>";
					print defined $v->{hyouji} && $v->{hyouji} && defined from_json($v->{hyouji})->{$Kahifu::Junbi::lang} && from_json($v->{hyouji})->{$Kahifu::Junbi::lang} ? midasi_settei(from_json($v->{hyouji})->{$Kahifu::Junbi::lang}, 0, 0, $kensaku) : midasi_settei($v->{midasi}, 0, 0, $kensaku);
					print "</a>";
					print "</span>";
				print "</div>";
				#print "<div class='count'>";
					if((scalar @sitazi_bind != 0) && ($v->{turu} ne '' || ($v->{turu} eq '' && $v->{tag} eq 'yotei'))){
						my @sakuhin_colle;
						if($v->{id}==1){
							my $turu_meirei = "select saku.`id` from sakuhin saku left join rireki reki on reki.sid = saku.id where reki.sid is null order by saku.`time` desc";
							@sakuhin_colle = $dbh->selectall_array($turu_meirei);
							for(my $i=0; $i<scalar(@sakuhin_colle); $i++){$sakuhin_colle[$i] = $sakuhin_colle[$i][0]}
						} elsif($v->{midasi_seisiki} eq 'watchlist') {
							my $turu_meirei = "select saku.`id` from sakuhin saku left join rireki reki on reki.sid = saku.id where reki.sid is null and saku.`yotei` = 1 order by saku.`time` desc";
							@sakuhin_colle = $dbh->selectall_array($turu_meirei);
							for(my $i=0; $i<scalar(@sakuhin_colle); $i++){$sakuhin_colle[$i] = $sakuhin_colle[$i][0]}
						} else {
							@sakuhin_colle = split ',', $v->{turu};
						}
						my $colle_placeholders = join ", ", ("?") x @sakuhin_colle;
						my $colle_meirei = "select count(*) from sakuhin where `id` in($colle_placeholders) ${kensaku_sitazi} ${hantyuu_sibori_sitazi} ${jyoukyou_sibori_sitazi}";
						my $kensuu_collebetu = $dbh->prepare($colle_meirei);
						$kensuu_collebetu->execute(@sakuhin_colle, @sitazi_bind);
						my $row_count = $kensuu_collebetu->fetchall_arrayref();
						print "<div class='count kensuu_", $row_count->[0][0],"'>";
						print $row_count->[0][0], '件';
						$colle_waku->[scalar(@$colle_waku)-1][2] = $row_count->[0][0] > 0 ? 1 : 0;
					} else {
						print "<div class='count'>";
						print my $row_count = scalar(split(/,/,$v->{turu})), '件' if $v->{tag} ne 'yotei';
					}
				print "</div>";
			print "</div>";
		}
		print "</div>"; #div.collection_box
		my $wakuna = ["oowaku", "kowaku"];
		my $colle_stop = scalar(@$colle_waku);
		for my $j (reverse 0 .. 1){
			my $colle_group;
			print "<div class='collection_tag $wakuna->[$j]'>";
			for my $i (0 .. $colle_stop){
				print "</div>" if $i != 0 && ($colle_waku->[$i][$j] ne $colle_group || $i == $colle_stop); 
				print "<div class='colle_group'><span class='$colle_waku->[$i][$j]${\( sub { return ' rinsetunasi' if $j == 0 && $colle_waku->[$i][1] eq $colle_waku->[$i][0] }->() )}'><span>${\( sub { return Kahifu::Template::dict('COLLE_WAKU_' . uc($colle_waku->[$i][$j])) if !($j == 1 && $colle_waku->[$i][1] eq $colle_waku->[$i][0]) }->() )}</span></span>" if $colle_waku->[$i][$j] ne $colle_group && $i != $colle_stop;
				print "<div class='koumoku${\( sub { return ' border' if defined $colle_waku->[$i-1][2] && $colle_waku->[$i-1][2] == 0 && $colle_waku->[$i][2] == 1 }->() )}'>　</div>" if $i != $colle_stop;
				$colle_group = $colle_waku->[$i][$j];
			}
			print "</div>";
		}
		print "</div>";
	}
} elsif ($paginate == 3){
	#　PAGINATE=3
	#　履歴　RIREKI
	$rirekiran = $dbh->prepare($meirei[0]);
	$rirekiran->execute($week_limit_lower, $week_limit_upper, @sitazi_bind, $week_limit_lower, $week_limit_upper, @sitazi_bind);
	sub ongaku_sounyuu {
		my $last_sakuhin = shift;
		my $saigentei = shift; 
		my $teigentei = shift;
		#はい、お借りしまーす！
		my @listen_time = reverse @{$_[0]};
		my @listen_info_artist = reverse @{$_[1]};
		my @listen_info_album = reverse @{$_[2]};
		my @listen_info_track = reverse @{$_[3]};
		for my $p (0 .. scalar @listen_time){
			if(defined $listen_time[$p] && $listen_time[$p] < $saigentei && $listen_time[$p] >= $teigentei){
				#　音楽セッションを挿入す
				my $artist_json = from_json($listen_info_artist[$p]);
				my $album_json = from_json($listen_info_album[$p]);
				my $track_json = from_json($listen_info_track[$p]);
				my $max_artist = (sort {$artist_json->{$a} <=> $artist_json->{$b}} keys %$artist_json)[-1];
				my $max_artist_nii = (sort {$artist_json->{$a} <=> $artist_json->{$b}} keys %$artist_json)[-2] if scalar %$artist_json > 1;
				my $max_artist_sanni = (sort {$artist_json->{$a} <=> $artist_json->{$b}} keys %$artist_json)[-3] if scalar %$artist_json > 2;
				my $max_album = (sort {$album_json->{$a} <=> $album_json->{$b}} keys %$album_json)[-1];
				my $max_track = (sort {$track_json->{$a} <=> $track_json->{$b}} keys %$track_json)[-1];
				my $track_total = sum values %$track_json; # 再生数("scrobble") VS 曲数
				print "<div class='koumoku ongaku lang_${Kahifu::Junbi::lang}'>";
					print "<div title='${\(date_split($listen_time[$p], 8, $sanjyuujikan_seido))}' class='hiduke'>";
						print "<span>${\(date_split($listen_time[$p], 7, $sanjyuujikan_seido))}</span>";
						print "<span class='jikantai'>${\(jikantai($listen_time[$p], $sanjyuujikan_seido))}</span>" if $Kahifu::Junbi::lang eq 'ja' && $ninsyou;
					print "</div>";
					print "<div class='sakuhinmei'>";
						print "<p class='midasi'>";
							if($track_json->{$max_track} != $track_total && $album_json->{$max_album} * 1.25 > $track_total){
								print $max_artist if $artist_json->{$max_artist} * 1.25 > $track_total;
								print "${\(Kahifu::Template::dict('KAGIKAKKO_HIDARI'))}", $max_album, "${\(Kahifu::Template::dict('KAGIKAKKO_MIGI'))}";
								print "${\(Kahifu::Template::dict('NADO'))}" if scalar %$album_json > 1;
							} else {
								print $max_artist;
								if($track_json->{$max_track} * 2 > $track_total){
									print "${\(Kahifu::Template::dict('KAGIKAKKO_HIDARI'))}", $max_track, "${\(Kahifu::Template::dict('KAGIKAKKO_MIGI'))}";
									print "${\(Kahifu::Template::dict('NADO'))}" if scalar %$track_json > 1;
								} else {
									print defined $max_artist_nii && ($artist_json->{$max_artist_nii} * 2 >= $artist_json->{$max_artist}) ? "${\(Kahifu::Template::dict('DOKUTEN_COMMA'))}${max_artist_nii}" : (%$artist_json == 2 ? "${\(Kahifu::Template::dict('NADO'))}" : "");
									print defined $max_artist_sanni && ($artist_json->{$max_artist_sanni} * 2 >= $artist_json->{$max_artist}) ? "${\(Kahifu::Template::dict('DOKUTEN_COMMA'))}${max_artist_sanni}" : (%$artist_json == 3 ? "${\(Kahifu::Template::dict('NADO'))}" : "");
									print "${\(Kahifu::Template::dict('NADO'))}" if scalar %$artist_json > 3;
								}
							}
						print "</p>";
					print "</div>";
					print "<div class='jyou'>";
						print "<div class='jyoukyou'>";
							print "<span class='onpu'>";
							print '聴';
							print "</span>";
						print "</div>";
						print "<span class='jyouhou'>";
						print scalar %$track_json, (%$track_json > 1 ? Kahifu::Template::dict('ONGAKU_TRACK_JOSUU') : Kahifu::Template::dict('ONGAKU_TRACK_SINGULAR_JOSUU')), Kahifu::Template::dict('FULLSLASH'), scalar %$artist_json, , (%$artist_json > 1 ? Kahifu::Template::dict('ONGAKU_ARTIST_JOSUU') : Kahifu::Template::dict('ONGAKU_ARTIST_SINGULAR_JOSUU')), Kahifu::Template::dict('FULLSLASH'), scalar %$album_json, , (%$album_json > 1 ? Kahifu::Template::dict('ONGAKU_ALBUM_JOSUU') : Kahifu::Template::dict('ONGAKU_ALBUM_SINGULAR_JOSUU'));
						print "</span>";
					print "</div>";
				print "</div>";
				$last_sakuhin = 0;
			}
		}
		return $last_sakuhin;
	}

	print "<div class='rireki_box'>";
		my ($last_sakuhin, $rireki_row_count);
		my $last_timestamp = $week_limit_upper;
		while(my $v = $rirekiran->fetchrow_hashref){
			$rireki_row_count++;
			$last_sakuhin = ongaku_sounyuu($last_sakuhin, $last_timestamp, $v->{jiten}, \@listen_time, \@listen_info_artist, \@listen_info_album, \@listen_info_track);
			print "<div class='koumoku type_$v->{hantyuu}${\( sub { return ' hankakusi' if defined $v->{kakusu} && $v->{kakusu}==1 }->() )} lang_${Kahifu::Junbi::lang} ${\( sub { return ' subtype_' . $v->{part} if defined $v->{hantyuu} && $v->{hantyuu}==700 }->() )}'>";
				print "<div title='${\(date_split($v->{jiten}, 8, $sanjyuujikan_seido))}' class='hiduke${\( sub { return ' hankakusi' if defined $v->{mkt} && $v->{mkt}==1 }->() )} '>";
					print "<span>${\(date_split($v->{jiten}, 7, $sanjyuujikan_seido))}</span>";
					print "<span class='jikantai'>${\(jikantai($v->{jiten}, $sanjyuujikan_seido))}</span>" if $Kahifu::Junbi::lang eq 'ja' && $ninsyou;
				print "</div>";
				print "<div class='sakuhinmei${\( sub { return ' ditto' if !((defined ${last_sakuhin} && ${last_sakuhin} ne '' && ${last_sakuhin} ne $v->{sid}) || not defined ${last_sakuhin}) }->() )}'>";
					print "<span class='syurui type_$v->{jyoukyou}'>", Kahifu::Template::dict('KUTIKOMI_TYPE_'.$v->{jyoukyou}), "</span>" if $v->{hantyuu} == 700 && !Kahifu::Infra::mobile();
					print "<p id='$v->{id}' class='midasi $v->{id}' data-kansou='$v->{id}'>";
					my $tekisetu_reference = midasi_tekisetuka($v->{midasi}, $v->{betumei}, $v->{colle}, $sitei_gengo);
					print "<a href='${\(url_get_tuke(\%url_get, 'id', $v->{sid}))}'>";
					print midasi_settei($tekisetu_reference, $v->{mikakutei}, $v->{current}, $kensaku) if (defined $last_sakuhin && $last_sakuhin ne "" && $last_sakuhin ne $v->{sid}) || not defined $last_sakuhin;
					print "</a>";
					print "</p>";	
				print "</div>";
				if($v->{hantyuu} != 700){
				print "<div class='jyou'>";
					print "<div class='jyoukyou' data-jyoutype='$v->{jyoukyou}' data-jyoukyou='$v->{id}'>";
						my $jyoukyou_syori = jyoukyou_settei($v->{jyoukyou}, 0, $v->{jiten}, 609, 609, $v->{syuuryou});
						print "<span title='${\(Kahifu::Template::dict('HYOUKA_JYOU_KAISETU_' . $jyoukyou_type{$jyoukyou_syori}))}' class='jyoukyou_type_$jyoukyou_type{$jyoukyou_syori} $jyoukyou_class{$jyoukyou_syori}'>";
						print $jyoukyou_syori;
						print "</span>";
					print "</div>";
					print "<span class='jyouhou' data-jyouhou='$v->{id}'>";
					print $v->{part};
					print defined $v->{eternal} && $v->{eternal} == 1 ? "" : "／$v->{whole}";
					print $josuu_tati_tekilang->{$v->{josuu}}{"$Kahifu::Junbi::lang"};
					print "</span>";
					print with_sengen($v->{with}, \%with_color, \%with_kigou) if defined $v->{with} && $v->{with} ne '' && Kahifu::Infra::mobile();
				print "</div>";
				}
				print "<div class='bikou${\( sub { return ' ari' if defined $v->{text} && $v->{text} }->() )}'>";
					print with_sengen($v->{with}, \%with_color, \%with_kigou) if defined $v->{with} && $v->{with} ne '' && $v->{hantyuu} != 700 && !Kahifu::Infra::mobile();
					print "<span class='syurui type_$v->{jyoukyou}'>", Kahifu::Template::dict('KUTIKOMI_TYPE_'.$v->{jyoukyou}), "</span>" if $v->{hantyuu} == 700 && Kahifu::Infra::mobile();
					print defined $v->{text} && $v->{text} && $v->{jyoukyou} != 7 ? title_settei(Kahifu::Infra::bunsyou($v->{text})) : "";
				print "</div>";
			print "</div>";
			$last_sakuhin = $v->{sid};
			$last_timestamp = $v->{jiten};
		}
		#$last_sakuhin = 0;
		!defined $rireki_row_count ? ongaku_sounyuu($last_sakuhin, $week_limit_upper, $week_limit_lower, \@listen_time, \@listen_info_artist, \@listen_info_album, \@listen_info_track) : ($last_sakuhin == 0 ? '' : ongaku_sounyuu($last_sakuhin, $last_timestamp, $week_limit_lower, \@listen_time, \@listen_info_artist, \@listen_info_album, \@listen_info_track));
		print "<div class='week'>";
		print "</div>";
	print "</div>";
	
	print "<script>
\$(function()
		{
		\$('div.navi > span').click(function()
		  {
			var span = \$(this);
			var text = ${week};
			var new_text = prompt(\"${\(Kahifu::Template::dict('WEEK_NUMBER'))}\", text);
			const params = new URLSearchParams(window.location.search);
			if (new_text != null && Number.isInteger(parseInt(text)) && new_text != text){
				params.set('week', new_text);
				window.location.search = params;
			}
		  });
		});	
	</script>";
} elsif($paginate == 4){
	print "<div class='music_box'>";
	my $kyoku = $dbh->prepare($meirei[0]);
	$kyoku->execute(@sitazi_bind, $ongaku_page_offset);
	my ($last_uta, $last_kasyu, $last_album, $last_time, $last_jikantai, $last_tosi, $i, $l);
	while(my $v = $kyoku->fetchrow_hashref){
		$l = $i % 2 == 0 ? 90 : 96;
		$i++;
		print "<div class='koumoku lang_${Kahifu::Junbi::lang}${\( sub { return ' ditto' if $v->{name} eq $last_uta || $v->{artist} eq $last_kasyu || $v->{album} eq $last_album }->() )}' style='color: hsl(${\(Kahifu::Infra::sitei_rand($v->{artist}, 255))}, 60%, 30%); background-color: hsl(${\(Kahifu::Infra::sitei_rand($v->{artist}, 255))}, 90%, ${l}%)'>";
			print "<div class='hiduke'>";
				print "<span class='tosi'>", date_split($v->{date}, 0, $sanjyuujikan_seido), "</span>" if $last_tosi ne date_split($v->{date}, 0, $sanjyuujikan_seido);
				print "<span${\( sub { return ' class=\"kakusi\"' if (date_split($v->{date}, 7, $sanjyuujikan_seido) eq $last_time && jikantai($v->{date}, $sanjyuujikan_seido) ne $last_jikantai && ($v->{name} eq $last_uta || $v->{artist} eq $last_kasyu || $v->{album} eq $last_album)) }->() )}>${\( sub { return date_split($v->{date}, 7, $sanjyuujikan_seido) if !(date_split($v->{date}, 7, $sanjyuujikan_seido) eq $last_time && ($v->{name} eq $last_uta || $v->{artist} eq $last_kasyu || $v->{album} eq $last_album)) ||
				!(jikantai($v->{date}, $sanjyuujikan_seido) eq $last_jikantai && ($v->{name} eq $last_uta || $v->{artist} eq $last_kasyu || $v->{album} eq $last_album)) }->() )}</span>";
				print "<span class='jikantai'>${\( sub { return jikantai($v->{date}, $sanjyuujikan_seido) if (!(jikantai($v->{date}, $sanjyuujikan_seido) eq $last_jikantai && ($v->{name} eq $last_uta || $v->{artist} eq $last_kasyu || $v->{album} eq $last_album)) || date_split($v->{date}, 7, $sanjyuujikan_seido) ne $last_time) }->() )}</span>" if $Kahifu::Junbi::lang eq 'ja' && $ninsyou;
			print "</div>";
			print "<div class='kyokumei'>";
				print $v->{name} if $v->{name} ne $last_uta;
			print "</div>";
			print "<div class='artist'>";
				print $v->{artist} if $v->{artist} ne $last_kasyu;
			print "</div>";
			print "<div class='album'>";
				print $v->{album} if $v->{album} ne $last_album;
			print "</div>";
		print "</div>";
		$last_uta = $v->{name};
		$last_kasyu = $v->{artist};
		$last_album = $v->{album};
		$last_time = date_split($v->{date}, 7, $sanjyuujikan_seido);
		$last_jikantai = jikantai($v->{date}, $sanjyuujikan_seido);
		$last_tosi = date_split($v->{date}, 0, $sanjyuujikan_seido);
	}
	print "</div>";
	print "<script>
	\$(function()
			{
			\$('div.navi > span').click(function()
			  {
				var span = \$(this);
				var text = ${page};
				var new_text = prompt(\"${\(Kahifu::Template::dict('PAGE_NUMBER'))}\", text);
				const params = new URLSearchParams(window.location.search);
				if (new_text != null && Number.isInteger(parseInt(text)) && new_text != text){
					params.set('page', new_text);
					window.location.search = params;
				}
			  });
			});	
		</script>";
}

print "<div class='keitai_last'><div class='sengen'>${\(navi($paginate))}</div></div>" if Kahifu::Infra::mobile() && $paginate != 2;

#他に
# 手引書
# 設定
#第４のpaginate=音楽室
#第５のpaginate=人物欄

print <<HTML
<script>
	\$(document).ready(function(){
		function getCookie(name) { 
	  	var cookies = '; ' + document.cookie; 
	  	var splitCookie = cookies.split('; ' + name + '='); 
	  	if (splitCookie.length == 2) return splitCookie.pop();
		}
		
		if(true){
			var current_class = \$('div.commander > div.migi > div.narabikae select:nth-of-type(1) option:selected').attr('class');
			\$('div.commander > div.migi > div.narabikae select:nth-of-type(1)').removeClass();
			\$('div.commander > div.migi > div.narabikae select:nth-of-type(1)').addClass(current_class);
			var current_class_2 = \$('.h_sakuhin select:nth-of-type(2) option:selected').attr('class');
			\$('div.commander > div.migi > div.narabikae select:nth-of-type(2)').removeClass();
			\$('div.commander > div.migi > div.narabikae select:nth-of-type(2)').addClass(current_class_2);
		}
 	});
	
	\$(document).on('change', 'div.commander > div.migi > div.narabikae select', function(){
		\$('#paginate_siborikomi').show();
 	});
 	
 	\$(document).on('change', 'div.commander > div.migi > div.narabikae select:nth-of-type(1)', function(){
		var current_class = \$('div.commander > div.migi > div.narabikae select:nth-of-type(1) option:selected').attr('class');
		\$('div.commander > div.migi > div.narabikae select:nth-of-type(1)').removeClass();
		\$('div.commander > div.migi > div.narabikae select:nth-of-type(1)').addClass(current_class);
	});
  	
	\$(document).on('change', 'div.commander > div.migi > div.narabikae select:nth-of-type(2)', function(){
		var current_class = \$('div.commander > div.migi > div.narabikae select:nth-of-type(2) option:selected').attr('class');
		\$('div.commander > div.migi > div.narabikae select:nth-of-type(2)').removeClass();
		\$('div.commander > div.migi > div.narabikae select:nth-of-type(2)').addClass(current_class);
	});

	\$('.theme').click(function() {
		var sheet = \$(this).attr('class').split(' ')[1];
		var now = new Date();
		var time = now.getTime();
		var expireTime = time + 10000000*36000;
		now.setTime(expireTime);
		document.cookie = 'hyouka_style='+sheet+';expires='+now.toUTCString()+';path=/;SameSite=Strict';	
		console.log("here");		
		\$("div[data-style]").click(function() {
			\$("link[rel=stylesheet][href~=\'/chronicle/style\']:not([href*=\'heart\']):not([href*=\'keitai.css\']):not([href*=\'sumi.css\'])").remove();
			\$("head link[rel=stylesheet]:not([href*=\'heart\']):not([href*=\'keitai.css\']):not([href*=\'sumi.css\'])").attr("href", '/chronicle/' + \$(this).data("style"));
		});
	});
	
	var category_selected = 0;
	var state_selected = 0;
	var lang_selected = 0;
	
	if(document.cookie.split(";").some((item) => item.trim().startsWith("hyouka_category="))){
		category_selected = document.cookie.split("; ").find((row) => row.startsWith("hyouka_category="))?.split("=")[1];
	}
	
	if(document.cookie.split(";").some((item) => item.trim().startsWith("hyouka_state="))){
		state_selected = document.cookie.split("; ").find((row) => row.startsWith("hyouka_state="))?.split("=")[1];
	}

	if(document.cookie.split(";").some((item) => item.trim().startsWith("hyouka_gengo="))){
		lang_selected = document.cookie.split("; ").find((row) => row.startsWith("hyouka_gengo="))?.split("=")[1];
	}
	
	if(category_selected != 0){
		\$('.hanrei.button div').removeClass('selected_category');
		\$(`.hanrei.button div[data-nokori='\${category_selected}']`).addClass('selected_category');
		\$('div[class^="koumoku type"]:visible').hide();
		\$('div[class^="colle koumoku type"]:visible').hide();
			var onokori = category_selected;
			var onokori_list = onokori.split(',');
			for (let index = 0; index < onokori_list.length; ++index) {
				const element = onokori_list[index];
				\$(`div[class\$="_\${element}"]`).show();
		}
	}
	
	if(state_selected != 0){
		\$('.hanrei.jyoukyou_itirann div').removeClass('selected_category');
		\$(`.hanrei.jyoukyou_itirann div[data-name='\${state_selected}']`).addClass('selected_category');
		\$('.koumoku > .jyou > .jyoukyou:visible').parents('.koumoku').hide().find(`[data-jyoutype='\${state_selected}']`).parents('.koumoku').show();
	}
	
	\$('.hanrei.button div').not('div[class^="hantyuu_all"]').click(function(){
		\$('.hanrei.button div').removeClass('selected_category');
		\$(this).addClass('selected_category');
		\$('div[class^="koumoku type"]:visible').hide();
		\$('div[class^="colle koumoku type"]:visible').hide();
		var onokori = \$(this).attr('data-nokori');
		var onokori_list = onokori.split(',');
		for (let index = 0; index < onokori_list.length; ++index) {
			const element = onokori_list[index];
			\$(`div[class*="_\${element}"]`).show();
		}
		category_selected = onokori;
		if(state_selected != 0){
			\$('.koumoku > .jyou > .jyoukyou:visible').parents('.koumoku').hide().find(`[data-jyoutype='\${state_selected}']`).parents('.koumoku').show();
		}
		
		var now = new Date();
		var time = now.getTime();
		var expireTime = time + 10000000*36000;
		now.setTime(expireTime);
		document.cookie = 'hyouka_category='+category_selected+';expires='+now.toUTCString()+';path=/;SameSite=Strict';		
	});
	
	\$('.hanrei.jyoukyou_itirann div').not('div[class^="jyoukyou all"]').click(function(){
		\$('.hanrei.jyoukyou_itirann div').removeClass('selected_category');
		\$(this).addClass('selected_category');
		var jyou = \$(this).attr('data-name');
		state_selected = jyou;
		if(category_selected != 0){
			\$('div[class^="koumoku type"]:visible').hide();
			\$('div[class^="colle koumoku type"]:visible').hide();
			var onokori = category_selected;
			var onokori_list = onokori.split(',');
			for (let index = 0; index < onokori_list.length; ++index) {
				const element = onokori_list[index];
				\$(`div[class*="_\${element}"]`).show();
			}
		}
		\$('.koumoku > .jyou > .jyoukyou:visible').parents('.koumoku').hide().find(`[data-jyoutype='\${jyou}']`).parents('.koumoku').show();
		
		var now = new Date();
		var time = now.getTime();
		var expireTime = time + 10000000*36000;
		now.setTime(expireTime);
		document.cookie = 'hyouka_state='+state_selected+';expires='+now.toUTCString()+';path=/;SameSite=Strict';	
	});
	
	\$('.hantyuu_all').click(function(){
		\$('.hanrei.button div').removeClass('selected_category');
		\$('div[class^="colle koumoku type"]').show();
		\$('div[class^="koumoku type"]').show();
		category_selected = 0;
		if(state_selected != 0){
			\$('.koumoku > .jyou > .jyoukyou:visible').parents('.koumoku').hide().find(`[data-jyoutype='\${state_selected}']`).parents('.koumoku').show();
		}
		
		var now = new Date();
		var time = now.getTime();
		var expireTime = time + 10000000*36000;
		now.setTime(expireTime);
		document.cookie = 'hyouka_category='+category_selected+';expires='+now.toUTCString()+';path=/;SameSite=Strict';	
	});
	
	\$('.jyoukyou.all').click(function(){
		\$('.hanrei.jyoukyou_itirann div').removeClass('selected_category');
		\$('div[class^="koumoku type"]').show();
		\$('div[class^="colle koumoku type"]').show();
		state_selected = 0;
		if(category_selected != 0){
			\$('div[class^="koumoku type"]:visible').hide();
			\$('div[class^="colle koumoku type"]:visible').hide();
			var onokori = category_selected;
			var onokori_list = onokori.split(',');
			for (let index = 0; index < onokori_list.length; ++index) {
				const element = onokori_list[index];
				\$(`div[class*="_\${element}"]`).show();
			}
		}
		
		var now = new Date();
		var time = now.getTime();
		var expireTime = time + 10000000*36000;
		now.setTime(expireTime);
		document.cookie = 'hyouka_state='+state_selected+';expires='+now.toUTCString()+';path=/;SameSite=Strict';	
	});

	\$('.hanrei .lang').click(function(){
		var gengo = \$(this).attr('data-lang');
		lang_selected = gengo;
		
		var now = new Date();
		var time = now.getTime();
		var expireTime = time + 10000000*36000;
		now.setTime(expireTime);
		document.cookie = 'hyouka_gengo='+lang_selected+';expires='+now.toUTCString()+';path=/;SameSite=Strict';	
	});

\$(function() {
  \$('.jyoukyou').on('click', function() {
	\$(".activity.active").add('#a_' + \$(this).attr('data-jyoukyou')).toggleClass('active');
  });
  \$('.jyouhou').on('click', function() {
	\$(".activity_kousin.active").add('#ak_' + \$(this).attr('data-jyouhou')).toggleClass('active');
  });
  \$('.ten').on('click', function() {
	\$(".ten_kousin.active").add('#tk_' + \$(this).attr('data-ten')).toggleClass('active');
  });
  \$('.midasi').on('click', function() {
	\$(".kansou_kousin.active").add('#kk_' + \$(this).attr('data-kansou')).toggleClass('active');
  });
  \$(document.body).on('click', '.betumei_tuika', function(e){
	var singyou = \$(this).parents('.betumei').find(".betumei_block:first-child").clone();
	\$(singyou).insertBefore(\$(this).siblings('.betumei_block:first-child'));
  });
  \$(document.body).on('click', '.betumei_sakujyo', function(e){
	\$(this).closest('.betumei_block').remove();
  });
});
</script>
HTML
;
# html>exeunt
print Kahifu::Template::html_noti('Hyouka');