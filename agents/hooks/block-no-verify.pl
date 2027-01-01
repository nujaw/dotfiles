# block-no-verify.sh の判定部。標準入力のコマンドを単純コマンドに分け、
# 止める理由があれば出力する。
use strict;
use warnings;
use utf8;
binmode STDIN, ':encoding(UTF-8)';
binmode STDOUT, ':encoding(UTF-8)';

my $raw = do { local $/; <STDIN> };
my $src = $raw;
# ヒアドキュメントの中身は文章なので捨てる
$src =~ s/<<-?\s*\\?(["']?)([\w-]+)\1([^\n]*)\n.*?\n\s*\2(?=\n|\)|\z)/$3\n/sg;
$src =~ s/\\\n//g;

# 単純コマンドごとに、引用符を解いた単語の列にする。> の直後の単語は書き込み先として別に持つ
my @commands;

sub parse {
    my ($s) = @_;
    my (@words, @writes, @inner);
    my ($word, $redirect);
    my $end_word = sub {
        return unless defined $word;
        if ($redirect) { push @writes, $word if $redirect eq '>'; undef $redirect }
        else           { push @words, $word }
        undef $word;
    };
    my $end_command = sub {
        $end_word->();
        push @commands, { words => [@words], writes => [@writes] } if @words || @writes;
        push @commands, @inner;
        @words = @writes = @inner = ();
        undef $redirect;
    };
    # $( ) は単語の一部として残し、中のコマンドも調べる
    my $substitute = sub {
        my ($body) = @_;
        my $n = @commands;
        parse($body);
        push @inner, splice(@commands, $n);
    };
    my $paren = qr/(\((?:[^()]++|(?-1))*\))/;
    pos($s) = 0;
    while (pos($s) < length $s) {
        if    ($s =~ /\G[ \t\r]+/gc)                  { $end_word->() }
        elsif (!defined $word && $s =~ /\G#[^\n]*/gc) { }
        elsif ($s =~ /\G\$$paren/gc) {
            my $group = $1;
            $word .= "\$$group";
            my $at = pos($s);
            $substitute->(substr $group, 1, -1);
            pos($s) = $at;
        }
        elsif ($s =~ /\G'([^']*)'/gc) { $word .= $1 }
        elsif ($s =~ /\G"((?:[^"\\]|\\.)*)"/gcs) {
            (my $q = $1) =~ s/\\(["\\\$`])/$1/g;
            $word .= $q;
            my $at = pos($s);
            $substitute->(substr $_, 1, -1) for $q =~ /\$$paren/g;
            pos($s) = $at;
        }
        elsif ($s =~ /\G\\(.)/gcs) { $word .= $1 }
        # 2>&1 などのファイル記述子の複製
        elsif ($s =~ /\G\d*[<>]&(?:\d+|-)/gc) { $end_word->() }
        elsif ($s =~ /\G(?:\d+|&)?>>?\|?/gc)  { $end_word->(); $redirect = '>' }
        elsif ($s =~ /\G<+/gc)                { $end_word->(); $redirect = '<' }
        elsif ($s =~ /\G[;&|()\n`]/gc)        { $end_command->() }
        else                                  { $s =~ /\G(.)/gcs; $word .= $1 }
    }
    $end_command->();
}
parse($src);

sub stop { print "$_[0]\n"; exit }

sub glob_matches {
    my ($glob, $name) = @_;
    my $re = quotemeta $glob;
    $re =~ s/\\\*/.*/g;
    $re =~ s/\\\?/./g;
    $re =~ s/\\\{([^}]*?)\\\}/'(?:' . join('|', split m{\\,}, $1) . ')'/ge;
    $re =~ s/\\\[(.*?)\\\]/'[' . ($1 =~ s{^\\!}{^}r =~ s{\\-}{-}gr) . ']'/ge;
    # 解釈できない glob は、当たるものとして扱う
    return eval { $name =~ /^(?:$re)$/ ? 1 : 0 } // 1;
}

sub normalize {
    my ($path) = @_;
    $path =~ s{/(?:\.?/)+}{/}g;
    $path =~ s{^\./}{};
    return $path;
}

# .git/hooks そのもの、pre-push、pre-push に当たる glob
sub is_hook {
    my ($path, $dir) = @_;
    $path = normalize($path);
    # cd で .git の中にいるときの相対パス
    $path = "$dir/$path" if $dir && $path !~ m{^[/~\$]};
    # $(git rev-parse --git-dir)/hooks/pre-push や $GIT_DIR/hooks/pre-push の形
    return 1 if $path =~ m{\$} && $path =~ m{(?:/hooks|git-path\s+hooks\)?)/pre-push\)?$};
    return 0 unless $path =~ m{(?:^|/)\.git(?:/(?:worktrees|modules)/[^/]+)?/hooks(?:/([^/]*))?/?$};
    my $name = $1;
    return 1 if !defined $name || $name eq '' || $name eq '.';
    return glob_matches($name, 'pre-push');
}

sub is_git_config { normalize($_[0]) =~ m{(?:^|/)\.git/config$} }

sub check_git {
    my @args = @_;
    my $hookspath_option = 0;
    while (@args && $args[0] =~ /^-/) {
        my $o = shift @args;
        $hookspath_option = 1 if $o =~ /core\.hookspath/i;
        if ($o =~ /^(?:-C|-c|--git-dir|--work-tree|--namespace|--config-env)$/ && @args) {
            my $v = shift @args;
            $hookspath_option = 1 if $o =~ /^(?:-c|--config-env)$/ && $v =~ /^core\.hookspath(?:=|$)/i;
        }
    }
    my $sub = shift(@args) // return;
    if ($sub eq 'push' || $sub eq 'commit') {
        stop('core.hooksPath の指定') if $hookspath_option;
        while (@args) {
            my $a = shift @args;
            last if $a eq '--';
            stop('--no-verify') if $a =~ /^--no-veri(?:f|fy)?$/;
            next unless $sub eq 'commit';
            if ($a =~ /^--(?:message|file|reuse-message|reedit-message|author|date|template|trailer|fixup|squash)$/) {
                shift @args;
            }
            elsif ($a =~ /^-([^-].*)$/s) {
                my @flags = split //, $1;
                while (@flags) {
                    my $f = shift @flags;
                    stop('commit -n') if $f eq 'n';
                    # 値を取るフラグより後ろは、その値
                    if ($f =~ /^[mFCct]$/) { shift @args unless @flags; last }
                    last if $f =~ /^[uS]$/;
                }
            }
        }
    }
    elsif ($sub eq 'config') {
        my @pos;
        my $writes = 0;
        my $reads  = 0;
        while (@args) {
            my $a = shift @args;
            if    ($a =~ /^(?:-f|--file|--blob|--type|--default|--comment|--value)$/) { shift @args }
            elsif ($a =~ /^--(?:add|unset|unset-all|replace-all|remove-section|rename-section)$/) { $writes = 1 }
            elsif ($a =~ /^(?:--get(?:-all|-regexp|-urlmatch)?|--list|-l)$/) { $reads = 1 }
            elsif ($a !~ /^-/) { push @pos, $a }
        }
        # git 2.46 以降の git config set / unset などの書き方
        if (@pos && $pos[0] =~ /^(?:set|unset|rename-section|remove-section|get|list|edit)$/) {
            my $verb = shift @pos;
            if ($verb =~ /^(?:get|list)$/) { $reads = 1 }
            else                           { $writes = 1 }
        }
        return if $reads;
        if ($writes && grep({ /^core$/i } @pos) && !grep({ /\./ } @pos)) {
            stop('core セクションの削除・改名');
        }
        my ($i) = grep { $pos[$_] =~ /^core\.hookspath$/i } 0 .. $#pos;
        # 値を渡すか、削除などの指定があれば変更。名前だけなら読み取り
        stop('core.hooksPath の変更') if defined $i && ($writes || $i < $#pos);
    }
}

my $destructive = qr/^(?:rm|rmdir|unlink|shred|trash|trash-put|mv|truncate|chmod|chown|tee)$/;
# 前に置くコマンドと、値を次の単語に取るオプション
my %wrapper = (
    sudo    => qr/^-[ugCDhprtU]$/,
    env     => qr/^-[uCS]$/,
    timeout => qr/^-[sk]$/,
    nice    => qr/^-n$/,
    xargs   => qr/^-[InPdaELs]$/,
    (map { $_ => qr/(?!)/ } qw(command exec nohup time builtin if then else elif do while until ! {)),
);

# 単純コマンドの、実行される名前と引数
sub command_of {
    my @w = @_;
    while (@w) {
        my $w    = shift @w;
        next if $w =~ /^\w+=/;
        (my $name = $w) =~ s{.*/}{};
        return ($name, @w) unless $wrapper{$name};
        while (@w && $w[0] =~ /^(?:-|\w+=|\d+(?:\.\d+)?[smhd]?$)/) {
            my $o = shift @w;
            shift @w if $o =~ $wrapper{$name};
        }
    }
    return ('');
}

sub check_files {
    my ($dir, $name, @a) = @_;
    my @path = grep { !/^-/ } @a;
    # 読むだけの使い方は通す
    if ($name eq 'find') {
        my @start;
        push @start, shift @a while @a && $a[0] !~ /^[-(!]/;
        my $changes = grep { $_ eq '-delete' } @a;
        for my $i (0 .. $#a - 1) {
            next unless $a[$i] =~ /^-(?:exec|execdir|ok)$/;
            (my $run = $a[ $i + 1 ]) =~ s{.*/}{};
            $changes = 1 if $run =~ $destructive;
        }
        return unless $changes;
        my @names = map { $a[$_] =~ /^-i?name$/ ? $a[ $_ + 1 ] // () : () } 0 .. $#a;
        return if @names && !grep { glob_matches($_, 'pre-push') } @names;
        @path = grep { is_hook($_, $dir) || (@names && m{^\.$|(?:^|/)\.git/?$}) } @start;
        stop('pre-push の削除・置き換え') if @path;
        return;
    }
    if ($name =~ /^(?:cp|mv|ln|install|rsync)$/) {
        my ($t) = grep { $a[$_] =~ /^(?:-t|--target-directory)$/ } 0 .. $#a;
        my ($joined) = map { /^--target-directory=(.*)/ ? $1 : () } @a;
        my $to = defined $t ? $a[ $t + 1 ] : $joined;
        my @from = @path;
        if    (defined $to) { @from = grep { $_ ne $to } @from }
        elsif (@from > 1)   { $to = pop @from }
        stop('pre-push の削除・置き換え') if $name eq 'mv' && grep { is_hook($_, $dir) } @from;
        return unless defined $to && is_hook($to, $dir);
        # hooks フォルダに別の名前のフックを入れるのは通す
        my $into_dir = normalize($to) =~ m{(?:^|/)hooks/?\.?$} || ($dir =~ m{/hooks$} && $to =~ m{^\./?$});
        return if $into_dir && $name ne 'rsync' && !grep({ /^-[a-zA-Z]*[rRaT]/ } @a)
            && !grep { glob_matches((m{([^/]*)/*$})[0], 'pre-push') } @from;
        stop('pre-push の削除・置き換え');
    }
    elsif ($name eq 'sed' || $name eq 'perl') { return unless grep { /^-[a-zA-Z0-9]*i|^--in-place/ } @a }
    elsif ($name eq 'dd') { @path = map { /^of=(.*)/ ? $1 : () } @a }
    elsif ($name eq 'chmod') { return if @path && $path[0] =~ /^(?:[ugoa]*\+[rwx]+|0?[75][0-7]{2})$/ }
    elsif ($name !~ $destructive) { return }
    stop('pre-push の削除・置き換え') if grep { is_hook($_, $dir) } @path;
    stop('core.hooksPath の変更') if $raw =~ /hookspath/i && grep { is_git_config($_) } @path;
}

my $dir = '';
for my $c (@commands) {
    my @w = @{ $c->{words} };
    stop('pre-push の書き換え') if grep { is_hook($_, $dir) } @{ $c->{writes} };
    stop('core.hooksPath の変更') if $raw =~ /hookspath/i && grep { is_git_config($_) } @{ $c->{writes} };
    stop('core.hooksPath の指定')
        if grep { /^GIT_CONFIG_(?:KEY_\d+|PARAMETERS)=.*core\.hookspath/i } @w;

    # env や timeout などを前に置いた形も拾うため、どの位置の git も見る
    for my $i (0 .. $#w) {
        check_git(@w[ $i + 1 .. $#w ]) if $w[$i] =~ m{(?:^|/)git$};
    }

    my ($name, @a) = command_of(@w);
    if ($name eq 'cd' || $name eq 'pushd') {
        my $to = normalize((grep { !/^-/ } @a)[-1] // '') =~ s{/$}{}r;
        $dir = $to =~ m{(?:^|/)\.git(?:/|$)} ? $to : '';
        next;
    }
    check_files($dir, $name, @a);
}
